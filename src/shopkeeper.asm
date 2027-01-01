;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
; The shopkeeper (oShopkeeper, an oEnemy: docs/GAME.md "The shopkeeper"), bank 3 after
; the damsel (src/damsel.asm's header has his entries, 36 on). His body is the
; caveman's: the Mines' cave_step runs oEnemy's part, moveTo, gravity, the
; collisions, being crushed, then calls sk_step for his own states, then cv_after
; (scrCheckCollisions, the friction, his sprite running or standing, held).
;
; His slot (type ET_SHOP): ESTAT status (SK_*), EHP hp, ECNT counter, EFACE facing,
; ESPR his sprite (SKS_*: the caveman's numbers, then the throw; his box EBOXB + ESPR),
; EANL/EANH image_index (EANH whole), ECFL flags (the caveman's bits 0-6, SKF_GUN),
; ECXS/ECYL/ECYH the caveman's exact speeds, EAL0 alarm 0 (whipped while non-zero),
; EAL1 firing, SKTURN turnTimer (EN0F: the start tables are free after en_init).
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
SK_IDLE    = 0
SK_WALK    = 1
SK_ATTACK  = 2
SK_THROW   = 3
SK_PATROL  = 4
SK_FOLLOW  = 5
SK_STUN    = 98
SK_DEAD    = 99
SKF_BNC    = 1                ; ECFL: bounced
SKF_DEAD   = 2                ;   dead before (his cry, the nuggets: once)
SKF_FAST   = 4                ;   image_speed 1 (else 0.5)
SKF_GUN    = 128              ;   hasGun
SKS_LEFT   = 0                ; his sprites (area.SHOP_SPRITES' order)
SKS_RUN    = 1
SKS_STUN   = 2
SKS_BOUNCE = 3
SKS_FALL   = 4
SKS_DIELL  = 5
SKS_DIELR  = 6
SKS_DIEL   = 7
SKS_HELD   = 8
SKS_DHELD  = 9
SKS_THROW  = 10
ECXS       = $4F40            ; (the caveman's: src/mines.asm)
ECYL       = $4FC0
ECYH       = $4FE0
NCAVE      = $4FB1
BFL        = $4E25            ; (the step's collisions: left, right, bottom, top)
BFR        = $4E26
BFB        = $4E27
BFT        = $4E28
SKTURN     = EN0F
SKANGK     = EN0VXH           ; he is angered (the start table, free after en_init; SKANG:
                              ;   any of them)
                              ; (SKCRIME $213F: src/game.asm)
SKT0       = $4F0C            ; (temporaries: the giant spider's, the damsel's, never at once)
SKT1       = $4F0D
SKT2       = $4F0E
SKT3       = $4F0F
                              ; (SKANG, SKBUL, the bullet box BB0L..BC1H, SKWEL:
                              ;   src/game.asm, in GEXT)
SKDL       = $4F10            ; the distance to the player, squared ($FFFF: 160 or more)
SKDH       = $4F11
TRMXL      = $4F14            ; (a treasure made: src/things.asm's)
TRMXH      = $4F15
TRMYL      = $4F16
TRMYH      = $4F17
TRMK       = $4F18
TRMVX      = $4F19
TRMVY      = $4F1A
TK_NUGGET  = 6

; ---- his slot made (a level's start, slot X): oShopkeeper's create ----
sk_init:
    LDA #20
    STA EHP,X
    LDA #SKF_GUN+64             ; hasGun; yVel's units exact (0)
    STA ECFL,X
    LDA #0
    STA ECXS,X
    STA ECYL,X
    STA ECYH,X
    STA EAL0,X
    STA EAL1,X
    STA SKTURN,X
    STA SKANGK,X
    STA ESPR,X
    INC NCAVE                   ; (the animation pass runs for him)
    STX SKT3                    ; his shop's room: where he starts (scrGetRoomX,
    LDA EXL,X                   ;   scrGetRoomY: the room path's 4 or 5 in the Mines;
    LDY EXH,X                   ;   en_init's slot X, EK not set)
    JSR sk_cellx
    STA MT2
    LDX SKT3
    LDA EYL,X
    LDY EYH,X
    JSR sk_celly
    ASL A
    ASL A
    ORA MT2
    LDX SKT3
    STA SKROOM,X
    LDA ESTAT,X                 ; (the exit's, made patrolling: no shop)
    CMP #SK_PATROL
    BNE ski_nx
    LDA #$FF
    STA SKROOM,X
ski_nx:
    LDA #0                      ; not angered, not welcomed (one shopkeeper a level)
    STA SKANG
    STA SKWEL
    JMP sk_look

; ---- his step (slot EK), after the body's part (cave_step): yVel at most 8, then his
; states, then the gun dropped once stunned or dead ----
sk_step:
    LDX EK
    LDA EVYH,X                  ; yVel > 8: 8
    BMI sks_c
    CMP #8
    BCC sks_c
    BNE sks_8
    LDA EVYL,X
    BEQ sks_c
sks_8:
    LDA #8
    JSR sk_yset
sks_c:
    JSR sk_dist                 ; dist = distance_to_object(oPlayer1)
    LDX EK                      ; idle or following, goods for sale held: their price
    LDA ESTAT,X
    BEQ sks_p
    CMP #SK_FOLLOW
    BNE sks_np
sks_p:
    JSR sk_hs
    BCC sks_np
    LDX #M_BUY
    JSR msg_show                ; (bank 3's own, O9)
sks_np:
    LDX EK
    LDA ESTAT,X                 ; patrolling or walking: the player alive within 64 and
    CMP #SK_PATROL              ;   py - (y + 8) < 16, or |px - (x + 8)| < 4: attack
    BEQ skp_chk
    CMP #SK_WALK
    BNE sks_st
skp_chk:
    LDA DEAD
    BNE skp_x
    LDA SKDH
    CMP #16
    BCS skp_x
    LDA PYL
    SEC
    SBC EYCL
    STA MT0
    LDA PYH
    SBC EYCH
    BMI skp_att
    BNE skp_x
    LDA MT0
    CMP #24
    BCC skp_att
skp_x:
    JSR sk_pdx8
    LDA MT1
    BNE sks_st
    LDA MT0
    CMP #4
    BCS sks_st
skp_att:
    LDA #SK_ATTACK
    STA ESTAT,X
sks_st:
    LDA ESTAT,X
    BNE sks_1
    JSR sk_idle
    JMP sks_t
sks_1:
    CMP #SK_PATROL
    BNE sks_2
    JSR sk_patrol
    JMP sks_t
sks_2:
    CMP #SK_WALK
    BNE sks_3
    JSR sk_walk
    JMP sks_t
sks_3:
    CMP #SK_ATTACK
    BNE sks_4
    JSR sk_attack
    JMP sks_t
sks_4:
    CMP #SK_STUN
    BNE sks_5
    JSR sk_stun
    JMP sks_t
sks_5:
    CMP #SK_DEAD
    BNE sks_6
    JSR sk_dead
    JMP sks_t
sks_6:
    CMP #SK_FOLLOW
    BNE sks_t
    JSR sk_follow
sks_t:
    LDX EK                      ; stunned or dead: the gun dropped
    LDA ESTAT,X
    CMP #SK_STUN
    BCC sks_r
    JSR sk_gun
sks_r:
    RTS

; ---- IDLE: not bounced; nudged out of a wall (both: attack); facing the player;
; rising into a ceiling: yVel 0; a murderer or thief: patrolling ----
sk_idle:
    LDX EK
    LDA ECFL,X
    AND #$FF-SKF_BNC
    STA ECFL,X
    LDA BFL                     ; colLeft: x + 1
    BEQ ski_1
    INC EXCL
    BNE ski_1
    INC EXCH
ski_1:
    LDA BFR                     ; colRight: x - 1
    BEQ ski_2
    LDA EXCL
    BNE ski_1d
    DEC EXCH
ski_1d:
    DEC EXCL
ski_2:
    LDA BFL
    AND BFR
    BEQ ski_3
    LDA #SK_ATTACK
    STA ESTAT,X
ski_3:
    JSR sk_face8                ; px < x + 8: left, else right
    LDA EVYH,X                  ; rising into a ceiling: yVel 0
    BPL ski_4
    LDA BFT
    BEQ ski_4
    LDA #0
    JSR sk_yset
ski_4:
    LDA SKCRIME                 ; a murderer or a thief: patrolling
    BEQ ski_w
    LDA #SK_PATROL
    STA ESTAT,X
    RTS
ski_w:
    LDA SKWEL                   ; else not welcomed, the player in his room (scrGetRoomX,
    BNE ski_r                   ;   scrGetRoomY): welcomed, his name rand(1,32) (the
    JSR s3_colx               ; message's: every shop but the Ankh's, none in the Mines)
    BNE ski_r
    JSR s3_rowy               ; in the player's row of cells? (Z)
    BNE ski_r
    LDA #32
    JSR en_rand
    CLC
    ADC #1
    STA SKWEL
    LDX #M_WELCOME              ; WELCOME TO ...'S ...!
    JSR msg_show                ; (bank 3's own, O9)
ski_r:
    LDA SKSTY                   ; a dice house: its result (style "Craps"), and never
    CMP #5                      ;   FOLLOW
    BNE ski_nd
    JSR dc_result
    JMP skf_r
ski_nd:
    JSR sk_hs                   ; (not the dice house) the player holding goods (or the
    BCC skf_r                   ;   damsel) for sale in his room: FOLLOW
    JSR sk_sameroom
    BNE skf_r
    LDX EK
    LDA #SK_FOLLOW
    STA ESTAT,X
skf_r:
    LDX EK
    RTS
sk_cellx:                       ; (A, Y: x) its room column: x < 176: 0, else (x - 16) / 160,
    JSR s3_m16                ; at most 3
    BCC skcx_0
    TAY
    LDX #0
skcx_l:
    LDA MT0
    CMP #160
    TYA
    SBC #0
    BCC skcx_r
    JSR s3_m160               ; MT0:Y less 160, X the next; the third? (C)
    BCC skcx_l
skcx_r:
    TXA
    LDX EK
    RTS
skcx_0:
    LDA #0
    RTS
sk_celly:                       ; (A, Y: y) its room row: y < 144: 0, else (y - 16) / 128,
    JSR s3_m16                ; at most 4
    BCC skcx_0
    JSR s3_x4                 ; MT1 = the high byte of A:MT0 x 2; 4 or more? (C)
    BCC skcy_r
    LDA #4
skcy_r:
    RTS

; ---- PATROL: not bounced; rising into a ceiling: yVel 0; on the ground, the counter
; down; under 1: facing rand(0,1), walking ----
sk_patrol:
    LDX EK
    LDA ECFL,X
    AND #$FF-SKF_BNC
    STA ECFL,X
    LDA EVYH,X
    BPL skt_1
    LDA BFT
    BEQ skt_1
    LDA #0
    JSR sk_yset
skt_1:
    LDA BFB
    BEQ skt_2
    LDA ECNT,X
    BEQ skt_2
    DEC ECNT,X
skt_2:
    LDA ECNT,X
    BNE skt_r
    LDA #2
    JSR en_rand
    LDX EK
    STA EFACE,X
    LDA #SK_WALK
    STA ESTAT,X
skt_r:
    RTS

; ---- WALK: image_speed 0.5; turned at a wall; no floor ahead ((x - 1, y) or (x + 16,
; y) not solid): patrolling for rand(20,50) (xVel set again just after: +-1.5 all the
; same); rand(1,100) == 1: patrolling, still ----
sk_walk:
    JSR s3_slow               ; slot EK not fast; its wall turn
    LDA EFACE,X
    BNE skw_r
    LDA #$FF                    ; facing left: (x - 1, y)
    LDY #0
    JSR ept_solid
    BNE skw_l
    JSR sk_pause
skw_l:
    LDA #$F1                    ; xVel -1.5
    BNE skw_v
skw_r:
    LDA #16                     ; facing right: (x + 16, y)
    LDY #0
    JSR ept_solid
    BNE skw_rv
    JSR sk_pause
skw_rv:
    LDA #15                     ; xVel 1.5
skw_v:
    LDX EK
    JSR sk_xv
    LDA #100                    ; rand(1,100) == 1: patrolling, still
    JSR en_rand
    CMP #0
    BNE skw_x
    JSR sk_pause
    LDA #0
    LDX EK
    JMP sk_xv
skw_x:
    RTS
sk_pause:                       ; patrolling, counter rand(20,50)
    LDA #31
    JSR en_rand
    CLC
    ADC #20
    LDX EK
    STA ECNT,X
    LDA #SK_PATROL
    STA ESTAT,X
    RTS
sk_wturn:                       ; (slot X) a wall either side: turned
    LDA BFL
    ORA BFR
    BEQ skwt_r
    LDA EFACE,X
    EOR #1
    STA EFACE,X
skwt_r:
    RTS

; ---- ATTACK: image_speed 1; turnTimer down, else at the player's height on the ground
; and over 16 off: facing the player, turnTimer 20; turned at a wall; xVel +-3; a jump
; at a wall ahead, or at a gap ahead with the player not below; in the air with the
; player below: xVel +-1.5; the player dead: walking ----
sk_attack:
    LDX EK
    LDA SKANGK,X                ; the first time (each): angered; every item's cost 0 (the
    BNE ska_a                   ;   shop's bags made slots: picked up by touch)
    INC SKANGK,X
    LDA SKANG                   ;   (once a level)
    BNE ska_a
    INC SKANG
    LDA #SH_IMFREE
    JSR th_call
ska_a:
    LDX EK
    LDA ECFL,X
    ORA #SKF_FAST
    STA ECFL,X
    LDA SKTURN,X
    BEQ ska_t
    DEC SKTURN,X
    JMP ska_w
ska_t:
    JSR sk_pdy8                 ; |py - (y + 8)| < 8, on the ground, dist > 16
    LDA MT1
    BNE ska_w
    LDA MT0
    CMP #8
    BCS ska_w
    LDA BFB
    BEQ ska_w
    LDA SKDH
    CMP #2
    BCS ska_f
    CMP #1
    BNE ska_w
    LDA SKDL
    BEQ ska_w
ska_f:
    JSR sk_face0                ; px < x: left, else right
    LDA #20
    STA SKTURN,X
ska_w:
    JSR sk_wturn
    LDA EFACE,X                 ; xVel +-3
    BNE ska_vr
    LDA #$E2
    BNE ska_v
ska_vr:
    LDA #30
ska_v:
    JSR sk_xv
    JSR sk_gunfire
    LDA EYCL                    ; the player below (py > y) within 64 of x + 8: no jump
    CMP PYL
    LDA EYCH
    SBC PYH
    BCS ska_j1
    JSR sk_pdx8
    LDA MT1
    BNE ska_j1
    LDA MT0
    CMP #64
    BCC ska_air
ska_j1:
    JSR sk_ahead                ; a wall ahead ((x - 16, y) or (x + 32, y)): a jump
    LDY #0
    JSR ept_solid
    BNE ska_jump
    LDA EYCL                    ; py <= y + 16, no floor ahead at y + 16: a jump
    CLC
    ADC #16
    JSR s3_ypy                ; A and EYC's high byte against the player's y
    BCC ska_air
    JSR sk_ahead
    LDY #16
    JSR ept_solid
    BNE ska_air
ska_jump:
    LDA BFB                     ; on the ground, nothing 4 above: yVel -rand(7,8)
    BEQ ska_air
    LDA EBT
    SEC
    SBC #4
    JSR eline_h
    CMP #0
    BNE ska_air
    LDA #2
    JSR en_rand
    CLC
    ADC #7
    JSR s3_neg                ; A = -A
    LDX EK
    JSR sk_yset
ska_air:
    LDX EK                      ; in the air, the player below y + 8: xVel +-1.5
    LDA BFB
    BNE ska_d
    JSR s3_y8                 ; A = EYCL + 8
    JSR s3_ypy                ; A and EYC's high byte against the player's y
    BCS ska_d
    LDA EFACE,X
    BNE ska_ar
    LDA #$F1
    BNE ska_av
ska_ar:
    LDA #15
ska_av:
    JSR sk_xv
ska_d:
    LDA DEAD                    ; the player dead: walking
    BEQ ska_r
    LDA #SK_WALK
    STA ESTAT,X
ska_r:
    RTS
sk_ahead:                       ; A = the x offset ahead: -16 facing left, else 32
    LDX EK
    LDA EFACE,X
    BNE ska_hr
    LDA #$F0
    RTS
ska_hr:
    LDA #32
    RTS

; ---- STUNNED: his sprite (on the ground StunL; bounced: BounceL rising, else FallL;
; else DieLL moving left, DieLR); landing the first time: bounced, blood (3); on the
; ground or held: the counter down, at 0 with hp left: attacking (held: dropped) ----
sk_stun:
    LDX EK
    LDA BFB
    BEQ sst_1
    LDA #SKS_STUN
    BNE sst_s
sst_1:
    LDA ECFL,X
    AND #SKF_BNC
    BEQ sst_nb
    LDA EVYH,X
    BPL sst_f
    LDA #SKS_BOUNCE
    BNE sst_s
sst_f:
    LDA #SKS_FALL
    BNE sst_s
sst_nb:
    LDA EVXH,X
    BPL sst_lr
    LDA #SKS_DIELL
    BNE sst_s
sst_lr:
    LDA #SKS_DIELR
sst_s:
    STA ESPR,X
    LDA BFB
    BEQ sst_c
    LDA ECFL,X
    AND #SKF_BNC
    BNE sst_c
    LDA ECFL,X
    ORA #SKF_BNC
    STA ECFL,X
    LDA #3                      ; blood (3) at x + 8, y + 8
    LDY #8
    JSR dm_blood
sst_c:
    LDA CVHELD
    ORA BFB
    BEQ sst_r
    LDA ECNT,X
    BEQ sst_up
    DEC ECNT,X
    RTS
sst_up:
    LDA EHP,X
    BEQ sst_r
    BMI sst_r
    LDA #SK_ATTACK
    STA ESTAT,X
    LDA CVHELD
    BEQ sst_r
    LDA #0
    STA HOLD
    STA CVHELD
sst_r:
    RTS

; ---- DEAD: the first time a murderer, rand(1,4) gold nuggets at (x + 8, y + 8) (yVel
; -1, xVel rand(1,3) - rand(1,3)), his cry; DieL; moving: stunned (a body thrown) ----
sk_dead:
    LDX EK
    LDA ECFL,X
    AND #SKF_DEAD
    BNE skd_d
    LDA ECFL,X
    ORA #SKF_DEAD
    STA ECFL,X
    LDA #KC_SHOPKEEPERS         ; (global.shopkeepers + 1: G3-9)
    JSR kc_inc
    JSR sk_murd
    LDA #4
    JSR en_rand
    CLC
    ADC #1
skd_n:
    PHA
    JSR s3_xc8                ; A = EXCL + 8
    STA TRMXL
    LDA EXCH
    ADC #0
    STA TRMXH
    JSR s3_y8                 ; A = EYCL + 8
    STA TRMYL
    LDA EYCH
    ADC #0
    STA TRMYH
    LDA #TK_NUGGET
    STA TRMK
    LDA #$FF
    STA TRMVY
    LDA #3
    JSR en_rand
    STA TRMVX
    LDA #3
    JSR en_rand
    STA MT2
    LDA TRMVX
    SEC
    SBC MT2
    STA TRMVX
    LDA #SH_TRMAKE
    JSR th_call
    BCS skd_m
    LDA #$80                    ; (made among the steps: its own from the next)
    STA ESTAT,X
skd_m:
    PLA
    SEC
    SBC #1
    BNE skd_n
    LDA #SN_CAVEMANDIE
    JSR sfx_req
    LDX EK
skd_d:
    LDA #SKS_DIEL
    STA ESPR,X
    LDA EVXL,X
    ORA EVXH,X
    ORA EVYL,X
    ORA EVYH,X
    BEQ skd_r
    LDA #SK_STUN
    STA ESTAT,X
skd_r:
    RTS

; ---- the gun dropped (slot X = EK): yVel rand(4,6), xVel rand(4,6) away (the shotgun
; itself: later; its numbers drawn) ----
sk_gun:
    LDA ECFL,X
    BPL skg_r
    AND #$FF-SKF_GUN
    STA ECFL,X
    LDA #3                      ; yVel rand(4,6), then xVel's (on the stack: im_make's
    JSR en_rand                 ;   inputs are SKT0 .. SKDL's bytes)
    PHA
    LDA #3
    JSR en_rand
    PHA
    JSR s3_xc8                ; oShotgun at (x + 8, y + 8)
    STA IMQXL
    LDA EXCH
    ADC #0
    STA IMQXH
    JSR s3_y8                 ; A = EYCL + 8
    STA IMQYL
    LDA EYCH
    ADC #0
    STA IMQYH
    LDA #13
    STA IMQK
    LDA #SH_IMMAKE
    JSR th_call
    BCC skg_s
    PLA                         ; (no slot free: none)
    PLA
    LDX EK
skg_r:
    RTS
skg_s:
    JSR s3_vl0                ; slot X's speeds' low bytes and xVel's high byte 0
    PLA                         ; xVel: rand(4,6), - with his xVel below 0
    CLC
    ADC #4
    STX SKT0
    LDX EK
    LDY EVXH,X
    LDX SKT0
    CPY #$80
    BCC skg_x
    JSR s3_neg                ; A = -A
skg_x:
    STA EVXH,X
    PLA
    CLC
    ADC #4
    STA EVYH,X
    LDA #1                      ; (a gun lies about: sk_bcol's pass)
    STA SKBUL
    LDX EK
    RTS

; ---- crushed (slot EK: in a solid, before the body's blood and gone): not stunned or
; dead and held: not crushed (carry set); else a murderer, and not stunned or dead: the
; gun dropped (carry clear) ----
sk_crush:
    LDX EK
    LDA ESTAT,X
    CMP #SK_STUN
    BCS skc_m
    LDA CVHELD
    BEQ skc_m
    SEC
    RTS
skc_m:
    JSR sk_murd
    LDA ESTAT,X
    CMP #SK_STUN
    BCS skc_r
    JSR sk_gun
skc_r:
    CLC
    RTS

; ---- a murder (sk_dead's first time, sk_crush): global.murderer; not angered before:
; the goods free (oItem line 63: cost 0, not for sale, once there is no shopkeeper or a
; murderer; the still bags made slots, as the first ATTACK's im_free does). X: EK ----
sk_murd:
    LDA SKCRIME
    ORA #$80
    STA SKCRIME
    LDA SKANG
    BNE skm_r
    LDA #SH_IMFREE
    JSR th_call
skm_r:
    LDX EK
    RTS

; ---- the player meets him (oShopkeeper's collision with oCharacter; slot EK): not
; idle, following, stunned or dead, hp left, the player neither dead nor stunned and
; within 8 of x + 8: a stomp (jumping or falling, above y + 5); else, not invincible:
; a solid over his head hurts the player, else he throws the player ----
sk_col:
    LDX EK
    LDA ESTAT,X
    BEQ skl_r
    CMP #SK_FOLLOW
    BEQ skl_r
    CMP #SK_STUN
    BCS skl_r
    LDA EHP,X
    BEQ skl_r
    BMI skl_r
    LDA DEAD
    ORA STUNNED
    BNE skl_r
    JSR sk_pdx8c
    LDA MT1
    BNE skl_r
    LDA MT0
    CMP #9
    BCS skl_r
    LDA PST                     ; jumping or falling, above y + 5: a stomp
    CMP #ST_JUMP
    BEQ skl_j
    CMP #ST_FALL
    BNE skl_h
skl_j:
    LDA EYL,X
    CLC
    ADC #5
    JSR s3_mty                ; MT = A and slot X's y's high byte
    LDA PYL
    CMP MT0
    LDA PYH
    SBC MT1
    BCC skl_st
skl_h:
    JMP skl_hurt
skl_r:
    RTS
skl_st:
    LDX #2                      ; the player: yVel = -6 - 0.2 yVel
    LDA #1
    LDY #5
    JSR vscale
    LDA #0
    SEC
    SBC MP0
    STA YVL
    LDA #$FA
    SBC MP1
    STA YVH
    LDA FALLT                   ; hp -= ceil(fallTimer / 16); fallTimer = 0
    CLC
    ADC #15
    ROR A
    LSR A
    LSR A
    LSR A
    JSR st_spk
    STA SKT0
    LDX EK
    LDA EHP,X
    SEC
    SBC SKT0
    STA EHP,X
    LDA #0
    STA FALLT
    LDA #SK_STUN                ; stunned for 5, yVel -6, image_speed 0.5
    STA ESTAT,X
    LDA #5
    STA ECNT,X
    LDA #$FA
    JSR sk_yset
    LDA ECFL,X
    AND #$FF-SKF_FAST
    STA ECFL,X
    JSR s3_x8                 ; the player left of x + 8: xVel + 1, else - 1
    STA MT1
    LDA PXL
    CMP MT0
    LDA PXH
    SBC MT1
    LDA #1
    LDY #10
    BCC skl_add
    LDA #$FF
    LDY #$F6
skl_add:
    STY SKT0
    CLC
    ADC EVXH,X
    STA EVXH,X
    LDA ECXS,X                  ; (its run: one more whole, if it is one)
    CMP #$80
    BEQ skl_snd
    CLC
    ADC SKT0
    STA ECXS,X
skl_snd:
    LDA #SN_HIT
    JMP sfx_req
skl_hurt:
    LDA INVINC
    BNE skl_r2
    JSR en_load                 ; a solid at (x + 8, y - 4): the player hurt
    LDA #8
    LDY #$FC
    JSR ept_solid
    BEQ skl_throw
    LDA #30
    STA BLINK
    STA INVINC
    LDX EK
    LDA PXL                     ; the player left of x: xVel -6, else 6
    CMP EXL,X
    LDA PXH
    SBC EXH,X
    LDA #0
    STA XVL
    LDA #6
    BCS skl_h2
    LDA #$FA
skl_h2:
    STA XVH
    JSR sk_pblood               ; a drop of blood at the player
    LDY #SX_ESHOP               ; a life off, if any left
    LDA #1
    JSR pl_off
    LDA #SN_HURT
    JMP sfx_req
skl_r2:
    RTS
skl_throw:
    LDX EK                      ; not throwing already: the throw
    LDA ESTAT,X
    CMP #SK_THROW
    BEQ skl_r2
    LDA #SK_THROW
    STA ESTAT,X
    LDA #0                      ; xVel 0
    JSR sk_xv
    LDA #SKS_THROW
    STA ESPR,X
    LDA EYL,X                   ; the player at his y, yVel -6
    STA PYL
    LDA EYH,X
    STA PYH
    LDA #0
    STA YVL
    STA XVL
    LDA #$FA
    STA YVH
    JSR sk_pdx8c                ; the player right of x + 8: facing right, the player at
    LDA MT2                     ;   x, xVel 6; else left, at x + 16, xVel -6
    BMI skl_tl
    LDA MT0
    ORA MT1
    BEQ skl_tl
    LDA #1
    STA EFACE,X
    LDA EXL,X
    STA PXL
    LDA EXH,X
    STA PXH
    LDA #6
    STA XVH
    BNE skl_ts
skl_tl:
    LDA #0
    STA EFACE,X
    LDA EXL,X
    CLC
    ADC #16
    STA PXL
    LDA EXH,X
    ADC #0
    STA PXH
    LDA #$FA
    STA XVH
skl_ts:
    LDA #1                      ; stunned, not bounced, wallHurt 1
    STA STUNNED
    STA WALLH
    LDA #0
    STA BOUNCED
    LDX HOLD                    ; what the player holds let go at his speeds (scrDropItem):
    BEQ skl_dr                  ;   xVel +-6, yVel -6; the idol 8 higher
    DEX
    STA HOLD
    LDA ETYP,X
    CMP #ET_BOMB                ; (an enemy's body: its exact speeds)
    BCC skl_db
    CMP #ET_IDOL
    BNE skl_di
    LDA EYL,X
    SEC
    SBC #8
    STA EYL,X
    BCS skl_di
    DEC EYH,X
skl_di:
    JSR s3_vl0                ; slot X's speeds' low bytes and xVel's high byte 0
    LDA XVH
    STA EVXH,X
    LDA #$FA
    JSR s3_vyst               ; slot X's yVel's high byte; its ground looked for again
skl_dr:
    LDX EK
    RTS
skl_db:
    LDA #$FA
    JSR sk_yset
    LDA #60
    LDY XVH
    BPL skl_dx
    LDA #$C4
skl_dx:
    JSR sk_xv
    LDX EK
    RTS

; ---- the whip meets him (oWhip, oWhipPre; slot EK): not whipped lately: yVel -2,
; xVel 1 away from the whip's x, whipped for 10, attacking ----
sk_whip:
    LDX EK
    LDA EAL0,X
    BNE skw2_r
    LDA #$FE
    JSR sk_yset
    LDY EWK                     ; the whip's x: x + WOFF (signed)
    LDA WOFF,Y
    LDY #0
    CMP #$80
    BCC skw2_p
    DEY
skw2_p:
    CLC
    ADC PXL
    STA MT0
    TYA
    ADC PXH
    STA MT1
    LDA EWK                     ; the machete: hp - 2 (at least -100), a drop of blood
    AND #4
    BEQ skw2_w
    LDA EHP,X
    BPL skw2_m
    CMP #$9C
    BCC skw2_b
skw2_m:
    DEC EHP,X
    DEC EHP,X
skw2_b:
    LDA MT0                     ; (kept over the particle's call)
    PHA
    LDA MT1
    PHA
    JSR s3_blood              ; one drop of blood
    PLA
    STA MT1
    PLA
    STA MT0
skw2_w:
    LDA MT0                     ; whip x < x: xVel 1, else -1
    CMP EXL,X
    LDA MT1
    SBC EXH,X
    LDA #10
    BCC skw2_x
    LDA #$F6
skw2_x:
    JSR sk_xv
    LDA #10
    STA EAL0,X
    LDA #SK_ATTACK
    STA ESTAT,X
    LDA #SN_HIT
    JMP sfx_req
skw2_r:
    RTS

; ---- hit by a stunned enemy flying or a thrown thing (slot X): not stunned or dead:
; blood (1) at x, y, hp - 1, yVel -6, attacking (X kept) ----
sk_hit:
    LDA ESTAT,X
    CMP #SK_STUN
    BCS skh_r
    LDA #1
    LDY #0
    JSR dm_bloodx
    DEC EHP,X
    LDA #$FA
    JSR sk_yset
    LDA #SK_ATTACK
    STA ESTAT,X
    TXA
    PHA
    LDA #SN_HIT
    JSR sfx_req
    PLA
    TAX
skh_r:
    RTS

; ---- the animation (slot EK, after the collisions): 0.5 a step (1 attacking); at the
; end of his sprite's frames, the throw's: attacking, standing; then his look ----
sk_anim:
    LDX EK
    LDA ECFL,X
    AND #SKF_FAST
    BEQ skn_h
    INC EANH,X
    JMP skn_w
skn_h:
    LDA EANL,X
    CLC
    ADC #128
    STA EANL,X
    BCC skn_w
    INC EANH,X
skn_w:
    LDY ESPR,X
    LDA EANH,X
    CMP SKNF,Y
    BCC sk_look
    SBC SKNF,Y                  ; (once, as GM: a one-frame sprite keeps the count over it)
    STA EANH,X
    CPY #SKS_THROW
    BNE sk_look
    LDA #SK_ATTACK
    STA ESTAT,X
    LDA #SKS_LEFT
    STA ESPR,X
; ---- his look (slot X): the sprite's frame floor(image_index) mod its frames, his
; facing's copy (SKNL on for the right) ----
sk_look:
    LDY ESPR,X
    LDA EANH,X
skk_m:
    CMP SKNF,Y
    BCC skk_f
    SBC SKNF,Y
    JMP skk_m
skk_f:
    CLC
    ADC SKFB,Y
    LDY EFACE,X
    BEQ skk_h
    CLC
    ADC #SKNL
skk_h:
    TAY
    LDA SKGLO,Y
    STA EN0GLO,X
    LDA ESPR,X                  ; (PW, PG by sprite and facing)
    LDY EFACE,X
    BEQ skk_s
    CLC
    ADC #SKNS
skk_s:
    TAY
    LDA SKSPW,Y
    STA EN0PW,X
    LDA SKSPG,Y
    STA EN0PG,X
    RTS

; ---- a drop of blood at the player (X kept) ----
sk_pblood:
    LDA #1
    JSR s3_dzb                ; A drops of blood
    LDA PXL
    STA DZSXL
    LDA PXH
    STA DZSXH
    LDA PYL
    STA DZSYL
    LDA PYH
    STA DZSYH
    JMP dmz_go

; ---- drawn (slot EK; the fixed bank's en_draw): at x / 2, the throw's frames (24 wide,
; origin 4; mirrored at x + 16) from x - 4 in both facings ----
sk_draw:
    LDX EK
    JSR s3_sx                 ; SX = slot X's x / 2
    LDA ESPR,X
    CMP #SKS_THROW
    BNE skdr_y
    LDA SXL
    SEC
    SBC #2
    STA SXL
    BCS skdr_y
    DEC SXH
skdr_y:
    LDA EYL,X
    STA SYL
    LDA EYH,X
    STA SYH
    LDA EN0GLO,X
    STA SGLO
    LDA EN0PW,X
    STA SPW
    LDA EN0PG,X
    STA SPG
    JSR spr_emit
    LDX EK                      ; his gun (not idle or following): facing left at x + 6,
    LDA ECFL,X                  ;   y + 10 (sShotgunLeft, origin 8, 4: from x - 2, y + 6),
    BPL skdr_r                  ;   right at x + 10 (from x + 2)
    LDA ESTAT,X
    BEQ skdr_r
    CMP #SK_FOLLOW
    BEQ skdr_r
    LDA EFACE,X
    BNE skdr_rt
    LDY #0
    LDA EXL,X
    SEC
    SBC #2
    STA SXL
    LDA EXH,X
    SBC #0
    JMP skdr_h
skdr_rt:
    LDY #3
    LDA EXL,X
    CLC
    ADC #2
    STA SXL
    LDA EXH,X
    ADC #0
skdr_h:
    LSR A
    STA SXH
    ROR SXL
    LDX EK
    LDA EYL,X
    CLC
    ADC #6
    STA SYL
    LDA EYH,X
    ADC #0
    STA SYH
    LDA GNH,Y
    STA SGLO
    LDA GNH+1,Y
    STA SPW
    LDA GNH+2,Y
    STA SPG
    JMP spr_emit
skdr_r:
    RTS

; ---- helpers (slot X = EK) ----
sk_xv:                          ; xVel = A tenths (signed), its run A
    STA ECXS,X
    STA SKT0
    CMP #0                      ; (the sign: the caller's flags may be another's)
    BPL skx_a
    JSR s3_neg                ; A = -A
skx_a:
    LDY #0
skx_d:
    CMP #10
    BCC skx_m
    SBC #10
    INY
    JMP skx_d
skx_m:
    STA SKT1
    TYA
    STA EVXH,X
    LDY SKT1
    LDA TENFR,Y
    STA EVXL,X
    LDA SKT0
    BPL skx_r
    LDA #0
    SEC
    SBC EVXL,X
    STA EVXL,X
    LDA #0
    SBC EVXH,X
    STA EVXH,X
skx_r:
    RTS

sk_yset:                        ; yVel = A (whole, signed); its units A * 320 (exact)
    STA EVYH,X
    STA SKT0
    LDA #0
    STA EVYL,X
    LDA #$FF
    STA ESTRT,X
    LDA SKT0                    ; A * 64: (A << 6) with the sign
    STA SKT1
    LDA #0
    BIT SKT0
    BPL sky_p
    LDA #$FF
sky_p:
    STA SKT2
    LDY #6
sky_s:
    ASL SKT1
    ROL SKT2
    DEY
    BNE sky_s
    LDA SKT1                    ; + A * 256
    STA ECYL,X
    LDA SKT2
    CLC
    ADC SKT0
    STA ECYH,X
    LDA ECFL,X                  ; exact units (bit 6); 8.8 by en_grav (bit 5 clear)
    AND #$DF
    ORA #64
    STA ECFL,X
    RTS

sk_face8:                       ; facing: px < x + 8 left, else right (the step: EXC)
    JSR s3_xc8m               ; A = EXCL + 8
    JMP skf_c
sk_face0:                       ; facing: px < x left, else right
    LDA EXCL
    STA MT0
    LDA EXCH
    STA MT1
skf_c:
    LDX EK
    LDA PXL
    CMP MT0
    LDA PXH
    SBC MT1
    LDA #0
    ROL A
    STA EFACE,X
    RTS

sk_pdx8:                        ; MT0/MT1 = |px - (x + 8)| (the step: EXC), MT2 its sign
    JSR s3_xc8m               ; A = EXCL + 8
    JMP skp_s
sk_pdx8c:                       ; (the collision phase: the slot's x)
    LDX EK
    JSR s3_x8                 ; MT0 = slot X's x + 8 (A: the high byte)
    STA MT1
skp_s:
    LDA PXL
    SEC
    SBC MT0
    STA MT0
    LDA PXH
    SBC MT1
    STA MT1
    STA MT2
    JSR abs_mt
    LDX EK
    RTS

sk_pdy8:                        ; MT0/MT1 = |py - (y + 8)| (the step: EYC)
    JSR s3_y8                 ; A = EYCL + 8
    STA MT0
    LDA EYCH
    ADC #0
    STA MT1
    LDA PYL
    SEC
    SBC MT0
    STA MT0
    LDA PYH
    SBC MT1
    STA MT1
    JSR abs_mt
    LDX EK
    RTS

; ---- distance_to_object(oPlayer1): his box (EBOXB + ESPR) and the player's, the gaps
; across and down (0 if they overlap), squared and added (SKDL/SKDH; $FFFF if a gap is
; 160 or more) ----
sk_dist:
    JSR ecl_pbox
sk_dist2:
    LDX EK
    LDY ETYP,X
    LDA EBOXB,Y
    CLC
    ADC ESPR,X
    TAY
    LDA EXCL                    ; his left, right
    CLC
    ADC EBX0,Y
    STA SKT0
    LDA EXCH
    ADC #0
    STA SKT1
    LDA EXCL
    CLC
    ADC EBX1,Y
    STA SKT2
    LDA EXCH
    ADC #0
    STA SKT3
    LDA CPLL                    ; the player's left - his right
    SEC
    SBC SKT2
    STA MT0
    LDA CPLH
    SBC SKT3
    STA MT1
    BPL skd_x
    LDA SKT0                    ; his left - the player's right
    SEC
    SBC CPRL
    STA MT0
    LDA SKT1
    SBC CPRH
    STA MT1
    BPL skd_x
    LDA #0
    STA MT0
    STA MT1
skd_x:
    LDA MT1
    BNE skd_far
    LDA MT0
    CMP #160
    BCS skd_far
    STA SKDL                    ; (the gap across, for now)
    LDA EYCL                    ; his top, bottom
    ADC EBY0,Y
    STA SKT0
    LDA EYCH
    ADC #0
    STA SKT1
    LDA EYCL
    CLC
    ADC EBY1,Y
    STA SKT2
    LDA EYCH
    ADC #0
    STA SKT3
    LDA CPTL
    SEC
    SBC SKT2
    STA MT0
    LDA CPTH
    SBC SKT3
    STA MT1
    BPL skd_y
    LDA SKT0
    SEC
    SBC CPBL
    STA MT0
    LDA SKT1
    SBC CPBH
    STA MT1
    BPL skd_y
    LDA #0
    STA MT0
    STA MT1
skd_y:
    LDA MT1
    BNE skd_far
    LDY MT0
    CPY #160
    BCS skd_far
    LDX SKDL
    LDA SQL,X
    ADC SQL,Y
    STA SKDL
    LDA SQH,X
    ADC SQH,Y
    STA SKDH
    LDX EK
    RTS
skd_far:
    LDA #$FF
    STA SKDL
    STA SKDH
    LDX EK
    RTS

; ---- the gun (ATTACK, after xVel +-3; slot EK): firing down; else within 32 of his
; y + 8, dist < 96, the player on the side he faces (left: px < x + 8; right: px > x + 8):
; a blast ----
sk_gunfire:
    LDX EK
    LDA ECFL,X
    BPL sgf_r                   ; (no gun)
    LDA EAL1,X
    BEQ sgf_c
    DEC EAL1,X
sgf_r:
    RTS
sgf_c:
    JSR sk_pdy8
    LDA MT1
    BNE sgf_r
    LDA MT0
    CMP #32
    BCS sgf_r
    LDA SKDH                    ; dist < 96: dist^2 < 9216 ($2400)
    CMP #$24
    BCS sgf_r
    JSR sk_pdx8                 ; MT2: px - (x + 8)'s sign
    LDA EFACE,X
    BNE sgf_rt
    LDA MT2
    BPL sgf_r
    LDA #0
    BEQ sk_fire
sgf_rt:
    LDA MT2
    BMI sgf_r
    LDA MT0
    ORA MT1
    BEQ sgf_r
    LDA #1

; ---- a blast (A: 0 left, 1 right; slot EK): the flash at (x, y + 9) (right: x + 16);
; six bullets from (x + 4, y + 8) (right: x + 12): xVel -rand(6,8) + xVel, at most -6
; (right: rand(6,8) + xVel, at least 6), yVel random(1) - random(1), safe; one made
; inside a solid is gone (its numbers drawn all the same). Then yVel - 1, xVel + 3 (right:
; - 3: 0 either way), the sound, firing 30 ----
sk_fire:
    STA SKT3
    LDA #1                      ; the flash (a particle: bank 4)
    STA DZSN
    LDA SKT3
    CLC
    ADC #DZ_BLASTL
    STA DZSK
    LDA SKT3
    BEQ skfi_f
    LDA #16
skfi_f:
    JSR s3_dzx                ; the particles' x = EXC + A
    LDA EYCL
    CLC
    ADC #9
    STA DZSYL
    LDA EYCH
    ADC #0
    STA DZSYH
    JSR dmz_go
    LDA #6
    STA SKT2
skfi_b:
    LDA #3                      ; xVel: rand(6,8) + 3 away from him (the cap never bites)
    JSR en_rand
    CLC
    ADC #9
    LDY SKT3
    BNE skfi_x
    JSR s3_neg                ; A = -A
skfi_x:
    STA SKT0
    LDA #1                      ; yVel: random(1) - random(1), from the stream's states
    JSR en_rand                 ;   (8.8: the difference's top byte)
    LDX EK
    LDA ERNL,X
    STA SKT1
    LDA ERNH,X
    PHA
    LDA #1
    JSR en_rand
    LDX EK
    LDA SKT1
    SEC
    SBC ERNL,X
    PLA
    SBC ERNH,X
    STA SKT1
    LDA #0
    SBC #0
    STA SKDL                    ; (yVel's whole: 0 or -1; SKDL free here)
    LDA SKT3                    ; inside a solid at (x + 4, y + 8) (right: x + 12): none
    ASL A
    ASL A
    ASL A
    ADC #4
    LDY #8
    JSR ept_solid
    BNE skfi_n
    JSR en_new
    BCS skfi_n
    LDA #ET_BULLET
    STA ETYP,X
    LDA SKT3                    ; the slot: its x - 4 (x or x + 8), y + 8
    ASL A
    ASL A
    ASL A
    CLC
    ADC EXCL
    STA EXL,X
    LDA EXCH
    ADC #0
    STA EXH,X
    JSR s3_y8                 ; A = EYCL + 8
    STA EYL,X
    LDA EYCH
    ADC #0
    STA EYH,X
    LDA SKT0
    STA EVXH,X
    JSR s3_bul                ; slot X a shot: its yVel, active
    JSR s3_blh                ; (made among the steps: its own from the next)
skfi_n:
    DEC SKT2
    BEQ skfi_e
    JMP skfi_b
skfi_e:
    LDX EK                      ; yVel - 1 (8.8 and the exact units; read back as tenths)
    DEC EVYH,X
    LDA #$FE
    STA ESTRT,X
    LDA ECYL,X
    SEC
    SBC #<320
    STA ECYL,X
    LDA ECYH,X
    SBC #>320
    STA ECYH,X
    LDA #0                      ; xVel 0
    JSR sk_xv
    LDA #30                     ; firing 30
    STA EAL1,X
    LDA #SN_SHOTGUN
    JMP sfx_req

; ---- the player's gun (bank 2's im_use: X the held slot): scrUseItem's Pistol and
; Shotgun branches (lines 216-275, 529-596). Firing 0 and not ducking (sDuckLeft,
; sCrawlLeft): facing left, the flash at (x - 9, y + 1) and the bullets from (x - 9, y - 2)
; (right: x + 8), xVel -rand(6,8) + xVel, at least as fast as -6 (right: rand(6,8) + xVel,
; at least 6), from the level stream; the shotgun's six with yVel random(1) - random(1),
; the pistol's one with yVel 0; not safe (they hit enemies: G2-2). Then, not hanging or
; climbing: yVel - 1, xVel + 3 (the pistol: 1; right: -); the sound; firing 40 (the
; pistol: 20) ----
pl_fire:
    LDA ETYP,X
    CMP #ET_BOW
    BNE plf_t
    JMP bow_use
plf_t:
    CMP #ET_TELE
    BNE plf_g
    JMP im_tele
plf_g:
    LDY #1
    CMP #ET_PISTOL
    BEQ plf_k
    LDY #6
    CMP #ET_GUN
    BEQ plf_k
plf_r:
    RTS
plf_k:
    STY SKT2                    ; the bullets (counted down)
    STY SKT3                    ; 6 the shotgun, 1 the pistol
    LDA PFIRE
    BNE plf_r
    LDA PSPR
    CMP #SP_DUCK
    BEQ plf_r
    CMP #SP_CRAWL
    BEQ plf_r
    LDA #1                      ; the flash (a particle: bank 4)
    STA DZSN
    LDA PFACE
    CLC
    ADC #DZ_BLASTL
    STA DZSK
    LDY #$FF
    LDA #$F7                    ; x - 9 (right: x + 8)
    LDX PFACE
    BEQ plf_fx
    LDY #0
    LDA #8
plf_fx:
    CLC
    ADC PXL
    STA DZSXL
    TYA
    ADC PXH
    STA DZSXH
    LDA PYL
    CLC
    ADC #1
    STA DZSYL
    LDA PYH
    ADC #0
    STA DZSYH
    JSR dmz_go
plf_b:
    LDA #3                      ; xVel: rand(6,8), away, + xVel (8.8: its fraction kept)
    JSR lr_rand
    CLC
    ADC #6
    LDY PFACE
    BNE plf_xr
    JSR s3_neg                ; A = -A
plf_xr:
    CLC
    ADC XVH
    STA SKT0
    LDA XVL
    STA SKDH
    LDA SKT0                    ; (the whole as 64 + it: small either way)
    CLC
    ADC #64
    LDY PFACE
    BNE plf_cr
    CMP #64-6                   ; left: xVel >= -6 -> -6
    BCC plf_y
    LDA #$FA
    BNE plf_cl
plf_cr:
    CMP #64+6                   ; right: xVel < 6 -> 6
    BCS plf_y
    LDA #6
plf_cl:
    STA SKT0
    LDA #0
    STA SKDH
plf_y:
    LDA #0                      ; yVel: the pistol's 0
    STA SKT1
    STA SKDL
    LDA SKT3
    CMP #6
    BNE plf_mk
    LDA #1                      ; the shotgun's: random(1) - random(1), the level stream's
    JSR lr_rand                 ;   states (8.8: the difference's top byte)
    LDA LRNL
    STA SKT1
    LDA LRNH
    PHA
    LDA #1
    JSR lr_rand
    LDA SKT1
    SEC
    SBC LRNL
    STA MT0                     ; (the low byte: the 8.8 rounded, not cut)
    PLA
    SBC LRNH
    STA SKT1
    LDA #0
    SBC #0
    STA SKDL
    ASL MT0
    BCC plf_mk
    INC SKT1
    BNE plf_mk
    INC SKDL
plf_mk:
    JSR en_new
    BCS plf_n
    LDA #ET_BULLET
    STA ETYP,X
    LDA PFACE                   ; the slot: the bullet's x - 4 (x - 13; right: x + 4), its y
    BNE plf_sr                  ;   (y - 2)
    LDA PXL
    SEC
    SBC #13
    STA EXL,X
    LDA PXH
    SBC #0
    STA EXH,X
    JMP plf_sy
plf_sr:
    LDA PXL
    CLC
    ADC #4
    STA EXL,X
    LDA PXH
    ADC #0
    STA EXH,X
plf_sy:
    LDA PYL
    SEC
    SBC #2
    JSR s3_pyh                ; slot X's y = A and the player's high byte
    LDA SKT0
    STA EVXH,X
    LDA SKDH
    STA EVXL,X
    JSR s3_bul                ; slot X a shot: its yVel, active
    STA EFACE,X                 ; (the player's: not safe)
    JSR s3_blh                ; (made among the steps: its own from the next)
plf_n:
    DEC SKT2
    BEQ plf_e
    JMP plf_b
plf_e:
    LDA PST                     ; not hanging or climbing: yVel - 1, xVel + 3 (the pistol:
    CMP #ST_HANG                ;   1; right: - )
    BEQ plf_s
    CMP #ST_CLIMB
    BEQ plf_s
    DEC YVH
    LDA #$FF                    ; (a new yVel run)
    STA PSTRT
    LDA #1
    LDY SKT3
    CPY #6
    BNE plf_ka
    LDA #3
plf_ka:
    LDY PFACE
    BEQ plf_xa
    JSR s3_neg                ; A = -A
plf_xa:
    CLC
    ADC XVH
    STA XVH
plf_s:
    LDA #20                     ; firing 40 (the pistol: 20)
    LDY SKT3
    CPY #6
    BNE plf_fs
    LDA #40
plf_fs:
    STA PFIRE
    LDA #SN_SHOTGUN
    JMP sfx_req

; ---- types 35 on (bank 1's step: entry 15): "HELP!", the shopkeeper's bullets ----
dm_t35:
    LDX EK
    LDA ETYP,X
    CMP #ET_HELP
    BNE d35_b
    JMP hl_step
d35_b:
    CMP #ET_BULLET
    BNE d35_r

; ---- a bullet's step (slot EK, its x, y in EXC, EYC): x + xVel, y + yVel (its y's
; fraction in EANL); made among the steps: from the next ----
sk_bstep:
    LDA ESTAT,X
    BPL skb_go
    LDA #0
    STA ESTAT,X
d35_r:
    RTS
skb_go:
    LDA EANH,X                  ; (x's fraction: the player's bullets; 0 for his)
    CLC
    ADC EVXL,X
    STA EANH,X
    LDA EXCL
    ADC EVXH,X
    STA EXCL
    LDA EVXH,X
    AND #$80
    BEQ skb_xp
    LDA #$FF
skb_xp:
    ADC EXCH
    STA EXCH
    LDA EANL,X
    CLC
    ADC EVYL,X
    STA EANL,X
    LDA EYCL
    ADC EVYH,X
    STA EYCL
    LDA EVYH,X
    AND #$80
    BEQ skb_yp
    LDA #$FF
skb_yp:
    ADC EYCH
    STA EYCH
    RTS

; ---- the bullets' collision events (bank 1's AREA_EXPL, after en_collide: the newest
; instances), each in turn (oBullet): the damsel, then the player, then a solid; gone
; at the first. SKBUL: any left ----
sk_bcol:
    LDA #0
    STA SKBUL
    JSR sk_sgs                  ; (the level's still shotguns first: older than the slots)
    LDX #0
skc_l:
    CPX NEN
    BCC skc_one
    RTS
skc_one:
    STX EK
    LDA ETYP,X
    CMP #ET_BULLET
    BEQ skc_bl
    CMP #ET_GUN                 ; a gun: the shopkeeper may take it back
    BNE skc_next
    STA SKBUL
    JSR skc_gun
    JMP skc_next
skc_bl:
    STA SKBUL
    LDA EACT,X
    BEQ skc_next
    JSR skc_box
    JSR skc_dm                  ; (carry set: gone)
    BCS skc_next
    JSR skc_en                  ; (the player's: an enemy)
    BCS skc_next
    JSR skc_pl
    BCS skc_next
    JSR skc_sol
skc_next:
    LDX EK
    INX
    JMP skc_l

skc_box:                        ; slot X's box: x + 2 .. x + 5, y + 2 .. y + 5 (+ 1 with a
    LDA EXL,X                   ;   fraction: the original's y is fractional)
    CLC
    ADC #2
    STA BB0L
    LDA EXH,X
    ADC #0
    STA BB0H
    LDA EANH,X
    CMP #1                      ; (carry set with an x fraction)
    LDA BB0L
    ADC #3
    STA BB1L
    LDA BB0H
    ADC #0
    STA BB1H
    LDA EYL,X
    CLC
    ADC #2
    STA BC0L
    LDA EYH,X
    ADC #0
    STA BC0H
    LDA EANL,X
    CMP #1                      ; (carry set with a fraction)
    LDA BC0L
    ADC #3
    STA BC1L
    LDA BC0H
    ADC #0
    STA BC1H
    RTS

skc_meet:                       ; the bullet's box (BB, BC) against CPL .. CPB: carry set
    LDA CPRL                    ;   if they meet (both inclusive)
    CMP BB0L
    LDA CPRH
    SBC BB0H
    BCC skm_no
    LDA BB1L
    CMP CPLL
    LDA BB1H
    SBC CPLH
    BCC skm_no
    LDA CPBL
    CMP BC0L
    LDA CPBH
    SBC BC0H
    BCC skm_no
    LDA BC1L
    CMP CPTL
    LDA BC1H
    SBC CPTH
skm_no:
    RTS

skc_dm:                         ; the damsel (each, by slot): not invincible: blood (1), no
    LDY #0                      ;   longer held, hp - 4, yVel -6, THROWN, counter 120, xVel
skd2_l:                         ;   the bullet's * 0.3, her cry; gone (carry set)
    CPY NEN
    BCS skd2_no
    LDA ETYP,Y
    CMP #ET_DAMSEL
    BNE skd2_n
    LDA EACT,Y
    BEQ skd2_n
    LDA EXL,Y                   ; her box: x + 2 .. x + 13, y .. y + 15 (it_box's)
    CLC
    ADC #2
    STA CPLL
    LDA EXH,Y
    ADC #0
    STA CPLH
    LDA EXL,Y
    CLC
    ADC #13
    STA CPRL
    LDA EXH,Y
    ADC #0
    STA CPRH
    LDA EYL,Y
    STA CPTL
    LDA EYH,Y
    STA CPTH
    LDA EYL,Y
    CLC
    ADC #15
    STA CPBL
    LDA EYH,Y
    ADC #0
    STA CPBH
    STY SKT0
    JSR skc_meet
    LDY SKT0
    BCS skd2_hit
skd2_n:
    INY
    JMP skd2_l
skd2_no:
    CLC
    RTS
skd2_hit:
    TYA
    TAX
    LDA ECFL,X
    AND #DF_INVINC
    BNE skd2_n0
    JSR dm_hitcore              ; (hp - 1 there; EK the bullet: xVel * 0.3)
    LDY #3
skd2_hp:
    LDA EHP,X
    CMP #$80
    BEQ skd2_s
    DEC EHP,X
    DEY
    BNE skd2_hp
skd2_s:
    LDA #SN_DAMSEL
    JSR sfx_req
    JMP skc_gone
skd2_n0:
    LDY SKT0                    ; (invincible: the next)
    JMP skd2_n

skc_pl:                         ; the player (not through the exit): life - 4 if any, xVel
    LDA PEXIT                   ;   the bullet's, yVel -4, a drop of blood, stunned for 20,
    BNE skp2_no                 ;   the hurt sound; gone (carry set)
    JSR ecl_pbox
    JSR skc_meet
    BCS skp2_hit
skp2_no:
    CLC
    RTS
skp2_hit:
    LDY #SX_ESHOP
    LDA #4
    JSR pl_off
    LDX EK
    LDA #0
    STA XVL
    STA YVL
    LDA EVXH,X
    STA XVH
    LDA #$FC
    STA YVH
    JSR sk_pblood
    LDA #1
    STA STUNNED
    LDA #20
    STA STUNT
    LDA #SN_HURT
    JSR sfx_req
    JMP skc_gone

skc_sol:                        ; a solid at a corner of its box: a smoke puff at (x, y),
    JSR en_load                 ;   the hit sound; gone
    JSR en_near                 ; (the push blocks near it, for ept_solid)
    LDA #2
    LDY #2
    JSR ept_solid
    BNE skc_hs
    LDA #5
    LDY #2
    JSR ept_solid
    BNE skc_hs
    LDA BC1L                    ; (the bottom: y + 5, or 6 with a fraction)
    SEC
    SBC EYCL
    STA SKT1
    LDA #2
    LDY SKT1
    JSR ept_solid
    BNE skc_hs
    LDA #5
    LDY SKT1
    JSR ept_solid
    BNE skc_hs
    RTS
skc_hs:
    LDX EK
    LDA #1
    STA DZSN
    LDA #DZ_SMOKE
    STA DZSK
    LDA EXL,X
    CLC
    ADC #4
    JSR s3_dzs                ; the particles' place: x A and slot X's, y slot X's
    JSR dmz_go
    LDA #SN_HIT
    JSR sfx_req
skc_gone:                       ; (skc_hs falls into it)
    LDX EK
    LDA #ET_NONE
    STA ETYP,X
    SEC
    RTS

; ---- oBullet's collision with oEnemy, not safe (the player's, EFACE 1): the first enemy
; by slot (the original's instance order), active, whose box meets the bullet's (a not
; ported one: 16 x 16, met but nothing done): queued for bank 1's bul_hits (BHQ: slot,
; xVel); its blood (1, at x + 8, y + 8; bloodLeft not kept: the particles are looks), the
; hit sound; the bullet gone (carry set) ----
skc_en:
    LDX EK
    LDA EFACE,X
    BEQ ske_no
    LDA BB0L                    ; the bullet's box as the player's (both inclusive)
    STA CPLL
    LDA BB0H
    STA CPLH
    LDA BB1L
    STA CPRL
    LDA BB1H
    STA CPRH
    LDA BC0L
    STA CPTL
    LDA BC0H
    STA CPTH
    LDA BC1L
    STA CPBL
    LDA BC1H
    STA CPBH
    LDX #0
ske_l:
    CPX NEN
    BCS ske_no
    LDY ETYP,X
    BEQ ske_n
    CPY #ET_OTHER
    BEQ ske_oth
    CPY #ET_BOMB                ; (enemies only)
    BCS ske_n
    LDA EACT,X
    BEQ ske_n
    LDA EBOXB,Y
    ADC ESPR,X
    TAY
    JMP ske_box
ske_oth:
    LDY #6
ske_box:
    JSR ecl_box                 ; (X, Y kept)
    BCS ske_hit
ske_n:
    INX
    JMP ske_l
ske_no:
    CLC
    RTS
ske_hit:
    LDA ETYP,X
    CMP #ET_OTHER
    BEQ ske_g
    LDY BHQN                    ; queued (16 at most)
    CPY #48
    BCS ske_b
    TXA
    STA BHQ,Y
    STX SKT0
    LDX EK
    LDA EVXL,X
    STA BHQ+1,Y
    LDA EVXH,X
    STA BHQ+2,Y
    LDX SKT0
    INY
    INY
    INY
    STY BHQN
ske_b:
    JSR s3_blood              ; its blood
ske_g:
    LDA #SN_HIT
    JSR sfx_req
    JMP skc_gone

IMQXL      = $4F0C            ; (src/items.asm's: im_make's place, kind; SKT0 .. SKDL's bytes)
IMQXH      = $4F0D
IMQYL      = $4F0E
IMQYH      = $4F0F
IMQK       = $4F10

IMI        = $4E2A            ; (src/items.asm's: an entry's number, im_conv's)

; ---- a still shotgun (a GOFF thing not moved: a shop's, the ash grave's) and an angry
; gunless shopkeeper (oShopkeeper's collision with oShotgun: every shotgun): his box
; (x .. x+15 by y .. y+15) meeting the gun's (x-6 .. x+6 by y-3 .. y+3: sShotgunRight's
; about its place) makes it his: the thing made a slot and gone. SGNONE set: none left ----
sk_sgs:
    LDA SGNONE
    BNE sgs_r
    LDY #0
sgs_k:
    CPY NEN
    BCS sgs_r
    LDA ETYP,Y
    CMP #ET_SHOP
    BNE sgs_kn
    LDA EHP,Y                   ; hp > 0, ATTACK, no gun
    BEQ sgs_kn
    BMI sgs_kn
    LDA ESTAT,Y
    CMP #SK_ATTACK
    BNE sgs_kn
    LDA ECFL,Y
    BMI sgs_kn
    STY SGK
    JSR sgs_walk
    LDY SGK
    LDA SGNONE                  ; (still shotguns left for him: this pass again next step)
    BNE sgs_kn
    LDA #1
    STA SKBUL
sgs_kn:
    INY
    JMP sgs_k
sgs_r:
    RTS
sgs_walk:
    LDA PTR2                    ; (PTR2 kept for the caller)
    PHA
    LDA PTR2+1
    PHA
    LDA #<GOFF
    STA PTR2
    LDA #>GOFF
    STA PTR2+1
    LDA #1                      ; (none seen yet)
    STA SGNONE
    LDA #0
    STA IMI
sgw_l:
    LDA IMI
    CMP GNOFF
    BCC sgw_go
    JMP sgw_d
sgw_go:
    LDY #0
    LDA (PTR2),Y
    CMP #GO_SHOTGUN
    BNE sgw_n0
    LDA #0
    STA SGNONE
    LDY #2                      ; D = 16 cx + dx - his x, in -6 .. 21
    LDA #4                      ;   (A: the offset's index)
    JSR sgw_pix
    LDX SGK
    SEC
    SBC EXL,X
    STA SKT0
    TYA
    SBC EXH,X
    TAY
    LDA SKT0
    CLC
    ADC #6
    BCC sgw_x1
    INY
sgw_x1:
    CPY #0
    BNE sgw_n0
    CMP #28
    BCS sgw_n0
    BCC sgw_yt
sgw_n0:
    JMP sgw_n
sgw_yt:
    LDY #3                      ; E = 16 cy + dy - his y, in -3 .. 18
    LDA #5
    JSR sgw_pix
    LDX SGK
    SEC
    SBC EYL,X
    STA SKT0
    TYA
    SBC EYH,X
    TAY
    LDA SKT0
    CLC
    ADC #3
    BCC sgw_y1
    INY
sgw_y1:
    CPY #0
    BNE sgw_n
    CMP #22
    BCS sgw_n
    LDA #SH_IMCVP               ; the thing made a slot (X; none free: not yet, the next
    JSR th_call                 ;   step again), then his: hasGun, the slot gone
    BCS sgw_d
    TXA
    PHA
    LDX SGK
    LDA ECFL,X
    ORA #SKF_GUN
    STA ECFL,X
    PLA
    TAX
    LDA #SH_IMGONE
    JSR th_call
    JMP sgw_d
sgw_n:
    LDA PTR2
    CLC
    ADC #6
    STA PTR2
    BCC sgw_c
    INC PTR2+1
sgw_c:
    INC IMI
    JMP sgw_l
sgw_d:
    PLA
    STA PTR2+1
    PLA
    STA PTR2
    RTS
sgw_pix:                        ; 16 (PTR2),Y + (PTR2),A (signed): A low, Y high
    PHA
    LDA (PTR2),Y
    STA SKT0
    LDA #0
    STA SKT1
    JSR s3_sk4                ; SKT0:1 x 4
    JSR s3_sk4                ; SKT0:1 x 4
    PLA
    TAY
    LDA (PTR2),Y
    LDY SKT1
    ORA #0
    BPL sgp_p
    DEY
sgp_p:
    CLC
    ADC SKT0
    BCC sgp_r
    INY
sgp_r:
    RTS

; ---- a gun (slot EK) and the shopkeeper (oShopkeeper's collision with oShotgun): hp
; left, attacking, no gun, his box (x .. x + 15 by y .. y + 15: sShopRunLeft's) meeting
; the gun's (x + 2 .. x + 14 by y + 1 .. y + 7): the gun gone (let go if held), his
; hasGun ----
skc_gun:
    LDY #0
skg_l:
    CPY NEN
    BCC skg_1
    RTS
skg_1:
    LDA ETYP,Y
    CMP #ET_SHOP
    BEQ skg_k
    INY
    JMP skg_l
skg_k:
    LDA EACT,Y                  ; awake, hp > 0, ATTACK, no gun
    BEQ skg_no
    LDA EHP,Y
    BEQ skg_no
    BMI skg_no
    LDA ESTAT,Y
    CMP #SK_ATTACK
    BNE skg_no
    LDA ECFL,Y
    BMI skg_no
    LDX EK
    LDA EXL,X                   ; dx = gun - him in -14 .. 13
    SEC
    SBC EXL,Y
    STA SKT0
    LDA EXH,X
    SBC EXH,Y
    BEQ skg_xp
    CMP #$FF
    BNE skg_no
    LDA SKT0
    CMP #$F2
    BCC skg_no
    BCS skg_y
skg_xp:
    LDA SKT0
    CMP #14
    BCS skg_no
skg_y:
    LDA EYL,X                   ; dy = gun - him in -7 .. 14
    SEC
    SBC EYL,Y
    STA SKT0
    LDA EYH,X
    SBC EYH,Y
    BEQ skg_yp
    CMP #$FF
    BNE skg_no
    LDA SKT0
    CMP #$F9
    BCC skg_no
    BCS skg_hit
skg_yp:
    LDA SKT0
    CMP #15
    BCS skg_no
skg_hit:
    LDA ECFL,Y
    ORA #SKF_GUN
    STA ECFL,Y
    LDA #SH_IMGONE              ; (let go if held)
    JMP th_call
skg_no:                         ; (not this one: the next shopkeeper)
    INY
    JMP skg_l

SKROOM     = EN0RL            ; his shop's room (column + row * 4; the start table, free
                              ;   after en_init)

; ---- oBomb's step's end (bank 1's bomb_step, slot EK the bomb, its x, y in EXC, EYC):
; armed (every bomb slot is), in the shop's room, distance_to_object(oShopkeeper) (the
; nearest) < 96: every awake one's scrShopkeeperAnger(2) ----
sk_bomb:
    JSR sk_shoproom
    BCS skb2_sr
skb2_x:
    LDX EK
    RTS
skb2_sr:
    LDA EYCL                    ; the bomb's room: its x, y (the slot keeps x - 4, y - 4)
    CLC
    ADC #4
    JSR s3_mt23               ; MT2 = A and EYC's high byte; A = EXCL
    ADC #4
    PHA
    LDA EXCH
    ADC #0
    TAY
    PLA
    JSR sk_roomof
    CMP SKT2
    BNE skb2_x
    LDA EXCL                    ; the bomb's box (sBombArmed: x + 1 .. x + 7, inclusive)
    CLC                         ;   as sk_dist's other box
    ADC #1
    STA CPLL
    LDA EXCH
    ADC #0
    STA CPLH
    LDA EXCL
    CLC
    ADC #7
    STA CPRL
    LDA EXCH
    ADC #0
    STA CPRH
    LDA EYCL
    CLC
    ADC #1
    STA CPTL
    LDA EYCH
    ADC #0
    STA CPTH
    LDA EYCL
    CLC
    ADC #7
    STA CPBL
    LDA EYCH
    ADC #0
    STA CPBH
    LDA EK                      ; sk_dist from each: his slot as EK, his x, y in EXC, EYC
    PHA                         ;   (kept here)
    LDA EXCL
    PHA
    LDA EXCH
    PHA
    LDA EYCL
    PHA
    LDA EYCH
    PHA
    LDY #0
skb2_l:
    CPY NEN
    BCS skb2_e                  ; (none near: carry set)
    LDA ETYP,Y
    CMP #ET_SHOP
    BNE skb2_n
    LDA EACT,Y
    BEQ skb2_n
    STY EK
    LDA EXL,Y
    STA EXCL
    LDA EXH,Y
    STA EXCH
    LDA EYL,Y
    STA EYCL
    LDA EYH,Y
    STA EYCH
    JSR sk_dist2
    LDA SKDH                    ; dist < 96: dist^2 < $2400
    CMP #$24
    BCC skb2_e
    LDY EK
skb2_n:
    INY
    BNE skb2_l
skb2_e:
    PLA                         ; (the carry kept)
    STA EYCH
    PLA
    STA EYCL
    PLA
    STA EXCH
    PLA
    STA EXCL
    PLA
    STA EK
    BCS skb2_r
    LDX #2                      ; TERRORIST! (a murderer: his crimes)
    JMP sk_angers
skb2_r:
    LDX EK
    RTS

; ---- the player in his room (scrGetRoomX, scrGetRoomY of both): Z set ----
sk_hs:                          ; carry set: something for sale held (bank 4's kz_hsale)
    JMP kz_hsale                ; (bank 3's own, O9)
sk_sameroom:
    JSR s3_colx               ; in the player's column of cells? (Z)
    BNE sksr_r
    JSR s3_rowy               ; in the player's row of cells? (Z)
sksr_r:
    RTS

; ---- FOLLOW (oShopkeeper line 291): image_speed 0.5; turned at a wall; turnTimer down,
; else at the player's height on the ground and over 16 off: facing the player,
; turnTimer 10; xVel dist / 16 * 1.5 the way he faces, at most 3; dist < 12 or the
; player above him: 0; the player not holding goods for sale: IDLE ----
SQN0       = $4F14            ; (sk_sqrt's: the radicand, the remainder; TRM*'s bytes)
SQN1       = $4F15
SQN2       = $4F16
SQN3       = $4F17
SQR0       = $4F18
SQR1       = $4F19
SQR2       = $4F1A
SQT2       = $4F1B            ; (T's top byte; TRQXL's byte)
sk_follow:
    JSR s3_slow               ; slot EK not fast; its wall turn
    LDA SKTURN,X
    BEQ skfo_t
    DEC SKTURN,X
    JMP skfo_v
skfo_t:
    JSR sk_pdy8                 ; |py - (y + 8)| < 8, on the ground, dist > 16
    LDA MT1
    BNE skfo_v
    LDA MT0
    CMP #8
    BCS skfo_v
    LDA BFB
    BEQ skfo_v
    LDA SKDH
    CMP #2
    BCS skfo_f
    CMP #1
    BNE skfo_v
    LDA SKDL
    BEQ skfo_v
skfo_f:
    JSR sk_face0                ; px < x: left, else right
    LDA #10
    STA SKTURN,X
skfo_v:
    LDA SKDH                    ; dist >= 32 (dist^2 >= 1024): 3
    CMP #4
    BCC skfo_s
    LDX EK
    LDA EFACE,X
    BNE skfo_3r
    LDA #$E2
    BNE skfo_3
skfo_3r:
    LDA #30
skfo_3:
    JSR sk_xv
    JMP skfo_z
skfo_s:
    JSR sk_sqrt                 ; (bank 3's own, O9)
    LDA SKT0                    ; a whole one, 12 .. 31: its speed after the friction
    BNE skfo_c                  ;   from the table (the original's doubles)
    LDA SKT1
    SEC
    SBC #12
    BCC skfo_c
    TAY
    LDA SKFVL,Y
    STA SKT2
    LDA SKFVH,Y
    STA SKT3
    LDX EK
    LDA #$81                    ; (cv_fric: none this step)
    BNE skfo_st
skfo_c:
    JSR s3_sk2                ; else * 3 / 32
    LDA SKT2
    CLC
    ADC SKT0
    STA SKT2
    LDA SKT3
    ADC SKT1
    LDY #5
skfo_sh:
    LSR A
    ROR SKT2
    DEY
    BNE skfo_sh
    STA SKT3
    LDX EK
    LDA #$80                    ; (not tenths: cv_fric's plain 0.1)
skfo_st:
    STA ECXS,X
    LDA EFACE,X
    BNE skfo_pr
    LDA #0
    SEC
    SBC SKT2
    STA EVXL,X
    LDA #0
    SBC SKT3
    STA EVXH,X
    JMP skfo_z
skfo_pr:
    LDA SKT2
    STA EVXL,X
    LDA SKT3
    STA EVXH,X
skfo_z:
    LDX EK
    LDA SKDH                    ; dist < 12 (dist^2 < 144), or the player above (py < y): 0
    BNE skfo_y
    LDA SKDL
    CMP #144
    BCC skfo_0
skfo_y:
    LDA PYL
    CMP EYCL
    LDA PYH
    SBC EYCH
    BCS skfo_h
skfo_0:
    LDA #0
    JSR sk_xv
skfo_h:
    JSR sk_hs                   ; goods (or the damsel) for sale held, or IDLE
    BCS skfo_r
    LDX EK
    LDA #SK_IDLE
    STA ESTAT,X
skfo_r:
    LDX EK
    RTS



M_WELCOME  = 0                ; (the messages' numbers: tools/stbuild.py MESSAGES)
M_BUY      = 1

; ==========================================================================
; The shop's selling (bank 4 until O9, 2026-12-04): the pay key.
; ==========================================================================
SKROOM     = EN0RL            ; (the shopkeeper's shop room: src/shopkeeper.asm)
SKT3       = $4F0F            ; (the goods' number 0-3: as src/shopkeeper.asm's)
lv_rcx:                         ; (A, Y: x) its room column: x < 176: 0, else (x - 16) / 160,
    JSR s3_m16                ; at most 3 (scrGetRoomX)
    BCC lvrx_0
    TAY
    LDX #0
lvrx_l:
    LDA MT0
    CMP #160
    TYA
    SBC #0
    BCC lvrx_r
    JSR s3_m160               ; MT0:Y less 160, X the next; the third? (C)
    BCC lvrx_l
lvrx_r:
    TXA
    RTS
lvrx_0:
    LDA #0
    RTS
lv_rcy:                         ; (A, Y: y) its room row: y < 144: 0, else (y - 16) / 128,
    JSR s3_m16                ; at most 4 (scrGetRoomY)
    BCC lvrx_0
    JSR s3_x4                 ; MT1 = the high byte of A:MT0 x 2; 4 or more? (C)
    BCC lvry_r
    LDA #4
lvry_r:
    RTS

; ---- the pay key (oPlayer1 line 1632; bank 2's im_use, entry 66: carry set, the goods
; used up, for im_use to take away): not dead or stunned, in the
; shop's room, a shopkeeper about, holding goods for sale: their cost (BCD: the base, +
; a tenth of it for each level past 2) over the money: let go; else paid, and
; scrStealItem: a bomb bag 3 bombs, a box 12, a rope pile 3 ropes (gone); the shotgun
; no longer for sale (still held) ----
SKC0       = $4F0C            ; (the cost, BCD: SKT0 .. SKT2's bytes)
SKC1       = $4F0D
SKC2       = $4F0E
sk_pay:
    LDA DEAD
    ORA STUNNED
    BNE skpy_r
    LDX HOLD
    BEQ skpy_kz
    LDA EFACE-1,X
    BMI skpy_gd
skpy_kz:
    JMP kz_pay                  ; (no goods held: the kissing parlour's)
skpy_gd:
    LDY #0                      ; the shopkeeper: his room the shop's
skpy_k:
    CPY NEN
    BCS skpy_r
    LDA ETYP,Y
    CMP #ET_SHOP
    BEQ skpy_g
    INY
    JMP skpy_k
skpy_r:
    CLC
    RTS
skpy_g:
    STY SKT3
    LDA PXL                     ; the player's room
    LDY PXH
    JSR lv_rcx
    STA MT2
    LDA PYL
    LDY PYH
    JSR lv_rcy
    ASL A
    ASL A
    ORA MT2
    LDY SKT3
    CMP SKROOM,Y
    BNE skpy_r
    JSR sk_gnum                 ; its cost: by its goods number (none: nothing, critique L6)
    BMI skpy_r
    BPL skpy_c
sk_gnum:                        ; the held goods' number in Y (SKGN by type 31-55, from
    JSR s3_hbag
                              ; tools/stbuild.py GOODS: 0 bag, 1 pile, 2 box, 3 shotgun, 4-19 G1's
                              ;   kinds); $FF none (N set)
    BCS skgn_n
    TAY
    LDA SKGN,Y
    TAY
    RTS
skgn_n:
    LDY #$FF
    RTS
skpy_c:
    STY SKT3                    ; (its number)
    JSR sk_cost
    JSR s3_pay                ; money - cost (BCD): short of it, let go
    BCS skpy_pay
    LDX #M_POOR                 ; YOU HAVEN'T GOT ENOUGH MONEY!: let go
    JSR msg_show
    LDA #0
    STA HOLD
    CLC
    RTS
skpy_pay:
    JSR s3_mon                ; the money = MT0, MT1, A
    LDY #SX_BOUGHT
    JSR st_inc
    JSR sk_stealit              ; (a purchase: its message 80 steps)
    PHP
    LDA #80
    STA MSGT
    PLP
    RTS
sk_cost:                        ; goods SKT3's cost (BCD, SKC0..2): the base, + its tenth
    LDY SKT3                    ;   for each level past 2 (the level itself: currLevel; G2's
    LDA #0                      ;   dice prize has no rise); the base's low byte is 0
    STA SKC0
    LDA SKCB1,Y
    STA SKC1
    LDA SKCB2,Y
    STA SKC2
    LDA GLV
    SEC
    SBC #2
    BEQ skco_r
    BCC skco_r
    TAX
    SED
skco_l:
    LDY SKT3
    CLC
    LDA SKC0
    ADC SKCI0,Y
    STA SKC0
    LDA SKC1
    ADC SKCI1,Y
    JSR s3_skc                ; the cost's carry on
    BNE skco_l
    CLD
skco_r:
    RTS
sk_stealit:                     ; (pay, theft: the held goods)
; ---- scrStealItem (dm_call 105) for the held slot by its type (SKACT, SKMSG, SKFM:
; tools/stbuild.py): carry set: used up (bank 2 takes it away); clear: still held (a
; weapon, no longer for sale) or nothing (a weapon at cost 0; the damsel, HELP, a bullet).
; The swap's item is made last: IMQ shares bytes with SKT0-SKT3 ----
sk_got:
    JSR s3_hbag               ; the held thing a shop's? (C clear)
    BCS skgt_no
    TAY
    LDA SKACT,Y
    BEQ skgt_no
    STA SKGA
    CMP #4                      ; a weapon at cost 0: nothing at all (scrStealItem's branches
    BNE skgt_go                 ;   need cost > 0)
    LDA EFACE,X
    BMI skgt_go
skgt_no:
    CLC
    RTS
skgt_go:
    STY SKGY
    LDA SKMSG,Y                 ; YOU GOT ..., the sound
    TAX
    JSR msg_show
    LDA #SN_PICKUP
    JSR sfx_req
    LDA #DZ_GOT                 ; (its sign over him: bank 4)
    JSR area2
    LDY SKGY
    LDA SKGA
    CMP #4
    BNE skgt_1
    LDX HOLD                    ; a weapon: its cost 0, still held
    DEX
    LDA EFACE,X
    AND #$7F
    STA EFACE,X
    CLC
    RTS
skgt_1:
    CMP #2
    BEQ skgt_rp
    BCS skgt_2
    LDA #3                      ; a bag: 3 bombs (binary; capped at the step's start)
skgt_b:
    CLC
    ADC BOMBS
    STA BOMBS
    SEC
    RTS
skgt_rp:
    LDA ROPES                   ; a pile: 3 ropes
    CLC
    ADC #3
    STA ROPES
    SEC
    RTS
skgt_2:
    CMP #3
    BNE skgt_3
    LDA #12                     ; a box: 12 bombs
    BNE skgt_b
skgt_3:
    CMP #5
    BNE skgt_4
    LDA EQF                     ; EQF's flag
    ORA SKFM,Y
    STA EQF
    BNE skgt_br
skgt_4:
    CMP #6
    BNE skgt_5
    LDA EQF2                    ; EQF2's flag
    ORA SKFM,Y
    STA EQF2
skgt_br:
    LDA #108                    ; (the spectacles, the eye: what is in the bricks shown)
    JSR b0_call
    SEC
    RTS
skgt_5:
    CMP #7                      ; the cape: had a jetpack, it's made at the player
    BNE skgt_6
    LDA EQF
    ORA #$20
    STA EQF
    AND #$40
    BEQ skgt_d
    LDA #15                     ; (kind 15: the jetpack)
    BNE skgt_sw
skgt_6:
    LDA EQF                     ; the jetpack: had a cape, it's made at the player
    ORA #$40
    STA EQF
    AND #$20
    BEQ skgt_d
    LDA #16                     ; (kind 16: the cape; the worn cape's G5)
skgt_sw:
    STA IMQK                    ; (IMQ: SKT0-SKT3's bytes, read no more)
    LDA PXL
    STA IMQXL
    LDA PXH
    STA IMQXH
    LDA PYL
    STA IMQYL
    LDA PYH
    STA IMQYH
    LDA #SH_IMMAKE
    JSR th_call
    BCS skgt_d                  ; (no slot free: the worn one's bit kept, nothing lost)
    LDA #0                      ; yVel -1, cost 0
    STA EVYL,X
    LDA #$FF
    STA EVYH,X
    STA ESTRT,X
    LDA #$BF                    ; made: the worn one's bit cleared (the cape: the jetpack's)
    LDY SKGA
    CPY #7
    BEQ skgt_c
    LDA #$DF                    ;   (the jetpack: the cape's)
skgt_c:
    AND EQF
    STA EQF
skgt_d:
    SEC
    RTS
; (the goods' costs, SKCB1/SKCB2 and SKCI0/SKCI1, and SKGN: tools/stbuild.py GOODS)
SKGA       = $4F11            ; (sk_got's action, its type's index; IMBDL, IMBDH: not in
SKGY       = $4F12            ;   use while sk_got runs)

; ==========================================================================
; Theft and anger (step 3b).
; ==========================================================================
SK_ATTACK  = 2
SKF_DEAD   = 2

; ---- scrShopkeeperAnger (X: why, 0 a thief, 1 a vandal, 2 a terrorist, 4 only I): the
; awake shopkeeper nearest to slot Y (the caller; their squares, each side under 160; else
; the first), if not dead and not angered: ATTACK, thiefLevel + 2 (+ 3 a thief already) ----
sk_anger:
    STX SKWHY
    STY MT2
    LDA #$FF
    STA SKDH                    ; (the nearest so far: SKDL, SKDH, its slot MT3)
    STA SKDL
    STA MT3
    LDX #0
skan_l:
    CPX NEN
    BCS skan_e
    LDA ETYP,X
    CMP #ET_SHOP
    BNE skan_n
    LDA EACT,X
    BEQ skan_n
    LDY MT2
    LDA EXL,Y
    SEC
    SBC EXL,X
    STA MT0
    LDA EXH,Y
    SBC EXH,X
    JSR skan_abs
    BCS skan_f
    STA MT1
    LDA EYL,Y
    SEC
    SBC EYL,X
    STA MT0
    LDA EYH,Y
    SBC EYH,X
    JSR skan_abs
    BCS skan_f
    TAY
    LDA SQL,Y
    STA MT0
    LDA SQH,Y
    LDY MT1
    PHA
    LDA MT0
    ADC SQL,Y
    STA MT0
    PLA
    ADC SQH,Y
    STA MT1
    LDA MT0
    CMP SKDL
    LDA MT1
    SBC SKDH
    BCS skan_n
    LDA MT0
    STA SKDL
    LDA MT1
    STA SKDH
    BCC skan_k
skan_f:                         ; (far: the first, till one is near)
    LDA MT3
    BPL skan_n
skan_k:
    STX MT3
skan_n:
    INX
    BNE skan_l
skan_e:
    LDY MT3
    BPL sk_anger1
skan_r:
    RTS
skan_abs:                       ; |A, MT0|: A, carry set if 160 or more
    BPL skan_a
    LDA MT0
    JSR s3_neg                ; A = -A
    BCS skan_a2                 ; (-256: far)
    PHA
    CMP #160
    PLA
    RTS
skan_a:
    BNE skan_a2
    LDA MT0
    CMP #160
    RTS
skan_a2:
    SEC
    RTS

sk_anger1:                      ; slot Y: not dead, not angered
    LDA ECFL,Y
    AND #SKF_DEAD
    ORA SKANGK,Y
    BNE skan_r
    LDA #SK_ATTACK
    STA ESTAT,Y
    LDA SKCRIME
    AND #$7F
    CLC
    ADC #2
    CMP #3
    BCC skan_t
    ADC #0                      ; (a thief already: + 3; carry set here)
    BPL skan_t                  ; (127 at most: bit 7 is the murderer's; the original's
    LDA #127                    ;   runs on, + 3 a step for one out of view)
skan_t:
    STA MT2
    LDA SKCRIME
    AND #$80
    ORA MT2
    STA SKCRIME
    LDX SKWHY                   ; (a murderer: his crimes)
    JMP msg_anger

; ---- with oShopkeeper: scrShopkeeperAnger (entry 69, X: why): each awake one's. X: EK ----
sk_angers:
    STX SKWHY
    LDY #0
skas_l:
    CPY NEN
    BCS skas_r
    LDA ETYP,Y
    CMP #ET_SHOP
    BNE skas_n
    LDA EACT,Y
    BEQ skas_n
    TYA
    PHA
    JSR sk_anger1
    PLA
    TAY
skas_n:
    INY
    BNE skas_l
skas_r:
    LDX EK
    RTS

; ---- the shop's room: SKT2 (the first shopkeeper's), carry set if there is one ----
sk_shoproom:
    LDY #0
sksr_l:
    CPY NEN
    BCS sksr_n
    LDA ETYP,Y
    CMP #ET_SHOP
    BNE sksr_i
    LDA SKROOM,Y                ; (the exit's: none)
    BPL sksr_k
sksr_i:
    INY
    BNE sksr_l
sksr_k:
    STA SKT2
    SEC
    RTS
sksr_n:
    CLC
    RTS

; ---- the room of (A, Y: x; MT2, MT3: y): A (column + row * 4) ----
sk_roomof:
    JSR lv_rcx
    PHA
    LDA MT2
    LDY MT3
    JSR lv_rcy
    ASL A
    ASL A
    STA MT2
    PLA
    ORA MT2
    RTS

; ---- oPlayer1 line 816 (bank 2's im_use, first): holding goods for sale, the player's
; room not the shop's: scrStealItem, and the shopkeeper's anger (a thief). Carry set:
; the goods used up (im_use takes them away) ----
sk_theft:
    JSR kz_hsale                ; (goods or her for sale)
    BCC skth_n
    JSR sk_shoproom
    BCC skth_n
    JSR s3_prm                ; the player's room; SKT2's? (Z)
    BEQ skth_n
    LDX HOLD                    ; scrStealItem, then the anger (its message last)
    DEX
    TXA
    PHA
    LDA ETYP,X
    CMP #ET_DAMSEL
    BNE skth_g
    JSR kz_love                 ; (her: YOU MUST BE IN LOVE!)
    JMP skth_a
skth_g:
    LDY #SX_STOLEN
    JSR st_inc
    JSR sk_stealit
skth_a:
    PLA                         ; (the held thing's slot: the caller's place; carry kept)
    TAY
    PHP
    LDX #0                      ; (COME BACK HERE, THIEF!)
    JSR sk_anger
    PLP
    RTS
skth_n:
    CLC
    RTS

; ---- oItem line 63 (bank 1's hv_step, goods for sale, in view; slot EK, its x, y in
; EXC, EYC): the shop not dealing (no shopkeeper, a thief, a murderer; angered): free;
; else out of the shop's room (its x, y: the slot + 8, + its origin's y): the anger (a
; thief), free ----
SKGOY:                          ; the goods' origin y by type, 31-55: a bag, a pile, a box,
    .byte 6,5,8,8,8,0,4,6,8,8,12,8,6,4,4,8,6,6,6,6,8,6,6,6,8 ;   (34-37 as ITOY), G1's kinds (38-55)
sk_goods:
    LDA SKANG
    ORA SKCRIME
    BNE skgo_f
    JSR sk_shoproom
    BCC skgo_f
    LDX EK                      ; (its origin's y: SKGOY, the shotgun's 4 and the damsel's 8
    LDA ETYP,X                  ;   at 37 and 34)
    SBC #ET_BBAG
    TAY
    LDA SKGOY,Y
    CLC
    ADC EYCL
    JSR s3_mt23               ; MT2 = A and EYC's high byte; A = EXCL
    ADC #8
    PHA
    LDA EXCH
    ADC #0
    TAY
    PLA
    JSR sk_roomof
    CMP SKT2
    BEQ skgo_r
    JSR s3_ang                ; (stolen: COME BACK HERE, THIEF!)
    LDY #SX_STOLEN              ; (each thing taken counts once: GAME.md "The extended stats")
    JSR st_inc
skgo_f:
    LDX EK
    LDA EFACE,X
    AND #$7F
    STA EFACE,X
    LDA ETYP,X                  ; (the damsel: cost 0, KZF_SALE)
    CMP #ET_DAMSEL
    BNE skgo_r
    LDA ECFL,X
    AND #$FF-KZF_SALE
    STA ECFL,X
skgo_r:
    LDX EK
    RTS

; ==========================================================================
; The kissing parlour (step 5a; the original's "Kissing" shop): oPlayer1 lines 1632-1730
; (the pay key), oDamsel's KISS (image_index 7: a heart and sndKiss; the animation's
; end: SLAVE, bank 3), oItem's step for her while for sale (sk_goods), oHeart (a
; particle, DZ_HEART). Her for sale: ECFL bit 5 (KZF_SALE: the original's cost > 0 and
; forSale), set at her create in the shop (bank 3's dm_init). A kiss costs
; getKissValue() = 10000 + 5000 * (level - 2) = 5000 * level; she costs three.
; ==========================================================================
KZ_SLAVE   = 5
KZ_KISS    = 6
KZ_DSKISS  = 12               ; (her kiss's sprite: bank 3's DS_KISS)
KZF_SALE   = 32
KZD        = $4F10            ; (her slot; the giant spider's GSCB, never at once)

; ---- each step, drawn last: a run of goods still on the shelf as one sprite, all at one
; height (the original's differ by 4 lines at most); once one has left it, each slot for
; sale (EFACE bit 7, bit 6 the prize); in a parlour her (KZF_SALE) ----
spk_draw:
    LDA SKANG                   ; (the shop doesn't deal: no more)
    ORA SKCRIME
    BEQ spd_go
    LDA #0
    STA SPKN
    RTS
spd_go:
    LDX SPKC
    INX
    CPX #10
    BCC spd_f
    LDX #0
spd_f:
    STX SPKC
    LDA #SPC0                   ; the picture: 0-5, 6-7, 8-9
    CPX #6
    BCC spd_g
    LDA #SPC0+7
    CPX #8
    BCC spd_g
    LDA #SPC0+14
spd_g:
    STA SGLO
    LDA #SPPG
    STA SPG
    LDA SPKN
    BPL spd_go2
    JMP spd_her
spd_go2:
    LDA SPKQ
    BEQ spd_q
    JSR spk_list
spd_q:
    LDA SPKM
    BEQ spd_s
    STA SKT1
    LDX SPKX                    ; SKT2: the cell
spd_r:
    LSR SKT1
    BCS spd_b
    BEQ spd_s                   ; (Z the shift's: none left)
    INX
    BNE spd_r
spd_b:
    STX SKT2
    LDY #0                      ; a run: Y its count
spd_c:
    INX
    INY
    LSR SKT1
    BCS spd_c
    INX
    STX SKT3
    LDA SPPW,Y
    STA SPW
    LDA SPKYL
    STA SYL
    LDA SPKYH
    STA SYH
    LDY #0                      ; x / 2: 8 cell + 2
    LDA SKT2
    CMP #32
    BCC spd_x
    INY
spd_x:
    STY SXH
    ASL A
    ASL A
    ASL A
    ORA #2
    STA SXL
    JSR spr_emit
    LDX SKT3
    LDA SKT1
    BNE spd_r
spd_s:
    LDA SPKS
    BNE spd_sl
    RTS
spd_sl:
    STA SKT1                    ; (so many at most: the newest slots are the last ones,
    LDX NEN                     ;   and the look ends with the last one found)
    LDA #0                      ; (none found: no more, till one is picked up)
    STA SPKS
spd_t:
    DEX
    BMI spd_r0
    LDA EFACE,X
    CMP #$40
    BCC spd_t
    LDA ETYP,X
    SBC #ET_BBAG                ; (carry set)
    BCC spd_t
    CMP #25
    BCS spd_t
    TAY
    INC SPKS
    LDA SKGOY,Y                 ; (its origin's y)
    STX SKT2
    JSR spk_one
    LDX SKT2
    DEC SKT1
    BNE spd_t
spd_r0:
    RTS

spd_her:                        ; a parlour: her slot (SPKS), found again if it isn't
    LDX SPKS
    LDA ETYP,X
    CMP #ET_DAMSEL
    BNE spd_hf
    LDA ECFL,X
    AND #KZF_SALE
    BNE spd_h1
spd_hf:
    JSR kz_dfind
    BCC spd_r0                  ; (none: not marked yet at the first step, bought, gone)
    STX SPKS
spd_h1:
    LDA #8

; slot X's (active): A its origin's y ----
spk_one:
    LDY EACT,X
    BEQ spd_r0
    CLC
    ADC EYL,X
    STA SYL
    LDA EYH,X
    ADC #0
    STA SYH
    LDA SYL
    SEC
    SBC #16
    STA SYL
    BCS spo_1
    DEC SYH
spo_1:
    LDA EXL,X                   ; x + 8 - 4
    CLC
    ADC #4
    STA SXL
    LDA EXH,X
    ADC #0
    LSR A
    STA SXH
    ROR SXL
    LDA SPPW+1
    STA SPW
    JMP spr_emit

; ---- the goods still on the shelf (SPKM), and slots to look at once one has left it ----
spk_list:
    LDA #0
    STA SPKQ
    STA SPKM
    LDX SPKN
spl_l:
    DEX
    LDA SPKPL,X
    STA PTR2
    LDA SPKPH,X
    STA PTR2+1
    LDY #0
    LDA (PTR2),Y                ; (gone, or moved: a slot)
    BEQ spl_m
    BMI spl_m
    LDY #2
    LDA (PTR2),Y
    SEC
    SBC SPKX
    AND #7
    TAY
    LDA SPBIT,Y
    ORA SPKM
    STA SPKM
    BNE spl_n
spl_m:
    INC SPKS
spl_n:
    TXA
    BNE spl_l
    RTS
SPBIT:
    .byte 1,2,4,8,0,0,0,0

; ---- a level's start: the shop's type (its sign) kept, then its art and the goods'
; sparkle to MARIA's RAM (bank 2's shop_art, src/items.asm) ----
kz_art:
    JSR cp_find                 ; (the exit's cell: every level's)
    JSR msh_sign
    STY SKSTY
    LDA #SH_SPARK
    JMP th_call

; ==========================================================================
; The dice house (G2; the original's "Craps"): oDice's own step's parts beside its
; flight (bank 1's hv_step, mn_step; slot EK, its x, y less the origin (8) in EXC, EYC).
; EFACE bits 0-2 the value, 3 rolled, 4 rolling, 5 the roll's look; ERNL the roll's
; frame (sDiceRoll, image_speed 1)
; ==========================================================================
DCF_ROLLED = 8
DCF_ROLLING = 16
DCF_ROLL   = 32

; ---- in view, first (oDice's step: isInShop(x, y) false: scrShopkeeperAnger(0)): the
; shop's room (sk_shoproom: none, no anger to give), the die's x, y in another room:
; the anger (a thief) ----
dc_anger:
    JSR sk_shoproom
    BCC dcan_r
    JSR s3_y8                 ; A = EYCL + 8
    JSR s3_mt23               ; MT2 = A and EYC's high byte; A = EXCL
    ADC #8
    PHA
    LDA EXCH
    ADC #0
    TAY
    PLA
    JSR sk_roomof
    CMP SKT2
    BEQ dcan_r
    JSR s3_ang                ; (COME BACK HERE, THIEF!)
dcan_r:
    LDX EK
    RTS

; ---- last, every step (oDice's step's end): fast, the roll; slow on the ground, the
; face (and rolled, if it was rolling and yVel is 0); slow in the air, as it was ----
dc_roll:
    LDX EK
    LDY EVXL,X
    LDA EVXH,X
    JSR dc_fast
    BCS dcr_f
    LDX EK
    LDY EVYL,X
    LDA EVYH,X
    JSR dc_fast
    BCS dcr_f
    JSR ecol_bot                ; (isCollisionBottom(1))
    BEQ dcr_r
    LDX EK
    LDA EFACE,X                 ; rolling and yVel 0: rolled (rolled already: the anger,
    AND #DCF_ROLLING            ;   NO CHEATING), not rolling
    BEQ dcr_face
    LDA EVYL,X
    ORA EVYH,X
    BNE dcr_face
    LDA EFACE,X
    AND #DCF_ROLLED
    BEQ dcr_ok
    JSR s3_ang                ; (a thief)
    LDX EK
dcr_ok:
    LDA EFACE,X
    AND #$FF-DCF_ROLLING
    ORA #DCF_ROLLED
    STA EFACE,X
dcr_face:
    LDA EFACE,X                 ; the face: sDice<value>
    AND #$FF-DCF_ROLL
    STA EFACE,X
    AND #7
    SEC
    SBC #1
    JMP dcr_look
dcr_f:
    LDA #6                      ; value = rand(1,6), the level stream
    JSR lr_rand
    STA MT2
    INC MT2
    LDX EK
    LDA EFACE,X                 ; the roll's look; rolling if a bet
    AND #$F8
    ORA #DCF_ROLL
    ORA MT2
    STA EFACE,X
    LDA PBET
    ORA PBET+1
    BEQ dcr_nb
    LDA EFACE,X
    ORA #DCF_ROLLING
    STA EFACE,X
dcr_nb:
    LDY ERNL,X                  ; its frame (0-5)
    INY
    CPY #6
    BCC dcr_fy
    LDY #0
dcr_fy:
    TYA
    STA ERNL,X
    CLC
    ADC #6
dcr_look:
    ASL A                       ; (2 columns a frame)
    CLC
    ADC #DCC0
    STA EN0GLO,X
dcr_r:
    RTS

; ---- the pay key in a dice house (kz_pay: kz_near's tests passed; oPlayer1 lines
; 1667-1692): no bet, money >= the bet: taken, every die still in the list a slot; a
; bet already: one at a time; else too poor. Carry clear (nothing used up) ----
dc_bet:
    JSR dc_bval                 ; SKC = the bet
    LDA PBET
    ORA PBET+1
    BNE dcb_one
    JSR kz_paid
    BCC dcb_need
    LDY #SX_DICE
    JSR st_inc
    LDA SKC0
    STA PBET
    LDA SKC1
    STA PBET+1
    JSR dc_slots
    LDX #M_BET
    BNE dcb_m
dcb_one:
    LDX #M_ONEBET
    BNE dcb_m
dcb_need:
    LDX #M_NEEDB
dcb_m:
    JSR msg_show
    CLC
    RTS

; ---- SKC0..2 (BCD) = the bet: 1000 + 500 * level (betValue) ----
dc_bval:
    LDA #0
    STA SKC0
    STA SKC2
    LDA #$10
    STA SKC1
    LDX GLV
    BEQ dcbv_r
    SED
dcbv_l:
    CLC
    LDA SKC1
    ADC #$05
    JSR s3_skc                ; the cost's carry on
    BNE dcbv_l
    CLD
dcbv_r:
    RTS

; ---- the bet taken: each die still in the list (GOFF, not moved) made a slot, so its
; arrow is drawn with the slots (dc_draw) ----
dc_slots:
    LDA #0
    STA DCI
dcs_l:
    LDA DCI
    CMP GNOFF
    BCS dcs_r
    STA IMI
    LDA #<GOFF                  ; PTR2 = its entry (6 bytes each)
    STA PTR2
    LDA #>GOFF
    STA PTR2+1
    LDX DCI
    BEQ dcs_p
dcs_a:
    LDA PTR2
    CLC
    ADC #6
    STA PTR2
    BCC dcs_c
    INC PTR2+1
dcs_c:
    DEX
    BNE dcs_a
dcs_p:
    LDY #0
    LDA (PTR2),Y
    CMP #GO_DICE
    BNE dcs_n
    LDA #SH_IMCVP
    JSR th_call
dcs_n:
    INC DCI
    JMP dcs_l
dcs_r:
    RTS

; ---- (the fixed bank's en_draw, slot EK, before the die itself) a bet on and the die
; not rolled: sRedArrowDown at (x, y - 12) (oDice's draw): its slot's x (x - 8: the
; arrow's origin is 8 too), y - 12 ----
dc_draw:
    LDA PBET
    ORA PBET+1
    BEQ dcd_r
    LDX EK
    LDA EFACE,X
    AND #DCF_ROLLED
    BNE dcd_r
    JSR s3_sx                 ; SX = slot X's x / 2
    LDA EYL,X
    SEC
    SBC #12
    STA SYL
    LDA EYH,X
    SBC #0
    STA SYH
    LDA #DCAGLO
    STA SGLO
    LDA #DCAPW
    STA SPW
    LDA #DCAPG
    STA SPG
    JSR spr_emit
dcd_r:
    RTS

; ---- (sk_idle, IDLE, after the welcome: oShopkeeper lines 211-280) exactly two dice,
; a bet, both rolled: the sum (DCI) decides; then no bet, neither die rolled ----
dc_result:
    LDA PBET
    ORA PBET+1
    BNE dcre_go
dcre_x:
    LDX EK
    RTS
dcre_go:
    LDA #0
    STA DCI                     ; (the sum)
    STA MT2                     ; (the dice: instance_number(oDice), the bet's made them
    LDX #0                      ;   all slots)
dcrs_l:
    CPX NEN
    BCS dcrs_d
    LDA ETYP,X
    CMP #ET_DICE
    BNE dcrs_n
    INC MT2
    LDA EFACE,X                 ; (one not rolled: nothing yet)
    AND #DCF_ROLLED
    BEQ dcre_x
    LDA EFACE,X
    AND #7
    CLC
    ADC DCI
    STA DCI
dcrs_n:
    INX
    JMP dcrs_l
dcrs_d:
    LDA MT2
    CMP #2
    BNE dcre_x
    LDA DCI
    CMP #7
    BEQ dcre_7
    BCC dcre_lo
    SED                         ; over 7: collect + bet * 2, collectCounter + 20 (100 at
    LDX #2                      ;   most)
dcrw_l:
    CLC
    LDA COLL0
    ADC PBET
    STA COLL0
    LDA COLL1
    ADC PBET+1
    STA COLL1
    LDA COLL2
    ADC #0
    STA COLL2
    DEX
    BNE dcrw_l
    CLD
    LDA CCNT
    CLC
    ADC #20
    CMP #101
    BCC dcrw_c
    LDA #100
dcrw_c:
    STA CCNT
    LDX #M_DWIN                 ; YOU ROLLED A n! / CONGRATULATIONS! YOU WIN!
    BNE dcre_m
dcre_lo:
    LDX #M_DLOSE                ; YOU ROLLED A n! / I'M SORRY, BUT YOU LOSE!
    BNE dcre_m
dcre_7:
    LDA #SH_PRIZE               ; the prize (bank 2's im_prize)
    JSR th_call
    LDX #M_SEVEN                ; YOU ROLLED A SEVEN! / YOU WIN A PRIZE!
dcre_m:
    LDY #SX_DWON
    CPX #M_DLOSE
    BNE dcre_w
    LDY #SX_DLOST
dcre_w:
    JSR st_inc
    JSR msg_show
    LDA #0
    STA PBET
    STA PBET+1
    LDX #0                      ; neither die rolled
dcru_l:
    CPX NEN
    BCS dcre_r
    LDA ETYP,X
    CMP #ET_DICE
    BNE dcru_n
    LDA EFACE,X
    AND #$FF-DCF_ROLLED
    STA EFACE,X
dcru_n:
    INX
    JMP dcru_l
dcre_r:
    LDX EK
    RTS

; ---- SKC0..2 (BCD) = the dice's sum (DCI: 2-12) ----
dc_sval:
    LDA #0
    STA SKC1
    STA SKC2
    LDA DCI
    CMP #10
    BCC dcsv_s
    ADC #5                      ; (10-12 -> $10-$12: + 6, carry set)
dcsv_s:
    STA SKC0
    RTS

; ==========================================================================
; The idol (G3; oGoldIdol): its own step after oItem's (bank 1's mn_step; slot EK: its x
; the slot + 8, its y the slot + 12). EFACE bit 5: its trigger spent
; ==========================================================================
id_step:
    JSR id_inv                  ; in view +-8, not held
    BCC ids_r
    LDX EK
    INX
    CPX HOLD
    BEQ ids_r
    JSR id_sale
    BCS ids_r
    LDX EK                      ; not on the ground with its trigger: the trigger off
    LDA EFACE,X
    AND #$20
    BNE ids_r
    JSR ecol_bot
    BNE ids_r
    LDX EK
    LDA EFACE,X
    ORA #$20
    STA EFACE,X
    LDY #SX_IDGRAB
    JSR st_inc
ids_r:
    LDX EK
    RTS

id_inv:                         ; carry set: x in (VX - 8, VX + 328), y in (OVY - 8, OVY + 248)
    LDX EK
    LDA EXL,X                   ; x + 8 - VX (x: the slot + 8): 1 .. 335
    CLC
    ADC #16
    JSR s3_mtx                ; MT = A and slot X's x's high byte; A = MT0
    SBC VXL
    STA MT0
    LDA MT1
    SBC VXH
    BMI idv_no
    STA MT1
    ORA MT0
    BEQ idv_no
    LDA MT0
    CMP #<336
    LDA MT1
    SBC #>336
    BCS idv_no
    LDA EYL,X                   ; y + 8 - OVY (y: the slot + 12): 1 .. 255
    ADC #20
    JSR s3_mty                ; MT = A and slot X's y's high byte
    LDA MT0
    SEC
    SBC OVYL
    STA MT0
    LDA MT1
    SBC OVYH
    BNE idv_no
    LDA MT0
    BEQ idv_no
    SEC
    RTS
idv_no:
    CLC
    RTS

; ---- the sale (oGoldIdol's step): on a smooth brick at (x, y + 4), the first shopkeeper
; IDLE within 80 of x, no crime: collect + 5000, collectCounter + 20, the coin, "PLEASURE
; DOING BUSINESS!", gone (carry set) ----
id_sale:
    LDA SKCRIME
    BNE idsa_no
    LDX EK                      ; the cell at (x, y + 4): the generator's grid
    LDA EYL,X
    CLC
    ADC #16
    STA MT0
    LDA EYH,X
    ADC #0
    JSR s3_dv4                ; A:MT0 / 4
    JSR s3_dv4                ; A:MT0 / 4
    LDY MT0                     ; (its row)
    CPY #LH
    BCS idsa_no
    LDA MGRL,Y
    STA PTR
    LDA MGRH,Y
    STA PTR+1
    JSR s3_x8                 ; MT0 = slot X's x + 8 (A: the high byte)
    JSR s3_dv4                ; A:MT0 / 4
    JSR s3_dv4                ; A:MT0 / 4
    LDY MT0                     ; (its column)
    LDA (PTR),Y
    AND #31
    CMP #GK_SMOOTH
    BEQ idsa_sm
idsa_no:                        ; (here: the branches before and after reach it)
    CLC
    RTS
idsa_sm:
    LDY #0                      ; the first shopkeeper: IDLE, |x - his x| < 80
idsa_k:
    CPY NEN
    BCS idsa_no
    LDA ETYP,Y
    CMP #ET_SHOP
    BEQ idsa_f
    INY
    JMP idsa_k
idsa_f:
    LDA ESTAT,Y
    BNE idsa_no
    JSR s3_x8                 ; x - his x
    STA MT1
    LDA MT0
    SEC
    SBC EXL,Y
    STA MT0
    LDA MT1
    SBC EXH,Y
    BPL idsa_p
    EOR #$FF                    ; |.|
    STA MT1
    LDA MT0
    JSR s3_neg                ; A = -A
    STA MT0
    LDA MT1
    ADC #0
idsa_p:
    BNE idsa_no
    LDA MT0
    CMP #80
    BCS idsa_no
    LDA #KC_IDOLS               ; sold (global.idols + 1: G3-9)
    JSR kc_inc
    SED
    CLC
    LDA COLL1
    ADC #$50
    STA COLL1
    LDA COLL2
    ADC #0
    STA COLL2
    CLD
    LDA CCNT
    CLC
    ADC #20
    CMP #101
    BCC idsa_c
    LDA #100
idsa_c:
    STA CCNT
    LDA #SN_COIN
    JSR sfx_req
    LDX #M_IDSOLD
    JSR msg_show
    LDX EK
    LDY #DZ_COIN
    LDA #DZ_GET
    JSR area2
    LDX EK
    LDA #SH_IMGONE
    JSR th_call
    SEC
    RTS

dc_fast:                        ; A:Y (8.8): carry set if |v| > 2
    BMI dcf_n
    CMP #2
    BCC dcf_no
    BNE dcf_y
    CPY #1                      ; (2 and a fraction)
    RTS
dcf_n:
    CMP #$FE                    ; (below -2: high byte $FD or less)
    BCC dcf_y
dcf_no:
    CLC
    RTS
dcf_y:
    SEC
    RTS

; ---- SKC0..2 (BCD) = a kiss's price (kz_kval: 5000 * level) or hers (kz_dval: three) ----
kz_dval:
    LDA GLV
    ASL A
    CLC
    ADC GLV
    JMP kz_v
kz_kval:
    LDA GLV
kz_v:
    TAX
    LDA #0
    STA SKC0
    STA SKC1
    STA SKC2
    TXA
    BEQ kzv_r
    SED
kzv_l:
    CLC
    LDA SKC1
    ADC #$50
    JSR s3_skc                ; the cost's carry on
    BNE kzv_l
    CLD
kzv_r:
    RTS

; ---- money - SKC (BCD): carry set, paid; clear, short of it (unchanged) ----
kz_paid:
    JSR s3_pay                ; the money less SKC, in MT0, MT1, A (C: enough)
    BCC kzpd_r
    JSR s3_mon                ; the money = MT0, MT1, A
kzpd_r:
    RTS

; ---- carry set: the player holds something for sale (goods: EFACE bit 7; the damsel:
; KZF_SALE) ----
kz_hsale:
    LDX HOLD
    BEQ kzh_n
    LDA EFACE-1,X
    BMI kzh_y
    LDA ETYP-1,X
    CMP #ET_DAMSEL
    BNE kzh_n
    LDA ECFL-1,X
    AND #KZF_SALE
    BEQ kzh_n
kzh_y:
    SEC
    RTS
kzh_n:
    CLC
    RTS

; ---- the damsel for sale: KZD her slot, carry set (the first; one a level) ----
kz_dfind:
    LDX #0
kzf_l:
    CPX NEN
    BCS kzh_n
    LDA ETYP,X
    CMP #ET_DAMSEL
    BNE kzf_x
    LDA ECFL,X
    AND #KZF_SALE
    BNE kzf_y
kzf_x:
    INX
    BNE kzf_l
kzf_y:
    STX KZD
    SEC
    RTS

; ---- (entry 87, and the pay) the parlour's pay key: not dead or stunned, no crime, the
; damsel for sale, the player in the shopkeeper's room, a kissing parlour (its sign);
; holding her, or holding nothing and within 16 of her (distance_to_object: the gap
; between the player's box and her sDamselLeft box, x - 6 .. x + 5 by y - 8 .. y + 7).
; Carry set: it's the parlour's ----
kz_near:
    LDA DEAD
    ORA STUNNED
    ORA SKCRIME
    BNE kzh_n
    LDA SKSTY                   ; a dice house: the bet, nothing held, the player in the
    CMP #5                      ;   shop's room (oPlayer1 line 1665: isInShop, a
    BNE kzn_p                   ;   shopkeeper, Craps)
    LDA HOLD
    BNE kzh_n
    BEQ kzn_rm
kzn_p:
    JSR kz_dfind
    BCC kzn_r
    LDA HOLD
    BEQ kzn_f
    SBC #1
    CMP KZD
    BNE kzh_n
    BEQ kzn_rm
kzn_f:
    JSR kz_dist16
    BCC kzn_r
kzn_rm:
    JSR sk_shoproom
    BCC kzn_r
    JSR s3_prm                ; the player's room; SKT2's? (Z)
    BNE kzh_n
    LDA SKSTY                   ; (the shop's type: a kissing parlour, or a dice house)
    CMP #5
    BEQ kzn_y
    CMP #6
    BNE kzh_n
kzn_y:
    SEC
kzn_r:
    RTS

; ---- carry set: the player's box within 16 of hers (dx^2 + dy^2 < 256) ----
kz_dist16:
    JSR ecl_pbox                ; CPL .. CPB (inclusive)
    LDX KZD
    LDA EXL,X                   ; her left (slot + 2) - the player's right
    CLC
    ADC #2
    JSR s3_mtx                ; MT = A and slot X's x's high byte; A = MT0
    SBC CPRL
    STA MT0
    LDA MT1
    SBC CPRH
    STA MT1
    JSR kz_d16
    BCS kzd_far
    STA MT2
    LDX KZD
    LDA EXL,X                   ; the player's left - her right (slot + 13)
    ADC #13
    STA MT3
    LDA EXH,X
    ADC #0
    STA MT1
    LDA CPLL
    SEC
    SBC MT3
    STA MT0
    LDA CPLH
    SBC MT1
    STA MT1
    JSR kz_d16
    BCS kzd_far
    ORA MT2                     ; (one side's at most: dx)
    STA MT2
    LDX KZD
    LDA EYL,X                   ; her top (slot) - the player's bottom
    SEC
    SBC CPBL
    STA MT0
    LDA EYH,X
    SBC CPBH
    STA MT1
    JSR kz_d16
    BCS kzd_far
    STA MT3
    LDX KZD
    LDA EYL,X                   ; the player's top - her bottom (slot + 15)
    ADC #15
    JSR s3_mty                ; MT = A and slot X's y's high byte
    LDA CPTL
    SEC
    SBC MT0
    STA MT0
    LDA CPTH
    SBC MT1
    STA MT1
    JSR kz_d16
    BCS kzd_far
    ORA MT3                     ; dy
    TAY
    LDA KZSQ,Y
    LDY MT2
    ADC KZSQ,Y
    BCS kzd_far                 ; (256 or more)
    SEC
    RTS
kzd_far:
    CLC
    RTS
kz_d16:                         ; MT1:MT0 (signed): 0 or less: A 0; 1-15: A; else carry set
    LDA MT1
    BMI kz16_0
    BNE kz16_f
    LDA MT0
    CMP #16
    RTS
kz16_0:
    LDA #0
    CLC
    RTS
kz16_f:
    SEC
    RTS
KZSQ:
    .byte 0,1,4,9,16,25,36,49,64,81,100,121,144,169,196,225

; ---- (sk_pay's, no goods held: oPlayer1 lines 1636-1729) holding her: her price paid
; (scrStealItem: YOU MUST BE IN LOVE!, the message 80 steps), or let go and "YOU NEED
; $...!"; holding nothing: the kiss (money - its price, a life, her KISS, "NOW AIN'T SHE
; SWEET!") or "YOU NEED $...!". Carry clear (nothing used up) ----
kz_pay:
    JSR kz_near
    BCC kzp_r
    LDA SKSTY                   ; (a dice house: the bet)
    CMP #5
    BNE kzp_pl
    JMP dc_bet
kzp_pl:
    LDA HOLD
    BEQ kzp_kiss
    JSR kz_dval
    JSR kz_paid
    BCS kzp_love
    LDA #0                      ; (too poor: let go; the parlour's message over his)
    STA HOLD
    LDX #M_NEEDD
    JSR msg_show
    CLC
    RTS
kzp_love:
    LDY #SX_BOUGHT
    JSR st_inc
    JSR kz_love
    LDA #80
    STA MSGT
    CLC
    RTS
kzp_kiss:
    JSR kz_kval
    JSR kz_paid
    BCS kzp_k
    LDX #M_NEEDK
    JSR msg_show
    CLC
    RTS
kzp_k:
    LDY #SX_KISS
    JSR st_inc
    LDX KZD                     ; her KISS (sDamselKissL; image_index as it was)
    LDA #KZ_KISS
    STA ESTAT,X
    LDA #KZ_DSKISS
    STA EAL1,X
    INC PLIFE
    LDX #M_SWEET
    JSR msg_show
kzp_r:
    CLC
    RTS

; ---- scrStealItem for her (held): no longer for sale, "YOU MUST BE IN LOVE!",
; sndPickup. Carry clear ----
kz_love:
    LDY #SX_DMBUY
    JSR st_inc
    LDX HOLD
    LDA ECFL-1,X
    AND #$FF-KZF_SALE
    STA ECFL-1,X
    LDX #M_LOVE
    JSR msg_show
    LDA #SN_PICKUP
    JSR sfx_req
    CLC
    RTS

; ---- (entry 90) her kiss's look (slot X, kept): floor(image_index), facing right 10 on ----
kz_look:
    LDA EANL,X
    LDY #0
kzl_t:
    CMP #10
    BCC kzl_m
    SBC #10
    INY
    BNE kzl_t
kzl_m:
    TYA
    LDY EFACE,X
    BEQ kzl_h
    CLC
    ADC #10
kzl_h:
    TAY
    LDA KZGLO,Y
    STA EN0GLO,X
    LDA KZPW,Y
    STA EN0PW,X
    LDA KZPG,Y
    STA EN0PG,X
    RTS

; ---- (entry 93, her step's start: slot EK) KISS at image_index 7: a heart at (x - 8 or,
; facing right, x + 8, y - 8) and sndKiss; for sale with hp 0 or less: the shopkeeper's
; anger (oDamsel line 104: "HEY, ONLY I CAN DO THAT!") ----
kz_step:
    LDX EK
    LDA ESTAT,X
    CMP #KZ_KISS
    BNE kzs_s
    LDA EANL,X
    CMP #70
    BNE kzs_s
    LDA #0
    LDY EFACE,X
    BEQ kzs_x
    LDA #16
kzs_x:
    CLC
    ADC EXL,X
    JSR s3_dzs                ; the particles' place: x A and slot X's, y slot X's
    LDA #DZ_HEART
    STA DZSK
    LDA #1
    STA DZSN
    LDA #DZ_SPAWN
    JSR area2
    LDA #SN_KISS
    JSR sfx_req
kzs_s:
    LDX EK
    LDA ECFL,X
    AND #KZF_SALE
    BEQ kzs_r
    LDA EHP,X
    BMI kzs_a
    BNE kzs_r
kzs_a:
    LDX #4
    LDY EK
    JSR sk_anger
kzs_r:
    LDX EK
    RTS

; ---- (bank 3's FOLLOW, entry 78) sqrt(dist^2) in 8.8 (dist^2 in SKDL/SKDH, under 1024): SKT1.SKT0 = isqrt(dist^2
; * 65536), bit by bit (16 rounds) ----
sk_sqrt:
    LDA #0
    STA SQN0
    STA SQN1
    STA SQR0
    STA SQR1
    STA SQR2
    STA SKT0
    STA SKT1
    LDA SKDL
    STA SQN2
    LDA SKDH
    STA SQN3
    LDY #16
sqt_l:
    LDX #2                      ; R = R * 4 + N's top two bits; N * 4
sqt_s:
    ASL SQN0
    ROL SQN1
    ROL SQN2
    ROL SQN3
    ROL SQR0
    ROL SQR1
    ROL SQR2
    DEX
    BNE sqt_s
    ASL SKT0                    ; Q * 2; T = Q * 2 + 1 (in SKT2, SKT3, SQT2)
    ROL SKT1
    JSR s3_sk2                ; SKT2:3 = SKT0:1 x 2
    LDA #0
    ROL A
    STA SQT2
    LDA SKT2
    ORA #1
    STA SKT2
    LDA SQR0                    ; R >= T: R - T, Q + 1
    CMP SKT2
    LDA SQR1
    SBC SKT3
    LDA SQR2
    SBC SQT2
    BCC sqt_n
    LDA SQR0
    SBC SKT2
    STA SQR0
    LDA SQR1
    SBC SKT3
    STA SQR1
    LDA SQR2
    SBC SQT2
    STA SQR2
    INC SKT0
sqt_n:
    DEY
    BNE sqt_l
    RTS

SKT0       = $4F0C            ; (src/shopkeeper.asm's temporaries)
SKT1       = $4F0D
SKT2       = $4F0E
SKDL       = $4F10
SKDH       = $4F11
SQN0       = $4F14
SQN1       = $4F15
SQN2       = $4F16
SQN3       = $4F17
SQR0       = $4F18
SQR1       = $4F19
SQR2       = $4F1A
SQT2       = $4F1B

; ==========================================================================
; The compass (G5-6; scrDrawHUD's hasCompass): an arrow at the edge of the view that the
; exit is past, drawn over the level's things. Below the view: at its foot, in the exit's
; column, or in the left or right corner; else at the left or right edge, at the exit's
; height (so not seen when the exit is above the view: the original's). While a message
; shows, the small ones. By this view (176 lines, the original's 240). None once the player
; is dead (global.drawHUD).
; ==========================================================================
; ---- a level's start: the exit's cell, XITC, XITR ($FF: none) ----
cp_find:
    LDY #0
cpf_l:
    LDA LMROWLO,Y
    STA PTR3
    LDA LMROWHI,Y
    STA PTR3+1
    STY XITR
    LDY #0
cpf_c:
    LDA (PTR3),Y
    AND #8
    BNE cpf_f
    INY
    CPY #LW
    BCC cpf_c
    LDY XITR
    INY
    CPY #LH
    BCC cpf_l
    LDY #$FF
    STY XITR
cpf_f:
    STY XITC
cpf_r:
    RTS

; ---- drawn last (EQF bit 7): Y the arrow, 0 down, 1 and 2 the lower corners, 3 and 4
; left and right; 5 on, the small ones ----
cp_draw:
    LDA DEAD
    BNE cpf_r
    LDA XITR
    BMI cpf_r
    SEC                         ; T0: its row in the view (12 on: below it, as FINE < 16)
    SBC R
    BCC cpf_r                   ; (above)
    CMP #11                     ; just below it: below too (the original's test is a pixel
    BNE cpd_t                   ;   later and its arrow out of view then; this view rests
    LDY FINE                    ;   there)
    BNE cpd_t
    LDA #12
cpd_t:
    STA T0
    LDY #0
    STY TMP
    LDA XITC                    ; its x / 2 in the view
    ASL A
    ASL A
    ASL A
    ROL TMP
    SEC
    SBC CX
    STA HPOS
    LDA TMP
    SBC #0
    BMI cpd_lf
    BNE cpd_rt
    LDA HPOS
    CMP #153                    ; (320 - 16, halved)
    BCS cpd_rt
    LDA T0
    CMP #12
    BCC cpf_r                   ; (in view)
    BCS cpd_dn
cpd_rt:
    LDY #2
    LDA #152
    BNE cpd_sd
cpd_lf:
    LDY #1
    LDA #0
cpd_sd:
    STA HPOS
    LDA T0
    CMP #12
    BCS cpd_dn
    INY                         ; beside the view: at its height (se_place's D)
    INY
    ADC #1
    ASL A
    ASL A
    ASL A
    ASL A
    BCC cpd_y
cpd_dn:
    LDA FINE                    ; the view's last 16 lines
    CLC
    ADC #176
cpd_y:
    STA T0
    LDA MSGS
    BEQ cpd_g
    TYA
    CLC
    ADC #5
    TAY
    LDA HPOS                    ; (cut to their one byte)
    CLC
    ADC CMDX-5,Y
    STA HPOS
cpd_g:
    LDA CMGLO,Y
    STA SGLO
    LDA CMPW,Y
    STA SPW
    LDA #CMPG
    STA SPG
    LDA DKSD                    ; (a dark level: over the dark too; dk_build sets ZLIM again)
    BEQ cpd_e
    STA ZLIM
cpd_e:
    JMP se_place
CMDX:
    .byte 2,0,4,0,4             ; down, the corners, left, right

; ==========================================================================
; scrInitLevel: a murderer or a thief: a shopkeeper at the exit (x, y of its cell),
; status PATROL, made after the level's enemies (his stream lfsr_seed(his slot): (slot +
; 1) * $9E37); sk_init (bank 3, en_einit's pass) makes the rest of him; his room is no
; shop ($FF, after it). The exit: cp_find's.
; ==========================================================================
sk_exitman:
    LDA XITR                    ; column MT2, row MT3 (none: nobody)
    BMI skx_n
    STA MT3
    LDA XITC
    STA MT2
    JSR en_new
    BCS skx_n
    LDA #ET_SHOP
    STA ETYP,X
    LDA #4                      ; PATROL
    STA ESTAT,X
    LDA #1
    STA EACT,X
    LDA MT2                     ; x = column * 16, y = row * 16
    STA EXL,X
    LDA #0
    STA EXH,X
    LDY #4
skx_x:
    ASL EXL,X
    ROL EXH,X
    DEY
    BNE skx_x
    LDA MT3
    STA EYL,X
    LDA #0
    STA EYH,X
    LDY #4
skx_y:
    ASL EYL,X
    ROL EYH,X
    DEY
    BNE skx_y
    LDA #0                      ; his stream: (slot + 1) * $9E37
    STA ERNL,X
    STA ERNH,X
    INX
    STX MT2
    DEX
skx_m_b4:
    LDA ERNL,X
    CLC
    ADC #$37
    STA ERNL,X
    LDA ERNH,X
    ADC #$9E
    STA ERNH,X
    DEC MT2
    BNE skx_m_b4
    LDA #$FF                    ; (ESTRT: a new run for en_grav)
    STA ESTRT,X
skx_n:
    RTS

; ==========================================================================
; Messages (step 4): global.message, global.message2 in the HUD row (the fixed bank's
; DLIs and DLL). A message's stream (stbuild.MESSAGES) to the two lines' glyph codes
; (MSGB1, MSGB2), centred as the original's (x = 160 - 4 n in 320 pixels: 80 - 2 n in
; the list's), each line one or two headers (20 a header) in MSGL1 / MSGL2. PTR, PTR2,
; PTR3 are kept (a blast's pass may be the caller).
; ==========================================================================
SKWHY      = $7F86            ; (the anger's why: the bullet box's bytes, free here)
MSGD       = $7F87            ; (msg_show: a digit put yet)
GSNAKE     = $7E67            ; (the generator's: snakePit; darkLevel bit 0)
KMSGW      = $4F1E            ; (src/kali.asm's: $F8 YOUR (0) or THE (1); $F9 line 2's text)
KMSG2      = $4F1F
GDARK      = $7EC0
GK_SIGN    = 15               ; (the grid's kind for oSign; its sprite in bits 5-7)
msg_anger:                      ; (entry 84: X why) his crimes for a murderer
    LDA SKCRIME
    BPL msg_anger2
    LDX #3
msg_anger2:
    CPX #4                      ; (4: HEY, ONLY I CAN DO THAT!)
    BNE mag_t
    LDX #M_ONLYI
    BNE msg_show
mag_t:
    TXA
    CLC
    ADC #M_THIEF
    TAX
msg_show:
    LDA PTR                     ; (kept)
    PHA
    LDA PTR+1
    PHA
    LDA PTR2
    PHA
    LDA PTR2+1
    PHA
    LDA PTR3
    PHA
    LDA PTR3+1
    PHA
    CPX #M_WELCOME              ; the kissing parlour's welcome (its price, the pay key)
    BNE msh_b
    JSR msh_sign
    LDX #M_DICEWEL              ; (the dice house's: the bet, the pay key)
    CPY #5
    BEQ msh_x
    LDX #M_WELCOME
    CPY #6
    BNE msh_x
    LDX #M_KISSWEL
    BNE msh_x
msh_b:
    CPX #M_BUY                  ; the damsel's price when she's held
    BNE msh_x
    LDY HOLD
    BEQ msh_x
    LDA ETYP-1,Y
    CMP #ET_DAMSEL
    BNE msh_x
    LDX #M_DMBUY
msh_x:
    LDA MSGMT,X
    STA MSGT
    LDA MSGML,X
    STA PTR2
    LDA MSGMH,X
    STA PTR2+1
    LDA #<MSGB1
    STA PTR3
    LDA #>MSGB1
    STA PTR3+1
    LDA #0
    STA MSGC
msh_l:
    JSR msh_get
    CMP #$FF
    BEQ msh_e
    CMP #$FE
    BEQ msh_2
    CMP #$F0
    BCS msh_sp
    JSR msh_put
    JMP msh_l
msh_2:
    JSR msh_line                ; line 1 done: its list; line 2 next
    LDA #<MSGB2
    STA PTR3
    LDA #>MSGB2
    STA PTR3+1
    LDA #0
    STA MSGC
    BEQ msh_l
msh_e:
    JSR msh_line
    PLA
    STA PTR3+1
    PLA
    STA PTR3
    PLA
    STA PTR2+1
    PLA
    STA PTR2
    PLA
    STA PTR+1
    PLA
    STA PTR
    RTS
msh_sp:                         ; a part: the name, the shop, the goods, the cost, a
    CMP #$FA
    BCC msh_spa
    JMP msh_go
msh_spa:
    CMP #$F8                    ;   kiss's price, the damsel's; Kali's ($F8, $F9)
    BCC msh_sp0
    TAX
    LDA PTR2                    ; (the stream kept)
    PHA
    LDA PTR2+1
    PHA
    LDY KMSG2
    CPX #$F8
    BNE msh_k2
    LDY KMSGW
    LDA MSKWL,Y
    LDX.w MSKWH,Y
    JMP msh_sub
msh_k2:
    LDA MSKLL,Y
    LDX.w MSKLH,Y
    JMP msh_sub
msh_sp0:
    CMP #$F4
    BCC msh_s0
    BNE msh_f5
    JSR kz_kval
    JMP msh_skc
msh_f5:
    CMP #$F6                    ; ($F6: the dice house's bet; $F7 the dice's sum)
    BEQ msh_f6
    BCS msh_f7
    JSR kz_dval
    JMP msh_skc
msh_f6:
    JSR dc_bval
    JMP msh_skc
msh_f7:
    JSR dc_sval
    JMP msh_skc
msh_s0:
    CMP #$F3
    BEQ msh_cost
    TAX
    LDA PTR2                    ; (the stream kept)
    PHA
    LDA PTR2+1
    PHA
    CPX #$F0
    BNE msh_s1
    LDY SKWEL                   ; his name (SKWEL: 1-32)
    DEY
    LDA MSGNL,Y
    LDX MSGNH,Y
    JMP msh_sub
msh_s1:
    CPX #$F1
    BNE msh_s2
    JSR msh_sign                ; the shop's type (its sign)
    LDA MSGSL,Y
    LDX MSGSH,Y
    JMP msh_sub
msh_s2:
    JSR sk_gnum                 ; the goods held: its text by the level (past 2: the other);
    BMI msh_se                  ;   none: nothing
    TYA
    ASL A
    TAY
    LDA GLV
    CMP #3
    BCC msh_g2
    INY
msh_g2:
    LDA MSGGL,Y
    LDX MSGGH,Y
msh_sub:
    STA PTR2
    STX PTR2+1
msh_sl:
    JSR msh_get
    CMP #$FF
    BEQ msh_se
    JSR msh_put
    JMP msh_sl
msh_se:
    PLA
    STA PTR2+1
    PLA
    STA PTR2
    JMP msh_l
msh_cost:                       ; the held goods' cost, its digits (no leading zeros; none:
    JSR sk_gnum                 ;   nothing)
    BPL msh_c1
    JMP msh_l
msh_c1:
    STY SKT3
    JSR sk_cost
msh_skc:
    LDA #0
    STA MSGD
    LDA SKC2
    JSR msh_bcd
    LDA SKC1
    JSR msh_bcd
    LDA SKC0
    JSR msh_bcd
    LDA MSGD                    ; (none: 0)
    BNE msh_c2
    JSR msh_d1
msh_c2:
    JMP msh_l
msh_bcd:
    PHA
    LSR A
    LSR A
    LSR A
    LSR A
    JSR msh_dig
    PLA
    AND #15
msh_dig:
    BNE msh_d1
    LDX MSGD
    BEQ msh_dr
msh_d1:
    INC MSGD
    CLC
    ADC #16                     ; ("0" is 48: code 16)
    JMP msh_put
msh_dr:
    RTS
msh_go:                         ; the game over's ($FA: blanks to 32 characters; $FB: the
    BNE msh_fs                  ;   final score so far)
msh_pad:
    LDA MSGC
    CMP #32
    BCS msh_pd
    LDA #0
    JSR msh_put
    JMP msh_pad
msh_pd:
    JMP msh_l
msh_fs:
    LDA MCN0
    STA SKC0
    LDA MCN1
    STA SKC1
    LDA MCN2
    STA SKC2
    JMP msh_skc
msh_get:
    LDY #0
    LDA (PTR2),Y
    INC PTR2
    BNE msh_gr
    INC PTR2+1
msh_gr:
    RTS
msh_put:
    LDY MSGC
    CPY #40
    BCS msh_pr
    STA (PTR3),Y
    INC MSGC
msh_pr:
    RTS
msh_line:                       ; the line just made (PTR3, MSGC chars): its list (line 1:
    LDA PTR3                    ;   MSGL1, palette 6; line 2: MSGL2, palette 7)
    CMP #<MSGB1
    BNE msl_2
    LDA #<MSGL1
    STA PTR
    LDA #>MSGL1
    STA PTR+1
    LDA #$C0
    BNE msl_go
msl_2:
    LDA #<MSGL2
    STA PTR
    LDA #>MSGL2
    STA PTR+1
    LDA #$E0
msl_go:
    STA MT3                     ; (the palette's bits)
    LDA MSGC                    ; x = 80 - 2 n
    ASL A
    STA MT2
    LDA #80
    SEC
    SBC MT2
    STA MT2
    LDY #0
    LDA MSGC
    BEQ msl_end
    CMP #21
    BCC msl_one
    LDA #20                     ; two headers: 20, then the rest at x + 80
    JSR msl_hdr
    LDA PTR3
    CLC
    ADC #20
    STA PTR3
    LDA MT2
    CLC
    ADC #80
    STA MT2
    LDA MSGC
    SEC
    SBC #20
msl_one:
    JSR msl_hdr
msl_end:
    LDA #0                      ; the list's end
    STA (PTR),Y
    INY
    STA (PTR),Y
    RTS
msl_hdr:                        ; a header of A chars at PTR3, x MT2 (Y: its place)
    STA MT1
    LDA PTR3
    STA (PTR),Y
    INY
    LDA #$60                    ; (indirect; 320A's write mode 0)
    STA (PTR),Y
    INY
    LDA PTR3+1
    STA (PTR),Y
    INY
    LDA #32
    SEC
    SBC MT1
    AND #31
    ORA MT3
    STA (PTR),Y
    INY
    LDA MT2
    STA (PTR),Y
    INY
    RTS

; ---- the shop's type (Y): its sign's sprite in the generator's grid (GK_SIGN, bits 5-7:
; levelbuild.SIGN_SPR's order); PTR used (msg_show keeps it) ----
msh_sign:
    LDY #0
mss_r:
    LDA MGRL,Y
    STA PTR
    LDA MGRH,Y
    STA PTR+1
    STY MT3
    LDY #0
mss_c:
    LDA (PTR),Y
    AND #31
    CMP #GK_SIGN
    BEQ mss_f
    INY
    CPY #LW
    BCC mss_c
    LDY MT3
    INY
    CPY #LH
    BCC mss_r
    LDY #0
    RTS
mss_f:
    LDA (PTR),Y
    LSR A
    LSR A
    LSR A
    LSR A
    LSR A
    TAY
    RTS

; ---- R7: runs of instructions that stood in several places (build/harness/patch_r7.py). Each
; leaves A, X, Y and the flags as the run did ----
s3_x8:                        ; MT0 = slot X's x + 8 (A: the high byte)
    LDA EXL,X
    CLC
    ADC #8
    STA MT0
    LDA EXH,X
    ADC #0
    RTS
s3_pay:                       ; the money less SKC, in MT0, MT1, A (C: enough)
    LDA MONEY0
    SEC
    SED
    SBC SKC0
    STA MT0
    LDA MONEY1
    SBC SKC1
    STA MT1
    LDA MONEY2
    SBC SKC2
    CLD
    RTS
s3_blh:                       ; slot X's art from BLH, its state $80
    LDA #$80
    STA ESTAT,X
    LDA BLH
    STA EN0GLO,X
    LDA BLH+1
    STA EN0PW,X
    LDA BLH+2
    STA EN0PG,X
    RTS
s3_dzs:                       ; the particles' place: x A and slot X's, y slot X's
    STA DZSXL
    LDA EXH,X
    ADC #0
    STA DZSXH
    LDA EYL,X
    STA DZSYL
    LDA EYH,X
    STA DZSYH
    RTS
s3_mt23:                      ; MT2 = A and EYC's high byte; A = EXCL
    STA MT2
    LDA EYCH
    ADC #0
    STA MT3
    LDA EXCL
    CLC
    RTS
s3_colx:                      ; in the player's column of cells? (Z)
    LDA PXL
    LDY PXH
    JSR sk_cellx
    STA SKT0
    LDA EXCL
    LDY EXCH
    JSR sk_cellx
    CMP SKT0
    RTS
s3_rowy:                      ; in the player's row of cells? (Z)
    LDA PYL
    LDY PYH
    JSR sk_celly
    STA SKT0
    LDA EYCL
    LDY EYCH
    JSR sk_celly
    CMP SKT0
    RTS
s3_skc:                       ; the cost's carry on
    STA SKC1
    LDA SKC2
    ADC #0
    STA SKC2
    DEX
    RTS
s3_bul:                       ; slot X a shot: its yVel, active
    LDA SKT1
    STA EVYL,X
    LDA SKDL
    STA EVYH,X
    LDA #1
    STA EACT,X
    STA SKBUL
    RTS
s3_neg:                       ; A = -A
    EOR #$FF
    CLC
    ADC #1
    RTS
s3_prm:                       ; the player's room; SKT2's? (Z)
    LDA PYL
    STA MT2
    LDA PYH
    STA MT3
    LDA PXL
    LDY PXH
    JSR sk_roomof
    CMP SKT2
    RTS
s3_m16:                       ; MT0 = A - 16 (A: Y less the borrow)
    SEC
    SBC #16
    STA MT0
    TYA
    SBC #0
    RTS
s3_vyst:                      ; slot X's yVel's high byte; its ground looked for again
    STA EVYH,X
    LDA #$FF
    STA ESTRT,X
    RTS
s3_y8:                        ; A = EYCL + 8
    LDA EYCL
    CLC
    ADC #8
    RTS
s3_ypy:                       ; A and EYC's high byte against the player's y
    STA MT0
    LDA EYCH
    ADC #0
    STA MT1
    LDA MT0
    CMP PYL
    LDA MT1
    SBC PYH
    RTS
s3_xc8:                       ; A = EXCL + 8
    LDA EXCL
    CLC
    ADC #8
    RTS
s3_dzx:                       ; the particles' x = EXC + A
    CLC
    ADC EXCL
    STA DZSXL
    LDA EXCH
    ADC #0
    STA DZSXH
    RTS
s3_mty:                       ; MT = A and slot X's y's high byte
    STA MT0
    LDA EYH,X
    ADC #0
    STA MT1
    RTS
s3_blood:                     ; one drop of blood
    LDA #1
    LDY #8
    JMP dm_bloodx
s3_mon:                       ; the money = MT0, MT1, A
    STA MONEY2
    LDA MT1
    STA MONEY1
    LDA MT0
    STA MONEY0
    RTS
s3_ang:                       ; angered
    LDX #0
    LDY EK
    JMP sk_anger

; ==========================================================================
; The bow (G7; oPlayer1 lines 1736-1752, scrUseItem line 517, scrFireBow). Button 2 held
; draws it: 0.2 a step, 12.2 at most (61 steps); let go it shoots: an arrow 14 before him
; (at him, with a wall there), xVel his, + 1 + the strength (1 at least), yVel 0, safe 10
; steps; firing 10. Let go hurt or dead, or dropped, it shoots too. A bow not had before has
; 6 arrows; with a bow held, resting arrows are picked up (bank 1's pl_arrows).
; ==========================================================================
bow_use:                      ; (pl_fire: button 2 pressed; X the held bow)
    LDA ARROWS
    BNE bwu_a
    LDX #M_NOARR
    JMP msg_show
bwu_a:
    LDA BOWN
    ORA PFIRE
    BNE bwu_r
    LDA PSPR
    CMP #SP_DUCK
    BEQ bwu_r
    CMP #SP_CRAWL
    BEQ bwu_r
    LDA #1
    STA BOWN
    LDA #SN_BOWPULL
    JMP sfx_req
bwu_r:
    RTS

bow_step:                     ; X HOLD
    LDA ESTAT-1,X             ; a new bow: 6 arrows
    AND #$20
    BNE bws_1
    LDA ESTAT-1,X
    ORA #$20
    STA ESTAT-1,X
    LDA ARROWS
    CLC
    ADC #6
    STA ARROWS
bws_1:
    LDA BOWN
    BEQ bwu_r
    CMP #62                   ; fully drawn: a bomb arrow at down's press (line 1405; while it
    BNE bws_2                 ;   is drawn further line 1746 makes it a plain one again)
    JSR ba_press
    BCC bws_2
    LDA #144
    STA BOWN
bws_2:
    LDA KRAW
    AND #K_A
    BNE bws_3
    LDX #81                   ; let go in the step of the press: a bomb arrow too
    JSR ba_press
    BCS bwf_0
    BCC bow_fire
bws_3:
    LDA BOWN
    CMP #62
    BCS bwu_r
    INC BOWN
    RTS

ba_press:                     ; down pressed, with bombs (none is used up; life above 0): C
    LDA KPRS
    AND #K_D
    BEQ bap_n
    LDA BOMBS
    BEQ bap_n
    LDA PLIFE
    BEQ bap_n
    ASL A
    BCS bap_n
    SEC
    RTS
bap_n:
    CLC
    RTS

bow_fire:
    LDX #0
bwf_0:                        ; (X: the bomb arrow's fuse + 1, 0 a plain one)
    LDA BOWN
    CMP #64
    BCC bwf_1
    SBC #63
    TAX
    LDA #62
    STA BOWN
bwf_1:
    STX SKWHY
    LDA #0                    ; the strength: BOWN - 1 times 0.2 (8.16, rounded: SKT0, SKDH,
    STA SKT0                  ;   SKT1)
    STA SKDH
    LDA #$80
    STA SKT1
    LDX BOWN
bwf_l:
    DEX
    BEQ bwf_d
    LDA SKT1
    CLC
    ADC #$33
    STA SKT1
    LDA SKDH
    ADC #$33
    STA SKDH
    BCC bwf_l
    INC SKT0
    BNE bwf_l
bwf_d:
    STX BOWN                  ; (0: not drawn)
    INC SKT0                  ; + 1
    LDA PFACE
    BNE bwf_r
    LDA XVL                   ; left: his xVel less it; over -1: -1
    SEC
    SBC SKDH
    STA SKDH
    LDA XVH
    SBC SKT0
    CMP #$80
    BCC bwf_lm
    CMP #$FF
    BCC bwf_v
bwf_lm:
    LDA #$FF
    BNE bwf_c
bwf_r:
    LDA XVL                   ; right: + it; under 1: 1
    CLC
    ADC SKDH
    STA SKDH
    LDA XVH
    ADC SKT0
    BMI bwf_rm
    BNE bwf_v
bwf_rm:
    LDA #1
bwf_c:
    LDX #0
    STX SKDH
bwf_v:
    STA SKT0
    LDX #14                   ; its x: 14 before him, unless in a solid there
    LDY #0
    LDA PFACE
    BNE bwf_x
    LDX #$F2
    DEY
bwf_x:
    TXA
    CLC
    ADC PXL
    STA SKT2
    STA MT0
    TYA
    ADC PXH
    STA SKT3
    STA MT1
    LDA PYL
    STA MT2
    LDA PYH
    STA MT3
    JSR bw_solid
    BCC bwf_n
    LDA PXL
    STA SKT2
    LDA PXH
    STA SKT3
bwf_n:
    JSR en_new
    BCS bwf_s
    LDA #ET_ARROW
    STA ETYP,X
    LDA SKT2                  ; the slot: x - 4, y - 4 (ducking: y)
    SEC
    SBC #4
    STA EXL,X
    LDA SKT3
    SBC #0
    STA EXH,X
    LDY #4
    LDA PSPR
    CMP #SP_DUCK
    BNE bwf_y
    LDY #0
bwf_y:
    STY MT0
    LDA PYL
    SEC
    SBC MT0
    JSR s3_pyh                ; slot X's y = A and the player's high byte
    LDA SKDH
    STA EVXL,X
    LDA SKT0
    STA EVXH,X
    LDA #$FF
    STA ESTRT,X
    LDA #1
    STA EACT,X
    INC NITEM
    LDY PFACE
    LDA BWAR,Y
    STA EN0GLO,X
    LDA #BWAPW
    STA EN0PW,X
    LDA #BWAPG
    STA EN0PG,X
    LDA #$95                  ; (made among the steps: its own from the next; safe, 10)
    STA ESTAT,X
    LDY SKWHY                 ; a bomb arrow: its alarm 1, its eighth (left 4, right 0) + 1
    BEQ bwf_s
    DEY
    TYA
    STA EAL1,X
    LDY PFACE
    LDA BAF,Y
    STA ESPR,X
bwf_s:
    DEC ARROWS
    LDA #10
    STA PFIRE
    LDA #0                    ; the pull's sound stopped
    LDX SFXID
    CPX #SN_BOWPULL
    BNE bwf_q
    STA SFXFN
bwf_q:
    LDX SFXRQ
    CPX #SN_BOWPULL
    BNE bwf_a
    STA SFXRQ
bwf_a:
    LDA #SN_ARROWTRAP
    JMP sfx_req

; ---- a bomb arrow in the bow (oPlayer1 lines 302-319): its counter; at 0 it goes off at the
; player, the bow still drawn; held in a shop: scrShopkeeperAnger(2) ----
ba_hand:
    LDA BOWN
    CMP #64
    BEQ bah_x
    DEC BOWN
    JMP bah_s
bah_x:
    LDA #62
    STA BOWN
    JSR en_new
    BCS bah_s
    LDA PXL                   ; (a slot at him, as a bomb's: bank 4's bomb_blow)
    SEC
    SBC #4
    STA EXL,X
    LDA PXH
    SBC #0
    STA EXH,X
    LDA PYL
    SEC
    SBC #4
    JSR s3_pyh
    INC NITEM
    LDA #81
    JSR area2
bah_s:
    JSR sk_shoproom
    BCC bah_r
    JSR s3_prm
    BNE bah_r
    LDX #2
    LDY HOLD
    DEY
    JMP sk_anger
bah_r:
    RTS

BAF:
    .byte 5,1

bow_look:                     ; its frame: over 2, over 6, 10 on
    LDX EK
    LDY #3
    LDA BOWN
    CMP #52
    BCS bwl_1
    DEY
    CMP #31
    BCS bwl_1
    DEY
    CMP #12
    BCC bwl_r
bwl_1:
    LDA PFACE
    BEQ bwl_2
    INY
    INY
    INY
bwl_2:
    LDA BWGLO-1,Y
    STA EN0GLO,X
    LDA #BWPW
    STA EN0PW,X
    LDA #BWPG
    STA EN0PG,X
bwl_r:
    RTS

bw_solid:                     ; (MT0/MT1, MT2/MT3) in a solid: carry (ept_solid about EXC,
    LDA MT0                   ;   EYC; the push blocks near the player)
    STA EXCL
    LDA MT1
    STA EXCH
    LDA MT2
    STA EYCL
    LDA MT3
    STA EYCH
    JSR en_near
    LDA #0
    TAY
    JSR ept_solid
    BEQ bwo_n
    SEC
    RTS
bwo_n:
    CLC
    RTS

bw_enemy:                     ; the first active enemy whose box meets CPL .. CPB: X, carry
    LDX #0                    ;   set (bank 2's iel_find)
bwe_l:
    CPX NEN
    BCS bwo_n
    LDA EACT,X
    BEQ bwe_n
    LDY ETYP,X
    BEQ bwe_n
    CPY #ET_BOMB
    BCS bwe_n
    LDA EBOXB,Y
    ADC ESPR,X
    TAY
    JSR ecl_box
    BCS bwe_r
bwe_n:
    INX
    JMP bwe_l
bwe_r:
    RTS

TLXL       = $4F0C            ; (src/items.asm's IMQXL .. IMQYH, IMN, IMI) a place, counts
TLXH       = $4F0D
TLYL       = $4F0E
TLYH       = $4F0F
TLN        = $4E29
TLI        = $4E2A
SFXFN      = $27EC            ; (src/sound.asm's: the effects' frames left)

; ---- the teleporter (scrUseItem line 398): with up 16 * rand(4,8) up (from y 16), else as
; far the way he faces, inside the room; up to 3 rows higher while in a solid. Three sparks
; where he was; the first enemy his box meets there is gone (not counted: its instance only
; destroyed), with 3 drops of his blood; falling ----
TELXR      = $0298            ; (the room's width less 8)
im_tele:
    LDA PXL                   ; (IMQ: the place)
    STA TLXL
    LDA PXH
    STA TLXH
    LDA PYL
    STA TLYL
    LDA PYH
    STA TLYH
    LDA KRAW
    AND #K_U
    BEQ tlp_h
    JSR tlp_rand
    LDA TLYL
    SEC
    SBC MT0
    STA TLYL
    BCS tlp_u
    DEC TLYH
tlp_u:
    LDA TLYH                 ; (above 16: 16 more, again)
    BMI tlp_u2
    BNE tlp_s
    LDA TLYL
    CMP #16
    BCS tlp_s
tlp_u2:
    LDA TLYL
    CLC
    ADC #16
    STA TLYL
    BCC tlp_u
    INC TLYH
    JMP tlp_u
tlp_x:
    RTS
tlp_h:
    LDA PFIRE                 ; (firing, or ducking without down: tx, ty as they were)
    BNE tlp_x
    LDA PSPR
    CMP #SP_DUCK
    BEQ tlp_x
    CMP #SP_CRAWL
    BEQ tlp_x
    JSR tlp_rand
    LDA PFACE
    BNE tlp_hr
    LDA TLXL
    SEC
    SBC MT0
    STA TLXL
    BCS tlp_hl
    DEC TLXH
    BMI tlp_h8
tlp_hl:
    LDA TLXH
    BNE tlp_s
    LDA TLXL
    CMP #8
    BCS tlp_s
tlp_h8:
    LDA #8
    LDX #0
    BEQ tlp_hs
tlp_hr:
    LDA TLXL
    CLC
    ADC MT0
    STA TLXL
    BCC tlp_hc
    INC TLXH
tlp_hc:
    LDA #<TELXR
    CMP TLXL
    LDA #>TELXR
    SBC TLXH
    BCS tlp_s
    LDA #<TELXR
    LDX #>TELXR
tlp_hs:
    STA TLXL
    STX TLXH
tlp_s:                        ; in a solid (its 9 x 9 around the place): up a row, 3 at most
    LDA #3
    STA TLN
tlp_sl:
    LDA TLYH
    BNE tlp_sc
    LDA TLYL
    CMP #17
    BCC tlp_go
tlp_sc:
    LDY #3
tlp_c:                        ; (its corners)
    STY TLI
    TYA
    LSR A
    LDX #TLYL-TLXL          ; (y by bit 1, x by bit 0)
    PHP
    JSR tlp_o
    STA MT2
    STX MT3
    PLP
    LDA #0
    ROL A
    LDX #0
    JSR tlp_o
    STA MT0
    STX MT1
    JSR bw_solid
    BCS tlp_up
    LDY TLI
    DEY
    BPL tlp_c
    BMI tlp_go
tlp_up:
    LDA TLYL
    SEC
    SBC #16
    STA TLYL
    BCS tlp_n
    DEC TLYH
tlp_n:
    DEC TLN
    BNE tlp_sl
tlp_go:
    LDA #3                    ; the sparks: x - 4 + rand(0,8), y - 4 + rand(0,8)
    STA TLN
    LDA #1
    STA DZSN
    LDA #DZ_SPARK
    STA DZSK
tlp_k:
    LDX #0
    JSR tlp_p
    LDX #2
    JSR tlp_p
    LDA #DZ_SPAWN
    JSR area2
    DEC TLN
    BNE tlp_k
    LDX #3                    ; there
tlp_m:
    LDA TLXL,X
    STA PXL,X
    DEX
    BPL tlp_m
    LDA #18                   ; (Kali's ball with him)
    JSR b5_call
    LDA #ST_FALL
    STA PST
    LDA #1                    ; (in a wall: crushed, tested this step)
    STA PCRCK
    LDA #SN_TELEPORT
    JSR sfx_req
    JSR ecl_pbox
    JSR bw_enemy
    BCC tlp_r
    LDA #ET_NONE
    STA ETYP,X
    LDX #3
tlp_b:
    LDA PXL,X
    STA DZSXL,X
    DEX
    BPL tlp_b
    LDA #3
    JSR s3_dzb                ; A drops of blood
    LDA #DZ_SPAWN
    JMP area2
tlp_p:                        ; the player's x or y (X 0, 2) - 4 + rand(0,8) to the spark's
    TXA
    PHA
    LDA #9
    JSR lr_rand
    STA MT0
    PLA
    TAX
    LDA PXL,X
    SEC
    SBC #4
    PHP
    CLC
    ADC MT0
    STA DZSXL,X
    LDA PXH,X
    ADC #0
    PLP
    SBC #0
    STA DZSXH,X
tlp_r:
    RTS
tlp_rand:                     ; MT0 = 16 * rand(4,8)
    LDA #5
    JSR lr_rand
    CLC
    ADC #4
    ASL A
    ASL A
    ASL A
    ASL A
    STA MT0
    RTS
tlp_o:                        ; TLXL,X - 4, or + 4 (A 1): A, X its high byte
    TAY
    LDA TLXL+1,X
    PHA
    LDA TLXL,X
    CPY #0
    BEQ tlp_ol
    CLC
    ADC #4
    TAY
    PLA
    ADC #0
    TAX
    TYA
    RTS
tlp_ol:
    SEC
    SBC #4
    TAY
    PLA
    SBC #0
    TAX
    TYA
    RTS

; ---- R9: more runs that stood in several places (build/harness/patch_r9.py). Each leaves A, X, Y
; and the flags as the run did ----
s3_dzb:                       ; A drops of blood
    STA DZSN
    LDA #DZ_BLOOD
    STA DZSK
    RTS
s3_pyh:                       ; slot X's y = A and the player's high byte
    STA EYL,X
    LDA PYH
    SBC #0
    STA EYH,X
    RTS
s3_sk2:                       ; SKT2:3 = SKT0:1 x 2
    LDA SKT0
    ASL A
    STA SKT2
    LDA SKT1
    ROL A
    STA SKT3
    RTS
s3_slow:                      ; slot EK not fast; its wall turn
    LDX EK
    LDA ECFL,X
    AND #$FF-SKF_FAST
    STA ECFL,X
    JMP sk_wturn
s3_m160:                      ; MT0:Y less 160, X the next; the third? (C)
    LDA MT0
    SBC #160
    STA MT0
    TYA
    SBC #0
    TAY
    INX
    CPX #3
    RTS
s3_vl0:                       ; slot X's speeds' low bytes and xVel's high byte 0
    LDA #0
    STA EVXL,X
    STA EVYL,X
    RTS
s3_sk4:                       ; SKT0:1 x 4
    ASL SKT0
    ROL SKT1
    ASL SKT0
    ROL SKT1
    RTS
s3_dv4:                       ; A:MT0 / 4
    LSR A
    ROR MT0
    LSR A
    ROR MT0
    RTS
s3_sx:                        ; SX = slot X's x / 2
    LDA EXH,X
    LSR A
    STA SXH
    LDA EXL,X
    ROR A
    STA SXL
    RTS
s3_hbag:                      ; the held thing a shop's? (C clear)
    LDX HOLD
    DEX
    LDA ETYP,X
    SEC
    SBC #ET_BBAG
    CMP #25
    RTS
s3_mtx:                       ; MT = A and slot X's x's high byte; A = MT0
    STA MT0
    LDA EXH,X
    ADC #0
    STA MT1
    LDA MT0
    SEC
    RTS
s3_xc8m:                      ; MT = EXC + 8
    JSR s3_xc8
    STA MT0
    LDA EXCH
    ADC #0
    STA MT1
    RTS
s3_x4:                        ; MT1 = the high byte of A:MT0 x 2; 4 or more? (C)
    STA MT1
    LDA MT0
    ASL A
    ROL MT1
    LDA MT1
    CMP #4
    RTS
