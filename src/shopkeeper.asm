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
    LDA #81
    JSR area2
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
    LDA PXL                     ;   message's: every shop but the Ankh's, none in the Mines)
    LDY PXH
    JSR sk_cellx
    STA SKT0
    LDA EXCL
    LDY EXCH
    JSR sk_cellx
    CMP SKT0
    BNE ski_r
    LDA PYL
    LDY PYH
    JSR sk_celly
    STA SKT0
    LDA EYCL
    LDY EYCH
    JSR sk_celly
    CMP SKT0
    BNE ski_r
    LDA #32
    JSR en_rand
    CLC
    ADC #1
    STA SKWEL
    LDX #M_WELCOME              ; WELCOME TO ...'S ...!
    LDA #81
    JSR area2
ski_r:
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
    SEC                         ;   at most 3
    SBC #16
    STA MT0
    TYA
    SBC #0
    BCC skcx_0
    TAY
    LDX #0
skcx_l:
    LDA MT0
    CMP #160
    TYA
    SBC #0
    BCC skcx_r
    LDA MT0
    SBC #160
    STA MT0
    TYA
    SBC #0
    TAY
    INX
    CPX #3
    BCC skcx_l
skcx_r:
    TXA
    LDX EK
    RTS
skcx_0:
    LDA #0
    RTS
sk_celly:                       ; (A, Y: y) its room row: y < 144: 0, else (y - 16) / 128,
    SEC                         ;   at most 4
    SBC #16
    STA MT0
    TYA
    SBC #0
    BCC skcx_0
    STA MT1
    LDA MT0
    ASL A
    ROL MT1
    LDA MT1
    CMP #4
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
    LDX EK
    LDA ECFL,X
    AND #$FF-SKF_FAST
    STA ECFL,X
    JSR sk_wturn
    LDA EFACE,X
    BNE skw_r
    LDA #$FF                    ; facing left: (x - 1, y)
    LDY #0
    JSR ept_solid
    BNE skw_l
    JSR sk_pause
skw_l:
    LDA #$F1                    ; xVel -1.5
    JMP skw_v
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
    LDA SKANG                   ; the first time: every item's cost 0 (the shop's bags
    BNE ska_a                   ;   made slots: picked up by touch)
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
    STA MT0
    LDA EYCH
    ADC #0
    STA MT1
    LDA MT0
    CMP PYL
    LDA MT1
    SBC PYH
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
    EOR #$FF
    CLC
    ADC #1
    LDX EK
    JSR sk_yset
ska_air:
    LDX EK                      ; in the air, the player below y + 8: xVel +-1.5
    LDA BFB
    BNE ska_d
    LDA EYCL
    CLC
    ADC #8
    STA MT0
    LDA EYCH
    ADC #0
    STA MT1
    LDA MT0
    CMP PYL
    LDA MT1
    SBC PYH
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
    LDA SKCRIME
    ORA #$80
    STA SKCRIME
    LDA #4
    JSR en_rand
    CLC
    ADC #1
skd_n:
    PHA
    LDA EXCL
    CLC
    ADC #8
    STA TRMXL
    LDA EXCH
    ADC #0
    STA TRMXH
    LDA EYCL
    CLC
    ADC #8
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
    LDA EXCL                    ; oShotgun at (x + 8, y + 8)
    CLC
    ADC #8
    STA IMQXL
    LDA EXCH
    ADC #0
    STA IMQXH
    LDA EYCL
    CLC
    ADC #8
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
    LDA #0
    STA EVXL,X
    STA EVYL,X
    PLA                         ; xVel: rand(4,6), - with his xVel below 0
    CLC
    ADC #4
    STX SKT0
    LDX EK
    LDY EVXH,X
    LDX SKT0
    CPY #$80
    BCC skg_x
    EOR #$FF
    CLC
    ADC #1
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
    LDA SKCRIME
    ORA #$80
    STA SKCRIME
    LDA ESTAT,X
    CMP #SK_STUN
    BCS skc_r
    JSR sk_gun
skc_r:
    CLC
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
    STA MT0
    LDA EYH,X
    ADC #0
    STA MT1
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
    LDA EXL,X                   ; the player left of x + 8: xVel + 1, else - 1
    CLC
    ADC #8
    STA MT0
    LDA EXH,X
    ADC #0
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
    LDA #1                      ; a drop of blood at the player
    STA DZSN
    LDA #DZ_BLOOD
    STA DZSK
    LDA PXL
    STA DZSXL
    LDA PXH
    STA DZSXH
    LDA PYL
    STA DZSYL
    LDA PYH
    STA DZSYH
    JSR dmz_go
    LDA PLIFE                   ; a life off, if any left
    BEQ skl_hs
    BMI skl_hs
    DEC PLIFE
skl_hs:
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
    JMP skl_ts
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
    LDA #1                      ; stunned, not bounced (wallHurt 1: later)
    STA STUNNED
    LDA #0
    STA BOUNCED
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
skn_l:
    SBC SKNF,Y
    CMP SKNF,Y
    BCS skn_l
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
    LDA SKPW,Y
    STA EN0PW,X
    LDA SKPG,Y
    STA EN0PG,X
    RTS

; ---- drawn (slot EK; the fixed bank's en_draw): at x / 2, the throw's frames (24 wide,
; origin 4; mirrored at x + 16) from x - 4 in both facings ----
sk_draw:
    LDX EK
    LDA EXH,X
    LSR A
    STA SXH
    LDA EXL,X
    ROR A
    STA SXL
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
    EOR #$FF
    CLC
    ADC #1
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
    LDA EXCL
    CLC
    ADC #8
    STA MT0
    LDA EXCH
    ADC #0
    STA MT1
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
    LDA EXCL
    CLC
    ADC #8
    STA MT0
    LDA EXCH
    ADC #0
    STA MT1
    JMP skp_s
sk_pdx8c:                       ; (the collision phase: the slot's x)
    LDX EK
    LDA EXL,X
    CLC
    ADC #8
    STA MT0
    LDA EXH,X
    ADC #0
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
    LDA EYCL
    CLC
    ADC #8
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
    CLC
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
    CLC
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
    CLC
    ADC EXCL
    STA DZSXL
    LDA EXCH
    ADC #0
    STA DZSXH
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
    EOR #$FF
    CLC
    ADC #1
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
    LDA EYCL
    CLC
    ADC #8
    STA EYL,X
    LDA EYCH
    ADC #0
    STA EYH,X
    LDA SKT0
    STA EVXH,X
    LDA SKT1
    STA EVYL,X
    LDA SKDL
    STA EVYH,X
    LDA #1
    STA EACT,X
    STA SKBUL
    LDA #$80                    ; (made among the steps: its own from the next)
    STA ESTAT,X
    LDA BLH
    STA EN0GLO,X
    LDA BLH+1
    STA EN0PW,X
    LDA BLH+2
    STA EN0PG,X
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
    LDA EVXH,X
    CLC
    ADC EXCL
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
    LDA BB0L
    CLC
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
    LDA PLIFE
    BEQ skp2_l
    BMI skp2_l
    SEC
    SBC #4
    STA PLIFE
skp2_l:
    LDX EK
    LDA #0
    STA XVL
    STA YVL
    LDA EVXH,X
    STA XVH
    LDA #$FC
    STA YVH
    LDA #1
    STA DZSN
    LDA #DZ_BLOOD
    STA DZSK
    LDA PXL
    STA DZSXL
    LDA PXH
    STA DZSXH
    LDA PYL
    STA DZSYL
    LDA PYH
    STA DZSYH
    JSR dmz_go
    LDA #1
    STA STUNNED
    LDA #20
    STA STUNT
    LDA #SN_HURT
    JSR sfx_req
    JMP skc_gone

skc_sol:                        ; a solid at a corner of its box: a smoke puff at (x, y),
    JSR en_load                 ;   the hit sound; gone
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
    STA DZSXL
    LDA EXH,X
    ADC #0
    STA DZSXH
    LDA EYL,X
    STA DZSYL
    LDA EYH,X
    STA DZSYH
    JSR dmz_go
    LDA #SN_HIT
    JSR sfx_req
skc_gone:
    LDX EK
    LDA #ET_NONE
    STA ETYP,X
    SEC
    RTS

IMQXL      = $4F0C            ; (src/items.asm's: im_make's place, kind; SKT0 .. SKDL's bytes)
IMQXH      = $4F0D
IMQYL      = $4F0E
IMQYH      = $4F0F
IMQK       = $4F10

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
    LDA EHP,Y                   ; hp > 0, ATTACK, no gun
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
skg_no:
    RTS

SKROOM     = EN0RL            ; his shop's room (column + row * 4; the start table, free
                              ;   after en_init)

; ---- oBomb's step's end (bank 1's bomb_step, slot EK the bomb, its x, y in EXC, EYC):
; armed (every bomb slot is), in the shop's room, distance_to_object(oShopkeeper) < 96:
; scrShopkeeperAnger(2): not dead, not angered: ATTACK, thiefLevel + 2 (+ 3 if a thief
; already) ----
sk_bomb:
    LDY #0
skb2_l:
    CPY NEN
    BCC skb2_1
    RTS
skb2_1:
    LDA ETYP,Y
    CMP #ET_SHOP
    BEQ skb2_k
    INY
    JMP skb2_l
skb2_q:
    LDX EK
    RTS
skb2_k:
    LDA ECFL,Y                  ; not dead, not angered
    AND #SKF_DEAD
    ORA SKANG
    BNE skb2_q
    STY SKT3
    LDA EXCL                    ; the bomb's room: its x, y (the slot keeps x - 4, y - 4)
    CLC
    ADC #4
    PHA
    LDA EXCH
    ADC #0
    TAY
    PLA
    JSR sk_cellx
    STA MT2
    LDA EYCL
    CLC
    ADC #4
    PHA
    LDA EYCH
    ADC #0
    TAY
    PLA
    JSR sk_celly
    ASL A
    ASL A
    ORA MT2
    LDY SKT3
    CMP SKROOM,Y
    BNE skb2_q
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
    LDA EK                      ; sk_dist from him: his slot as EK, his x, y in EXC, EYC
    PHA
    LDA EXCL
    PHA
    LDA EXCH
    PHA
    LDA EYCL
    PHA
    LDA EYCH
    PHA
    LDY SKT3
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
    LDX EK                      ; (his slot: X from here; sk_dist2 used SKT0 .. SKT3)
    PLA
    STA EYCH
    PLA
    STA EYCL
    PLA
    STA EXCH
    PLA
    STA EXCL
    PLA
    STA EK
    LDA SKDH                    ; dist < 96: dist^2 < $2400
    CMP #$24
    BCS skb2_r
    LDA #SK_ATTACK              ; angered
    STA ESTAT,X
    LDA SKCRIME
    AND #$7F
    CLC
    ADC #2
    CMP #3
    BCC skb2_t
    ADC #0                      ; (a thief already: + 3; carry set here)
skb2_t:
    STA MT2
    LDA SKCRIME
    AND #$80
    ORA MT2
    STA SKCRIME
    LDX #2                      ; TERRORIST! (a murderer: his crimes)
    LDA #84
    JSR area2
skb2_r:
    LDX EK
    RTS

; ---- the player in his room (scrGetRoomX, scrGetRoomY of both): Z set ----
sk_hs:                          ; carry set: something for sale held (bank 4's kz_hsale)
    LDA #96
    JMP area2
sk_sameroom:
    LDA PXL
    LDY PXH
    JSR sk_cellx
    STA SKT0
    LDA EXCL
    LDY EXCH
    JSR sk_cellx
    CMP SKT0
    BNE sksr_r
    LDA PYL
    LDY PYH
    JSR sk_celly
    STA SKT0
    LDA EYCL
    LDY EYCH
    JSR sk_celly
    CMP SKT0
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
    LDX EK
    LDA ECFL,X
    AND #$FF-SKF_FAST
    STA ECFL,X
    JSR sk_wturn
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
    LDA #78                     ; dist in 8.8 (SKT1.SKT0: bank 4's sk_sqrt)
    JSR area2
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
    LDA SKT0                    ; else * 3 / 32
    ASL A
    STA SKT2
    LDA SKT1
    ROL A
    STA SKT3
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
