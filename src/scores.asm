; ==========================================================================
; The game over and the high scores (W6; bank 0, after src/transition.asm).
;
; The original: at the death scrUpdateHighscores(0) keeps the best money, kills and saves,
; and counts the play and the death; oGame draws GAME OVER, 50 steps on FINAL SCORE:, 50 on
; the money counting up (1000, 100 a step) and PRESS .. FOR HIGH SCORES. A press hurries it
; (drawStatus 3, all the money); the next one goes to the high scores. Here the text is in
; the HUD's row (messages M_GO1 .. M_GO3, src/shopkeeper.asm): the original hides its HUD at
; the death. Its high scores are a room to walk in; here a table (the user's choice,
; 2026-12-23), also from the title (SELECT). No time yet: the original shows it after a win.
; ==========================================================================
SCDLL      = $1800            ; the table's DLL, the rows' lists (12 bytes each, rows 2-21;
SCLS       = $1A00            ;   an empty one at +$F0), the texts' glyph codes (TNTX, for
SCTX       = $1900            ;   tn_bcd): the game's list RAM
GOST       = $2163            ; the game over's text shown (1-3)
SCV0       = $2164            ; (temporaries)
SCV1       = $2165
SCV2       = $2166
SCV3       = $2167
SCV5       = $2168

; ---- the level's kills and saves into the game's (a level's end, the death): global.kills
; is the counters KC_BATS .. KC_DAMSELSKILLED together, global.damsels KC_XDAMSELS ----
kl_add:
    SED
    LDX #KC_BATS
kla_k:
    LDY CNT,X
    BEQ kla_n
kla_1:
    LDA TKILL
    CLC
    ADC #1
    STA TKILL
    LDA TKILH
    ADC #0
    STA TKILH
    DEY
    BNE kla_1
kla_n:
    INX
    CPX #KC_DAMSELSKILLED+1
    BNE kla_k
    LDY CNT+KC_XDAMSELS
    BEQ kla_r
kla_s:
    LDA TSAV
    CLC
    ADC #1
    STA TSAV
    DEY
    BNE kla_s
kla_r:
    CLD
    RTS

; ---- the death (pl_died): scrUpdateHighscores(0) ----
rc_die:
    JSR kl_add
    LDA RMON0                 ; global.money > the best
    CMP MONEY0
    LDA RMON1
    SBC MONEY1
    LDA RMON2
    SBC MONEY2
    BCS rcd_k
    LDX #2
rcd_m:
    LDA MONEY0,X
    STA RMON0,X
    DEX
    BPL rcd_m
    LDA #1
    JSR rc_new
rcd_k:
    LDA RKIL0                 ; kills
    CMP TKILL
    LDA RKIL1
    SBC TKILH
    BCS rcd_s
    LDA TKILL
    STA RKIL0
    LDA TKILH
    STA RKIL1
    LDA #2
    JSR rc_new
rcd_s:
    LDA RSAV                  ; saves
    CMP TSAV
    BCS rcd_p
    LDA TSAV
    STA RSAV
    LDA #4
    JSR rc_new
rcd_p:
    LDX #RPLY0-RMON0          ; a play, a death
    JSR rc_inc
    LDX #RDTH0-RMON0
rc_inc:
    SED
    LDA RMON0,X
    CLC
    ADC #1
    STA RMON0,X
    LDA RMON0+1,X
    ADC #0
    STA RMON0+1,X
    CLD
    RTS
rc_new:
    ORA RNEW
    STA RNEW
    RTS

; ---- a step while dead (lv_after): the text, the money counted. Carry set: on to the
; high scores ----
go_step:
    LDA DTIME                 ; 1 at the death's step, to 101
    CMP #101
    BCS gos_t
    INC DTIME
gos_t:
    LDA DTIME
    CMP #1
    BNE gos_p
    LDA #0
    STA MCN0
    STA MCN1
    STA MCN2
    STA GOST
    CLC                       ; (its text from the next step: oGame's step comes first)
    RTS
gos_p:
    LDA KPRS                  ; either button
    AND #K_J+K_A+K_I+K_P
    BEQ gos_s
    LDA DTIME
    CMP #101
    BCC gos_h
    JSR gos_eq
    BNE gos_h
    SEC
    RTS
gos_h:                        ; hurried: all of it
    LDA #101
    STA DTIME
    JSR gos_all
    LDA #0
    STA GOST
gos_s:
    LDX #1                    ; drawStatus
    LDA DTIME
    CMP #52
    BCC gos_d
    INX
    CMP #101
    BCC gos_d
    INX
    JSR gos_eq                ; 3: the money counts up
    BEQ gos_d
    LDA #0                    ; (drawn again)
    STA GOST
    CLC                       ; money - count - 1: 1000 or more, 100 or more, else all
    LDA MONEY0
    SED
    SBC MCN0
    LDA MONEY1
    SBC MCN1
    TAY
    LDA MONEY2
    SBC MCN2
    BNE gos_k
    TYA
    BEQ gos_l
    CMP #$10
    BCS gos_k
    LDA #1
    BNE gos_a
gos_k:
    LDA #$10
gos_a:
    CLC
    ADC MCN1
    STA MCN1
    LDA MCN2
    ADC #0
    STA MCN2
    CLD
    JMP gos_d
gos_l:
    CLD
    JSR gos_all
gos_d:
    LDA MSGT                  ; (another message written over it: again)
    BNE gos_w
    CPX GOST
    BEQ gos_r
gos_w:
    STX GOST
    TXA
    CLC
    ADC #M_GO1-1
    TAX
    LDA #81
    JSR dm_call
gos_r:
    LDA #1                    ; shown this step
    STA MSGT
    CLC
    RTS
gos_eq:                       ; Z: all the money counted
    LDY #2
gos_e1:
    LDA MCN0,Y
    CMP MONEY0,Y
    BNE gos_er
    DEY
    BPL gos_e1
    INY
gos_er:
    RTS
gos_all:
    LDY #2
gos_a1:
    LDA MONEY0,Y
    STA MCN0,Y
    DEY
    BPL gos_a1
    RTS

; ---- the high scores, until a button: 320A text in the title's font, 24 rows of 8 lines
; in the safe area. Then the title (which makes the new records old: oTitle's create) ----
sc_run:
    JSR snd_quiet
scr_a:                        ; (again, the records cleared)
    LDA #$60                  ; DMA off while the lists are made
    STA CTRL
    LDA #0
    STA BACKGRND
    TAX
scr_z:
    STA SCDLL,X
    STA SCLS,X
    STA SCTX,X
    INX
    BNE scr_z
    LDY #0                    ; the DLL: 41 blank lines, 20 rows, 42 blank
    LDX #$F0
    LDA #$0F
    JSR sc_dl
    LDA #$08
    JSR sc_dl
    LDA #$0F
    JSR sc_dl
    LDX #0
scr_d:
    LDA #$07
    JSR sc_dl
    TXA
    CLC
    ADC #12
    TAX
    CPX #$F0
    BNE scr_d
    LDA #$0F
    JSR sc_dl
    LDA #$0F
    JSR sc_dl
    LDA #$09
    JSR sc_dl
    LDX #0                    ; the lines: SCLN's (X), their codes to SCTX (Y)
    LDY #0
scr_l:
    LDA SCLN,X                ; the list's place ($FF: the end)
    CMP #$FF
    BNE scr_l1
    JMP scr_go
scr_l1:
    STA SCV0
    LDA SCLN+1,X              ; x, the palette's bits
    STA SCV1
    LDA SCLN+2,X
    STA SCV2
    INX
    INX
    INX
    STY SCV3
scr_c:
    LDA SCLN,X
    INX
    CMP #$F0
    BCS scr_s
    STA SCTX,Y
    INY
    BNE scr_c
scr_s:
    CMP #$FF
    BEQ scr_e
    AND #15                   ; $F0 + a record's place: its number (money 3 bytes, the
    STX SCV5                  ;   others 2)
    TAX
    LDA RMON0+1,X
    STA TNT1
    LDA #0
    CPX #0
    BNE scr_n
    LDA RMON2
scr_n:
    PHA
    LDA RMON0,X
    TAX
    PLA
    JSR tn_bcd
    LDX SCV5
    BNE scr_c
scr_e:                        ; the line's header (an odd place: NEW, if its record is)
    LDA SCV0
    LSR A
    BCC scr_h
    LSR RNEW
    BCC scr_nl
scr_h:
    STX SCV5
    LDX SCV0
    LDA SCV3
    STA SCLS,X
    LDA #$60                  ; (indirect; 320A's write mode 0)
    STA SCLS+1,X
    LDA #>SCTX
    STA SCLS+2,X
    TYA                       ; 32 - its characters
    EOR #$FF
    SEC
    ADC SCV3
    AND #31
    ORA SCV2
    STA SCLS+3,X
    LDA SCV1
    STA SCLS+4,X
    LDX SCV5
scr_nl:
    JMP scr_l
scr_go:
    LDA #$F0                  ; the warning's row: empty
    STA SCDLL+65
    LDA #0
    STA SCV0
    LDA #$0F                  ; white, gold, green
    STA $22
    LDA #$1A
    STA $26
    LDA #$DA
    STA $2A
    LDA #$D0
    STA CHBASE
    LDA #>SCDLL
    STA DPPH
    LDA #<SCDLL
    STA DPPL
    JSR tn_frame
    LDA #$43                  ; DMA on, one-byte characters, 320A
    STA CTRL
scr_u:                        ; the buttons (and RESET) up, then either pressed
    JSR tn_frame
    LDA SWCHB
    LSR A
    BCC scr_u
    LDA INPT0
    ORA INPT1
    BMI scr_u
scr_p:                        ; RESET: the warning over its hint's row; again: the records
    JSR tn_frame              ;   cleared (the original's button in rHighscores)
    LDA SWCHB
    LSR A
    BCS scr_p1
    LDA SCV0
    BNE scr_clr
    INC SCV0
    LDA #216
    STA SCDLL+68
    BNE scr_u
scr_clr:
    LDA #$60                  ; (DMA off for the device)
    STA CTRL
    JSR sv_clr
    LDA #SN_THUMP
    JSR sfx_req
    JMP scr_a
scr_p1:
    LDA INPT0
    ORA INPT1
    BPL scr_p
    LDA #$60
    STA CTRL
    RTS
sc_dl:                        ; a DLL entry: A its flags and lines, X its list
    STA SCDLL,Y
    INY
    LDA #>SCLS
    STA SCDLL,Y
    INY
    TXA
    STA SCDLL,Y
    INY
    RTS
