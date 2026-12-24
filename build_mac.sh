#!/bin/sh
# Builds the X68000 program (with wine) and the Falcon port on macOS. VASM and
# VLINK name other builds of these two tools.

cd "$(dirname "$0")" || exit 1

# The native ASM56000 rebuild of Motorola's CLAS56 ("make asm56000 cldlod" in
# its checkout). Set DSP_TOOLS to its build directory if it is not next to this
# one.
DSP_TOOLS="${DSP_TOOLS:-../ASM56000/build}"

vasm() { "${VASM:-./tools/vasmm68k_mot_mac}" "$@"; }
vlink() { "${VLINK:-./tools/vlink_mac}" "$@"; }
x68k_ld() { wine ./tools/human68k-ld.exe "$@"; }
x68k_objcopy() { wine ./tools/human68k-objcopy.exe "$@"; }
asm56000() { "$DSP_TOOLS/asm56000" "$@"; }
cldlod() { "$DSP_TOOLS/cldlod" "$@"; }

VASM_HINT="set VASM to a vasmm68k_mot built for this system."
VLINK_HINT="set VLINK to a vlink built for this system."

. ./tools/build_common.sh
