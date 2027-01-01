; ==========================================================================
; The dark levels (W2-1; bank 6 at $9DF0, after the builder; docs/FINDINGS.md "W2").
; The original multiplies the view by a surface black outside its lights' circles. Here
; the light is whole tiles (the user's choice): each zone keeps up to three spans of lit
; columns (a tile is lit if its middle is inside a circle), its background's runs are made
; for those spans only, and a sprite whose middle column is not lit is left out (the fixed
; bank's dp_go).
; The dimming (1 - d on red and green there) is five steps of the palettes (tools/
; stbuild.py's dark_tables): each colour's hue kept, up to four brightness steps down.
; Entries (dk_call, the fixed bank): $9DF0 dk_build (frame_build, for the background), $9DF3
; dk_start (a level's start), $9DF6 dk_pals (the flip).
; ==========================================================================
    .org $9DF0
    JMP dk_build
    JMP dk_start
    JMP dk_pals

; zero page (frame_build's and the sprites' temporaries, free until build_spr)
DLXL       = MT0              ; a light's middle
DLXH       = MT1
DLYL       = MT2
DLYH       = MT3
DOXL       = SXL              ; the first column's and row's tiles' middles: 16 COL + 8,
DOXH       = SXH              ;   16 R + 8
DOYL       = SYL
DOYH       = SYH
DKD        = SGLO             ; the nearest light's distance to the player, 160 at most
DGX        = T0               ; dk_len: the gaps between the boxes
DGY        = SPW
DWX        = TMP              ;   the boxes' half sizes, added
DWY        = HI
DLR        = SPG              ; a light's radius
DQX        = JX               ; its tile, from COL and R (signed), and the pixels left over
DQY        = FR
DFX        = E
DFY        = PAL
DDY        = S                ; a row's middle less the light's y (signed)
DKE        = YOUT             ; the light's last row
DLA        = MP0              ; a span's columns, both lit
DLB        = MP1
DCM        = MP2              ; the last column in view
DKI        = RI               ; loops' index
DCX        = Z                ; a cell
DCY        = HPOS
DPC        = MAPL             ; the player's tile
DPR        = MAPH
DCK        = K                ; the crate's state
DKV        = JX               ; (dkr: the set's runs are its last ones)
DSA        = DLXL             ; a zone's spans, packed (dkr: DKSA ..)
DSB        = DLXH
DSC        = DLYL

; ---- a level's start: the lamps' cells, the flare crate's thing ----
dk_start:
    LDA #0
    STA DKLN
    STA DKSET
    STA DKSET+1
    STA NDK
    STA DKCUR                 ; (sh_start just set the palettes)
    STA DKCP+1
    STA DKSD
    LDA GDARK
    AND #1
    STA DKLV
    LDX #$FF                  ; (no spans kept)
    STX DKSV
    LDX #0
    STX DKVER
    STX DKVB
    STX DKVB+1
    LDA GNOFF                 ; (lit levels too: a shop's lamp can fall)
    BEQ dks_r
    STA DKI
    LDA #<GOFF
    STA PTR2
    LDA #>GOFF
    STA PTR2+1
dks_l:
    LDY #0
    LDA (PTR2),Y
    CMP #GO_LAMP
    BEQ dks_lamp
    CMP #GO_LAMPRED
    BEQ dks_lamp
    CMP #GO_FLARECRATE
    BNE dks_n
    LDA PTR2
    STA DKCP
    LDA PTR2+1
    STA DKCP+1
    BNE dks_n
dks_lamp:
    LDX DKLN
    CPX #DKLMAX
    BCS dks_n
    LDY #2
    LDA (PTR2),Y
    STA DKLC,X
    INY
    LDA (PTR2),Y
    STA DKLR,X
    INC DKLN
dks_n:
    LDA PTR2
    CLC
    ADC #6
    STA PTR2
    BCC dks_c
    INC PTR2+1
dks_c:
    DEC DKI
    BNE dks_l
dks_r:
    RTS

; ---- the palettes for the set now shown (NDK: 0 as lit, 1-5 dimmed), in the blank ----
dk_pals:
    LDX NDK
    STX DKCUR
    LDY DPOF,X
    LDA DPAL,Y
    STA BACKGRND
    LDX #0
dkp_l:
    LDA DPAL+1,Y
    STA $21,X
    LDA DPAL+2,Y
    STA $22,X
    LDA DPAL+3,Y
    STA $23,X
    INY
    INY
    INY
    INY
    INX
    INX
    INX
    INX
    CPX #32
    BNE dkp_l
    LDX #0                    ; (palettes 5 and 6 and 7's second colour: the DLI's, below
dkp_d:                        ;   the HUD; from this step's last 12 bytes)
    LDA DPAL-11,Y
    STA DKP5,X
    LDA DPAL-7,Y
    STA DKP6,X
    INY
    INX
    CPX #3
    BNE dkp_d
    LDA DPAL-5,Y              ; (Y is 3 on)
    STA DKP72
    RTS

; ---- the lights, the lit spans, the background ----
dk_build:
    LDX BUILD
    LDA DEAD                  ; (no darkness once the player is dead: the lit frame
    BEQ dkb_go                ;   builder's, from nothing the first time)
    LDA DKSET,X
    BEQ dkb_d
    LDA #0
    STA DKSET,X
    STA BK,X
    STA DKSD
dkb_d:
    RTS
dkb_go:
    LDX KMAX                  ; (se_place: every sprite to dp_go)
    INX
    INX
    STX DKSD
    LDA #0
    STA ZLIM
; set B's step, in the same column and row as set A's: its spans (a step old; the light is
; whole tiles, and a step's move at most a few pixels)
    LDA BUILD
    BEQ dkb_a
    LDA DKSV                  ; ($FF: a cell changed)
    CMP #$FF
    BEQ dkb_a
    AND #4                    ; (made before the level's first step: no traps' boxes, the
    BEQ dkb_a                 ;   crate not active yet)
    LDA R
    CMP DKLR0
    BNE dkb_a
    LDA COL
    CMP DKLC0
    BNE dkb_a
    JMP dsm_u
dkb_a:
    LDA COL                   ; the first tiles' middles
    LDX #0
    JSR dk_mid
    STA DOXL
    STX DOXH
    LDA CYTL
    ORA #8
    STA DOYL
    LDA CYTH
    STA DOYH
    LDA COLE
    CLC
    SBC COL
    STA DCM
    LDA PXL                   ; the player's tile
    LSR A
    LSR A
    LSR A
    LSR A
    STA DPC
    LDA PXH
    ASL A
    ASL A
    ASL A
    ASL A
    ORA DPC
    STA DPC
    LDA PYL
    LSR A
    LSR A
    LSR A
    LSR A
    STA DPR
    LDA PYH
    ASL A
    ASL A
    ASL A
    ASL A
    ORA DPR
    STA DPR
    LDA #160
    STA DKD
; the still lights (the crate, the lamps, the arrow traps: all lit on a dark level): their
; spans kept (from 2 columns before the view to 2 past it) while the camera stays in the
; same row and within 2 columns, until a cell changes
; (cell_fix) or the crate moves or goes
    LDA #0                    ; (the flares at rest, ESTAT bit 6: their places, hashed)
    LDX NEN
    BEQ dfh_e
dfh_l:
    LDY ETYP-1,X              ; (ET_LAMP too)
    CPY #ET_FLARE
    BCC dfh_n
    CPY #ET_LAMPR
    BCS dfh_n
    LDY EACT-1,X
    BEQ dfh_n
    PHA
    LDA ESTAT-1,X
    AND #$40
    BEQ dfh_p
    PLA
    ASL A
    ADC EXL-1,X
    ASL A
    ADC EYL-1,X
    ADC #1
    JMP dfh_n
dfh_p:
    PLA
dfh_n:
    DEX
    BNE dfh_l
dfh_e:
    CMP DKFH
    BEQ dfh_s
    STA DKFH
    LDA #$FF
    STA DKSV
dfh_s:
    LDX #0                    ; the crate: 0 none, 1 still, 2 moved
    LDA FLAL
    BEQ dkc_k
    LDA FLACT                 ; (switched off: no light)
    BEQ dkc_k
    LDA DKCP+1
    BEQ dkc_k
    STA PTR2+1
    LDA DKCP
    STA PTR2
    LDY #0
    INX
    LDA (PTR2),Y
    BPL dkc_k
    INX
dkc_k:
    STX DCK
    TXA
    LDX TTINIT                ; (the traps' boxes made: the level's first step)
    BEQ dkc_k1
    ORA #4
dkc_k1:
    TAX
    CPX DKSV
    BEQ dkc_k2                 ; (too far for a branch)
    JMP dst_go
dkc_k2:
    LDA COL
    SEC
    SBC DKSC0
    CMP #5
    BCC dkf_0                 ; (too far for a branch)
    JMP dst_go
dkf_0:
    LDA R
    CMP DKSR0
    BEQ dkf_1                 ; (too far for a branch)
    BNE dst_go
dkf_1:
    CMP DKLR0
    BNE dsm_n
    LDA COL
    CMP DKLC0
    BNE dsm_n
; nothing moving gives light, and the player where they were: the spans, and the set's rows
; if they are the last set's too
    LDA GHS
    ORA DZN
    BNE dsm_n
    LDA DCK
    CMP #2
    BEQ dsm_n
    LDX NEN
    BEQ dsm_e
dsm_l:
    LDA ETYP-1,X
    CMP #ET_SCAR
    BEQ dsm_s
    CMP #ET_EXPL
    BEQ dsm_n
    CMP #ET_FLARE             ; (a flare or a lamp moving or held)
    BCC dsm_x
    CMP #ET_LAMPR
    BCS dsm_x
    LDA EACT-1,X
    BEQ dsm_x
    LDA ESTAT-1,X
    AND #$40
    BEQ dsm_n
dsm_x:
    DEX
    BNE dsm_l
dsm_e:
    LDA DKMV                  ; (nor at the last step)
    BNE dsm_n0
    LDA PXL
    CMP DKPX
    BNE dsm_n0
    LDA PYL
    CMP DKPY
    BNE dsm_n0
dsm_u:
    LDY BUILD
    LDA DKSTN
    STA DKSET,Y
    JMP dkr_go0
dsm_s:
    LDA EACT-1,X
    BEQ dsm_x
dsm_n:
    LDA #1
    BNE dsm_n1
dsm_n0:
    LDA #0
dsm_n1:
    STA DKMV
    JMP dst_k
dst_go:
    STX DKSV
    LDA #1                    ; (the next step: not by the test above)
    STA DKMV
    LDA COL                   ; (COL and DCM those columns' for now)
    PHA
    SEC
    SBC #2
    STA COL
    STA DKSC0
    LDA DCM
    PHA
    LDA #24
    STA DCM
    LDA R
    STA DKSR0
    LDA KMAX                  ; (the last zone's too, whether it is in view now or not)
    PHA
    LDA #11
    STA KMAX
    LDX #11
    LDA #0
dst_z:
    STA DKN,X
    DEX
    BPL dst_z
    LDA DCK
    CMP #1
    BNE dst_l
    LDY #2
    LDA (PTR2),Y
    STA DCX
    INY
    LDA (PTR2),Y
    STA DCY
    LDX #6
    JSR dk_tile
dst_l:
    LDX DKLN
    BEQ dst_t
dst_l1:
    DEX
    STX DKI
    LDA DKLC,X
    STA DCX
    LDA DKLR,X
    STA DCY
    LDX #6
    JSR dk_tile
    LDX DKI
    BNE dst_l1
dst_t:
    LDX #0
    LDA DKLV                  ; the traps: those still in the grid (DKTG; a level made dark
    CMP #2                    ;   by Kali: they don't glow)
    BEQ dst_te
    LDA TTINIT
    BEQ dst_te
    LDX TTN
dst_te:
    STX DKTN
    TXA
    BEQ dst_s
dst_t1:
    DEX
    STX DKI
    LDY TTR,X
    STY DCY
    LDA DGRL,Y
    STA PTR
    LDA DGRH,Y
    STA PTR+1
    LDY TTC,X
    STY DCX
    LDA (PTR),Y
    AND #30                   ; (GK_ARROWL, GK_ARROWR: 16, 17)
    EOR #GK_ARROWL
    STA DKTG,X                ; (0: there)
    BNE dst_tn
    LDX #2
    JSR dk_tile
dst_tn:
    LDX DKI
    BNE dst_t1
dst_s:
    LDX NEN                   ; the flares at rest (the first column's middle 2 columns
    BEQ dst_f                 ;   back for them, as COL)
    LDA DOXL
    SEC
    SBC #32
    STA DOXL
    BCS dst_f0
    DEC DOXH
dst_f0:
    DEX
    STX DKI
    LDA ETYP,X
    CMP #ET_FLARE
    BCC dst_f1
    CMP #ET_LAMPR
    BCS dst_f1
    LDA EACT,X
    BEQ dst_f1
    LDA ESTAT,X
    AND #$40
    BEQ dst_f1
    JSR dk_flsl
    LDA #96
    JSR dk_light
dst_f1:
    LDX DKI
    BNE dst_f0
    LDA DOXL
    CLC
    ADC #32
    STA DOXL
    BCC dst_f
    INC DOXH
dst_f:                        ; kept
    PLA
    STA KMAX
    PLA
    STA DCM
    PLA
    STA COL
    LDX #83
dst_c:
    LDA DKN,X
    STA DKSN,X
    DEX
    BPL dst_c
dst_k:                        ; ... and taken for the columns in view
    LDA COL
    SEC
    SBC DKSC0
    STA DQX                   ; (0-4)
    LDX KMAX
dst_k1:
    LDA #0
    STA DKN,X
    LDA DKSN,X
    BEQ dst_kn
    STA DQY
    STX DKE
    TXA
    TAY
dst_k2:                       ; a span: X the zone's in DKSN (+12 each), Y in DKN
    LDA DKSN+48,X
    SEC
    SBC DQX
    BMI dst_k5
    CMP DCM
    BCC dst_k3
    LDA DCM
dst_k3:
    STA DKHI,Y
    LDA DKSN+12,X
    SEC
    SBC DQX
    BPL dst_k4
    LDA #0
dst_k4:
    STA DKLO,Y
    LDA DCM
    CMP DKLO,Y
    BCC dst_k5
    STX TMP
    LDX DKE
    INC DKN,X
    LDX TMP
    TYA
    CLC
    ADC #12
    TAY
dst_k5:
    DEC DQY
    BEQ dst_k6
    TXA
    CLC
    ADC #12
    TAX
    BNE dst_k2
dst_k6:
    LDX DKE
dst_kn:
    DEX
    BPL dst_k1
dst_d:
; the nearest: the still ones within 11 tiles
    LDA DCK
    BEQ dkc_n
    CMP #2
    BEQ dkc_m
    LDY #2
    LDA (PTR2),Y
    TAX
    INY
    LDA (PTR2),Y
    TAY
    TXA
    JSR dk_near11
    BCS dkc_n
    LDX #13
    LDY #14
    JSR dk_near
    JMP dkc_n
dkc_m:                        ; the crate moved or carried: its slot's place
    LDY #1
    LDA (PTR2),Y
    TAX
    LDA #8
    JSR dk_slot
    LDX #13
    LDY #14
    JSR dk_near
    LDA #96
    JSR dk_light
dkc_n:
    LDX DKLN
    BEQ dkl_n
dkl_l:
    DEX
    STX DKI
    LDY DKLR,X
    LDA DKLC,X
    JSR dk_near11
    BCS dkl_x
    LDX #12
    LDY #15
    JSR dk_near
dkl_x:
    LDX DKI
    BNE dkl_l
dkl_n:
    LDX DKTN
    BEQ dkt_n
dkt_l:
    DEX
    STX DKI
    LDA DKTG,X
    BNE dkt_x
    LDY TTR,X
    LDA TTC,X
    JSR dk_near11
    BCS dkt_x
    LDX #13
    LDY #15
    JSR dk_len
    BCS dkt_x
    ADC #48
    BCS dkt_x
    JSR dk_min
dkt_x:
    LDX DKI
    BNE dkt_l
dkt_n:
; the scarabs and the explosions
    LDX NEN
    BNE dkf_9                 ; (too far for a branch)
    JMP dke_n
dkf_9:
dke_l:
    DEX
    LDA ETYP,X
    CMP #ET_SCAR
    BEQ dke_s
    CMP #ET_EXPL
    BEQ dke_e
    CMP #ET_FLARE
    BCC dke_x
    CMP #ET_LAMPR
    BCC dke_fl
dke_x:
    CPX #0
    BNE dke_l
    BEQ dke_n
dke_s:
    STX DKI
    LDA #8
    JSR dk_slot
    LDA #16
    BNE dke_d
dke_fl:
    LDA EACT,X                ; (switched off: no light)
    BEQ dke_x
    STX DKI
    JSR dk_flsl
    LDX #10
    LDY #11
    BCC dke_fn                ; (a flare; a lamp's box: a still one's)
    LDX #12
    LDY #15
dke_fn:
    JSR dk_near
    LDX DKI
    LDA ESTAT,X               ; (at rest: among the still ones)
    AND #$40
    BNE dke_x
    BEQ dke_f
dke_e:
    STX DKI
    LDA #24
    JSR dk_slot
    LDX #29
    LDY #29
    JSR dk_len
    BCS dke_f
    STA DLA                   ; its image_index: 16 nearer a frame up to 3, then 16
    LDX DKI                   ;   further
    LDA EANL,X
    STA DLB
    LDA EANH,X
    LDY #4
dke_4:
    ASL DLB
    ROL A
    DEY
    BNE dke_4
    CMP #49
    BCS dke_o
    EOR #$FF
    SEC
    ADC DLA
    BCS dke_m
    LDA #0
    BEQ dke_m
dke_o:
    SBC #48
    CLC
    ADC DLA
    BCS dke_f
dke_m:
    JSR dk_min
dke_f:
    LDA #96
dke_d:
    JSR dk_light
    LDX DKI
    BEQ dkf_10               ; (too far for a branch)
    JMP dke_l
dkf_10:
dke_n:
; the shotgun's flash: its distance only
    LDA DZN
    BEQ dkz_n
    LDX #8
dkz_l:
    DEX
    LDA DZK,X
    CMP #DZ_BLASTL
    BEQ dkz_g
    CMP #DZ_BLASTR
    BNE dkz_x
dkz_g:
    STX DKI
    LDA DZXL,X
    STA DLXL
    LDA DZXH,X
    STA DLXH
    LDA DZYL,X
    STA DLYL
    LDA DZYH,X
    STA DLYH
    LDX #12
    LDY #13
    JSR dk_near
    LDX DKI
dkz_x:
    CPX #0
    BNE dkz_l
dkz_n:
; the ghost
    LDA GHS
    BEQ dkg_n
    LDA GHXL
    CLC
    ADC #16
    STA DLXL
    LDA GHXH
    ADC #0
    STA DLXH
    LDA GHYL
    CLC
    ADC #16
    STA DLYL
    LDA GHYH
    ADC #0
    STA DLYH
    LDA #64
    JSR dk_light
dkg_n:
; the player: 96 - 0.4 of the nearest light's distance; the dimming's step
    LDA PXL
    STA DLXL
    LDA PXH
    STA DLXH
    LDA PYL
    STA DLYL
    LDA PYH
    STA DLYH
    LDA DKD
    LSR A
    LSR A
    TAX
    LDY BUILD
    LDA DSTEP,X
    STA DKSET,Y
    STA DKSTN
    LDA DRAD,X
    JSR dk_light
    LDA COL
    STA DKLC0
    LDA R
    STA DKLR0
    LDA PXL
    STA DKPX
    LDA PYL
    STA DKPY
    INC DKVER                 ; (new spans)

; the background: each zone's runs, for its spans; a zone whose spans are its last
; build's (packed: DKSA, DKSB, DKSC) keeps them, moved by the change in FX, while the
; camera stays in the same column and row
dkr_go0:
    LDY #0
    LDX BUILD
    LDA BK,X
    CMP KMAX
    BNE dkv_n
    LDA BRR,X
    CMP R
    BNE dkv_n
    LDA BC,X
    CMP COL
    BNE dkv_n
    LDA DKVB,X                ; (all as this set has them: the lit builder's bg_patch)
    CMP DKVER
    BNE dkv_y
    JMP bg_patch
dkv_y:
    INY
dkv_n:
    LDA DKVER
    STA DKVB,X
    STY DKV
    LDA BFX,X
    SEC
    SBC FX
    STA T0
    LDA FX
    STA BFX,X
    LDA KMAX
    STA BK,X
    LDA R
    STA BRR,X
    LDA COL
    STA BC,X
    LDA #0
    STA K
dkr_z:
    LDX K
    INX
    STX Z
    LDY DKN-1,X
    BEQ dkr_ns                ; (none: nothing to keep)
    LDA DKLO-1,X              ; packed: the first's columns, the count, the second's
    ORA DKNP-1,Y
    STA DSA
    LDA DKHI-1,X
    CPY #2
    BCC dkr_p1
    LDY DKHI+11,X
    ORA DKPB,Y
    STA DSB
    LDA DKLO+11,X
    ORA DKPC,Y
    BCS dkr_p2
dkr_p1:
    STA DSB
    LDA #0
dkr_p2:
    STA DSC
    TXA
    CLC
    ADC IBASE
    TAY
    LDA DKV
    BEQ dkr_w
    LDA DSA
    CMP DKSA,Y
    BNE dkr_w
    CMP #$60                  ; (three spans: made again)
    BCS dkr_w
    LDA DSB
    CMP DKSB,Y
    BNE dkr_w
    LDA DSC
    CMP DKSC,Y
    BNE dkr_w
    LDA ZRUNA,Y               ; the same: kept
    STA ZFILL,X
    STA E
    LDA T0
    BEQ dkr_kn
    JSR zptr
    LDY #4
dkr_kh:
    LDA (PTR),Y
    CLC
    ADC T0
    STA (PTR),Y
    TYA
    CLC
    ADC #5
    TAY
    CPY E
    BCC dkr_kh
dkr_kn:
    LDA K
    INC K
    CMP KMAX
    BCC dkr_z
    RTS
dkr_ns:
    TXA
    CLC
    ADC IBASE
    TAY
    LDA #0
    STA ZFILL,X
    STA ZRUNA,Y
    STA DKSA,Y
    BEQ dkr_kn
dkr_w:
    LDA DSA
    STA DKSA,Y
    LDA DSB
    STA DKSB,Y
    LDA DSC
    STA DKSC,Y
    LDA #0
    STA YOUT
    JSR zptr
    LDA R
    CLC
    ADC K
    TAX
    LDA RUNLO,X
    STA PTR2
    LDA RUNHI,X
    STA PTR2+1
    LDA ROWLO,X
    STA MAPL
    LDA ROWHI,X
    STA MAPH
    LDX K
    LDA DKN,X
    STA DKI
dkr_s:                        ; a span: columns S to HI
    LDA DKLO,X
    CLC
    ADC COL
    STA S
    LDA DKHI,X
    SEC
    ADC COL
    STA HI
    LDY #2
dkr_f:                        ; the first run whose next start is past S
    LDA S
    CMP (PTR2),Y
    BCC dkr_g
    INY
    INY
    BNE dkr_f
dkr_g:
    DEY
dkr_r:
    LDA (PTR2),Y              ; its code: bit 0 a gap, else its palette
    LSR A
    BCS dkr_gap
    ASL A
    STA PAL
    INY
    LDA (PTR2),Y
    CMP HI
    BCC dkr_e
    LDA HI
dkr_e:
    STA E
    STY TMP
    LDY YOUT
    LDA MAPL
    CLC
    ADC S
    STA (PTR),Y
    INY
    LDA #$60
    STA (PTR),Y
    INY
    LDA MAPH                  ; (columns 214-255: no carry)
    STA (PTR),Y
    INY
    LDA S
    SEC
    SBC E
    AND #$1F
    ORA PAL
    STA (PTR),Y
    INY
    LDA S
    SEC
    SBC COL
    ASL A
    ASL A
    ASL A
    SEC
    SBC FX
    STA (PTR),Y
    INY
    STY YOUT
    LDY TMP
    LDA E
    CMP HI
    BCS dkr_se
    STA S
    INY
    BNE dkr_r
dkr_gap:
    INY
    LDA (PTR2),Y
    CMP HI
    BCS dkr_se
    STA S
    INY
    BNE dkr_r
dkr_se:
    TXA                       ; the zone's next span
    CLC
    ADC #12
    TAX
    DEC DKI
    BEQ dkj_0                 ; (too far for a branch)
    JMP dkr_s
dkj_0:
dkr_ze:
    LDX Z
    LDA YOUT
    STA ZFILL,X
    TXA
    CLC
    ADC IBASE
    TAX
    LDA YOUT
    STA ZRUNA,X               ; (where the sprites' headers start: dk_spr)
    LDA K
    INC K
    CMP KMAX
    BCS dkr_r2
    JMP dkr_z
dkr_r2:
    RTS

; ---- X = slot, A added to its x and y -> the light's middle ----
dk_flsl:                      ; a flare's or a lamp's (carry set): 4, 4 or 8, 8 (its
    LDA ETYP,X                ;   y - 4) in its slot
    CMP #ET_LAMP
    LDA #4
    BCC dk_slot
    ASL A
    JSR dk_slot
    SEC
    RTS
dk_slot:
    PHA
    CLC
    ADC EXL,X
    STA DLXL
    LDA EXH,X
    ADC #0
    STA DLXH
    PLA
    CLC
    ADC EYL,X
    STA DLYL
    LDA EYH,X
    ADC #0
    STA DLYH
    RTS

; ---- the cell (A, Y), if near: its middle -> the light's ----
dk_near11:                    ; (carry set: 12 tiles or more from the player's)
    STA DCX
    SEC
    SBC DPC
    CLC
    ADC #11
    CMP #23
    BCS dkm_r
    TYA
    SBC DPR                   ; (carry clear: one less)
    CLC
    ADC #12
    CMP #23
    BCS dkm_r
    LDA DCX
    JSR dk_mid
    STA DLXL
    STX DLXH
    TYA
    JSR dk_mid
    STA DLYL
    STX DLYH
    CLC
    RTS
dk_mid:                       ; 16 A + 8: A, X
    PHA
    LSR A
    LSR A
    LSR A
    LSR A
    TAX
    PLA
    ASL A
    ASL A
    ASL A
    ASL A
    ORA #8
    RTS

; ---- the light's distance to the player (box to box: distance_to_object), X and Y the
; boxes' half sizes added: dk_len A (carry set: 160 or more), dk_near the nearest so far ----
dk_near:
    JSR dk_len
    BCS dkm_r
dk_min:
    CMP DKD
    BCS dkm_r
    STA DKD
dkm_r:
    RTS
dk_len:
    STX DWX
    STY DWY
    LDA DLXL
    SEC
    SBC PXL
    TAY
    LDA DLXH
    SBC PXH
    BEQ dkn_xp
    CMP #$FF
    BNE dkn_f
    TYA                       ; (-256 stays 0: far enough off to be met by no test below)
    BEQ dkn_f
    EOR #$FF
    CLC
    ADC #1
    TAY
dkn_xp:
    TYA
    SEC
    SBC DWX
    BCS dkn_x
    LDA #0
dkn_x:
    STA DGX
    CMP #160
    BCS dkn_f
    LDA DLYL
    SEC
    SBC PYL
    TAY
    LDA DLYH
    SBC PYH
    BEQ dkn_yp
    CMP #$FF
    BNE dkn_f
    TYA
    BEQ dkn_f
    EOR #$FF
    CLC
    ADC #1
    TAY
dkn_yp:
    TYA
    SEC
    SBC DWY
    BCS dkn_y
    LDA #0
dkn_y:
    STA DGY
    CMP #160
    BCS dkn_f
    CMP DGX                   ; the length, within 3%: the larger, or 7/8 of it and half
    BCC dkn_s                 ;   the smaller
    LDX DGX
    STA DGX
    STX DGY
dkn_s:
    LSR DGY
    LDA DGX
    LSR A
    LSR A
    LSR A
    EOR #$FF
    SEC
    ADC DGX
    CLC
    ADC DGY
    CMP DGX
    BCS dkn_m
    LDA DGX
dkn_m:
    CMP #160
    RTS
dkn_f:
    SEC
    RTS

; ---- a light of radius A (a multiple of 4) at the middle: its lit columns, zone by zone
; ----
dk_light:
    STA DLR
    LSR A
    LSR A
    TAX
    LDA DHLO,X                ; half the circle's width by the height from its middle
    STA PTR2
    LDA DHHI,X
    STA PTR2+1
    LDA DLXL                  ; x: tiles from the first column, and pixels
    SEC
    SBC DOXL
    TAY
    LDA DLXH
    SBC DOXH
    ASL A
    ASL A
    ASL A
    ASL A
    STA DQX
    TYA
    AND #15
    STA DFX
    TYA
    LSR A
    LSR A
    LSR A
    LSR A
    ORA DQX
    STA DQX
    CLC
    ADC #7
    CMP #40                   ; (out of view to either side)
    BCC dkj_1                 ; (too far for a branch)
    RTS
dkj_1:
    LDA DLYL                  ; y, the same
    SEC
    SBC DOYL
    TAY
    LDA DLYH
    SBC DOYH
    ASL A
    ASL A
    ASL A
    ASL A
    STA DQY
    TYA
    AND #15
    STA DFY
    TYA
    LSR A
    LSR A
    LSR A
    LSR A
    ORA DQY
    STA DQY
    CLC
    ADC #7
    CMP #27
    BCC dkj_2                 ; (too far for a branch)
    RTS
dkj_2:
    LDA DLR                   ; its last row
    CLC
    ADC DFY
    LSR A
    LSR A
    LSR A
    LSR A
    CLC
    ADC DQY
    BPL dkj_3                 ; (too far for a branch)
    RTS
dkj_3:
    CMP KMAX
    BCC dkh_l
    LDA KMAX
dkh_l:
    STA DKE
    LDA DLR                   ; its first, and that row's middle from the light's (above)
    SEC
    SBC DFY
    TAY
    AND #$F0
    CLC
    ADC DFY
    EOR #$FF
    CLC
    ADC #1
    STA DDY
    TYA
    LSR A
    LSR A
    LSR A
    LSR A
    EOR #$FF
    SEC
    ADC DQY
    BPL dkh_f
    TAX                       ; (above the view: down to the first)
    LDA DDY
dkh_d:
    CLC
    ADC #16
    INX
    BNE dkh_d
    STA DDY
    TXA
dkh_f:
    TAX
    CPX DKE
    BEQ dkh_z
    BCS dkh_r
dkh_z:                        ; a zone (X): half the width there
    LDA DDY
    BPL dkh_p
    EOR #$FF
    CLC
    ADC #1
dkh_p:
    LSR A
    TAY
    LDA (PTR2),Y
    TAY
    CLC
    ADC DFX
    LSR A
    LSR A
    LSR A
    LSR A
    CLC
    ADC DQX
    BMI dkh_n                 ; all left of the view
    CMP DCM
    BCC dkh_b
    LDA DCM
dkh_b:
    STA DLB
    TYA
    SEC
    SBC DFX
    BCS dkh_a
    LDY DQX                   ; (narrower than the pixels left over: the next tile on)
    INY
    TYA
    BCC dkh_c
dkh_a:
    LSR A
    LSR A
    LSR A
    LSR A
    EOR #$FF
    SEC
    ADC DQX
dkh_c:
    BPL dkh_g
    LDA #0
dkh_g:
    STA DLA
    CMP DLB
    BEQ dkh_i
    BCS dkh_n                 ; none, or right of the view
dkh_i:
    JSR dk_ins
dkh_n:
    LDA DDY
    CLC
    ADC #16
    STA DDY
    INX
    CPX DKE
    BCC dkh_z
    BEQ dkh_z
dkh_r:
    RTS

; ---- a light on a tile's middle (DCX, DCY): X = its last row, 6 (radius 96) or 2 (32);
; the columns it reaches each side by the rows from it: DTW, DTW+7 ----
dk_tile:
    STX DLR
    LDA DCX
    SEC
    SBC COL
    STA DQX
    CLC
    ADC #6
    CMP #37
    BCS dkh_r
    LDA DCY
    SEC
    SBC R
    STA DQY
    CLC
    ADC DLR                   ; its last row
    BMI dkh_r
    CMP KMAX
    BCC dtl_l
    LDA KMAX
dtl_l:
    STA DKE
    LDA DQY
    SEC
    SBC DLR
    BPL dtl_f
    LDA #0
dtl_f:
    TAX
    CPX DKE
    BEQ dtl_z
    BCS dkh_r
dtl_z:
    TXA
    SEC
    SBC DQY
    BPL dtl_p
    EOR #$FF
    CLC
    ADC #1
dtl_p:
    LDY DLR
    CPY #6
    BEQ dtl_w
    ADC #7                    ; (carry clear: DLR 2)
dtl_w:
    TAY
    LDA DQX
    CLC
    ADC DTW,Y
    BMI dtl_n
    CMP DCM
    BCC dtl_b
    LDA DCM
dtl_b:
    STA DLB
    LDA DQX
    SEC
    SBC DTW,Y
    BPL dtl_a
    LDA #0
dtl_a:
    STA DLA
    CMP DLB
    BEQ dtl_i
    BCS dtl_n
dtl_i:
    JSR dk_ins
dtl_n:
    INX
    CPX DKE
    BCC dtl_z
    BEQ dtl_z
    RTS
DTW:
    .byte 6,5,5,5,4,3,0       ; 96
    .byte 2,1,0               ; 32

; ---- the span DLA-DLB into zone X's: one that meets it (or stands beside it) is taken
; out and joined to it ----
dk_ins:
    LDY DKN,X
    BNE dki_go
dki_0:
    LDA DLA
    STA DKLO,X
    LDA DLB
    STA DKHI,X
    INC DKN,X
dki_r:
    RTS
dki_go:
    LDA DLA                   ; (inside the first: most are, where lights overlap)
    CMP DKLO,X
    BCC dki_gn
    LDA DKHI,X
    CMP DLB
    BCS dki_r
dki_gn:
    LDA DKHI,X
    CLC
    ADC #1
    CMP DLA
    BCC dki_1
    LDA DLB
    CLC
    ADC #1
    CMP DKLO,X
    BCC dki_1
    LDA DKLO,X
    CMP DLA
    BCS dki_a
    STA DLA
dki_a:
    LDA DKHI,X
    CMP DLB
    BCC dki_b
    STA DLB
dki_b:
    DEC DKN,X
    BEQ dki_0
    LDA DKLO+12,X             ; (the second into its place, the third into the second's)
    STA DKLO,X
    LDA DKHI+12,X
    STA DKHI,X
dki_c:
    LDA DKLO+24,X
    STA DKLO+12,X
    LDA DKHI+24,X
    STA DKHI+12,X
    JMP dk_ins
dki_1:
    LDY DKN,X
    DEY
    BNE dki_g2
    LDA DLA
    STA DKLO+12,X
    LDA DLB
    STA DKHI+12,X
    INC DKN,X
    RTS
dki_g2:
    LDA DKHI+12,X
    CLC
    ADC #1
    CMP DLA
    BCC dki_2
    LDA DLB
    CLC
    ADC #1
    CMP DKLO+12,X
    BCC dki_2
    LDA DKLO+12,X
    CMP DLA
    BCS dki_d
    STA DLA
dki_d:
    LDA DKHI+12,X
    CMP DLB
    BCC dki_e
    STA DLB
dki_e:
    DEC DKN,X
    BNE dki_c
dki_2:
    LDY DKN,X
    CPY #3
    BCS dki_g3
    LDA DLA
    STA DKLO+24,X
    LDA DLB
    STA DKHI+24,X
    INC DKN,X
    RTS
dki_g3:
    LDA DKHI+24,X
    CLC
    ADC #1
    CMP DLA
    BCC dki_x
    LDA DLB
    CLC
    ADC #1
    CMP DKLO+24,X
    BCC dki_x
    LDA DKLO+24,X
    CMP DLA
    BCS dki_f
    STA DLA
dki_f:
    LDA DKHI+24,X
    CMP DLB
    BCC dki_h
    STA DLB
dki_h:
    DEC DKN,X
    JMP dk_ins
dki_x:                        ; a fourth apart from the others: in a narrower one's
    TXA                       ;   place, else not lit
    PHA
    LDA DLB
    SEC
    SBC DLA
    STA TMP
    LDY #3
dki_w:
    LDA DKHI,X
    SEC
    SBC DKLO,X
    CMP TMP
    BCC dki_rp
    TXA
    CLC
    ADC #12
    TAX
    DEY
    BNE dki_w
    BEQ dki_wr
dki_rp:
    LDA DLA
    STA DKLO,X
    LDA DLB
    STA DKHI,X
dki_wr:
    PLA
    TAX
    RTS

DKNP:                         ; the count (1-3), in DSA's bits 5-6
    .byte $20,$40,$60
DKPB:                         ; the second span's last column: bits 3-4 in DSB's 5-6,
    .byte 0,0,0,0,0,0,0,0,$20,$20,$20,$20,$20,$20,$20,$20,$40,$40,$40,$40,$40
DKPC:                         ;   bits 0-2 in DSC's 5-7
    .byte $00,$20,$40,$60,$80,$A0,$C0,$E0,$00,$20,$40,$60,$80,$A0,$C0,$E0,$00,$20,$40,$60,$80
