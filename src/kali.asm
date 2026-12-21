; ==========================================================================
; Kali's sacrifice (G3-5; in the common bank, bank 0, after src/boulder.asm): oDamsel's
; and oEnemy's "sacrifice" parts and scrGetFavorMsg. A damsel (thrown or dead) or a
; body (a caveman's or the shopkeeper's, stunned or dead), not held and still, whose
; point (the damsel's x, y + 8; a body's x + 8, y + 16) is on the sacrificial altar
; (the grid's GK_SACL or GK_SACR cell): sacCount 20 steps (KSAC, the level's start table
; EN0VXL, free in play: counted up from 0), then a flame and blood at (x + 8, y + 8) of
; its slot, sndSmallExplode, "KALI ACCEPTS YOUR (THE) SACRIFICE!" ("DEVOURS" when the
; favour is -8 or less, the favour then unchanged), the favour + its own (the damsel 8;
; a body: the caveman 2, the shopkeeper 12, halved when dead), scrGetFavorMsg's line 2
; and gift, messageTimer 200, shake 10, gone. The gifts' numbers come from the caller's
; stream: the damsel's the level stream (an oItem), a body's its own.
; global.favor (signed, 16 bits) and kaliGift are kept from level to level, above the
; RAM tables beside EQF; game_new clears them (a test's: SPL_FAVOR).
; ==========================================================================
FAVORL     = $5FFA            ; global.favor, signed (16 bits)
FAVORH     = $5FFB
KGIFT      = $5FFC            ; global.kaliGift
KSAC       = EN0VXL           ; a slot's sacCount (up from 0: 20 still steps, then the
                              ;   sacrifice; the level's start table, unused in play)
KMSGW      = $4F1E            ; (msg_show's $F8: 0 YOUR, 1 THE; its $F9: line 2's text)
KMSG2      = $4F1F
KS_GRID    = $6000            ; (the generator's grid: a cell's kind, bits 0-4)
KS_THROWN  = 2                ; (src/damsel.asm's DM_THROWN)
KS_DEAD    = 99
KS_STUN    = 98
KQXL       = $4F0C            ; (src/items.asm's IMQXL .. IMQK: the gift made)
KQXH       = $4F0D
KQYL       = $4F0E
KQYH       = $4F0F
KQK        = $4F10
KST        = $4F14            ; (temporaries: the scarab's SCVL ..; never at once) the
KSW        = $4F15            ;   stream (0 the level's, 1 the slot's), the word, the
KSF        = $4F16            ;   favour added, the cell's column and row, its kind, the
KSC        = $4F17            ;   gift's y (the instance's y - 8)
KSR        = $4F18
KSK        = $4F19
KSYL       = $4F1A
KSYH       = $4F1B
KSN        = $4F1C            ; (the gift's search: n, m)
KSM        = $4F1D

; ---- oDamsel's (slot EK): thrown or dead ----
ks_dm:
    LDX EK
    LDA ESTAT,X
    CMP #KS_THROWN
    BEQ ksd_s
    CMP #KS_DEAD
    BEQ ksd_s
    RTS
ksd_s:
    LDA #0                      ; the level stream, YOUR, favour 8
    STA KST
    STA KSW
    LDA #8
    STA KSF
    LDA EYL,X                   ; the gift's y: her y - 8 (the slot keeps y - 8)
    STA KSYL
    LDA EYH,X
    STA KSYH
    LDA #16                     ; her point (x, y + 8): the slot's (+ 8, + 16)
    JMP ks_core

; ---- oEnemy's (slot EK, a caveman's or the shopkeeper's body): stunned or dead ----
ks_en:
    LDX EK
    LDA ESTAT,X
    CMP #KS_STUN
    BCS kse_s
    RTS
kse_s:
    LDY #2                      ; favour: the caveman 2, the shopkeeper 12
    LDA ETYP,X
    CMP #ET_SHOP
    BNE kse_f
    LDY #12
kse_f:
    TYA
    LDY ESTAT,X                 ; dead: halved
    CPY #KS_DEAD
    BNE kse_f2
    LSR A
kse_f2:
    STA KSF
    LDA #1                      ; its own stream, THE
    STA KST
    STA KSW
    LDA EYL,X                   ; the gift's y: y - 8
    SEC
    SBC #8
    STA KSYL
    LDA EYH,X
    SBC #0
    STA KSYH
    LDA #16                     ; its point (x + 8, y + 16)

; ---- not held, still, its point (the slot's x + 8, y + A) on the altar: 20 steps, then
; the sacrifice; else the count from 0 ----
ks_core:
    STA KSR
    INX                         ; held: no
    CPX HOLD
    BEQ ksc_z
    DEX
    LDA EVXL,X                  ; still
    ORA EVXH,X
    ORA EVYL,X
    ORA EVYH,X
    BNE ksc_z
    LDA EXL,X                   ; the point's column: (x + 8) / 16
    CLC
    ADC #8
    STA MT0
    LDA EXH,X
    ADC #0
    JSR ks_d16
    STA KSC
    LDA EYL,X                   ; its row: (y + A) / 16
    CLC
    ADC KSR
    STA MT0
    LDA EYH,X
    ADC #0
    JSR ks_d16
    STA KSR
    JSR ks_kind
    CMP #GK_SACL
    BEQ ksc_on
    CMP #GK_SACR
    BEQ ksc_on
ksc_z:
    LDX EK
    LDA #0
    STA KSAC,X
    RTS
ksc_on:
    STA KSK
    LDX EK
    LDA KSAC,X                  ; sacCount
    CMP #20
    BCS ksc_go
    INC KSAC,X
    RTS
ksc_go:
    LDA #DZ_FLAME               ; a flame and 3 blood at (x + 8, y + 8)
    LDY #1
    JSR ks_dz
    LDA #SN_SMALLEXPLODE
    JSR sfx_req
    LDA #DZ_BLOOD
    LDY #3
    JSR ks_dz
    LDX #M_KDEV                 ; favour -8 or less: devoured, unchanged
    LDA FAVORH
    BPL ksc_add
    CMP #$FF
    BNE ksc_dev
    LDA FAVORL
    CMP #$F9                    ; (-7 .. -1: added)
    BCC ksc_dev
ksc_add:
    LDA FAVORL
    CLC
    ADC KSF
    STA FAVORL
    BCC ksc_acc
    INC FAVORH
ksc_acc:
    LDX #M_KACC
ksc_dev:
    TXA
    PHA
    JSR ks_msg2                 ; scrGetFavorMsg: line 2, the gift
    PLA
    TAX
    LDA KSW
    STA KMSGW
    LDA #81                     ; the message (bank 3's msg_show: timer 200)
    JSR dm_call
    LDA #10                     ; global.shake = 10
    STA SHAKE
    LDX EK                      ; gone: the damsel's item slot (bank 2), a body's slot
    LDA ETYP,X
    CMP #ET_DAMSEL
    BNE ksc_en
    LDA #SH_IMGONE
    JMP th_call
ksc_en:
    LDA #ET_NONE
    STA ETYP,X
    LDA #0
    STA KSAC,X
    RTS

ks_dz:                          ; Y particles of kind A at the slot's (x + 8, y + 8)
    STA DZSK
    STY DZSN
    LDX EK
    LDA EXL,X
    CLC
    ADC #8
    STA DZSXL
    LDA EXH,X
    ADC #0
    STA DZSXH
    LDA EYL,X
    CLC
    ADC #8
    STA DZSYL
    LDA EYH,X
    ADC #0
    STA DZSYH
    LDA #DZ_SPAWN
    JMP area2

ks_d16:                         ; (A:MT0) / 16
    ASL A
    ASL A
    ASL A
    ASL A
    STA MT1
    LDA MT0
    LSR A
    LSR A
    LSR A
    LSR A
    ORA MT1
    RTS

ks_kind:                        ; the grid's kind at (KSC, KSR): A (bits 0-4)
    LDA KSR                     ; KS_GRID + 43 r + c (r * 32 + r * 8 + r * 2 + r)
    STA MT0
    LDA #0
    STA MT1
    LDA MT0
    STA MT2                     ; (r)
    ASL MT0                     ; 2r
    ROL MT1
    LDA MT0
    CLC
    ADC MT2
    STA MT2                     ; 3r
    LDA #0
    ADC #0
    STA MT3
    ASL MT0                     ; 4r, 8r
    ROL MT1
    ASL MT0
    ROL MT1
    LDA MT0
    CLC
    ADC MT2
    STA MT2                     ; 11r
    LDA MT1
    ADC MT3
    STA MT3
    ASL MT0                     ; 16r, 32r
    ROL MT1
    ASL MT0
    ROL MT1
    LDA MT0
    CLC
    ADC MT2
    STA MT2                     ; 43r
    LDA MT1
    ADC MT3
    STA MT3
    LDA MT2
    CLC
    ADC KSC
    STA MT2
    LDA MT3
    ADC #>KS_GRID
    STA MT3
    LDY #0
    LDA (MT2),Y
    AND #31
    RTS

ks_rand:                        ; A = b - a + 1 -> 0 .. b - a, the caller's stream
    LDY KST
    BNE ksr_s
    JMP lr_rand
ksr_s:
    JMP en_rand

; ---- scrGetFavorMsg: line 2 (KMSG2) by the favour, the gifts ----
ks_msg2:
    LDA FAVORH
    BPL ksm_p
    LDY #1                      ; < 0: angry; <= -8: very angry
    CMP #$FF
    BNE ksm_va
    LDA FAVORL
    CMP #$F9
    BCS ksm_set
ksm_va:
    LDY #0
ksm_set:
    STY KMSG2
    RTS
ksm_p:
    BNE ksm_32                  ; (>= 256)
    LDA FAVORL
    BNE ksm_nz
    LDY #2                      ; 0: forgiven
    BNE ksm_set
ksm_nz:
    CMP #32
    BCS ksm_32
    CMP #16
    BCC ksm_l16
    JMP ksm_16
ksm_l16:
    CMP #8
    BCC ksm_l8
    JMP ksm_8
ksm_l8:
    LDY #9                      ; > 0: pleased
    BNE ksm_set
ksm_32:
    LDA KGIFT                   ; >= 32: kaliGift >= 3 and favour >= 32 + (kaliGift - 2) * 16:
    CMP #3                      ;   invigorated
    BCC ksm_bomb
    SEC
    SBC #2
    STA MT0
    LDA #0
    STA MT1
    ASL MT0
    ROL MT1
    ASL MT0
    ROL MT1
    ASL MT0
    ROL MT1
    ASL MT0
    ROL MT1
    LDA MT0
    CLC
    ADC #32
    STA MT0
    BCC ksm_t
    INC MT1
ksm_t:
    LDA FAVORL                  ; favour - that >= 0
    CMP MT0
    LDA FAVORH
    SBC MT1
    BPL ksm_inv
    LDY #4                      ; ecstatic
    BNE ksm_set
ksm_bomb:
    LDA BOMBS                   ; bombs < 80: the satchel full (99), kaliGift 3
    CMP #80
    BCS ksm_inv
    LDA #99
    STA BOMBS
    LDA #3
    STA KGIFT
    LDY #5
    BNE ksm_set
ksm_inv:
    INC KGIFT                   ; invigorated: kaliGift + 1, plife + rand(4,8)
    LDA #5
    JSR ks_rand
    CLC
    ADC #4
    CLC
    ADC PLIFE
    STA PLIFE
    LDY #3
    JMP ksm_set
ksm_16:
    LDA KGIFT                   ; >= 16: the Kapala (kaliGift 2), else very happy
    CMP #2
    BCC ksm_kap
    LDY #6
    JMP ksm_set
ksm_kap:
    LDA #2
    STA KGIFT
    LDA #IK_KAPALA
    JSR ks_gift
    LDY #7
    JMP ksm_set
ksm_8:
    LDA KGIFT                   ; >= 8: the first gift (kaliGift 1), else happy
    BEQ ksm_g1
    LDY #8
    JMP ksm_set
ksm_g1:
    LDA #1
    STA KGIFT
    JSR ks_poof
    LDA #8                      ; n = rand(1,8); the first from n on not had (cape:
    JSR ks_rand                 ;   nor the jetpack); round to n: the jetpack, or a box
    STA KSN
    STA KSM
ksm_l:
    LDY KSN
    LDA KGREG,Y                 ; (its flag: EQF or EQF2, the bit)
    TAX
    LDA EQF,X
    AND KGBIT,Y
    BNE ksm_n
    CPY #0                      ; (the cape: no jetpack either)
    BNE ksm_mk
    LDA EQF
    AND #KG_JETBIT
    BNE ksm_n
ksm_mk:
    LDA KGKIND,Y
    JMP ksm_gift
ksm_n:
    INC KSN
    LDA KSN
    CMP #8
    BCC ksm_n2
    LDA #0
    STA KSN
ksm_n2:
    CMP KSM
    BNE ksm_l
    LDA EQF                     ; round: the jetpack, if not had, else a bomb box
    AND #KG_JETBIT
    BNE ksm_box
    LDA #IK_JETPACK
    BNE ksm_gift
ksm_box:
    LDA #IK_BOMBBOX
ksm_gift:
    JSR ks_gift
    LDY #7
    JMP ksm_set

ks_poof:                        ; two poofs at the gift's place (cosmetic: smoke)
    JSR ks_gplace
    LDA #DZ_SMOKE
    STA DZSK
    LDA #2
    STA DZSN
    LDA KQXL
    STA DZSXL
    LDA KQXH
    STA DZSXH
    LDA KQYL
    STA DZSYL
    LDA KQYH
    STA DZSYH
    LDA #DZ_SPAWN
    JMP area2

ks_gplace:                      ; the gift's place: oSacAltarRight.x (the altar's right
    LDA KSC                     ;   cell: the cell met, or the one after it), y - 8
    LDY KSK
    CPY #GK_SACL
    BNE ksg_r
    CLC
    ADC #1
ksg_r:
    STA MT0                     ; x = 16 c
    LDA #0
    ASL MT0
    ROL A
    ASL MT0
    ROL A
    ASL MT0
    ROL A
    ASL MT0
    ROL A
    STA KQXH
    LDA MT0
    STA KQXL
    LDA KSYL
    STA KQYL
    LDA KSYH
    STA KQYH
    RTS

; ---- the altar defiled (oSacAltarLeft's destroy event, defile set: bank 4's ex_altar
; destroys the other half after) ----
kd_defile:
    LDX #M_KDEF                 ; YOU DARE DEFILE MY ALTAR? / I WILL PUNISH YOU! (200)
    LDA #81
    JSR dm_call
    LDA SHAKE                   ; scrShake(10)
    CMP #10
    BCS kdd_f
    LDA #10
    STA SHAKE
kdd_f:
    LDA FAVORL                  ; favour - 16
    SEC
    SBC #16
    STA FAVORL
    BCS kdd_p
    DEC FAVORH
kdd_p:
    LDA KPUN                    ; kaliPunish 0: the Kali head's alarm 0 = 1 (1: the ball
    BNE kdd_n                   ;   and chain, 2 on: darkness and the ghost: not built)
    JSR kh_find
    BCC kdd_n
    STA KALIE
    LDA #1
    STA KALIT
kdd_n:
    INC KPUN                    ; kaliPunish + 1 (at most 255)
    BNE kdd_r
    DEC KPUN
kdd_r:
    RTS

kh_find:                        ; carry set: the Kali head's GOFF entry in A (the first)
    LDA #<GOFF
    STA MT0
    LDA #>GOFF
    STA MT1
    LDX #0
khf_l:
    CPX GNOFF
    BCS khf_no
    LDY #0
    LDA (MT0),Y
    CMP #GO_KALI
    BEQ khf_y
    LDA MT0
    CLC
    ADC #6
    STA MT0
    BCC khf_n
    INC MT1
khf_n:
    INX
    JMP khf_l
khf_y:
    TXA
    SEC
    RTS
khf_no:
    CLC
    RTS

kh_hole:                        ; the Kali head's hole (sGTHHole) over its cells
    LDA KALIE
    JSR bl_ent
    LDY #4
    JMP bl_two

; ---- the Kali head's alarm 0: its hole, 6 spiders at its x, y (each: made, its stream
; the level stream's state; xVel = rand(0,3) - rand(0,3), yVel = -rand(1,3), the level
; stream's), sndThump ----
kh_alarm:
    LDA #1
    STA KALIH
    LDA KALIE                   ; its x, y: the entry's 16 c + d (bl_ent's + 16)
    JSR bl_ent
    LDA MT0
    CLC
    ADC #16
    STA KQXL
    LDA MT1
    ADC #0
    STA KQXH
    LDA MT2
    CLC
    ADC #16
    STA KQYL
    LDA MT3
    ADC #0
    STA KQYH
    LDA #6
    STA KSN
kha_l:
    JSR en_new
    BCS kha_s
    LDA #ET_SPIDER
    STA ETYP,X
    STA NSPID
    LDA KQXL
    STA EXL,X
    LDA KQXH
    STA EXH,X
    LDA KQYL
    STA EYL,X
    LDA KQYH
    STA EYH,X
    LDA LRNL                    ; (its stream: the level stream's state now)
    STA ERNL,X
    LDA LRNH
    STA ERNH,X
    LDA #1
    STA EHP,X
    LDA #$FF
    STA ESTRT,X
    LDA #KSGLO                  ; (its look: the level's hanging spider's)
    STA EN0GLO,X
    LDA #KSPW
    STA EN0PW,X
    LDA #KSPG
    STA EN0PG,X
    STX KSM
    LDA #4                      ; xVel = rand(0,3) - rand(0,3)
    JSR lr_rand
    STA KSK
    LDA #4
    JSR lr_rand
    STA KSC
    LDX KSM
    LDA KSK
    SEC
    SBC KSC
    STA EVXH,X
    LDA #3                      ; yVel = -rand(1,3)
    JSR lr_rand
    CLC
    ADC #1
    EOR #$FF
    CLC
    ADC #1
    LDX KSM
    STA EVYH,X
kha_s:
    DEC KSN
    BEQ kha_e
    JMP kha_l
kha_e:
    LDA #SN_THUMP
    JMP sfx_req

ks_gift:                        ; an item of kind A at the gift's place (cost 0, not for
    PHA                         ;   sale: im_make's)
    JSR ks_gplace
    PLA
    STA KQK
    LDA #SH_IMMAKE
    JMP th_call
