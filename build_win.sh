#!/bin/sh
# Builds the X68000 program and the Falcon port on Windows, from Git Bash,
# MSYS2 or Cygwin. VASM and VLINK name other builds of these two tools.

cd "$(dirname "$0")" || exit 1

vasm() { "${VASM:-./tools/vasmm68k_mot.exe}" "$@"; }
vlink() { "${VLINK:-./tools/vlink.exe}" "$@"; }
x68k_ld() { ./tools/human68k-ld.exe "$@"; }
x68k_objcopy() { ./tools/human68k-objcopy.exe "$@"; }
asm56000() { ./tools/asm56000.exe "$@"; }
cldlod() { ./tools/cldlod.exe "$@"; }

VASM_HINT="tools/vasmm68k_mot.exe needs Cygwin's cygwin1.dll in the PATH. Or set VASM to a vasmm68k_mot.exe that runs."
VLINK_HINT="tools/vlink.exe needs Cygwin's cygwin1.dll in the PATH. Or set VLINK to a vlink.exe that runs."

. ./tools/build_common.sh
