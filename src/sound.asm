;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
; Sound (bank 2, with src/shell.asm). The music (src/music.asm: the toolkit's
; pokeymusic.py player, POKEY channels 1-4; the cave's song leaves 4 silent, the
; title's plays it, and an effect there wins) and the effects (src/sfx.asm:
; tools/sfxconv.py's frames, three voices: POKEY channel 4, TIA 0, TIA 1) are
; ticked a frame at a time into shadows of the registers (POKEY's at $2130, the
; TIA's at TSH), and each frame goes into two rings of eight frames (SNBUF: 8
; bytes a frame, POKEY's AUDF1 .. AUDC4; TBUF: 6, the TIA's AUDC0 .. AUDV1) that
; the HUD's DLI plays out, one frame a frame (src/game.asm nmi). snd_fill runs
; at each step's end (frame_done) and fills them to seven frames: the frames'
; timing is the DLI's, so the music keeps time while a step runs late (up to
; seven frames: a blast's steps); a longer hitch holds a note.
;
; The effects: a voice each by id (src/sfxids.asm: 1-15 POKEY, 16-31 TIA 0,
; 32-47 TIA 1); an effect never changes chip. A request (sfx_req, fixed bank)
; keeps the voice's highest id asked for this step; it starts unless a higher id
; plays on that voice, and its first frames go into the frames already queued,
; from the next the DLI plays. An effect is a frame count, then two bytes a
; frame: POKEY AUDF, AUDC; TIA AUDF, AUDC << 4 | AUDV.
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

SFXPL      = $27E6            ; each voice's next frame (3)
SFXPH      = $27E9
SFXFN      = $27EC            ; ... its frames left
SFXQN      = $27F6            ; (sfx_new: frames to rewrite, the rings' places, the voice)
SFXQX      = $27F7
SFXQT      = $27F8
SFXV       = $27F9
DRPL       = $7FF5            ; the drums (the CPU's bank RAM: only snd_fill reads them,
DRPH       = $7FF6            ;   and a song's start sets them): the stream's next pair
DRW        = $7FF7            ; ... rows to its hit
DRID       = $7FF8            ; ... the hit's id (0: none)
DACCL      = $7FF9            ; ... the rows' clock (the player's tempo, as MU_ACC)
DACCH      = $7FFA
DRSONG     = $27FC            ; ... its song

; The fade (oLevel.musicFade, at the ghost's chill): scrMusicFade takes 100 off the song's
; 44100 a step for 100 steps, so it ends at 0.773 of its pitch and its tempo until the next
; level. Here MUFD goes up a step from 2 (gh_game) to 100: the tempo 21 less a step (of the
; cave's 9102; the original's 20.6), and each divider AUDF + (AUDF + 1) * m / 256 with m = MUFD * 3
; / 4 (at 100: 0.293, as 1 / 0.773; on the way up to 30 cents under the original's curve).
; Past 255: an octave up. The bass (distortion 6) keeps the timbre its AUDF + 1 prime to 15
; gives: the nearest such, one away at most.

; ---- a level's start (SH_SNDSTART): the rings empty and the chips quiet (snd_quiet did
; it as the load began), the Mines' song from the top. snd_song: song A from the top ----
snd_start:
    LDA #0
snd_song:
    LDX #0                      ; (no fade)
    STX MUFD
    PHA
    JSR MU_START
    PLA                         ; the song's drums from the top
dr_start:
    STA DRSONG
    TAX
    LDA DRSL,X
    STA DRPL
    LDA DRSH,X
    STA DRPH
    LDA #$FF                    ; (as MU_START: the first frame falls on a row)
    STA DACCL
    STA DACCH
    JMP dr_pair

; ---- the fade, a frame: the music's three dividers scaled (bank 4's fd_scale: the rule
; above); then the drums ----
fd_tick:
    LDA MUFD
    BEQ dr_tick
    LDA #FD_SCALE               ; (bank 4)
    JSR area2

; ---- the drums, a frame: a row of the music's, then the hits due on it ----
dr_tick:
    LDA MU_ON
    BEQ dr_r
    CLC
    LDA DACCL
    ADC MU_TPL
    STA DACCL
    LDA DACCH
    ADC MU_TPH
    STA DACCH
    BCC dr_r
dr_row:
    LDA DRW
    BNE dr_dec
    LDA DRID                    ; a hit: on TIA 1, unless an effect plays there (a drum
    BEQ dr_next                 ;   cuts the drum before it)
    LDA SFXID+2
    CMP #SN_KICKSNARE+1
    BCS dr_next
    LDA DRID
    LDX #2
    JSR sfx_start
dr_next:
    JSR dr_pair
    JMP dr_row
dr_dec:
    DEC DRW
dr_r:
    RTS
dr_pair:                        ; the stream's next pair into DRW, DRID ($FF: from the top)
    LDA DRPL
    STA PTR2
    LDA DRPH
    STA PTR2+1
    LDY #0
    LDA (PTR2),Y
    CMP #$FF
    BNE drp_g
    LDX DRSONG                  ; (from the song's top)
    LDA DRSL,X
    STA DRPL
    STA PTR2
    LDA DRSH,X
    STA DRPH
    STA PTR2+1
    LDA (PTR2),Y
drp_g:
    STA DRW
    INY
    LDA (PTR2),Y
    STA DRID
    LDA DRPL
    CLC
    ADC #2
    STA DRPL
    BCC drp_r
    INC DRPH
drp_r:
    RTS

; ---- each step's end (SH_SNDFILL): new effects into the frames queued, then the rings
; up to seven frames (of eight) ----
snd_fill:
    LDA MUFD                    ; (the fade: a step on, the tempo 21 less)
    BEQ sf_0
    CMP #100
    BCS sf_0
    INC MUFD
    LDA MU_TPL
    SBC #20                     ; (carry clear)
    STA MU_TPL
    BCS sf_0
    DEC MU_TPH
sf_0:
    LDX #2
sf_n:
    STX SFXV
    JSR sfx_new
    LDX SFXV
    DEX
    BPL sf_n
sf_l:
    LDA SNCNT
    CMP #7
    BCS sf_r
    JSR MU_TICK
    JSR fd_tick                 ; (the fade, then the drums)
    LDX #2
sf_v:
    STX SFXV
    JSR sfx_play
    LDX SFXV
    DEX
    BPL sf_v
    LDX SNWR                    ; POKEY's shadow into its ring
    LDA MU_AUDF+0
    STA SNBUF+0,X
    LDA MU_AUDF+1
    STA SNBUF+1,X
    LDA MU_AUDF+2
    STA SNBUF+2,X
    LDA MU_AUDF+3
    STA SNBUF+3,X
    LDA MU_AUDF+4
    STA SNBUF+4,X
    LDA MU_AUDF+5
    STA SNBUF+5,X
    LDA MU_AUDF+6
    STA SNBUF+6,X
    LDA MU_AUDF+7
    STA SNBUF+7,X
    JSR snd_tix                 ; the TIA's (its place: 6 / 8 of POKEY's)
    LDA TSH+0
    STA TBUF+0,X
    LDA TSH+1
    STA TBUF+1,X
    LDA TSH+2
    STA TBUF+2,X
    LDA TSH+3
    STA TBUF+3,X
    LDA TSH+4
    STA TBUF+4,X
    LDA TSH+5
    STA TBUF+5,X
    LDA SNWR
    CLC
    ADC #8
    AND #63
    STA SNWR
    INC SNCNT                   ; (one instruction: the DLI's DEC can't split it)
    JMP sf_l
sf_r:
    RTS
snd_tix:                        ; X = the TIA ring's place for POKEY's SNWR: SNWR * 3 / 4
    LDA SNWR
    LSR A
    LSR A
    STA SFXQT
    ASL A
    CLC
    ADC SFXQT
    TAX
    RTS

; ---- voice SFXV: a request, started unless a higher id plays; its first frames written
; into the frames already queued, from the next the DLI plays ----
sfx_new:
    LDX SFXV
    LDA SFXRQ,X
    BNE sn_go
    RTS
sn_go:
    CMP SFXID,X
    BCC sn_drop
    JSR sfx_start
    LDA SNCNT                   ; the queued frames
    STA SFXQN
    LDA SNRD
    STA SFXQX
sn_q:
    LDA SFXQN
    BEQ sn_drop
    JSR sfx_play
    LDA SFXV
    BNE sn_t
    LDX SFXQX                   ; POKEY channel 4
    LDA MU_AUDF+6
    STA SNBUF+6,X
    LDA MU_AUDC+6
    STA SNBUF+7,X
    JMP sn_nx
sn_t:
    LDA SFXQX                   ; a TIA channel: its three bytes (AUDC, AUDF, AUDV)
    JSR s2_sfx3               ; SFXQT = A / 4, A = 3 x it
    CLC
    ADC SFXV
    TAX
    LDY SFXV
    LDA TSH-1,Y
    STA TBUF-1,X
    LDA TSH+1,Y
    STA TBUF+1,X
    LDA TSH+3,Y
    STA TBUF+3,X
sn_nx:
    LDA SFXQX
    CLC
    ADC #8
    AND #63
    STA SFXQX
    DEC SFXQN
    JMP sn_q
sn_drop:
    LDX SFXV
    LDA #0
    STA SFXRQ,X
sn_r:
    RTS

; ---- effect A on voice X from its first frame (X kept) ----
sfx_start:
    STA SFXID,X
    TAY
    DEY
    LDA SFXL,Y
    STA PTR2
    LDA SFXH,Y
    STA PTR2+1
    LDY #0
    LDA (PTR2),Y
    STA SFXFN,X
    LDA PTR2
    CLC
    ADC #1
    STA SFXPL,X
    LDA PTR2+1
    ADC #0
    STA SFXPH,X
    RTS

; ---- voice SFXV's next frame into its shadow (POKEY channel 4; TIA 0 or 1: AUDC, AUDF,
; AUDV at TSH + voice - 1, + 1, + 3) ----
sfx_play:
    LDX SFXV
    LDA SFXID,X
    BEQ sp_off
    LDA SFXFN,X
    BEQ sp_end
    DEC SFXFN,X
    LDA SFXPL,X
    STA PTR2
    LDA SFXPH,X
    STA PTR2+1
    LDA SFXID,X                 ; (the bow's pull, the push: each pair for two frames)
    CMP #SN_PUSH
    BEQ sp_h
    CMP #SN_BOWPULL
    BNE sp_a
sp_h:
    LDA SFXFN,X
    LSR A
    BCS sp_p
sp_a:
    LDA SFXPL,X
    CLC
    ADC #2
    STA SFXPL,X
    BCC sp_p
    INC SFXPH,X
sp_p:
    CPX #0
    BNE sp_tia
    LDY #0
    LDA (PTR2),Y
    STA MU_AUDF+6
    INY
    LDA (PTR2),Y
    STA MU_AUDC+6
    RTS
sp_tia:
    LDY #0
    LDA (PTR2),Y
    STA TSH+1,X                 ; AUDF0/1 (TSH+2, +3: X 1, 2)
    INY
    LDA (PTR2),Y
    PHA
    AND #15
    STA TSH+3,X                 ; AUDV0/1 (TSH+4, +5)
    PLA
    LSR A
    LSR A
    LSR A
    LSR A
    STA TSH-1,X                 ; AUDC0/1 (TSH+0, +1)
    RTS
sp_end:
    LDA #0
    STA SFXID,X
sp_off:
    CPX #0                      ; POKEY channel 4: the music's (the title's fourth voice;
    BEQ sp_mu                   ;   in play the song leaves it silent)
    LDA #0
    STA TSH+3,X                 ; (AUDV 0)
    RTS
sp_mu:
    LDA MU_ON                   ; (the music off, as in the room between levels: nothing
    BNE sp_r                    ;   else writes it, and the damsel's kiss ends on a tone)
    STA MU_AUDC+6
sp_r:
    RTS

; ---- the title's sound (no DLIs there to play the rings): a frame, from sh_title's loop
; at each vertical blank. The rings filled as in play, then their next frame to the
; chips, as the NMI does ----
snd_frame:
    JSR snd_fill
    LDA SNCNT
    BEQ sfr_r
    LDX SNRD
    LDY #0
sfr_p:
    LDA SNBUF,X
    STA AUDF1,Y
    INX
    INY
    CPY #8
    BNE sfr_p
    LDA SNRD                    ; the TIA's: its place SNRD * 3 / 4
    JSR s2_sfx3               ; SFXQT = A / 4, A = 3 x it
    TAX
    LDY #0
sfr_t:
    LDA TBUF,X
    STA TIAAUD,Y
    INX
    INY
    CPY #6
    BNE sfr_t
    LDA SNRD
    CLC
    ADC #8
    AND #63
    STA SNRD
    DEC SNCNT
sfr_r:
    RTS
