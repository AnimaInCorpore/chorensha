
	xdef start

; ------------------------------------------------------------------------------
	text
; ------------------------------------------------------------------------------

start:
	move.l	4(sp),a0
	move.l	#256,d0
	add.l	12(a0),d0
	add.l	20(a0),d0
	add.l	28(a0),d0

	lea		(a0,d0.l),a1
	move.l	a1,game_heap_address

	add.l	#$100000,d0 ; Reserve 1 MB heap memory for the game.

	; Free unused memory.

	move.l	d0,-(sp)
	move.l	a0,-(sp)
	clr		-(sp)
	move	#74,-(sp)
	trap	#1
	lea		12(sp),sp

	; Super mode.

	pea		0
	move	#32,-(sp)
	trap	#1
	addq	#6,sp

	move.l	d0,old_stack_address
	move	sr,old_sr

	lea		my_stack,sp

	; Machine detection.

	jsr		detect_machine

	lea		no_falcon_text,a0
	cmp		#3,machine_type ; _MCH: 3 = Falcon030, above it clones. -1 = none.
	blt		stop_program

	; Load DSP program.

	move.l	#16000,-(sp)
	move.l	#16000,-(sp)
	move	#107,-(sp)
	trap	#14
	add		#10,sp

	pea		dsp_program_buffer
	move	#3,-(sp)
	pea		dsp_program_file_name
	move	#108,-(sp)
	trap	#14
	add		#12,sp

	lea		no_dsp_program_text,a0
	tst.l	d0
	bmi		stop_program

	; DSP synchronization.

	btst	#0,$ffffa202.w
	beq		*-6

	tst.l	$ffffa204.w

	; Print info text.

	jsr		print_info_text

	; Wait for user input.

	move	#1,-(sp)
	trap	#1
	addq.l	#2,sp

	; Initialize system and start emulator.

	jsr		initialize_audio

	lea		no_memory_text,a0
	tst.l	d0
	bmi		stop_program

	jsr		initialize_graphics

	tst.l	d0
	beq.s	.graphics_ready

	lea		no_memory_text,a0
	addq.l	#1,d0
	beq.s	.no_graphics

	lea		no_background_text,a0

.no_graphics:
	move.l	a0,-(sp)
	jsr		release_audio
	move.l	(sp)+,a0

	bra		stop_program

.graphics_ready:
	jsr		initialize_machine

	jsr		start_emulator

	jsr		release_machine
	jsr		release_graphics
	jsr		release_audio

	move	old_sr,sr ; TOS needs its interrupts (release_machine masks them).

	; Did the game give up (emulator.s)?

	tst.b	game_failed
	beq.s	exit_program

	lea		game_out_of_memory_text,a0
	tst.b	failed_file_name
	beq.s	stop_program

	lea		game_no_file_text,a0
	bsr		print_text
	lea		failed_file_name,a0

	; Stop with a message: a0 = the text.

stop_program:
	bsr		print_text
	lea		press_key_text,a0
	bsr		print_text

	move	#7,-(sp)
	trap	#1
	addq.l	#2,sp

exit_program:
	; User mode.

	move.l	old_stack_address,-(sp)
	move	#32,-(sp)
	trap	#1
	addq	#6,sp

	clr		-(sp)
	trap	#1

; ------------------------------------------------------------------------------

; a0 = the text.

print_text:
	move.l	a0,-(sp)
	move	#9,-(sp)
	trap	#1
	addq.l	#6,sp

	rts

; ------------------------------------------------------------------------------

print_info_text:
	; Print welcome text.

	pea		welcome_text
	move	#9,-(sp)
	trap	#1
	addq.l	#6,sp

	; Print detected machine type.

	move.l	machine_type,d0
	cmp.l	#-1,d0
	beq		.no_detection_info

	lea		machine_type_table,a0

.machine_type_loop:
	move.l	(a0)+,d1
	move.l	(a0)+,a6

	cmp.l	#-1,d1
	beq		.no_detection_info

	cmp.l	d0,d1
	bne		.machine_type_loop

	pea		detected_machine_text
	move	#9,-(sp)
	trap	#1
	addq.l	#6,sp

	move.l	a6,-(sp)
	move	#9,-(sp)
	trap	#1
	addq.l	#6,sp

	; Print detected CPU.

	move.l	machine_cpu,d0
	cmp.l	#-1,d0
	beq		.no_detection_info

	divu	#10,d0
	add.b	d0,machine_cpu_text+5

	pea		separator_text
	move	#9,-(sp)
	trap	#1
	addq.l	#6,sp

	pea		machine_cpu_text
	move	#9,-(sp)
	trap	#1
	addq.l	#6,sp

	; Print detected FPU.

	cmp.l	#-1,machine_fpu
	beq		.no_fpu

	tst		machine_fpu
	beq		.no_fpu

	pea		separator_text
	move	#9,-(sp)
	trap	#1
	addq.l	#6,sp

	move.l	machine_fpu,d0
	swap	d0
	lea		fpu_type_table-4,a0 ; Note: -4!

.fpu_loop:
	lsr		#1,d0
	addq	#4,a0
	bcc		.fpu_loop

	move.l	(a0),-(sp)
	move	#9,-(sp)
	trap	#1
	addq.l	#6,sp

.no_fpu:
	; Print detected SuperVidel.

	cmp.l	#-1,machine_supervidel
	beq		.no_supervidel

	pea		separator_text
	move	#9,-(sp)
	trap	#1
	addq.l	#6,sp

	pea		machine_supervidel_text
	move	#9,-(sp)
	trap	#1
	addq.l	#6,sp

.no_supervidel:
    ; Detect Fast-RAM.

    cmp		#-1,machine_has_fast_ram
	bne		.no_fast_ram

	pea		separator_text
	move	#9,-(sp)
	trap	#1
	addq.l	#6,sp

	pea		machine_fast_ram_text
	move	#9,-(sp)
	trap	#1
	addq.l	#6,sp

.no_fast_ram:
	pea		line_end_text
	move	#9,-(sp)
	trap	#1
	addq.l	#6,sp

.no_detection_info:
	cmp.l	#30,machine_cpu
	beq.s	.cpu_supported

	lea		cpu_warning_text,a0
	bsr		print_text

.cpu_supported:
	pea		press_space_text
	move	#9,-(sp)
	trap	#1
	addq.l	#6,sp

	rts

; ------------------------------------------------------------------------------
	data
; ------------------------------------------------------------------------------

welcome_text:
	dc.b	'Cho Ren Sha 68k',10,13
	dc.b	'---------------',10,13
	dc.b	10,13
	dc.b	'Original X68000 version (c) 1995 by Famibe No Yosshin.',10,13
	dc.b	10,13
	dc.b	'Atari Falcon030 port [beta 2] by Sascha Springer.',10,13
	dc.b	10,13
	dc.b	0

press_space_text:
	dc.b	10,13
	dc.b	'Press SPACE to start...',10,13
	dc.b	0

press_key_text:
	dc.b	10,13
	dc.b	10,13
	dc.b	'Press a key to return to the desktop...',10,13
	dc.b	0

cpu_warning_text:
	dc.b	10,13
	dc.b	'The game needs an MC68030 and may crash on this CPU.',10,13
	dc.b	0

no_falcon_text:
	dc.b	'Cho Ren Sha 68k needs a Falcon030.',0

no_dsp_program_text:
	dc.b	'Cho Ren Sha 68k cannot load DSPRITE.LOD.',10,13
	dc.b	'It has to be in the same folder as SZ2.TOS.',0

no_memory_text:
	dc.b	10,13
	dc.b	'There is not enough free ST-RAM: the game needs a Falcon030 with 14 MB.',0

no_background_text:
	dc.b	10,13
	dc.b	'The game cannot open ETC_DAT\BACKGND.DAT.',0

game_no_file_text:
	dc.b	10,13
	dc.b	'The game stopped, as it cannot open ',0

game_out_of_memory_text:
	dc.b	10,13
	dc.b	'The game stopped, as it ran out of memory.',0

detected_machine_text:
	dc.b	'Detected machine: ',0

separator_text:
	dc.b	', ',0

line_end_text:
	dc.b	'.',10,13,0

machine_type_atari_st_text:
	dc.b	'Atari ST',0

machine_type_atari_ste_text:
	dc.b	'Atari STE',0

machine_type_atari_st_book_text:
	dc.b	'Atari ST Book',0

machine_type_atari_mega_ste_text:
	dc.b	'Atari Mega STE',0

machine_type_atari_tt_text:
	dc.b	'Atari TT',0

machine_type_atari_falcon030_text:
	dc.b	'Atari Falcon030',0

machine_type_medusa_text:
	dc.b	'Medusa T40',0

machine_type_milan_text:
	dc.b	'Milan',0

machine_type_aranym_text:
	dc.b	'ARAnyM',0

machine_cpu_text:
	dc.b	'MC68000 CPU',0

machine_fast_ram_text:
	dc.b	'Fast-RAM',0

machine_supervidel_text:
	dc.b	'SuperVidel',0

fpu_type_sfp004:
	dc.b	'SFP004 FPU card',0
	
fpu_type_mc68881_or_mc68882:
	dc.b	'MC68881/2 FPU',0
	
fpu_type_mc68040_internal:
	dc.b	'MC68040 internal FPU',0
	
fpu_type_mc68060_internal:
	dc.b	'MC68060 internal FPU',0

dsp_program_file_name:
	dc.b	'dsprite.lod',0

	even

fpu_type_table:
	dc.l	fpu_type_sfp004
	dc.l	fpu_type_mc68881_or_mc68882
	dc.l	fpu_type_mc68881_or_mc68882
	dc.l	fpu_type_mc68040_internal
	dc.l	fpu_type_mc68060_internal
	
machine_type_table:
	dc.l	$00000000,machine_type_atari_st_text
	dc.l	$00010000,machine_type_atari_ste_text
	dc.l	$00010010,machine_type_atari_mega_ste_text
	dc.l	$00020000,machine_type_atari_tt_text
	dc.l	$00030000,machine_type_atari_falcon030_text
	dc.l	$00040000,machine_type_milan_text
	dc.l	$00050000,machine_type_aranym_text
	dc.l	-1,0

; ------------------------------------------------------------------------------
	bss
; ------------------------------------------------------------------------------

dsp_program_buffer:
	ds.l	10000

old_stack_address:
	ds.l	1

	ds.l	1024
my_stack:

old_sr:
	ds.w	1

; ------------------------------------------------------------------------------
	end
; ------------------------------------------------------------------------------

