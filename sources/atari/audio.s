
	xdef initialize_audio
	xdef release_audio
	xdef convert_pcm_sample
	xdef send_music_tables

;	xdef allocated_samples_buffer
	xdef next_free_sample_address

; ------------------------------------------------------------------------------
	text
; ------------------------------------------------------------------------------

SAMPLES_BUFFER_SIZE=3*1024*1024 ; The effects (370 kB of 8-bit mono) as 16-bit stereo at 24585 Hz.

; Returns d0.l = 0, or -1 if there is not enough memory.

initialize_audio:
	; Allocate the samples buffer (ST-RAM only, for the DMA).

	move	#0,-(sp)
	move.l	#SAMPLES_BUFFER_SIZE,-(sp)
	move	#68,-(sp)
	trap	#1
	addq.l	#8,sp

	tst.l	d0
	beq.s	.no_memory

	move.l	d0,allocated_samples_buffer_address
	move.l	d0,next_free_sample_address
	add.l	#SAMPLES_BUFFER_SIZE,d0
	move.l	d0,samples_buffer_end_address

	jsr		music_init ; MCDRV, for the game's music (music.s).

	moveq	#0,d0

	rts

.no_memory:
	moveq	#-1,d0

	rts

; ------------------------------------------------------------------------------

; The music kernel's tables, after the sprite masks (dsprite.asm music_init).

send_music_tables:
	movem.l	d0/a0-a1,-(sp)

	lea		music_tables,a0
	lea		$ffffa204.w,a1
	move.l	(a0),d0 ; The count, then the words.

.loop:
	btst	#1,$ffffa202.w
	beq		.loop
	move.l	(a0)+,(a1)
	subq.l	#1,d0
	bpl		.loop

	movem.l	(sp)+,d0/a0-a1

	rts

; ------------------------------------------------------------------------------
;
; a0 = the game's PCM entry: 2(a0).l length, 6(a0).l address of 8-bit signed
; mono samples at 12517 Hz (PCM_DAT). Converts them into the samples buffer
; as 16-bit stereo at 24585 Hz, the rate the DSP mixes at, and points the
; entry there. Each output frame lies between two input samples a and b and
; takes a + (b - a) * q / 4, q being its position rounded down to quarters.
;
; A step is a little more than half an interval, so an interval holds one or two
; frames, and the first one starts before a step's length: it is at quarter 0, 1
; or 2, and the second one, a step on, at quarter 2 or 3.
;
; Four silent frames end each sample, so that the DSP's last received word
; is zero.
;

PCM_STEP=33367 ; 12517 / 24585 in 16.16.

convert_pcm_sample:
	movem.l	d0-d7/a1-a2,-(sp)

	move.l	6(a0),a1
	move.l	2(a0),d7
	move.l	next_free_sample_address,a2
	move.l	a2,d6

	move.l	d7,d0 ; At most two frames (8 bytes) an input sample.
	lsl.l	#3,d0
	add.l	#4*4,d0
	add.l	a2,d0
	cmp.l	samples_buffer_end_address,d0
	bhi		.no_room

	subq.l	#2,d7 ; Intervals - 1.
	bmi		.end

	moveq	#0,d0 ; Position within the interval (16-bit fraction).
	move	#PCM_STEP,d1

	move.b	(a1)+,d2 ; a.
	ext		d2

.interval:
	move.b	(a1)+,d5 ; b, the next interval's a.
	ext		d5
	move	d5,d3
	sub		d2,d3
	lsl		#8,d2
	lsl		#6,d3 ; A quarter of the way from a to b.

	move	d0,d4
	add		d1,d0
	bcs.s	.one_frame ; The next frame lies in the next interval.

	cmp		#$4000,d4
	bcc.s	.quarter1

	move	d2,(a2)+ ; Left and right.
	move	d2,(a2)+

	bra.s	.second_frame

.quarter1:
	add		d3,d2
	move	d2,(a2)+
	move	d2,(a2)+
	sub		d3,d2

.second_frame:
	add		d3,d2
	add		d3,d2

	cmp		#$c000,d0
	bcs.s	.quarter2

	add		d3,d2

.quarter2:
	move	d2,(a2)+
	move	d2,(a2)+

	add		d1,d0
	move	d5,d2

	dbf		d7,.interval

	bra.s	.end

.one_frame:
	add		d3,d2
	tst		d4
	bpl.s	.store

	add		d3,d2 ; Quarter 2.

.store:
	move	d2,(a2)+
	move	d2,(a2)+
	move	d5,d2

	dbf		d7,.interval

.end:
	clr.l	(a2)+
	clr.l	(a2)+
	clr.l	(a2)+
	clr.l	(a2)+

	move.l	a2,next_free_sample_address
	move.l	d6,6(a0)
	sub.l	d6,a2
	move.l	a2,2(a0)

	movem.l	(sp)+,d0-d7/a1-a2

	rts

.no_room:
	clr.l	2(a0) ; Silent.

	movem.l	(sp)+,d0-d7/a1-a2

	rts

; ------------------------------------------------------------------------------

release_audio:
	; Free allocated samples buffer.

	move.l	allocated_samples_buffer_address,-(sp)
	move	#73,-(sp)
	trap	#1
	addq.l	#6,sp

	rts

; ------------------------------------------------------------------------------
	data
; ------------------------------------------------------------------------------

music_tables:
	incbin	"opm16_tab.bin"

; ------------------------------------------------------------------------------
	bss
; ------------------------------------------------------------------------------

allocated_samples_buffer_address:
	ds.l	1

next_free_sample_address:
	ds.l	1

samples_buffer_end_address:
	ds.l	1

; ------------------------------------------------------------------------------
	end
; ------------------------------------------------------------------------------


