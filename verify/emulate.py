"""Run the changed code in an emulator with fake Windows calls and compare the original file with the patched one.

    uv run --with pefile --with unicorn verify/emulate.py original.exe patched.exe
"""
import struct
import sys

import pefile
from unicorn import UC_ARCH_X86, UC_HOOK_CODE, UC_MODE_64, Uc
from unicorn.x86_const import *

STACK, STUBS = 0x20008000, 0x30000000
VOLATILE = (UC_X86_REG_RCX, UC_X86_REG_RDX, UC_X86_REG_R8, UC_X86_REG_R9, UC_X86_REG_R10, UC_X86_REG_R11)


def load(path):
    pe = pefile.PE(path)
    base, image = pe.OPTIONAL_HEADER.ImageBase, bytes(pe.get_memory_mapped_image())
    cpu, names = Uc(UC_ARCH_X86, UC_MODE_64), {}
    cpu.mem_map(base, len(image) + 0xFFFF & ~0xFFF)
    cpu.mem_write(base, image)
    cpu.mem_map(0x20000000, 0x10000)
    cpu.mem_map(STUBS, 0x10000)
    cpu.mem_write(STUBS, b"\xc3" * 0x10000)  # every fake Windows call returns at once
    for n, item in enumerate(i for dll in pe.DIRECTORY_ENTRY_IMPORT for i in dll.imports):
        names[STUBS + n * 16] = (item.name or b"?").decode()
        cpu.mem_write(item.address, struct.pack("<Q", STUBS + n * 16))
    return cpu, names


def run(cpu, names, start, stop, result):
    calls = []

    def on_call(cpu, address, size, _):
        if address not in names:
            return
        calls.append((names[address], cpu.reg_read(UC_X86_REG_RCX), cpu.reg_read(UC_X86_REG_RSP) % 16))
        cpu.reg_write(UC_X86_REG_RAX, result(names[address]))
        for register in VOLATILE:  # a real call may destroy these
            cpu.reg_write(register, 0xDEAD)

    hook = cpu.hook_add(UC_HOOK_CODE, on_call, begin=STUBS, end=STUBS + 0x10000)
    cpu.emu_start(start, stop, count=5000)
    cpu.hook_del(hook)
    return calls


WATCHES, WAIT_LIST, TRACE_FLAG, REARM = 0x140077000, 0x140077CE8, 0x140077044, 0x140001540
opened = []
for path in sys.argv[1:3]:
    cpu, names = load(path)
    cpu.mem_write(TRACE_FLAG, b"\0")  # tracing off
    cpu.mem_write(WAIT_LIST, struct.pack("<Q", 0x20001000))
    for i in (0, 1):
        cpu.mem_write(WATCHES + i * 32 + 16, struct.pack("<QQ", 0x500 + i, 0x600 + i))  # key and event from start-up
    opened.append(0)
    for i in (0, 1) * 3:
        cpu.reg_write(UC_X86_REG_RSP, STACK - 8)
        cpu.mem_write(STACK - 8, struct.pack("<Q", 0x140001000))
        cpu.reg_write(UC_X86_REG_RCX, i)
        calls = [c[0] for c in run(cpu, names, REARM, 0x140001000, lambda name: 0 if name.startswith("Reg") else 0x700)]
        opened[-1] += calls.count("RegOpenKeyExA") + calls.count("CreateEventA")
        event = cpu.mem_read(WATCHES + i * 32 + 24, 8)
        assert cpu.reg_read(UC_X86_REG_RAX) & 0xFFFFFFFF == 1 and cpu.reg_read(UC_X86_REG_RSP) == STACK
        assert cpu.mem_read(0x20001000 + (i + 1) * 8, 8) == event, "the wait list must hold the watched event"
    print(f"6 registry changes: {opened[-1]} calls that open something. Calls per change: {', '.join(calls)}")
assert opened == [12, 0], opened
