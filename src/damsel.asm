;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
; The damsel (oDamsel, an oItem: docs/GAME.md "The damsel"), bank 3 of the CPU's half,
; from $8000 (with src/shopkeeper.asm after it). Assembled with the fixed
; bank's symbols; called only through the fixed bank's dm_call (A: an entry's offset),
; which has this bank in and the caller's bank back after. It calls the fixed bank, and
; the shell's im_gone through th_call (which brings this bank back).
;
; Her slot (type ET_DAMSEL): x - 8, y - 8 (the heavy items' origin); her bounds
; setCollisionBounds(-4, -4, 4, 8): 4 .. 12 by 4 .. 16 from the slot. oItem's step (the
; Mines' hv_step) runs first, then dm_step. Her fields:
;   ESTAT status (0 IDLE, 1 RUN, 2 THROWN, 3 YELL, 4 EXIT, 99 DEAD), EHP hp, EFACE
;   facing (0 left), EANL image_index in tenths, ERNL counter, ERNH hit, EAL1 her
;   sprite (DS_*), ECFL flags (DF_*), ECNT her level entry, EANH burning (steps left).
; "HELP!" (oYellHelp) is a slot of its own (type ET_HELP): rising 0.1 a step, 40 steps.
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
ECFL       = $4F20            ; (the caveman's flags array: hers here)
DF_BOUNCED = 1
DF_DEAD    = 2
DF_FAST    = 4                ; image_speed 0.8 (else 0.5)
DF_INVINC  = 8
SPHR       = $4E85            ; (src/mines.asm's: spikes to bloody, their row, column)
SPHC       = $4E86
DF_GONE    = 16               ; through the exit (active false)
DF_SALE    = 32               ; for sale (a kissing parlour's: cost > 0, forSale)
DF_START   = 128              ; startled: thrown once (damselsGrabbed)
DF_NOGRAV  = 64               ; myGrav 0 for oItem's next step (the Mines' hv_fly)
DM_IDLE    = 0
DM_RUN     = 1
DM_THROWN  = 2
DM_YELL    = 3
DM_EXIT    = 4
DM_SLAVE   = 5                ; (a shop's, for sale: set by the shell's im_dmshop)
DM_KISS    = 6                ; (kissed: bank 4's kz_pay; the animation's end: SLAVE)
DM_DEAD    = 99
DS_LEFT    = 0                ; her sprites (area.DAMSEL_SPRITES' order)
DS_YELL    = 1
DS_RUN     = 2
DS_STUN    = 3
DS_DIELL   = 4
DS_DIELR   = 5
DS_BOUNCE  = 6
DS_FALL    = 7
DS_DIEL    = 8
DS_HOLD    = 9
DS_EXIT    = 10
DS_EXIT2   = 11
DS_KISS    = 12               ; (sDamselKissL: its look bank 4's, kz_look)
DMT0       = $4F0C            ; (temporaries: the giant spider's, never at once)
DMT1       = $4F0D
DMOB       = $4E3C            ; (src/mines.asm's OB0L .. OC1H)
DMCX       = $4F0E            ; (a cell tested: its column, row)
DMCY       = $4F0F

    .org $8000
    JMP dm_step                 ; 0: her step, after oItem's (slot EK loaded)
    JMP dm_anim                 ; 3: her animation, then her look (slot EK)
    JMP dm_held                 ; 6: picked up (slot X)
    JMP dm_thrown               ; 9: thrown or put down (slot X): before the throw's speeds
    JMP dm_pexit                ; 12: carried through the exit (slot X; the player at the
                                ;   door's middle)
    JMP dm_t35                  ; 15: "HELP!"'s step (slot EK)
    JMP dm_init                 ; 18: her slot at a level's start (slot X)
    JMP dm_pdoor                ; 21: carried onto the door (slot X; the player's x, y on it)
    JMP dm_whipped              ; 24: a whip meets her (slot X)
    JMP dm_blast                ; 27: an explosion meets her (slot X; EK the explosion)
    JMP dm_struck               ; 30: a thrown thing meets her (slot X; EK the thing):
                                ;   carry set if it hit her
    JMP dm_jarhit               ; 33: a thrown jar or skull meets her (slot X; EK the jar)
    JMP sk_step                 ; 36: the shopkeeper's states (src/shopkeeper.asm; slot EK)
    JMP sk_anim                 ; 39: his animation, then his look (slot EK)
    JMP sk_init                 ; 42: his slot at a level's start (slot X)
    JMP sk_crush                ; 45: crushed (slot EK): carry set if not (held, not stunned)
    JMP sk_col                  ; 48: the player meets him (slot EK)
    JMP sk_whip                 ; 51: a whip meets him (slot EK; EWK the whip)
    JMP sk_hit                  ; 54: a stunned enemy or a thrown thing hits him (slot X)
    JMP sk_draw                 ; 57: drawn (slot EK)
    JMP sk_bcol                 ; 60: the bullets' collision events (bank 1's AREA_EXPL)
    JMP sk_bomb                 ; 63: a bomb near a shopkeeper (bank 1's bomb_step)
    JMP sk_pay                  ; 66: the pay key (bank 2's im_use: carry set, used up)
    JMP sk_angers               ; 69: every shopkeeper's scrShopkeeperAnger (X: why)
    JMP sk_theft                ; 72: goods held out of the shop (bank 2: carry set, gone)
    JMP sk_goods                ; 75: goods for sale, their own step (bank 1's hv_step)
    JMP sk_sqrt                 ; 78: sqrt(dist^2) in 8.8 (bank 3's FOLLOW)
    JMP msg_show                ; 81: a message (X: its number, M_*)
    JMP msg_anger               ; 84: the anger's message (X: why: 0 thief, 1 vandal,
                                ;   2 terrorist, 4 only I; a murderer: his crimes)
    JMP kz_near                 ; 87: the pay key with no goods (bank 2's im_keys: carry
                                ;   set, the parlour's)
    JMP kz_look                 ; 90: her kiss's look (bank 3's dm_look: slot X, kept)
    JMP kz_step                 ; 93: her step's parlour part (bank 3's dm_step: slot EK)
    JMP kz_hsale                ; 96: carry set: something for sale held (bank 3)
    JMP kz_art                  ; 99: the parlour's frames (bank 4's xm_build)
    JMP sk_exitman              ; 102: the exit's shopkeeper (bank 4's xm_build)
    JMP sk_got                  ; 105: scrStealItem for the held item (bank 2's im_use: carry
                                ;   set, used up)
    JMP pl_fire                 ; 108: the player's gun (bank 2's im_use: X the held slot)
    JMP dc_anger                ; 111: a die in view out of the shop (bank 1's hv_step)
    JMP dc_roll                 ; 114: a die's roll, its look (bank 1's mn_step: slot EK)
    JMP dc_draw                 ; 117: a die's red arrow (the fixed bank's en_draw: slot EK)
    JMP id_step                 ; 120: the idol's own step (bank 1's mn_step: slot EK)
    JMP spk_draw                ; 123: the goods' sparkle (the fixed bank's en_draw)
    JMP cp_draw                 ; 126: the compass's arrow (the fixed bank's build_spr, last)
    JMP bow_step                ; 129: a held bow's step (the player's step)
    JMP bow_fire                ; 132: a drawn bow shoots (bank 2's im_release)
    JMP bow_look                ; 135: a drawn bow's look (bank 2's im_hold: slot EK)
    JMP ba_hand                 ; 138: a bomb arrow in the bow (the player's step)
; (let go by a dead or stunned player: at the step's start only no longer held, oPlayer1 line
; 606; hurt by the hazards later in the same step, line 1987: THROWN, yVel -6, im_hurt)

; ---- her slot made (im_check, a level's start): oDamsel's create ----
dm_init:
    LDA #4
    STA EHP,X
    LDA #200
    STA ERNL,X
    LDA #0
    STA ERNH,X
    STA EFACE,X
    STA EANL,X
    STA EAL1,X
    STA ECFL,X
    STA EANH,X
    LDA ESTAT,X                 ; (a shop's: for sale)
    CMP #DM_SLAVE
    BNE dmi_l
    LDA #DF_SALE
    STA ECFL,X
dmi_l:
    JMP dm_look

; ---- her step (oDamsel's step event, after oItem's) ----
dm_step:                        ; her step, then (still there) the sacrifice (bank 0's
    JSR dm_step1                ;   ks_dm: oDamsel's last part)
    LDX EK
    LDA ETYP,X
    CMP #ET_DAMSEL
    BNE dms_r0
    LDA #48
    JMP b0_call
dms_r0:
    RTS
dm_step1:
    JSR en_near                 ; (the push blocks about her, for the tests)
    JSR kz_step                 ; (bank 3's own, O9)
    LDX EK
    LDA ECFL,X                  ; myGrav 0.6 (the water's else)
    AND #$FF-DF_NOGRAV
    STA ECFL,X
    AND #DF_GONE                ; the exit: active, (x, y) on it, hp > 0, not held, not
    BNE dms_x1                  ;   thrown
    LDA EHP,X
    BMI dms_x1
    BEQ dms_x1
    JSR dm_isheld
    BEQ dms_x1
    LDA ESTAT,X
    CMP #DM_THROWN
    BEQ dms_x1
    LDA #8
    STA CMASK
    LDA #8
    TAY
    JSR dm_cell
    BEQ dms_x1
    JSR dm_door                 ; to the door's middle, exiting
    LDA #DS_EXIT2
    STA EAL1,X
dms_x1:
    LDX EK
    LDA EAL1,X                  ; the exit's sprite: invincible
    CMP #DS_EXIT2
    BNE dms_h
    LDA ECFL,X
    ORA #DF_INVINC
    STA ECFL,X
dms_h:
    LDA ERNH,X                  ; hit
    BEQ dms_iv
    DEC ERNH,X
dms_iv:
    LDA ECFL,X
    AND #DF_INVINC
    BNE dms_fall
    JSR dm_isheld               ; in a solid, not held: dead and gone
    BEQ dms_spk
    LDA #8
    LDY #8
    JSR ept_solid
    BEQ dms_spk
    LDX EK                      ; (hp > 0: global.damselsKilled + 1)
    LDA EHP,X
    BMI dmsc_n
    BEQ dmsc_n
    LDA #KC_DAMSELSKILLED
    JSR kc_inc
dmsc_n:
    LDA #3                      ; blood: 3 at her (x, y)
    LDY #8
    JSR dm_blood
    JSR dm_scream
    LDX EK
    LDA #SH_IMGONE
    JMP th_call
dms_spk:
    JSR dm_burn
    JSR dm_spikes
dms_fall:
    LDX EK                      ; not held and yVel > 2, not thrown: thrown, a scream
    JSR dm_isheld
    BEQ dms_held
    LDA ESTAT,X
    CMP #DM_THROWN
    BEQ dms_st
    JSR dm_vy2
    BCC dms_st
    LDA #DM_THROWN
    STA ESTAT,X
    JSR dm_scream
    JMP dms_st
dms_held:
    LDA PFACE                   ; held: her facing the player's
    STA EFACE,X
    RTS
dms_st:
    LDX EK
    LDA ESTAT,X
    BEQ dm_idle
    CMP #DM_YELL
    BEQ dm_yell
    CMP #DM_RUN
    BNE dms_th
    JMP dm_run
dms_th:
    CMP #DM_THROWN
    BNE dms_sl
    JMP dm_thr
dms_sl:
    CMP #DM_SLAVE
    BEQ dm_slave
    RTS

dm_slave:                       ; SLAVE (a shop's): facing the player (oPlayer1.x < x:
    LDA #DS_LEFT                ;   left)
    STA EAL1,X
    JSR s3_xc8                ; A = EXCL + 8
    STA DMT0
    LDA EXCH
    ADC #0
    STA DMT1
    LDA PXL
    CMP DMT0
    LDA PXH
    SBC DMT1
    LDA #0
    ROL A
    STA EFACE,X
    RTS

dm_idle:                        ; IDLE: the counter down, then a yell
    LDA #DS_LEFT
    STA EAL1,X
    LDA ERNL,X
    BEQ dmi_y
    DEC ERNL,X
    RTS
dmi_y:
    LDA #DM_YELL
    STA ESTAT,X
    LDA #DS_YELL
    STA EAL1,X
    JMP dm_scream

dm_yell:                        ; YELL: at image_index 4, "HELP!" at (x, y - 16)
    LDA EANL,X
    CMP #40
    BNE dmy_r
    JSR en_new
    BCS dmy_r
    LDA #ET_HELP
    STA ETYP,X
    LDA EXCL
    STA EXL,X
    LDA EXCH
    STA EXH,X
    LDA EYCL
    SEC
    SBC #16
    STA EYL,X
    LDA EYCH
    SBC #0
    STA EYH,X
    LDA #1
    STA EACT,X
    LDA #$80                    ; (made this step: its own from the next)
    STA ESTAT,X
    LDA #40                     ; alarm[0] 40
    STA EAL0,X
    LDA #1                      ; its y - 0.1 a step in doubles, floored: a pixel up at
    LDY EYH,X                   ;   steps 1, 11, 21, 31 (EVYH 1) where y is 5-16 or
    BNE dmy_a                   ;   65-256, else 1, 10, 20, 30 (EVYH 0); y is the
    LDY EYL,X                   ;   slot's + 8
    CPY #249
    BCS dmy_a
    CPY #57
    BCS dmy_b
    CPY #9
    BCC dmy_b
dmy_a:
    LDA #0
dmy_b:
    STA EVYH,X
    LDA #$FF
    STA ECNT,X
    LDA HLGLO
    STA EN0GLO,X
    LDA HLPW
    STA EN0PW,X
    LDA HLPG
    STA EN0PG,X
    INC NITEM
dmy_r:
    RTS

dm_run:                         ; RUN: 1.5 the way she faces, turning at walls 2 away
    LDA ECFL,X
    ORA #DF_FAST
    STA ECFL,X
    LDA #DS_RUN
    STA EAL1,X
    LDA EFACE,X
    BNE dmr_r
    LDA EBT                     ; facing left: isCollisionLeft(2), column lb - 2
    STA ET0
    LDA EBL
    SEC
    SBC #2
    JSR eline_v
    BEQ dmr_v
    LDX EK
    LDA #1
    STA EFACE,X
    BNE dmr_v
dmr_r:
    LDA EBT                     ; facing right: isCollisionRight(2), column rb + 1
    STA ET0
    LDA EBR
    CLC
    ADC #1
    JSR eline_v
    BEQ dmr_v
    LDX EK
    LDA #0
    STA EFACE,X
dmr_v:
    LDX EK
    LDA EFACE,X
    BNE dmr_vr
    LDA #$80                    ; -1.5
    STA EVXL,X
    LDA #$FE
    STA EVXH,X
    RTS
dmr_vr:
    LDA #$80                    ; 1.5
    STA EVXL,X
    LDA #1
    STA EVXH,X
    RTS

dm_thr:                         ; THROWN: her sprite by her speeds; on the ground the
    LDA ECFL,X
    BMI dmt_st
    ORA #DF_START
    STA ECFL,X
    LDY #SX_DMGRAB
    JSR st_inc
dmt_st:
    LDA EVXL,X                  ;   counter down, then she runs; hp gone: dead
    ORA EVXH,X
    BNE dmt_m
    LDA #DS_STUN
    BNE dmt_s
dmt_m:
    LDA ECFL,X
    AND #DF_BOUNCED
    BEQ dmt_f
    LDA EVYH,X
    BMI dmt_b
    LDA #DS_FALL
    BNE dmt_s
dmt_b:
    LDA #DS_BOUNCE
    BNE dmt_s
dmt_f:
    LDA EVXH,X
    BMI dmt_fl
    LDA #DS_DIELR
    BNE dmt_s
dmt_fl:
    LDA #DS_DIELL
dmt_s:
    STA EAL1,X
    LDA ECFL,X                  ; isCollisionBottom(1), not bounced: bounced
    AND #DF_BOUNCED
    BNE dmt_g
    JSR ecol_bot
    BEQ dmt_g
    LDX EK
    LDA ECFL,X
    ORA #DF_BOUNCED
    STA ECFL,X
dmt_g:
    LDA EBB                     ; isCollisionBottom(2), row bb + 1; or a web in x - 4 ..
    CLC                         ;   x + 4 by y - 6 .. y + 8
    ADC #1                      ; (the slow test: row 17 from a slot y of 15 into its cell
    JSR elh_slow                ;   is 2 cells down, past eline_h's 3 x 3 cells)
    BNE dmt_on
    JSR dm_web
    BEQ dmt_r
dmt_on:
    LDX EK
    LDA ECFL,X
    AND #DF_DEAD
    BNE dmt_hp
    LDA ERNL,X
    BEQ dmt_run
    DEC ERNL,X
    JMP dmt_hp
dmt_run:
    LDA #DM_RUN
    STA ESTAT,X
dmt_hp:
    LDA EHP,X                   ; hp <= 0: dead
    BEQ dmt_d
    BPL dmt_r
dmt_d:
    LDA ECFL,X                  ; (not dead before: global.damselsKilled + 1)
    AND #DF_DEAD
    BNE dmt_d2
    LDA #KC_DAMSELSKILLED
    JSR kc_inc
dmt_d2:
    LDA #DS_DIEL
    STA EAL1,X
    LDA #DM_DEAD
    STA ESTAT,X
    LDA ECFL,X
    ORA #DF_DEAD
    STA ECFL,X
dmt_r:
    RTS

; ---- spikes: (x, y + 6) in a spike's box (the cell's y + 3, + 4 bloodied, down), yVel
; > 2: bloodied, dead, myGrav 0, xVel 0, yVel 0.2 ----
dm_spikes:
    LDX EK
    JSR dm_vy2
    BCC dmk_r
    LDA #16
    STA CMASK
    LDA #8
    LDY #14
    JSR dm_cell
    BEQ dmk_r
    LDA (PTR3),Y                ; the box's top in the cell
    AND #32
    CMP #32                     ; (carry set bloodied: 4, else 3)
    LDA #3
    ADC #0
    STA DMT0
    LDA DMT1                    ; y within the cell
    CMP DMT0
    BCC dmk_r
    LDA DMCY                    ; bloodied (bank 0)
    STA SPHR
    LDA DMCX
    STA SPHC
    LDA #123
    JSR b0_call
    LDX EK
    LDA EHP,X                   ; hp above 0: blood, 3 at her (x, y)
    BEQ dmk_nb
    BMI dmk_nb
    LDY #SX_DMKILL
    JSR st_inc
    LDA #3
    LDY #8
    JSR dm_blood
dmk_nb:
    LDA #DS_DIEL
    STA EAL1,X
    LDA #DM_DEAD
    STA ESTAT,X
    LDA #0
    STA EHP,X
    STA EVXL,X
    STA EVXH,X
    STA EVYH,X
    LDA #51                     ; 0.2
    STA EVYL,X
    LDA #17                     ; (its run as an arrow's: 0.2, then steps of 0.6 from
    STA ESTRT,X                 ;   the next but one; the same doubles: 1.4 just under)
    LDA ECFL,X
    ORA #DF_DEAD+DF_NOGRAV
    STA ECFL,X
dmk_r:
    RTS

; ---- a web's cell in x - 4 .. x + 4 by y - 6 .. y + 8 (from the slot: 4 .. 12, 2 ..
; 16): Z clear ----
dm_web:
    LDA #64
    STA CMASK
    LDA #2                      ; the rows of y - 6 and y + 8, the columns of x - 4, x + 4
    JSR ey_plus
    JSR cell_of
    STA DMT0
    LDA #16
    JSR ey_plus
    JSR cell_of
    STA DMT1
    LDA #4
    JSR ex_plus
    JSR cell_of
    STA DMCX
    LDA #12
    JSR ex_plus
    JSR cell_of
    STA DMCY
dmw_r:
    LDA DMT0
    STA CROW
    LDA DMCX
    STA CCOL
dmw_c:
    JSR cell_at
    BNE dmw_y
    LDA CCOL
    CMP DMCY
    BCS dmw_nr
    INC CCOL
    BCC dmw_c
dmw_nr:
    LDA DMT0
    CMP DMT1
    BCS dmw_no
    INC DMT0
    BCC dmw_r
dmw_no:
    LDA NWBW                    ; a free one (bank 0's wf_stop)
    BEQ dmw_y
    LDX #0
    LDA #4
    JSR dmw_ox
    LDA #12
    JSR dmw_ox
    LDA #2
    JSR dmw_oy
    LDA #16
    JSR dmw_oy
    LDA #144
    JSR b0_call
    LDA #0
    ROL A
dmw_y:
    RTS
dmw_ox:                         ; x + A, y + A: into the box (OB0L on), X on
    STX DMT0
    JSR ex_plus
    JMP dmw_o
dmw_oy:
    STX DMT0
    JSR ey_plus
dmw_o:
    LDX DMT0
    LDA MT0
    STA DMOB,X
    LDA MT1
    STA DMOB+1,X
    INX
    INX
    RTS

; ---- the logic map's CMASK bit at (x - 8 + A, y - 8 + Y): Z clear if set; PTR3 its
; row, Y its column; DMCX, DMCY the cell; DMT1 y within the cell ----
dm_cell:
    STY DMT0
    JSR ex_plus
    JSR cell_of
    STA DMCX
    LDA DMT0
    JSR ey_plus
    LDA MT0
    AND #15
    STA DMT1
    JSR cell_of
    STA DMCY
    STA CROW
    LDA DMCX
    STA CCOL
    JSR cell_at
    PHP
    LDY CCOL
    PLP
    RTS

; ---- yVel > 2 (slot X): carry set ----
dm_vy2:
    LDA EVYH,X
    BMI dmv_no
    CMP #2
    BCC dmv_no
    BNE dmv_y
    LDA EVYL,X
    BEQ dmv_no
dmv_y:
    SEC
    RTS
dmv_no:
    CLC
    RTS

; ---- slot EK held: Z set (X = EK) ----
dm_isheld:
    LDX EK
    INX
    CPX HOLD
    PHP
    LDX EK
    PLP
    RTS

; ---- to the door's middle (its cell DMCX, DMCY), exiting: still, saved, inactive ----
dm_door:
    LDX EK
    LDA DMCX
    JSR dm_m16
    STA EXCL
    STY EXCH
    LDA DMCY
    JSR dm_m16
    STA EYCL
    STY EYCH
dm_door2:
    INC DMSAVED
    LDA #KC_XDAMSELS            ; (global.xdamsels + 1: G3-9)
    JSR kc_inc
    LDX EK
    LDA #DM_EXIT
    STA ESTAT,X
    LDA #0
    STA EVXL,X
    STA EVXH,X
    STA EVYL,X
    STA EVYH,X
    LDA ECFL,X
    ORA #DF_GONE
    STA ECFL,X
    LDA #SN_STEPS
    JMP sfx_req
dm_m16:                         ; A * 16: A low, Y high
    PHA
    LSR A
    LSR A
    LSR A
    LSR A
    TAY
    PLA
    ASL A
    ASL A
    ASL A
    ASL A
    RTS

; ---- her scream (sndDamsel: POKEY, tools/sfxconv.py). X kept ----
dm_scream:
    LDA #SN_DAMSEL
    JMP sfx_req

; ---- the particles (bank 4, through area2): A drops of blood at her (x, y) (Y: 8, her
; slot's + 8), from EXC/EYC (her own step: dm_blood) or slot X's (dm_bloodx); DZSN of
; kind DZSK at her slot + (A, Y) (dm_dz, dm_dzx). X kept ----
dm_blood:
    JSR s3_dzb                ; A drops of blood
    TYA
dm_dz:
    JSR s3_dzx                ; the particles' x = EXC + A
    TYA
    CLC
    ADC EYCL
    STA DZSYL
    LDA EYCH
    ADC #0
    STA DZSYH
    JMP dmz_go
dm_bloodx:
    JSR s3_dzb                ; A drops of blood
    TYA
    CLC
    ADC EXL,X
    STA DZSXL
    LDA EXH,X
    ADC #0
    STA DZSXH
    TYA
    CLC
    ADC EYL,X
    STA DZSYL
    LDA EYH,X
    ADC #0
    STA DZSYH
dmz_go:
    TXA
    PHA
    LDA #DZ_SPAWN
    JSR area2
    PLA
    TAX
    RTS

; ---- burning (oDamsel line 124, after an explosion: 50 steps): rand(1,5) == 1 makes a
; flame at rand(4,12), rand(4,12) (a particle; its numbers the level stream's, as the
; player's pl_burn) ----
dm_burn:
    LDX EK
    LDA EANH,X
    BEQ dbu_r
    LDA #5
    JSR lr_rand
    CMP #0
    BNE dbu_d
    LDA #9                      ; (x + rand(4,12), y + rand(4,12): her slot + 12 + r)
    JSR lr_rand
    CLC
    ADC #12
    PHA
    LDA #9
    JSR lr_rand
    CLC
    ADC #12
    TAY
    LDA #DZ_BURN
    STA DZSK
    LDA #1
    STA DZSN
    PLA
    JSR dm_dz
dbu_d:
    LDX EK
    DEC EANH,X
dbu_r:
    RTS

; ---- the whip (oDamsel's collision with oWhip, oWhipPre). The machete: hit 0: hp - 2 (at
; least -100), hit 10, a drop of blood, the sounds, nothing else. The whip: not thrown,
; status under EXIT or SLAVE, hit 0: yVel -2, hit 10, sndHit and her scream (a shop's:
; the shopkeeper's anger, not in the cart) ----
dm_whipped:
    LDA EWK                     ; (kinds 4-7)
    AND #4
    BEQ dwh_w
    LDA ERNH,X
    BNE dwh_r
    LDA #10
    STA ERNH,X
    LDA EHP,X
    BPL dwh_m
    CMP #$9C
    BCC dwh_b
dwh_m:
    DEC EHP,X
    DEC EHP,X
dwh_b:
    JSR s3_blood              ; one drop of blood
    LDA #SN_HIT
    JSR sfx_req
    JMP dm_scream
dwh_w:
    LDA ESTAT,X
    CMP #DM_THROWN
    BEQ dwh_r
    CMP #DM_EXIT
    BCC dwh_go
    CMP #DM_SLAVE
    BEQ dwh_go
    CMP #DM_KISS
    BNE dwh_r
dwh_go:
    LDA ERNH,X
    BNE dwh_r
    LDA #0
    STA EVYL,X
    LDA #$FE
    JSR s3_vyst               ; slot X's yVel's high byte; its ground looked for again
    LDA #10
    STA ERNH,X
    LDA #SN_HIT
    JSR sfx_req
    JSR dm_scream
    JMP dm_sanger
dwh_r:
    RTS

; ---- for sale: the shopkeeper's anger ("HEY, ONLY I CAN DO THAT!": bank 4's sk_anger,
; why 4). X kept ----
dm_sanger:
    LDA ECFL,X
    AND #DF_SALE
    BEQ dsa_r
    TXA
    PHA
    TAY
    LDX #4
    JSR sk_anger                ; (bank 3's own, O9)
    PLA
    TAX
dsa_r:
    RTS

; ---- an explosion (oExplosion's collision with oDamsel; its oItem event follows, the
; Mines' ex_items): not invincible: hp - 100, xVel rand(4,6) away from the explosion's
; x (its slot + 24; equal: left), yVel -6, burning 50, THROWN. hp stops at -128 ----
dm_blast:
    LDA ECFL,X
    AND #DF_INVINC
    BEQ dbl_go
    RTS
dbl_go:
    LDA EHP,X
    SEC
    SBC #100
    BVC dbl_hp
    LDA #$80
dbl_hp:
    STA EHP,X
    STX DMT0
    LDA #3                      ; rand(4,6)
    JSR lr_rand
    CLC
    ADC #4
    STA DMT1
    LDX EK                      ; the explosion's x (slot + 24) < hers (slot + 8): right
    LDA EXL,X
    CLC
    ADC #16
    STA DMCX
    LDA EXH,X
    ADC #0
    STA DMCY
    LDX DMT0
    LDA DMCX
    CMP EXL,X
    LDA DMCY
    SBC EXH,X
    LDA DMT1
    BCC dbl_x
    JSR s3_neg                ; A = -A
dbl_x:
    STA EVXH,X
    JSR s3_vl0                ; slot X's speeds' low bytes and xVel's high byte 0
    LDA #$FA                    ; yVel -6
    JSR s3_vyst               ; slot X's yVel's high byte; its ground looked for again
    LDA #50                     ; burning 50
    STA EANH,X
    LDA #DM_THROWN
    STA ESTAT,X
    RTS

; ---- a thrown thing (oItem line 420: |xVel| or |yVel| over 2, its box x-2 .. x+2 meeting
; hers): not invincible, not dead, hit 0, not (held and the thing safe: only bombs keep
; safe in the cart): the hit (below), hit 10, sndHit; carry set. (A shop's: the
; shopkeeper's anger, not in the cart; an arrow goes: the caller's) ----
dm_struck:
    LDY EK                      ; a die (oDice's step): not invincible, not THROWN, not
    LDA ETYP,Y                  ;   dead; no hit timer, no anger
    CMP #ET_DICE
    BNE dst_it
    LDA ECFL,X
    AND #DF_INVINC
    BNE dst_no
    LDA ESTAT,X
    CMP #DM_DEAD
    BEQ dst_no
    CMP #DM_THROWN
    BEQ dst_no
    JSR dm_hitcore
    LDA #SN_HIT
    JSR sfx_req
    SEC
    RTS
dst_it:
    LDA ECFL,X
    AND #DF_INVINC
    BNE dst_no
    LDA ESTAT,X
    CMP #DM_DEAD
    BEQ dst_no
    LDA ERNH,X
    BNE dst_no
    TXA                         ; held and a safe bomb: no
    CLC
    ADC #1
    CMP HOLD
    BNE dst_go
    STX DMT0
    LDX EK
    LDA ETYP,X
    LDY ESTAT,X
    LDX DMT0
    CMP #ET_BOMB                ; (things: ESTAT bit 0 safe)
    BCC dst_go
    TYA
    AND #1
    BNE dst_no
dst_go:
    JSR dm_hitcore
    LDA #10
    STA ERNH,X
    LDA #SN_HIT
    JSR sfx_req
    JSR dm_sanger
    SEC
    RTS
dst_no:
    CLC
    RTS

; ---- a thrown jar or skull (oJar, oSkull line 197: fast, its box x-3 .. x+3 meeting
; hers): the hit, whatever her state (the jar breaks: the caller's) ----
dm_jarhit:
    JMP dm_hitcore

; ---- the hit: no longer held, hp - 1 (stops at -128), yVel -6, THROWN, counter 120;
; xVel the thing's (EK) * 0.3. X kept ----
dm_hitcore:
    JSR s3_blood              ; blood: 1 at her (x, y) (oItem line 427)
    TXA
    CLC
    ADC #1
    CMP HOLD
    BNE dhc_h
    LDA #0
    STA HOLD
dhc_h:
    LDA EHP,X
    CMP #$80
    BEQ dhc_v
    DEC EHP,X
dhc_v:
    LDA #0
    STA EVYL,X
    LDA #$FA
    JSR s3_vyst               ; slot X's yVel's high byte; its ground looked for again
    LDA #DM_THROWN
    STA ESTAT,X
    LDA #120
    STA ERNL,X
    STX DMT0
    LDX EK
    LDA EVXL,X
    STA MT0
    LDA EVXH,X
    STA MT1
    LDA #3
    LDY #10
    JSR vscale_mt
    LDX DMT0
    LDA MP0
    STA EVXL,X
    LDA MP1
    STA EVXH,X
    RTS

; ---- picked up (oPlayer1 line 1557): sDamselHoldL ----
dm_held:
    LDA #DS_HOLD
    STA EAL1,X
    JMP dm_look

; ---- thrown or put down (scrUseItem's last branch): THROWN, counter stunMax (120),
; y - 4, a scream ----
dm_thrown:
    LDA #DM_THROWN
    STA ESTAT,X
    LDA #120
    STA ERNL,X
    LDA EYL,X
    SEC
    SBC #4
    STA EYL,X
    BCS dmth_s
    DEC EYH,X
dmth_s:
    JMP dm_scream

; ---- carried through the exit (oPlayer1 line 1055): hp left, to the door's middle
; (sDamselExit), exiting; else THROWN, let go ----
dm_pexit:
    LDA EHP,X
    BMI dmp_t
    BEQ dmp_t
    LDA PXL                     ; (the door's middle: the slot 8 up and left of it)
    SEC
    SBC #8
    STA EXL,X
    LDA PXH
    SBC #0
    STA EXH,X
    LDA PYL
    SEC
    SBC #8
    JSR s3_pyh                ; slot X's y = A and the player's high byte
    LDA #DS_EXIT
    STA EAL1,X
    STX EK
    JSR dm_door2
    JMP dmp_l
dmp_t:
    LDA #DM_THROWN
    STA ESTAT,X
dmp_l:
    LDA #0
    STA HOLD
    RTS

; ---- carried onto the door (oPlayer1 line 2338, the step's end: the player's x, y on an
; exit): active and hp left, through it at the door's middle (sDamselExit2), exiting,
; no longer held ----
dm_pdoor:
    LDA ECFL,X
    AND #DF_GONE
    BNE dpd_r
    LDA EHP,X
    BMI dpd_r
    BEQ dpd_r
    LDA PXL                     ; the door's cell (the player's): the slot at its corner
    STA MT0
    LDA PXH
    STA MT1
    JSR cell_of
    JSR dm_m16
    STA EXL,X
    TYA
    STA EXH,X
    LDA PYL
    STA MT0
    LDA PYH
    STA MT1
    JSR cell_of
    JSR dm_m16
    STA EYL,X
    TYA
    STA EYH,X
    LDA #DS_EXIT2
    STA EAL1,X
    STX EK                      ; (dm_door2's slot)
    JSR dm_door2
    LDA #0
    STA HOLD
dpd_r:
    RTS

; ---- her animation (after the end step): image_index + 0.5 (0.8 fast); past the
; last frame, Animation End: a yell ends (IDLE, counter 200), the exit's ends (gone) ----
dm_anim:
    LDX EK
    LDA ECFL,X
    AND #DF_FAST
    CMP #DF_FAST                ; (carry set: 0.8)
    LDA #5
    BCC dma_a
    LDA #8
dma_a:
    CLC
    ADC EANL,X
    STA EANL,X
    LDY EAL1,X
    CMP DMNF10,Y
    BCC dm_look
    SBC DMNF10,Y
    STA EANL,X
    LDA ESTAT,X
    CMP #DM_YELL
    BNE dma_x
    LDA #DM_IDLE
    STA ESTAT,X
    LDA #200
    STA ERNL,X
    BNE dm_look
dma_x:
    CMP #DM_KISS                ; a kiss ends: SLAVE
    BNE dma_x2
    LDA #DM_SLAVE
    STA ESTAT,X
dma_x2:
    LDA EAL1,X
    CMP #DS_EXIT2
    BNE dm_look
    LDA #SH_IMGONE
    JMP th_call

; ---- her look (slot X): the sprite's frame floor(image_index) mod its frames, her
; facing's copy (59 on for the right) ----
dm_look:
    LDY EAL1,X
    CPY #DS_KISS                ; (her kiss: bank 4's)
    BNE dml_go
    JMP kz_look                 ; (bank 3's own, O9)
dml_go:
    LDA DMNF,Y
    STA DMT0
    LDA EANL,X                  ; tenths to frames
    LDY #0
dml_t:
    CMP #10
    BCC dml_m
    SBC #10
    INY
    JMP dml_t
dml_m:
    TYA
dml_mod:
    CMP DMT0
    BCC dml_f
    SBC DMT0
    JMP dml_mod
dml_f:
    LDY EAL1,X
    CLC
    ADC DMBASE,Y
    LDY EFACE,X
    BEQ dml_h
    CLC
    ADC #DMNL
dml_h:
    TAY
    LDA DMGLO,Y
    STA EN0GLO,X
    LDA EAL1,X                  ; (PW, PG by sprite and facing)
    LDY EFACE,X
    BEQ dml_s
    CLC
    ADC #DMNS
dml_s:
    TAY
    LDA DMSPW,Y
    STA EN0PW,X
    LDA DMSPG,Y
    STA EN0PG,X
    RTS

; ---- "HELP!" (oYellHelp): y - 0.1 a step (its floor drawn: a pixel up at step 1, then
; at 11, 21, 31 or 10, 20, 30 by EVYH), gone when its alarm (40) ends ----
hl_step:
    LDX EK
    LDA ESTAT,X
    BPL hl_old
    AND #$7F
    STA ESTAT,X
    RTS
hl_old:
    LDA EAL0,X
    BNE hl_go
    LDA #ET_NONE
    STA ETYP,X
    DEC NITEM
    RTS
hl_go:
    INC EVYL,X                  ; steps so far
    LDA EVYL,X
    CMP #1
    BEQ hl_up
hl_m:
    CMP #10
    BCC hl_1
    SBC #10
    JMP hl_m
hl_1:
    CMP EVYH,X
    BNE hl_r
hl_up:
    LDA EYCL
    BNE hl_d
    DEC EYCH
hl_d:
    DEC EYCL
hl_r:
    RTS
