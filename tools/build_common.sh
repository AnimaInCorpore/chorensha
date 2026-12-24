# The build itself, for build.sh, build_mac.sh and build_win.sh. They set the
# tools as functions (vasm, vlink, x68k_ld, x68k_objcopy, asm56000, cldlod) and
# read this file from the repository's root.
#
# The first error stops the build. Only the X68000 program is left out, with a
# message, if its linker does not run here: the Falcon port does not need it.

set -e

BUILD_STEP="checking the tools"
trap '[ $? -eq 0 ] || echo "BUILD FAILED: $BUILD_STEP" >&2' EXIT

# 126 and 127: the shell could not start the program. Any other status will do,
# as the source it is given does not exist (without one, vasm would read the
# terminal, and write an a.out).

check_tool() {
	status=0
	"$1" tools/no-such-file </dev/null >/dev/null 2>&1 || status=$?

	if [ $status -eq 126 ] || [ $status -eq 127 ]; then
		echo "$1 does not run here: $2" >&2
		return 1
	fi
}

check_tool vasm "$VASM_HINT"
check_tool vlink "$VLINK_HINT"

PYTHON=
for name in python3 python; do
	if "$name" -c "import sys; sys.exit(sys.version_info < (3, 6))" >/dev/null 2>&1; then
		PYTHON=$name
		break
	fi
done

#
# X68000
#
if x68k_ld --version </dev/null >/dev/null 2>&1; then
	BUILD_STEP="the X68000 program"

	vasm sources/sz2.s -quiet -Felf -nosym -no-opt -m68000 -rangewarnings -o binaries/sz2_x68k.o
	vasm sources/x68000/mem_map.s -quiet -Felf -nosym -no-opt -m68000 -rangewarnings -o binaries/mem_map.o
	x68k_ld -q -o binaries/sz2.o binaries/sz2_x68k.o binaries/mem_map.o
	x68k_objcopy -O xfile binaries/sz2.o binaries/sz2.x

	# The sources have to give the original program, byte for byte.

	if [ -n "$PYTHON" ]; then
		"$PYTHON" tools/check_x68000.py binaries/sz2.x binaries/sz2.o binaries/x68000/sz2.hex
	else
		echo "X68000: no Python 3, so sz2.x is not compared with the original and its header may be wrong (tools/check_x68000.py)." >&2
	fi

	cp binaries/sz2.x binaries/x68000/CH68_101_B/SZ2.X
else
	echo "X68000: the Human68k linker does not run here, so the X68000 program is not built." >&2
fi

#
# Atari
#
BUILD_STEP="the Atari program"

vasm sources/sz2.s -quiet -no-opt -Faout -m68030 -D__ATARI__ -o binaries/sz2_atari.o
vasm sources/mcdrv.s -quiet -no-opt -Faout -m68030 -D__ATARI__ -o binaries/mcdrv.o

for name in main mem_map input emulator machine graphics audio music; do
	vasm sources/atari/$name.s -quiet -Faout -m68030 -o binaries/$name.o
done

ATARI_OBJECTS="binaries/main.o binaries/sz2_atari.o binaries/mem_map.o binaries/input.o binaries/emulator.o binaries/machine.o binaries/graphics.o binaries/audio.o binaries/music.o binaries/mcdrv.o"

vlink $ATARI_OBJECTS -tos-flags 7 -bataritos -estart -o binaries/atari/sz2_dbg.tos
vlink $ATARI_OBJECTS -s -tos-flags 7 -bataritos -estart -o binaries/atari/sz2.tos

BUILD_STEP="the DSP program"

asm56000 -q -a -isources/atari -bbinaries/dsprite.cld -z -lbinaries/dsprite.lst sources/atari/dsprite.asm
# dsprite.asm places its code by hand around fixed data (internal P up to
# $1FF, external from $200), and the assembler can size a forward jump
# differently in its two passes without an error: check the listing for code
# placed twice and for jump targets that missed their labels.
if [ -n "$PYTHON" ]; then
	"$PYTHON" tools/check_dsp_listing.py binaries/dsprite.lst
else
	DSP_OVERLAP=$(grep -E "^ *[0-9]+ +P:[0-9A-F]{4} [0-9A-F]{6}" binaries/dsprite.lst | awk '{print $2}' | sort | uniq -d | head -3)
	if [ -n "$DSP_OVERLAP" ]; then echo "dsprite.asm: code overlaps at $DSP_OVERLAP" >&2; exit 1; fi
fi
# TOS's Dsp_LoadProg needs CRLF line endings (an LF file crashes it). The DOS
# cldlod writes them, a native one does not.
cldlod binaries/dsprite.cld | awk '{ sub(/\r$/, ""); printf "%s\r\n", $0 }' > binaries/atari/dsprite.lod
grep -q "^_END" binaries/atari/dsprite.lod

#
# Amiga
#

echo "Built binaries/atari/sz2.tos and binaries/atari/dsprite.lod."
