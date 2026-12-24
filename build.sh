#!/bin/sh
# Builds the X68000 program and the Falcon port on Linux. The Human68k linker
# (human68k-ld, human68k-objcopy) has to be in the PATH for the X68000 program.
# VASM and VLINK name other builds of these two tools. The DSP assembler in
# tools/ is a Windows program; set DSP_TOOLS to the directory of a native one
# (asm56000, cldlod).

cd "$(dirname "$0")" || exit 1

vasm() { "${VASM:-./tools/vasmm68k_mot}" "$@"; }
vlink() { "${VLINK:-./tools/vlink}" "$@"; }
x68k_ld() { human68k-ld "$@"; }
x68k_objcopy() { human68k-objcopy "$@"; }

if [ -n "$DSP_TOOLS" ]; then
	asm56000() { "$DSP_TOOLS/asm56000" "$@"; }
	cldlod() { "$DSP_TOOLS/cldlod" "$@"; }
else
	asm56000() { ./tools/asm56000.exe "$@"; }
	cldlod() { ./tools/cldlod.exe "$@"; }
fi

VASM_HINT="set VASM to a vasmm68k_mot built for this system."
VLINK_HINT="set VLINK to a vlink built for this system."

. ./tools/build_common.sh
