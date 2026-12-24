#!/usr/bin/env python3
"""Compares the X68000 program with the original, byte for byte.

usage: check_x68000.py sz2.x sz2.o original.hex

sz2.x        the program (human68k-objcopy -O xfile)
sz2.o        what it was made from (human68k-ld -q), for the sizes
original.hex the original program, as an xxd dump

human68k-objcopy leaves some fields of the header as they were in memory
(section sizes, load mode, reserved bytes), so they differ from run to run.
They are put right in sz2.x first, with the sizes from sz2.o.

Our program also has a symbol table, which the original does not: its size in
the header and what follows the original's end are not compared.
"""

import re
import struct
import sys

ZERO = [0x02, 0x03, *range(0x20, 0x40)]  # Reserved, but for $03: the load mode (normal).
SECTION_SIZES = {"CODE": 0x0C, "DATA": 0x10, "BSS": 0x14}
SYMBOLS_SIZE = range(0x1C, 0x20)


def section_sizes(path):
    """The section sizes of an ELF file (32 bits, big-endian)."""
    elf = open(path, "rb").read()
    if elf[:6] != b"\x7fELF\x01\x02":
        sys.exit("%s: not a 68000 ELF file" % path)
    table, = struct.unpack_from(">I", elf, 32)
    entry_size, count, names = struct.unpack_from(">HHH", elf, 46)
    sections = [struct.unpack_from(">10I", elf, table + i * entry_size) for i in range(count)]
    names = elf[sections[names][4]:]
    return {names[s[0]:].split(b"\0")[0].decode("latin-1"): s[5] for s in sections}


def read_dump(path):
    """The bytes of an xxd dump."""
    data = bytearray()
    for line in open(path, encoding="latin-1"):
        match = re.match(r"([0-9a-f]+): ((?:[0-9a-f]{2,4} )+)", line)
        if not match or int(match[1], 16) != len(data):
            sys.exit("%s: not a complete xxd dump at $%x" % (path, len(data)))
        data += bytes.fromhex(match[2])
    return bytes(data)


def main():
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    program_path, object_path, original_path = sys.argv[1:]

    program = bytearray(open(program_path, "rb").read())
    if program[:2] != b"HU":
        sys.exit("%s: not an X68000 program" % program_path)

    sizes = section_sizes(object_path)
    for offset in ZERO:
        program[offset] = 0
    for name, offset in SECTION_SIZES.items():
        struct.pack_into(">I", program, offset, sizes[name])
    open(program_path, "wb").write(program)

    original = read_dump(original_path)
    if len(program) < len(original):
        sys.exit("X68000: %s is shorter than the original (%d bytes, not %d)"
                 % (program_path, len(program), len(original)))

    wrong = [i for i in range(len(original)) if program[i] != original[i] and i not in SYMBOLS_SIZE]
    if wrong:
        print("X68000: %s differs from the original in %d bytes:" % (program_path, len(wrong)))
        for i in wrong[:10]:
            print("  $%06x: $%02x, not $%02x" % (i, program[i], original[i]))
        sys.exit(1)

    print("X68000: %s is the original program (%d bytes compared)." % (program_path, len(original)))


if __name__ == "__main__":
    main()
