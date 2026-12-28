from pathlib import Path


def to_signed32(val: int) -> int:
    """Convert a 32-bit unsigned integer to a signed Python int (-2^31 to 2^31-1)."""
    val &= 0xFFFFFFFF
    return val - 0x100000000 if (val & 0x80000000) else val


class RV32IGoldenModel:
    """Cycle-accurate ISA Golden Model for the 12 core RV32I instructions."""

    IMEM_DEPTH = 64  # 64 words = 256 bytes (matches rtl/imem.sv)
    DMEM_DEPTH = 64  # 64 words = 256 bytes (matches rtl/dmem.sv)
    NOP_INSTR = 0x00000013

    def __init__(self, hex_path: Path) -> None: # hardware component state
        self.pc: int = 0
        self.regs: list[int] = [0] * 32
        self.imem: list[int] = [self.NOP_INSTR] * self.IMEM_DEPTH
        self.dmem: list[int] = [0] * self.DMEM_DEPTH
        self.wb_trace: list[tuple[int, int, int]] = []  # (pc, rd_addr, rd_data)
        self._load_hex(hex_path)

    def _load_hex(self, hex_path: Path) -> None:
        if not hex_path.exists():
            raise FileNotFoundError(f"Hex file not found: {hex_path}")
        lines = [
            line.strip()
            for line in hex_path.read_text(encoding="utf-8").splitlines()
            if line.strip() and not line.strip().startswith("//")
        ]
        for idx, word_str in enumerate(lines[: self.IMEM_DEPTH]):
            self.imem[idx] = int(word_str, 16) & 0xFFFFFFFF

    def _write_reg(self, rd: int, val: int, instr_pc: int) -> None:
        # x0 is hardwired to zero; hardware monitor ignores rd == 0 writes
        if rd != 0:
            val32 = val & 0xFFFFFFFF
            self.regs[rd] = val32
            self.wb_trace.append((instr_pc, rd, val32))

    def step(self) -> bool:
        """Execute a single instruction. Returns False when a self-loop halt is reached."""
        word_idx = (self.pc >> 2) & (self.IMEM_DEPTH - 1)
        instr = self.imem[word_idx]

        opcode = instr & 0x7F # Extract opcode (bits 0-6)
        rd = (instr >> 7) & 0x1F # Extract rd (bits 7-11)
        funct3 = (instr >> 12) & 0x7 # Extract funct3 (bits 12-14)
        rs1 = (instr >> 15) & 0x1F # Extract rs1 (bits 15-19)
        rs2 = (instr >> 20) & 0x1F # Extract rs2 (bits 20-24)
        funct7_5 = (instr >> 30) & 0x1 # Extract funct7_5 (bit 30)

        # Extract and sign-extend immediates (matches rtl/imm_gen.sv bit-for-bit)
        imm_i = to_signed32(((instr >> 20) & 0xFFF) | (0xFFFFF000 if (instr & 0x80000000) else 0))

        imm_s_raw = (((instr >> 25) & 0x7F) << 5) | ((instr >> 7) & 0x1F)
        imm_s = to_signed32(imm_s_raw | (0xFFFFF000 if (instr & 0x80000000) else 0))

        b12 = (instr >> 31) & 0x1
        b11 = (instr >> 7) & 0x1
        b10_5 = (instr >> 25) & 0x3F
        b4_1 = (instr >> 8) & 0xF
        imm_b_raw = (b12 << 12) | (b11 << 11) | (b10_5 << 5) | (b4_1 << 1)
        imm_b = to_signed32(imm_b_raw | (0xFFFFE000 if b12 else 0))

        imm_u = instr & 0xFFFFF000

        j20 = (instr >> 31) & 0x1
        j19_12 = (instr >> 12) & 0xFF
        j11 = (instr >> 20) & 0x1
        j10_1 = (instr >> 21) & 0x3FF
        imm_j_raw = (j20 << 20) | (j19_12 << 12) | (j11 << 11) | (j10_1 << 1)
        imm_j = to_signed32(imm_j_raw | (0xFFE00000 if j20 else 0))

        next_pc = (self.pc + 4) & 0xFFFFFFFF

        if opcode == 0b0110011:  # R-Type: ADD, SUB, AND, OR, SLT
            a, b = self.regs[rs1], self.regs[rs2]
            if funct3 == 0b000:
                res = (a - b) if funct7_5 else (a + b)
            elif funct3 == 0b010:
                res = 1 if to_signed32(a) < to_signed32(b) else 0
            elif funct3 == 0b110:
                res = a | b
            elif funct3 == 0b111:
                res = a & b
            else:
                raise ValueError(f"Unsupported R-Type funct3={funct3:#b} at PC={self.pc:#010x}")
            self._write_reg(rd, res, self.pc)

        elif opcode == 0b0010011:  # I-Type: ADDI
            if funct3 == 0b000:
                self._write_reg(rd, self.regs[rs1] + imm_i, self.pc)
            else:
                raise ValueError(f"Unsupported I-Type funct3={funct3:#b} at PC={self.pc:#010x}")

        elif opcode == 0b0000011:  # Load: LW
            addr = (self.regs[rs1] + imm_i) & 0xFFFFFFFF
            mem_idx = (addr >> 2) & (self.DMEM_DEPTH - 1)
            self._write_reg(rd, self.dmem[mem_idx], self.pc)

        elif opcode == 0b0100011:  # Store: SW
            addr = (self.regs[rs1] + imm_s) & 0xFFFFFFFF
            mem_idx = (addr >> 2) & (self.DMEM_DEPTH - 1)
            self.dmem[mem_idx] = self.regs[rs2] & 0xFFFFFFFF

        elif opcode == 0b1100011:  # Branch: BEQ, BNE
            equal = self.regs[rs1] == self.regs[rs2]
            take_branch = (not equal) if (funct3 & 0x1) else equal
            if take_branch:
                next_pc = (self.pc + imm_b) & 0xFFFFFFFF

        elif opcode == 0b0110111:  # U-Type: LUI
            self._write_reg(rd, imm_u, self.pc)

        elif opcode == 0b1101111:  # J-Type: JAL
            self._write_reg(rd, self.pc + 4, self.pc)
            next_pc = (self.pc + imm_j) & 0xFFFFFFFF

        else:
            raise ValueError(f"Unsupported opcode={opcode:#09b} at PC={self.pc:#010x}")

        # Detect infinite halt loop (e.g., beq x0, x0, halt)
        if next_pc == self.pc:
            return False

        self.pc = next_pc
        return True

    def run(self, max_steps: int = 500) -> None:
        for _ in range(max_steps):
            if not self.step():
                break

    def dump_trace(self, trace_path: Path) -> None:
        trace_path.parent.mkdir(parents=True, exist_ok=True)
        with trace_path.open("w", encoding="utf-8") as f:
            for pc, rd, data in self.wb_trace:
                f.write(f"{pc:08x} {rd:02x} {data:08x}\n")


if __name__ == "__main__":
    project_root = Path(__file__).resolve().parent.parent
    hex_file = project_root / "sw" / "program.hex"
    trace_file = project_root / "sim" / "golden_trace.txt"

    model = RV32IGoldenModel(hex_file)
    model.run(max_steps=500)
    model.dump_trace(trace_file)
    print(f"[Golden Model] Generated {len(model.wb_trace)} register-write transactions -> {trace_file}")