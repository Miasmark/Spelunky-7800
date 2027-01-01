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
; SELECT there: the extended stats, two pages (the original writes them to stats.txt).
; ==========================================================================
SCDLL      = $1800            ; the table's DLL, the rows' lists (24 bytes each, rows 2-21;
SCLS       = $1A00            ;   an empty one after), the numbers' glyph codes (TNTX, for
SCTX       = $1900            ;   tn_bcd): the game's list RAM
GOST       = $2163            ; the game over's text shown (1-3)
SCV0       = $2164            ; (temporaries)
SCV1       = $2165
SCV2       = $2166
SCV3       = $2167
SCV5       = $2168
SCPG       = $2169            ; the page shown: 0 the high scores, 1 and 2 the extended stats
SCNW       = $216A            ; RNEW, taken bit by bit
SCTP       = $216B            ; the next number's place in SCTX
SCWD       = $216C            ; the word
SCNX       = $216D            ; the next run

; ---- the level's kills and saves into the game's (a level's end, the death): global.kills
; is the counters KC_BATS .. KC_DAMSELSKILLED together, global.damsels KC_XDAMSELS; each into
; the extended stats too ----
kl_add:
    LDA #0
kl_addf:                      ; (A $80: not into the stats)
    STA SCV1
    LDX #KC_BATS
kla_k:
    LDA CNT,X
    BEQ kla_n
    STA SCV0
kla_1:
    SED
    LDA TKILL
    CLC
    ADC #1
    STA TKILL
    LDA TKILH
    ADC #0
    STA TKILH
    CLD
    LDY KLST-KC_BATS,X
    JSR kl_st
    DEC SCV0
    BNE kla_1
kla_n:
    INX
    CPX #KC_DAMSELSKILLED+1
    BNE kla_k
    LDX CNT+KC_XDAMSELS
    BEQ kla_r
kla_s:
    SED
    LDA TSAV
    CLC
    ADC #1
    STA TSAV
    CLD
    LDY #SX_DMSAVE
    JSR kl_st
    DEX
    BNE kla_s
kla_r:
    RTS
kl_st:
    BIT SCV1
    BMI kla_r
    JMP st_inc
KLST:
    .byte SX_KILLS,SX_KILLS+2,SX_KILLS+4,SX_KILLS+10,SX_KILLS+8,SX_KILLS+6,SX_KILLS+12,SX_DMKILL

; ---- the death (pl_died): scrUpdateHighscores(0) ----
rc_die:
    LDA #$80                  ; (the stats' share at the game over's end: a kill after the
    JSR kl_addf               ;   death counts there, not in the records)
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
    JSR rc_inc
    LDA #LVGEN                ; saved from the next flip on (sv_tick; a test cart: not)
    BEQ rcd_r
    LDA #GSFIX
    BNE rcd_r
    LDA #1
    STA SKSP
rcd_r:
    RTS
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
; in the safe area. SELECT: the extended stats, a page, another, the high scores again. Then
; the title. The words are in MARIA's own half (tools/stbuild.py SCORE_WORDS: 32 characters
; each from $D900), the pages' runs of them in SCRN; only the numbers are written to RAM.
; A row's list, 24 bytes: a word, its number (blank if none), a second word (or NEW), its number
sc_run:
    JSR snd_quiet
    LDA #0
scr_a:                        ; (page A; again, the records cleared)
    STA SCPG
    LDA #$60                  ; DMA off while the lists are made
    STA CTRL
    LDA #0
    STA BACKGRND
    STA SCTP
    TAX
scr_z:
    STA SCDLL,X
    STA SCLS,X
    STA SCLS+256,X
    STA SCTX,X
    INX
    BNE scr_z
    LDY #0                    ; the DLL: 41 blank lines, 20 rows, 42 blank (row 20: empty)
    LDX #20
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
    INX
    CPX #20
    BNE scr_d
    LDA #$0F
    JSR sc_dl
    LDA #$0F
    JSR sc_dl
    LDA #$09
    JSR sc_dl
    LDA RNEW
    STA SCNW
    LDX SCPG
    LDA SCST,X
    TAX
scr_r:                        ; a run: its word, row, x, how many
    LDA SCRN,X
    CMP #$FF
    BNE scr_r1
    JMP scr_go
scr_r1:
    STA SCV0
    LDA SCRN+1,X
    STA SCV1
    LDA SCRN+2,X
    STA SCV2
    LDA SCRN+3,X
    STA SCV3
    INX
    INX
    INX
    INX
    STX SCNX
scr_i:                        ; a word: its number (none: the text stays blank)
    LDY SCV0
    STY SCWD
    TYA
    BMI scr_k
    CPY #SCW_WHT
    BCS scr_t
    CPY #SCW_REC
    BCS scr_rc
    BCC scr_s
scr_k:                        ; (a kill: the word an enemy's death's, the number 15 on)
    AND #$7F
    STA SCWD
    CLC
    ADC #15
scr_s:
    ASL A                     ; a stat
    TAX
    LDA STB+1,X
    STA TNT1
    ORA STB,X
    BNE scr_v
    CPX #SX_EDEATH            ; a death or a kill never counted: ???, not its name
    BCC scr_v
    LDA #SCW_Q
    STA SCWD
scr_v:
    LDA STB,X
    TAX
    LDA #0
    BEQ scr_b
scr_rc:                       ; a record (the money 3 bytes, the others 2)
    LDX SCRO-SCW_REC,Y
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
scr_b:
    LDY SCTP
    JSR tn_bcd
scr_t:                        ; its headers: at the row's list's start, or 10 on (x from 160)
    LDA SCV1
    JSR sc_row
    LDY #0
    LDA SCV2
    CMP #80
    BCC scr_h
    LDY #10
scr_h:
    LDX SCPG                  ; (the page with two a row: 14 characters; else 32)
    CPX #2
    LDA #0
    BCC scr_h1
    LDA #18
scr_h1:
    LDX SCWD
    CPX #SCW_GLD
    BCC scr_h2
    ORA #$20
scr_h2:
    LDX SCV2
    JSR sc_wd
    LDA SCTP                  ; the number's
    STA (PTR),Y
    INY
    LDA #$60
    STA (PTR),Y
    INY
    LDA #>SCTX
    STA (PTR),Y
    INY
    LDA #26
    STA (PTR),Y
    INY
    LDX SCPG
    LDA SCV2
    CLC
    ADC SCPC,X
    STA (PTR),Y
    INY
    LDA SCTP
    ADC #6
    STA SCTP
    LDA SCV0                  ; a record: the next two rows down; the first three: NEW, if it
    SEC                       ;   is
    SBC #SCW_REC
    CMP #6
    BCS scr_x
    INC SCV1
    CMP #3
    BCS scr_x
    LSR SCNW
    BCC scr_x
    LDA #SCW_NEW
    STA SCWD
    LDA #$5D                  ; (green, 3 characters)
    LDX #116
    JSR sc_wd
scr_x:
    INC SCV1
    INC SCV0
    DEC SCV3
    BEQ scr_x1
    JMP scr_i
scr_x1:
    LDX SCNX
    JMP scr_r
scr_go:
    LDA SCPG
    BNE scr_g1
    LDA #<SCLS+480            ; the warning's row: empty
    STA SCDLL+65
scr_g1:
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
    JSR tn_vb                 ; (in the blank itself: after the sound's frame it could be 50
    LDA #$43                  ; lines down, MARIA on an old list) DMA on, one-byte characters,
    STA CTRL                  ;   320A
scr_u:                        ; the buttons, RESET and SELECT up, then one pressed
    JSR tn_frame
    LDA SWCHB
    AND #3
    CMP #3
    BNE scr_u
    LDA INPT0
    ORA INPT1
    BMI scr_u
scr_p:                        ; RESET: the warning over its hint's row; again: the records
    JSR tn_frame              ;   cleared (the original's button in rHighscores)
    LDA SWCHB
    LSR A
    BCS scr_p1
    LDA SCPG                  ; (the high scores' page only)
    BNE scr_u
    LDA SCV0
    BNE scr_clr
    INC SCV0
    LDA #<SCLS+432
    STA SCDLL+68
    BNE scr_u
scr_clr:
    LDA #$60                  ; (DMA off for the device)
    STA CTRL
    JSR sv_clr
    LDA #SN_THUMP
    JSR sfx_req
    LDA #0
scr_pa:
    JMP scr_a
scr_p1:
    LSR A                     ; SELECT: the next page
    BCS scr_p2
    LDX SCPG
    INX
    TXA
    CMP #3
    BNE scr_pa
    LDA #0
    BEQ scr_pa
scr_p2:
    LDA INPT0
    ORA INPT1
    BPL scr_p
    LDA #$60
    STA CTRL
    LDA #0                    ; (the new records old: oTitle's create)
    STA RNEW
    RTS
sc_wd:                        ; word SCWD's header at (PTR),Y: A its palette and width, X its x
    PHA
    LDA SCWD
    ASL A
    ASL A
    ASL A
    ASL A
    ASL A
    STA (PTR),Y
    INY
    LDA #$60                  ; (indirect; 320A's write mode 0)
    STA (PTR),Y
    INY
    LDA SCWD
    LSR A
    LSR A
    LSR A
    CLC
    ADC #$D9
    STA (PTR),Y
    INY
    PLA
    STA (PTR),Y
    INY
    TXA
    STA (PTR),Y
    INY
    RTS
sc_dl:                        ; a DLL entry: A its flags and lines, X its row's list
    PHA
    TXA
    JSR sc_row
    PLA
    STA SCDLL,Y
    INY
    LDA PTR+1
    STA SCDLL,Y
    INY
    LDA PTR
    STA SCDLL,Y
    INY
    RTS
sc_row:                       ; PTR = row A's list
    STA SCV5
    ASL A
    ADC SCV5
    ASL A
    ASL A
    ASL A
    STA PTR
    LDA #>SCLS
    ADC #0
    STA PTR+1
    RTS
