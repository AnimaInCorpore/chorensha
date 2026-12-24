	xdef ikbd_handler

	xdef program_exit_request

; ------------------------------------------------------------------------------
	text
; ------------------------------------------------------------------------------

; IKBD/MIDI interrupt routine (works only for the IKBD standard mode configuration).
;
; Each device has its own state (keyboard_input, joystick_input, mouse_input:
; emulator.s), which _JOYGET combines: a device that moves does not release
; what another one holds. The stick's fire button is an example, as the IKBD
; reports it as the right mouse button.

ikbd_handler:
	movem.l	d0-d1/a0,-(sp)

.next_byte:
	btst	#0,$fffffc04.w ; A MIDI byte: nobody wants it, but it holds the
	beq.s	.no_midi_byte ; interrupt line until it is read.

	tst.b	$fffffc06.w

.no_midi_byte:
	btst	#0,$fffffc00.w
	beq.s	.no_ikbd_byte

	move.b	$fffffc02.w,d0
	move.l	processing_routine,a0
	jsr		(a0)

.no_ikbd_byte:
	; Both ACIAs share one line, and the MFP interrupts only when it falls:
	; go on while it is low, or a byte that came meanwhile stays unread and
	; no other interrupt comes.

	btst	#4,$fffffa01.w
	beq.s	.next_byte

	movem.l	(sp)+,d0-d1/a0

	rte

; ------------------------------------------------------------------------------

; The routines for the next IKBD byte: d0.b = the byte. They may change
; d0-d1/a0.

process_key_code:
	cmp.b	#$f6,d0 ; Key?
	bhs.s	process_packet_header

	cmp.b	#$01+$80,d0 ; "ESC" released?
	bne.s	.no_exit_request

	move	#-1,program_exit_request

	rts

.no_exit_request:
	moveq	#$7f,d1
	and.b	d0,d1

	cmp.b	#$19,d1 ; "P"?
	bne.s	.not_pause

	tst.b	d0
	spl		keyboard_pause ; Pressed: $ff, released: 0.

	rts

.not_pause:
	; Joystick emulation.

	lea		key_table,a0

.find_key:
	tst.b	(a0)
	beq.s	.done ; Not a key of the game.

	cmp.b	(a0),d1
	beq.s	.key_found

	addq.l	#4,a0

	bra.s	.find_key

.key_found:
	move.b	1(a0),d1 ; What the key presses.
	tst.b	d0
	bmi.s	.key_released

	not.b	d1
	and.b	d1,keyboard_input

	move.b	2(a0),d1 ; What it releases: the opposite direction.

.key_released:
	or.b	d1,keyboard_input

.done:
	rts

; ------------------------------------------------------------------------------

process_packet_header:
	cmp.b	#$fe,d0 ; Joystick?
	bhs.s	.joystick

	cmp.b	#$f8,d0
	blo.s	.other_packet

	cmp.b	#$fc,d0 ; Mouse?
	blo.s	.mouse

	; A packet the game has not asked for (status, absolute mouse, time of
	; day, joystick report): skip its bytes.

.other_packet:
	moveq	#0,d1
	move.b	d0,d1
	lea		packet_lengths-$f6,a0
	move.b	(a0,d1.w),packet_bytes_left

	move.l	#skip_packet_byte,processing_routine

	rts

.joystick:
	; d0.b = %1111111n (n = joystick number).

	move.l	#process_joystick_data,processing_routine

	rts

.mouse:
	; d0.b = %111110lr (l = left button, r = right button).

	moveq	#-1,d1

	btst	#0,d0
	beq.s	.not_right_button

	bclr	#5,d1 ; Joystick button #2 down.

.not_right_button:
	btst	#1,d0
	beq.s	.not_left_button

	bclr	#6,d1 ; Joystick button #1 down.

.not_left_button:
	move.b	d1,mouse_input

	move.b	#2,packet_bytes_left ; The movement.
	move.l	#skip_packet_byte,processing_routine

	rts

; ------------------------------------------------------------------------------

process_joystick_data:
	; d0.b = %t000dddd (t = trigger, d = directions).

	not.b	d0
	or.b	#$f0,d0
	move.b	d0,joystick_input

	move.l	#process_key_code,processing_routine

	rts

; ------------------------------------------------------------------------------

skip_packet_byte:
	subq.b	#1,packet_bytes_left
	bne.s	.more

	move.l	#process_key_code,processing_routine

.more:
	rts

; ------------------------------------------------------------------------------
	data
; ------------------------------------------------------------------------------

processing_routine:
	dc.l	process_key_code

; Scan code, the bits of the X68000's joystick port the key presses, those it
; releases, 0.

key_table:
	dc.b	$2a,%01000000,0,0 ; "Left SHIFT": button #1.
	dc.b	$1d,%00100000,0,0 ; "CONTROL": button #2.
	dc.b	$4b,%00000100,%00001000,0 ; "Left arrow".
	dc.b	$4d,%00001000,%00000100,0 ; "Right arrow".
	dc.b	$48,%00000001,%00000010,0 ; "Up arrow".
	dc.b	$50,%00000010,%00000001,0 ; "Down arrow".
	dc.b	0

packet_lengths: ; The bytes that follow the headers $f6 to $fd (the mouse packets are not looked up).
	dc.b	7,5,2,2,2,2,6,2

	even

; ------------------------------------------------------------------------------
	bss
; ------------------------------------------------------------------------------

program_exit_request:
	ds		1

packet_bytes_left:
	ds.b	1
	even

; ------------------------------------------------------------------------------
	end
; ------------------------------------------------------------------------------
