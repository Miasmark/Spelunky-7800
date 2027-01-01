; ==========================================================================
; The tunnel man (G7; bank 0, after src/transition.asm): oTunnelMan, in the level-complete
; room after levels 4, 8 and 12. Met, he asks for money for a shortcut: up and down set the
; gift (100 a press; held, after 20 steps, 100 a step, after 100 steps 1000), the attack
; button gives it. The shortcuts lead to areas this cart does not have: what he was given is
; kept with the high scores, for a later one.
;
; The original keeps global.tunnel1 and tunnel2, what is still needed: 100001 and 200001 at
; first; a visit at one over the price only takes the 1 (no man); then he is there till it is
; 0: after level 4 tunnel1's, after level 8 tunnel2's, whose end puts tunnel1 at 300001 for
; the third, after level 12. All of it one way, so one number says it: RTUN, how much of
; 600003 is done (0 at first; a visit 1; a gift its dollars). The phases end at 100001,
; 300002 and 600003. Only ever higher, it saves as the other records do (src/save.asm).
; ==========================================================================
TMH        = $1D00            ; he is there; and the rest: 0 at the room's start
TMTK       = $1D01            ; talk (0-5)
TMD0       = $1D02            ; donate (BCD, 3)
TMD1       = $1D03
TMD2       = $1D04
TMHD       = $1D05            ; upHeld, downHeld (to 101)
TMCT       = $1D07            ; upCounter, downCounter (to 20)
TMN0       = $1D09            ; what is still needed (3)
TML0       = $1D0C            ; the most he can be given: that, or the money (3)
TMPS       = $1D0F            ; the stick (bit 4 up, 5 down; set: held)
TMAP       = $1D10            ; the buttons pressed this step (bit 6: attack)
TMY        = $1D11            ; a text row: its start in TNTX, its length, its place
TMLN       = $1D12
TMX        = $1D13
TNPS       = $1D14            ; the walk's frame as the player stopped for the damsel
TMPX       = 41               ; TNPX where the player meets him (x 90: x + 8 in his mask)

; ---- the room's start: is he there? ----
tm_new:
    LDA #21                   ; those at 0; Kali's ball's pictures (bank 5: kb_rst)
    JSR b5_call
    LDA SWCHA                 ; (the stick held from the level: not pressed)
    EOR #$FF
    AND #$30
    STA TMPS
    LDA GLV                   ; the next level 5, 9, 13: the phase 0, 1, 2
    SEC
    SBC #5
    BCC tmn_r
    LSR A
    BCS tmn_r
    LSR A
    BCS tmn_r
    CMP #3
    BCS tmn_r
    TAX
    LDA RTUN0                 ; before this phase: no
    CMP TMTL,X
    LDA RTUN1
    SBC #0
    LDA RTUN2
    SBC TMTH,X
    BCC tmn_r
    SED                       ; needed: the phase's end less what is done
    SEC
    LDA TMTL+1,X
    SBC RTUN0
    STA TMN0
    LDA #0
    SBC RTUN1
    STA TMN0+1
    LDA TMTH+1,X
    SBC RTUN2
    STA TMN0+2
    CLD
    BCC tmn_r                 ; past it: no
    ORA TMN0+1
    ORA TMN0
    BEQ tmn_r
    LDA RTUN0                 ; at its start: the first visit, only counted
    CMP TMTL,X
    BNE tmn_i
    LDA RTUN1
    BNE tmn_i
    LDA RTUN2
    CMP TMTH,X
    BNE tmn_i
    INC RTUN0
tmn_r:
    RTS
tmn_i:
    INC TMH
    LDA #48                   ; his place, x 96 (his teeth 100)
    STA TNLTM+3
    LDA #50
    STA TNLTM+7
    LDX #2                    ; the most: what is needed, or the money if less
    LDA MONEY0
    CMP TMN0
    LDA MONEY1
    SBC TMN0+1
    LDA MONEY2
    SBC TMN0+2
    BCC tmn_m
tmn_n:
    LDA TMN0,X
    STA TML0,X
    DEX
    BPL tmn_n
    RTS
tmn_m:
    LDA MONEY0,X
    STA TML0,X
    DEX
    BPL tmn_m
    RTS
TMTL:                         ; the phases' ends: 0, 100001, 300002, 600003 (the middle
    .byte $00,$01,$02,$03     ;   digits 0)
TMTH:
    .byte $00,$10,$30,$60

; ---- the stick (oTransition's step): pressed up or down, 100 more or less ----
tm_key:
    LDA SWCHA
    EOR #$FF
    AND #$30
    TAX
    EOR TMPS
    STX TMPS
    AND TMPS                  ; (pressed now)
    LDX TMH
    BEQ tmk_r
    TAX
    BEQ tmk_r
    LDY #$01
    AND #$10
    BEQ tm_less
tm_more:                      ; Y more (hundreds, BCD), no more than the most
    TYA
    SED
    CLC
    ADC TMD1
    STA TMD1
    LDA TMD2
    ADC #0
    STA TMD2
    CLD
    LDA TML0
    CMP TMD0
    LDA TML0+1
    SBC TMD1
    LDA TML0+2
    SBC TMD2
    BCS tmk_r
    LDX #2
tmk_c:
    LDA TML0,X
    STA TMD0,X
    DEX
    BPL tmk_c
tmk_r:
    RTS
tm_less:                      ; Y less, down to 0
    STY TNT0
    SED
    SEC
    LDA TMD1
    SBC TNT0
    STA TMD1
    LDA TMD2
    SBC #0
    STA TMD2
    CLD
    BCS tmk_r
    LDA #0
    STA TMD0
    STA TMD1
    STA TMD2
    RTS

; ---- oTunnelMan's step: the attack button on through his talk, the gift given; the stick
; held ----
tm_step:
    LDA TMTK
    BEQ tmk_r
    BIT TMAP
    BVC tms_k
    CMP #2
    BCS tms_g
    INC TMTK                  ; 1: he asks
    BNE tms_k
tms_g:
    BNE tmk_r
    LDA #0                    ; 2: answered; the player walks on
    STA TNPT
    LDA #2                    ; (sRunLeft's image_index there)
    STA TNPF
    LDX #4                    ; nothing: 4
    LDA TMD0
    ORA TMD1
    ORA TMD2
    BEQ tms_t
    SED                       ; the money and what is done
    SEC
    LDA MONEY0
    SBC TMD0
    STA MONEY0
    LDA MONEY1
    SBC TMD1
    STA MONEY1
    LDA MONEY2
    SBC TMD2
    STA MONEY2
    CLC
    LDA RTUN0
    ADC TMD0
    STA RTUN0
    LDA RTUN1
    ADC TMD1
    STA RTUN1
    LDA RTUN2
    ADC TMD2
    STA RTUN2
    CLD
    LDX #2                    ; all he needed: 5; else 3
tms_e:
    LDA TMD0,X
    CMP TMN0,X
    BNE tms_3
    DEX
    BPL tms_e
    LDX #5
    BNE tms_t
tms_3:
    LDX #3
tms_t:
    STX TMTK
tms_r:
    RTS
tms_k:
    LDA TMTK
    CMP #2
    BNE tms_r
    LDX #0                    ; up (X 0), down (1): how long
    LDA TMPS
    AND #$30
    BEQ tms_0
    AND #$10
    BNE tms_u
    INX
tms_u:
    TXA
    EOR #1
    TAY
    LDA #0                    ; (the other's counts 0)
    STA TMHD,Y
    STA TMCT,Y
    LDA TMHD,X
    CMP #101
    BCS tms_h
    INC TMHD,X
tms_h:
    LDA TMCT,X
    CMP #20
    BCS tms_a
    INC TMCT,X
    RTS
tms_a:
    LDY #$01                  ; 100 a step; past 100 steps 1000
    LDA TMHD,X
    CMP #101
    BCC tms_b
    LDY #$10
tms_b:
    TXA
    BNE tms_l
    JMP tm_more
tms_l:
    JMP tm_less
tms_0:
    STA TMHD
    STA TMHD+1
    STA TMCT
    STA TMCT+1
    RTS

; ---- his talk (oTransition's draw event): text rows at y 200, 208, 216 (X 0-2) in place of
; the floor's bricks between the outer ones. The original's are at 208, 216, 224: with three
; lines they go a line up, 224 being below the picture ----
tm_text:
    STY TMY                   ; (Y: the row's start in TNTX)
    LDA TMTK
    BNE tmt_a
    RTS
tmt_a:
    CMP #2
    BCC tmt_1
    BNE tmt_3
    JMP tmt_2
tmt_1:
    LDA #<TMS_HEY
    LDX #>TMS_HEY
    JSR tn_puts
    LDX #1
    JSR tmt_c
    LDA #<TMS_DIG
    LDX #>TMS_DIG
    BNE tmt_p
tmt_3:                        ; 3-5: the answer; the other rows bricks again
    LDX #1
tmt_b:
    LDY TMRD,X
    LDA TMBH,X
    STA TNDLL,Y
    LDA TMBL,X
    STA TNDLL+1,Y
    DEX
    BPL tmt_b
    LDY TMTK
    LDX TMSH-3,Y
    LDA TMSL-3,Y
    LDY TMY
tmt_p:
    JSR tn_puts
    LDX #2
tmt_c:                        ; the row X, from TMY to Y, in the middle
    TYA
    SEC
    SBC TMY
    ASL A
    EOR #$FF
    CLC
    ADC #81
    STA TMX
tmt_x:                        ; ... at TMX (320A: x / 2)
    TYA
    SEC
    SBC TMY
    STA TMLN
    TXA
    PHA
    LDA TMRO,X                ; its list's texts: two halves (32 characters a header)
    TAX
    LDA TMY
    STA TNLT,X
    LDA TMLN
    LSR A
    STA TNT0
    ADC #0                    ; (the first the longer)
    STA TNT1
    CLC
    ADC TMY
    STA TNLT+5,X
    LDA #32
    SEC
    SBC TNT1
    STA TNLT+3,X
    LDA #32
    SEC
    SBC TNT0
    STA TNLT+8,X
    LDA TMX
    STA TNLT+4,X
    LDA TNT1
    ASL A
    ASL A
    CLC
    ADC TMX
    STA TNLT+9,X
    PLA
    TAX
    STY TMY                   ; (the next row's start)
    LDY TMRD,X                ; the row's zone shows it
    LDA #>TNLT
    STA TNDLL,Y
    LDA TMRL,X
    STA TNDLL+1,Y
    LDY TMY
    RTS
tmt_2:
    LDA #<TMS_CAN
    LDX #>TMS_CAN
    JSR tn_puts
    LDX #0
    JSR tmt_c
    LDA #<TMS_NEED
    LDX #>TMS_NEED
    JSR tn_puts
    LDX #TMN0-TMD0
    JSR tmt_n
    LDA #<TMS_FOR
    LDX #>TMS_FOR
    JSR tn_puts
    LDX #1
    JSR tmt_c
    LDA #<TMS_DON
    LDX #>TMS_DON
    JSR tn_puts
    LDX #0
    JSR tmt_n
    LDX #2
    JSR tmt_x                 ; (from the line above's x)
    LDA TNLT+47           ; yellow
    ORA #$E0
    STA TNLT+47
    LDA TNLT+52
    ORA #$E0
    STA TNLT+52
    RTS
tmt_n:                        ; the number at TMD0,X
    LDA TMD0+1,X
    STA TNT1
    LDA TMD0+2,X
    PHA
    LDA TMD0,X
    TAX
    PLA
    JMP tn_bcd
