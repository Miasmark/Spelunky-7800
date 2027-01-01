;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
; The player: the original's platform engine (oPlayer1's step around
; characterStepEvent, moveTo, the ledge-flip's Animation End). docs/GAME.md.
;
; Step 1a: running, variable jumps, gravity, landing, walls, ceilings, looking up.
; Step 1b: ladders and their tops (ledges to stand on), hanging on ledges,
; ducking, the ledge-flip. Push blocks are solid cells here: moving them is next.
;
; Positions are the original's pixels (16 a tile, 16 bits). Speeds and accelerations
; are 8.8 fixed point, signed. One call is one step of the original (30 a second).
; The parts follow characterStepEvent's order; each is marked with its lines.
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

ST_STAND   = 10
ST_RUN     = 11
ST_DUCK    = 12
ST_LOOK    = 13
ST_CLIMB   = 14
ST_JUMP    = 15
ST_FALL    = 16
ST_HANG    = 23
ST_DTH     = 24               ; DUCKTOHANG: the ledge-flip

K_A        = $20              ; the attack (button 2)
K_L        = $01              ; KEYS bits
K_R        = $02
K_U        = $04
K_D        = $08
K_J        = $10
K_I        = $40              ; (KPRS) the original's attack on an item: src/items.asm
K_P        = $80              ; (KPRS) the pay key: up + button 2 holding goods for sale

; the player's other variables, in RAM
HANGC      = $1F00            ; hangCount
LADT       = $1F01            ; ladderTimer
CLAD       = $1F02            ; colLadder
CPB        = $1F03            ; colPlatBot
CPL        = $1F04            ; colPlat
GRAVF      = $1F05            ; grav: 1, or 0 while hanging and flipping
IMSL       = $1F06            ; image_speed (8.8, at most 1: kept from step to step, as the
IMSH       = $1F07            ;   original's; image_index is ANIM, in every state)
AWRAP      = $215C            ; the frames the last wrap took off ANIM (0: none; pe_len)
XPRL       = $1F08            ; xPrev, yPrev (line 60)
XPRH       = $1F09
YPRL       = $1F0A
YPRH       = $1F0B
LADXL      = $1F0C            ; a ladder found: its cell's x, y
LADXH      = $1F0D
LADYL      = $1F0E
LADYH      = $1F0F
PTXL       = $1F10            ; a point to test
PTXH       = $1F11
PTYL       = $1F12
PTYH       = $1F13
YFRIC      = $1F14            ; yFric x 256: 0 stands for 1.0
CMASK      = $1F15            ; the map bit a collision line tests
VTOP       = $1F16            ; the bounds' top for a side line: TBOFF, or TBOFF-5 moving
PINX       = $1F17            ; a tested point's x within its cell
T1         = $1F18
CXM6       = $1FB0            ; this step's cells for the collision flags: the columns of
CXM5       = $1FB1            ;   x-6, x-5, x+4, x+5 and the rows of y-TBOFF, y-TBOFF-1,
CXP4       = $1FB2            ;   y+7, y+8 (pl_cells)
CXP5       = $1FB3
RYT        = $1FB4
RYT1       = $1FB5
RYB7       = $1FB6
RYB8       = $1FB7
PSPR       = $1F19            ; the sprite the original shows (SP_*): its box for
                              ;   instance_place (characterSprite, at the step's end)
FDRAW      = $1F1A            ; facing at the last draw: 1 mirrors the box (image_xscale)
PUSHT      = $1F1B            ; pushTimer
BXL        = $1F1C            ; a box's x offsets, mirrored if need be
BXR        = $1F1D

SP_STAND   = 0                ; the sprites (PBL/PBR/PBT/PBB: their boxes)
SP_WHOA    = 1
WHOAMAX    = 30               ; whoaTimerMax (im_keys, and pl_pad's test before it)
SP_RUN     = 2
SP_LOOKRUN = 3
SP_DUCK    = 4
SP_CRAWL   = 5
SP_LOOK    = 6
SP_JUMP    = 7
SP_FALL    = 8
SP_HANG    = 9
SP_PUSH    = 10
SP_CLIMB   = 11
SP_DTH     = 12
SP_STUN    = 13               ; stunned and dead (lines 2066-2079): sStunL, sDieL,
SP_DIE     = 14               ;   sDieLBounce, sDieLFall, sDieLL, sDieLR
SP_DIEB    = 15
SP_DIEF    = 16
SP_DIELL   = 17
SP_DIELR   = 18
SP_ATTACK  = 19               ; sAttackLeft: whipping (its 11 frames from ANIM)
SP_CLIMBR  = 20               ; sClimbUp2: climbing a rope (12 frames; its box 2 higher)
WHIP       = $4E1A            ; whipping (oPlayer1): 1; 2 with the machete (its slot hidden)
RUNH       = $4E1B            ; runHeld (to 255)
RUNK       = $4E1C            ; runKey
WFRONT     = $4E1D            ; oWhip: 0 none, else its kind + 1 (0 right, 1 left); oSlash:
                              ;   5 right, 6 left, + 16 x its steps left; oMattockHit 9, 10
WPRE       = $4E1E            ; oWhipPre: a bit each, 4, 2, 1, gone (the mattock's: up to 3)
WPK        = $4E1F            ; ... its kind (2 behind facing right, 3 facing left; 6, 7
                              ;   the machete's; 10, 11 the mattock's)
CANTJ      = $5FE7            ; cantJump: the steps left with no jump (the mattock's 20)
DOWNT      = $4E22            ; steps down has been held (to 255)
BDT        = $4E23            ; (pl_bomb's)
BURN       = $4E4A            ; burning (steps left)
PHIDE      = $4E4B            ; the player hidden (visible = false: life under -99)
RCNT       = $4E4C            ; the ropes made this level (at most RPMAX)
VIEWC      = $4E4F            ; viewCount (looking up or down)
SPKF       = $4E80            ; y's fraction (a dead body sinking into spikes)
TTN        = $4E8D            ; the arrow traps' trigger boxes (src/mines.asm)
TTINIT     = $4E8E            ; ... made (the level's first step)
RDI        = $4E4D            ; (rope_draw's rope and segment)
RDJ        = $4E4E
RDZ        = $4E70            ;   (its zone, the segments left)
RDN        = $4E71
RPMAX      = 16
RPXL       = $4E50            ; each rope: its x (oRope's: the top's - 8), the top's y,
RPXH       = $4E60            ;   its segments (y + 8i, i = 1 .. n)
RPYL       = $7320            ; (past the ghost's frames; the generator clears these
RPYH       = $7330            ;   three: only RCNT says which are there)
RPN        = $69F0
RBX0L      = $4E78            ; rope_box's box (inclusive)
RBX0H      = $4E79
RBX1L      = $4E7A
RBX1H      = $4E7B
RBY0L      = $4E7C
RBY0H      = $4E7D
RBY1L      = $4E7E
RBY1H      = $4E7F

; the player's life and hurt (CPU bank RAM: reset sets them)
PLIFE      = $4DE0            ; global.plife, signed
INVINC     = $4DE1            ; invincible (steps)
BLINK      = $4DE2            ; blink (steps)
STUNNED    = $4DE3
DEAD       = $4DE4
STUNT      = $4DE5            ; stunTimer
FALLT      = $4DE6            ; fallTimer (at most 255)
BOUNCED    = $4DE7
BLTOG      = $4DE8            ; blinkToggle: 1 shown dim (the draw's)
KRAW       = $4DE9            ; the stick and button this step (K_*)
PSTRT      = $4DED            ; the player's yVel run (vgrav), and what vgrav last wrote
PVGL       = $4DEE
PVGH       = $4DEF
VN         = $4DEA            ; vscale's work
VD         = $4DEB
VSG        = $4DEC

pl_step:
    INC TIMEL                   ; oGame.time: moveTo spreads fractions by it
    BNE ps_t
    INC TIMEH
ps_t:
    LSR WPRE                    ; oWhipPre's alarm[0] (the alarm phase): gone at 0
    JSR pl_pad                  ; the gamepad (oGamepad, every step): pressed, released
    LDA BOWN                    ; line 302: a bomb arrow in the bow (bank 3's ba_hand)
    CMP #64
    BCC ps_noba
    LDA #138
    JSR dm_call
ps_noba:
    JSR pl_hidden               ; line 337: dead and hidden: still (it sinks a pixel a step)
    JSR pl_burn                 ; line 462: burning (its flames' numbers)
    JSR pl_active               ; oPlayer1's lines 515-571: the stun's timer, the fall's
    LDA STUNNED                 ;   timer, the long drop
    ORA DEAD
    BEQ ps_live
    LDA PST                     ; (line 594) stunned or dead: standing, unless ducking
    CMP #ST_DUCK                ;   or in the ledge-flip
    BEQ ps_still
    CMP #ST_DTH
    BEQ ps_still
    LDA #ST_STAND
    STA PST
ps_still:
    LDA BOWN                  ; (line 606) the bow drawn: it shoots, from where he was hit
    BEQ ps_nobow
    LDA #132
    JSR dm_call
ps_nobow:
    JSR pl_adv                ; (the step's advance: the engine is skipped)
    LDA #0                    ; lines 602-658: the bounces (bank 0's pl_still)
    JSR b0_call
    JMP pl_after
ps_live:
    LDA PST                     ; the ledge-flip: oPlayer1 skips the engine while it
    CMP #ST_DTH                 ;   plays (its step's line 590)
    BNE ps_eng
    JSR flip_anim
    JMP pl_after
ps_eng:
    JSR ps_engine
pl_after:
    LDA #73                    ;@PROF
    STA MARK                  ;@PROF
    LDA STUNNED                 ; line 658: not stunned or dead: looking up and down
    ORA DEAD
    BNE pa_nolook
    JSR pl_look
pa_nolook:
    LDA WHIP                    ; lines 688-811: the whip, its back swing, the machete's
    ORA WFRONT                  ;   (bank 0's wh_step)
    ORA WPRE
    BEQ pa_nowh
    LDA #111
    JSR b0_call
pa_nowh:
    JSR pl_rope                 ; line 1318: a rope
    JSR pl_bomb                 ; line 1410: a bomb
    LDA #74                    ;@PROF
    STA MARK                  ;@PROF
    LDA #SH_IMUSE               ; line 1476: an item picked up, thrown, put down
    JSR th_call
    LDA #75                    ;@PROF
    STA MARK                  ;@PROF
    JSR pl_attack               ; line 1450: the attack; its Animation End
    LDX HOLD                    ; lines 1736-1752: a bow held (bank 3's bow_step)
    BEQ pa_nobow
    LDA ETYP-1,X
    CMP #ET_BOW
    BNE pa_nobow
    LDA #129
    JSR dm_call
pa_nobow:
    JSR pl_gib                  ; lines 1757-1763: life under -99 hides the player;
    BNE pa_nohaz                ;   the hazards only while shown
    JSR pl_crush                ; line 1765: crushed
    BNE pa_nohaz
    JSR AREA_ARROW              ; line 1786: an arrow
    JSR AREA_BLAST              ; line 1887: in an explosion
    JSR AREA_SPIKE              ; line 1955: spikes
pa_nohaz:
    LDA STUNNED
    ORA DEAD
    BEQ pa_nohd
    LDA PARAO                   ; line 2013: stunned or dead, the parachute off (bank 0)
    BEQ pa_nopa
    LDA #99
    JSR b0_call
pa_nopa:
    LDA HOLD                    ; line 1987: hurt this step with a thing held: it flies off
    BEQ pa_nohd
    LDA #SH_IMHURT
    JSR th_call
pa_nohd:
    JSR pl_hurtspr              ; lines 2010-2079: the stun's and death's sprites
    JSR AREA_SPKD               ; line 2083: dead on spikes
    JSR pl_died                 ; line 2124: no life left
    JSR pl_wrap                 ; GM8's wrap of image_index, by the step's last sprite
    JMP pl_count                ; line 2201: invincibility and blink

; ---- GM8's advance: image_index += image_speed ----
pl_adv:
    LDA ANIML
    CLC
    ADC IMSL
    STA ANIML
    LDA ANIMH
    ADC IMSH
    STA ANIMH
    RTS

; ---- GM8's wrap: image_index past the sprite's frames loses them, once (an index left
; over from a longer sprite can stay past a shorter one's end). AWRAP: what it took ----
pl_wrap:
    LDX PSPR
    LDA #0
    STA AWRAP
    LDA ANIMH
    CMP PNFR,X
    BCC pwr_r
    SBC PNFR,X
    STA ANIMH
    LDA PNFR,X
    STA AWRAP
pwr_r:
    RTS
ps_engine:
    LDA #10                    ;@PROF
    STA MARK                  ;@PROF
    JSR blk_near                ; the push blocks this step's tests take in
    LDA PXL                     ; xPrev, yPrev
    STA XPRL
    LDA PXH
    STA XPRH
    LDA PYL
    STA YPRL
    LDA PYH
    STA YPRH

; ---- keys (lines 9-60) ----
    LDA #11                    ;@PROF
    STA MARK                  ;@PROF
    LDA CANTJ                   ; cantJump (characterStepEvent 42): no jump (bank 0)
    BEQ ps_jok
    LDA #120
    JSR b0_call
ps_jok:
    LDA KRAW                    ; the stick and button this step (pl_pad)
    STA KEYS
    LDA KEYS                    ; kLeftPushedSteps, kRightPushedSteps
    AND #K_L
    BEQ ps_nl
    INC KLPS
    BNE ps_l1
    DEC KLPS
    JMP ps_l1
ps_nl:
    STA KLPS
ps_l1:
    LDA KEYS
    AND #K_R
    BEQ ps_nr
    INC KRPS
    BNE ps_r1
    DEC KRPS
    JMP ps_r1
ps_nr:
    STA KRPS
ps_r1:

; ---- collisions (lines 91-116) ----
    LDA #12                    ;@PROF
    STA MARK                  ;@PROF
    JSR pl_flags                ; colLeft, colRight, colTop, colBot, the ledges
; ---- the run key (lines 117-129): the attack held while not whipping (no run key on the
; pad: checkRun is never true) ----
    LDA #0
    STA RUNK
    LDA KEYS
    AND #K_A
    BEQ rk_n
    LDA WHIP
    BNE rk_n
    INC RUNH
    BNE rk_1
    DEC RUNH
rk_1:
    LDA #1
    STA RUNK
rk_n:
    LDA RUNK
    BEQ rk_0
    LDA KEYS
    AND #K_L+K_R
    BNE rk_d
rk_0:
    LDA #0
    STA RUNH
rk_d:

; ---- running (lines 131-177), not climbing or hanging ----
    LDA #13                    ;@PROF
    STA MARK                  ;@PROF
    LDA PST
    CMP #ST_CLIMB
    BEQ ps_norun
    CMP #ST_HANG
    BNE ps_run
ps_norun:
    JMP ps_ladders
ps_run:
    LDA KREL                    ; a released key nudges a stopped player half a pixel
    AND #K_L
    BEQ ps_rl
    JSR xv_small
    BCC ps_rl
    LDA XAL
    SBC #$80
    STA XAL
    LDA XAH
    SBC #0
    STA XAH
ps_rl:
    LDA KREL
    AND #K_R
    BEQ ps_rr
    JSR xv_small
    BCC ps_rr
    LDA XAL
    CLC
    ADC #$80
    STA XAL
    LDA XAH
    ADC #0
    STA XAH
ps_rr:
    LDA KEYS                    ; left and not right
    AND #K_L+K_R
    CMP #K_L
    BNE ps_runr
    LDA CSL                     ; a push block: on the ground, not ducking, push
    BEQ ps_lnorm
    JSR on_ground
    BCC ps_fl
    LDA PST
    CMP #ST_DUCK
    BEQ ps_fl
    DEC XAH                     ; xAcc -= 1, pushTimer += 10
    JSR push10
    JMP ps_fl
ps_lnorm:
    LDA KLPS
    CMP #3
    BCC ps_fl
    LDA PFACE
    BEQ ps_accl
    JSR xv_small
    BCC ps_fl
ps_accl:
    LDA XAH                     ; xAcc -= runAcc (3)
    SEC
    SBC #3
    STA XAH
ps_fl:
    LDA #0
    STA PFACE
ps_runr:
    LDA KEYS                    ; right and not left
    AND #K_L+K_R
    CMP #K_R
    BNE ps_ladders
    LDA CSR
    BEQ ps_rnorm
    JSR on_ground
    BCC ps_fr
    LDA PST
    CMP #ST_DUCK
    BEQ ps_fr
    INC XAH                     ; xAcc += 1, pushTimer += 10
    JSR push10
    JMP ps_fr
ps_rnorm:
    LDA CSL                     ; (the original: kRightPushedSteps > 2 or colSolidLeft)
    BNE ps_rok
    LDA KRPS
    CMP #3
    BCC ps_fr
ps_rok:
    LDA PFACE
    BNE ps_accr
    JSR xv_small
    BCC ps_fr
ps_accr:
    LDA XAH
    CLC
    ADC #3
    STA XAH
ps_fr:
    LDA #1
    STA PFACE

; ---- ladders (lines 185-236) ----
ps_ladders:
    LDA #14                    ;@PROF
    STA MARK                  ;@PROF
    LDA PST
    CMP #ST_CLIMB
    BEQ ps_climb
    LDA LADT
    BEQ ps_nolad
    DEC LADT
ps_nolad:
    JMP ps_grav
ps_climb:
    LDA #10
    STA LADT
    LDA #0                      ; on a ladder: x to its middle
    STA KJUMPED
    STA CAPEO
    LDY #0
    JSR pt_ladder
    BEQ ps_c0
    JSR pt_mid
ps_c0:
    LDA KEYS
    AND #K_L
    BEQ ps_c1
    LDA #0
    STA PFACE
    BEQ ps_c2
ps_c1:
    LDA KEYS
    AND #K_R
    BEQ ps_c2
    LDA #1
    STA PFACE
ps_c2:
    LDA KEYS
    AND #K_U
    BEQ ps_cdown
    LDA #0                      ; up: a ladder (or its top) 8 above
    LDY #$F8
    JSR pt_ladder_or_top
    BEQ ps_cjump
    LDA YAL                     ; yAcc -= climbAcc (0.6)
    SEC
    SBC #154
    STA YAL
    LDA YAH
    SBC #0
    STA YAH
    JSR ps_csnd
    JMP ps_cjump
ps_cdown:
    LDA KEYS
    AND #K_D
    BEQ ps_cjump
    LDA #0                      ; down: a ladder (or its top) 8 below
    LDY #8
    JSR pt_ladder_or_top
    BEQ ps_cfall
    LDA YAL
    CLC
    ADC #154
    STA YAL
    LDA YAH
    ADC #0
    STA YAH
    JSR ps_csnd
    JMP ps_cbot
ps_cfall:
    LDA #ST_FALL
    STA PST
ps_cbot:
    LDA CB
    BEQ ps_cjump
    LDA #ST_STAND
    STA PST
ps_cjump:
    LDA KPRS                    ; jump off: +-departLadderXVel (4), departLadderYVel (-4)
    AND #K_J
    BEQ ps_grav
    LDA WHIP                    ; (not while whipping)
    BNE ps_grav
    JSR sf_xv0                ; xVel 0 (A 0)
    LDA KEYS
    AND #K_L
    BEQ ps_cj1
    LDA #$FC
    STA XVH
    BNE ps_cj2
ps_cj1:
    LDA KEYS
    AND #K_R
    BEQ ps_cj2
    LDA #4
    STA XVH
ps_cj2:
    LDA YAH
    SEC
    SBC #4
    STA YAH
    LDA #ST_JUMP
    STA PST
    LDA #0
    STA JBREL
    STA JTIME
    LDA #5
    STA LADT

; ---- gravity (lines 238-241) ----
ps_grav:
    LDA #15                    ;@PROF
    STA MARK                  ;@PROF
    JSR in_air
    BCC ps_land
    LDA YAL
    CLC
    ADC GINL
    STA YAL
    LDA YAH
    ADC GINH
    STA YAH

; ---- landed, walked off, ceiling, walls (lines 243-276) ----
ps_land:
    LDA #16                    ;@PROF
    STA MARK                  ;@PROF
    LDA CB                      ; on a solid or a ledge
    ORA CPB
    BEQ ps_off
    JSR in_air
    BCC ps_ld2
    LDA YVH                     ; yVel >= 0
    BMI ps_ld2
    LDA CPL                     ; not inside a ledge, or on a solid
    BEQ ps_ld1
    LDA CB
    BEQ ps_ld2
ps_ld1:
    LDA #0
    STA YVL
    STA YVH
    STA YAL
    STA YAH
    LDA #ST_RUN
    STA PST
ps_ld2:
    LDA CPL                     ; (colBot or colPlatBot) and not colPlat: yVel = 0
    BNE ps_off
    LDA #0
    STA YVL
    STA YVH
ps_off:
    LDA CB                      ; walked off: no solid, and no ledge (or inside one)
    BNE ps_ceil
    LDA CPB
    BEQ ps_off1
    LDA CPL
    BEQ ps_ceil
ps_off1:
    JSR on_ground
    BCC ps_ceil
    JSR sf_fall               ; yAcc += grav
    LDA #1
    STA KJUMPED
    LDA EQF                     ; gloves: hangCount = 5 (line 263)
    AND #$02
    BEQ ps_ceil
    LDA #5
    STA HANGC
ps_ceil:
    LDA CT
    BEQ ps_walls
    LDA PST
    CMP #ST_JUMP
    BNE ps_walls
    LDA YVL                     ; yVel = abs(yVel * 0.3)
    STA MT0
    LDA YVH
    STA MT1
    LDA #77
    JSR mul88
    JSR abs_mt
    LDA MT0
    STA YVL
    LDA MT1
    STA YVH
ps_walls:
    LDA PFACE
    BNE ps_wr
    LDA CL
    BEQ ps_jump
    BNE ps_wstop
ps_wr:
    LDA CR
    BEQ ps_jump
ps_wstop:
    JSR sf_xv0                ; xVel 0 (A 0)

; ---- jumping (lines 284-375) ----
ps_jump:
    LDA #17                    ;@PROF
    STA MARK                  ;@PROF
    LDA EQF                     ; the cape, the jetpack (bank 0's eq_jump): kJumped, the
    AND #$60                    ;   thrust
    BEQ ps_jnoe
    LDA #87
    JSR b0_call
    BCC ps_jnoe
    JMP ps_jt
ps_jnoe:
    LDA KPRS                    ; the jump pressed in a web (line 294): its own jump
    AND #K_J
    BEQ ps_jn
    JSR AREA_WEBJ
    BCS ps_jt
ps_jn:
    JSR on_ground
    BCC ps_jt
    LDA KPRS
    AND #K_J
    BEQ ps_jt
    LDA FALLT                   ; (line 338: only with fallTimer 0: not on the step he lands)
    BNE ps_jt
    LDA YAH                     ; yAcc += initialJumpAcc * 2 (-4)
    SBC #4
    STA YAH
    LDA #SN_JUMP               ; (sound)
    JSR sfx_req
    JSR abs_xv                  ; MT = |xVel|
    LDA MT1
    CMP #3
    BCC ps_jh
    BNE ps_j2
    LDA MT0
    BEQ ps_jh
ps_j2:
    LDA XVL
    ASL A
    STA MT0
    LDA XVH
    ROL A
    STA MT1
    JMP ps_jadd
ps_jh:
    LDA XVH
    CMP #$80                    ; arithmetic shift right
    ROR A
    STA MT1
    LDA XVL
    ROR A
    STA MT0
ps_jadd:
    LDA XAL
    CLC
    ADC MT0
    STA XAL
    LDA XAH
    ADC MT1
    STA XAH
    LDA EQF                     ; spring shoes: yAcc *= 1.5, grav as it was (line 357)
    AND #$08
    BEQ ps_jnsp
    LDA YAH
    CMP #$80
    ROR A
    TAX
    LDA YAL
    ROR A
    CLC
    ADC YAL
    STA YAL
    TXA
    ADC YAH
    STA YAH
    BNE ps_jsp                  ; (-6: always)
ps_jnsp:
    LDA #1                      ; grav = gravNorm
    STA GRAVF
ps_jsp:
    LDA #ST_FALL
    STA PST
    LDA #0
    STA JBREL
    STA JTIME
    STA PUSHT
ps_jt:
    LDA JTIME
    CMP #10
    BCS ps_jt1
    INC JTIME
ps_jt1:
    LDA KEYS
    AND #K_J
    BNE ps_jt2
    LDA #1
    STA JBREL
ps_jt2:
    LDA JBREL
    BEQ ps_jt3
    LDA #10
    STA JTIME
ps_jt3:
    LDA #0                      ; gravityIntensity = jumpTime / 10 * grav
    STA GINL
    STA GINH
    LDA GRAVF
    BEQ ps_look
    LDX JTIME
    LDA JGRAVL,X
    STA GINL
    LDA JGRAVH,X
    STA GINH

; ---- looking up (lines 382-392) ----
ps_look:
    LDA #18                    ;@PROF
    STA MARK                  ;@PROF
    LDA KEYS
    AND #K_U
    BEQ ps_nlook
    JSR on_ground
    BCC ps_hang
    LDA CLAD
    BNE ps_hang
    LDA XVL
    ORA XVH
    ORA XAL
    ORA XAH
    BNE ps_hang
    LDA #ST_LOOK
    STA PST
    JMP ps_hang
ps_nlook:
    LDA PST
    CMP #ST_LOOK
    BNE ps_hang
    LDA #ST_STAND
    STA PST

; ---- hanging (lines 394-537) ----
ps_hang:
    LDA #19                    ;@PROF
    STA MARK                  ;@PROF
    LDA CT
    BNE ps_hcount
    LDA HANGC                   ; hangCount 0, y > 16, not on the ground
    BNE ps_hcount
    LDA PYH
    BNE ps_h0
    LDA PYL
    CMP #17
    BCC ps_hcount
ps_h0:
    JSR on_ground
    BCS ps_hcount
    LDA KEYS                    ; pushing right into a wall with a ledge's corner
    AND #K_R
    BEQ ps_hl
    LDA CR
    BEQ ps_hl
    LDA #9
    JSR ledge_at
    BNE ps_grab
ps_hl:
    LDA KEYS
    AND #K_L
    BEQ ps_hcount
    LDA CL
    BEQ ps_hcount
    LDA #$F7                    ; -9
    JSR ledge_at
    BEQ ps_hcount
ps_grab:
    LDA #ST_HANG
    STA PST
    JSR snap8                   ; move_snap(1, 8)
    LDA #0
    STA YVL
    STA YVH
    STA YAL
    STA YAH
    STA GRAVF
ps_hcount:
    LDA HANGC
    BEQ ps_hst
    DEC HANGC
ps_hst:
    LDA PST
    CMP #ST_HANG
    BEQ ps_hanging
    LDA #1                      ; not hanging: grav = gravNorm
    STA GRAVF
    JMP ps_duck
ps_hanging:
    LDA #0
    STA KJUMPED
    STA CAPEO
    LDA KPRS
    AND #K_J
    BEQ ps_hlost
    LDA #1
    STA GRAVF
    LDA KEYS
    AND #K_D
    BEQ ps_hjump
    LDA #ST_FALL                ; down and jump: let go
    STA PST
    DEC YAH                     ; yAcc -= grav
    LDA EQF                     ; hangCount = 5, with gloves 10
    AND #$02
    BEQ ps_hdn
    LDA #5
ps_hdn:
    CLC
    ADC #5
    STA HANGC
    JMP ps_hlost
ps_hjump:
    LDA PFACE                   ; jump away from the wall: let go
    BEQ ps_hj1
    LDA KEYS
    AND #K_L
    BNE ps_hfall
    BEQ ps_hup
ps_hj1:
    LDA KEYS
    AND #K_R
    BEQ ps_hup
ps_hfall:
    LDA #ST_FALL
    STA PST
    DEC YAH
    JMP ps_hj3
ps_hup:
    LDA #ST_JUMP                ; jump up: -4, two pixels off the wall
    STA PST
    LDA YAH
    SEC
    SBC #4
    STA YAH
    LDA PFACE
    BEQ ps_hj2
    LDA PXL
    SEC
    SBC #2
    STA PXL
    LDA PXH
    SBC #0
    STA PXH
    JMP ps_hj3
ps_hj2:
    LDA PXL
    CLC
    ADC #2
    STA PXL
    LDA PXH
    ADC #0
    STA PXH
ps_hj3:
    LDA #3                      ; hangCountMax
    STA HANGC
ps_hlost:
    LDA PFACE                   ; the wall gone: fall (isCollisionLeft/Right(2))
    BNE ps_hlr
    JSR col_left2
    BNE ps_duck
    BEQ ps_hgone
ps_hlr:
    JSR col_right2
    BNE ps_duck
ps_hgone:
    LDA #1
    STA GRAVF
    LDA #ST_FALL
    STA PST
    DEC YAH
    LDA #4
    STA HANGC

; ---- ducking (lines 539-586) ----
ps_duck:
    LDA #20                    ;@PROF
    STA MARK                  ;@PROF
    LDA KEYS
    AND #K_D
    BEQ ps_ndk
    LDA WHIP                    ; (not while whipping: nor the un-duck below, down held)
    BEQ ps_dk0
    BNE ps_states
ps_dk0:
    JSR on_ground
    BCC ps_states
    LDA CB
    BEQ ps_dk1
    LDA #ST_DUCK
    STA PST
    BCS ps_states
ps_dk1:
    LDA CPB                     ; on a ledge: down the ladder below, or drop through
    BEQ ps_states
    LDY #16
    JSR ladder_near
    BCC ps_dk2
    JSR ladder_close
    BCC ps_states
    JSR to_ladder
    JMP ps_states
ps_dk2:
    INC PYL                     ; no ladder: y + 1, falling
    BNE ps_dk3
    INC PYH
ps_dk3:
    JSR sf_fall               ; falling, gravity on
    JMP ps_states
ps_ndk:
    LDA PST
    CMP #ST_DUCK
    BNE ps_states
    LDA #ST_STAND
    STA PST
    JSR sf_xv0                ; xVel 0 (A 0)
    STA XAL
    STA XAH

; ---- the state from the motion (lines 587-604) ----
ps_states:
    LDA #21                    ;@PROF
    STA MARK                  ;@PROF
    LDA PST
    CMP #ST_RUN
    BNE ps_s1
    LDA XVL
    ORA XVH
    ORA XAL
    ORA XAH
    BNE ps_s1
    LDA #ST_STAND
    STA PST
ps_s1:
    LDA PST
    CMP #ST_STAND
    BNE ps_s2
    LDA XAL
    ORA XAH
    BEQ ps_s2
    LDA #ST_RUN
    STA PST
ps_s2:
    LDA #8                      ; the top bound: -8, -6 while falling
    STA TBOFF
    JSR in_air
    BCC ps_cl
    LDA YVH
    BPL ps_s3
    LDA #ST_JUMP
    STA PST
    BCS ps_cl
ps_s3:
    ORA YVL
    BEQ ps_cl
    LDA #ST_FALL
    STA PST
    LDA #6
    STA TBOFF

; ---- onto a ladder (lines 606-634) ----
ps_cl:
    LDA #22                    ;@PROF
    STA MARK                  ;@PROF
    LDA LADT
    BNE ps_fric
    LDA #0                      ; colPointLadder: a ladder or its top at the player
    LDY #0
    JSR pt_ladder_or_top
    STA T1
    LDA KEYS
    AND #K_U
    BEQ ps_cl2
    LDA T1                      ; up, at a ladder
    BNE ps_cl4
    JSR in_air                  ; up, in the air, a ladder 8 above
    BCC ps_fric
    LDA #0
    LDY #$F8
    JSR pt_ladder
    BNE ps_cl4
    BEQ ps_fric
ps_cl2:
    LDA KEYS                    ; down, standing at a ladder's top, still
    AND #K_D
    BEQ ps_fric
    LDA T1
    BEQ ps_fric
    JSR on_ground
    BCC ps_fric
    LDA XVL
    ORA XVH
    BNE ps_fric
    LDA #0
    LDY #9
    JSR pt_top
    BEQ ps_fric
ps_cl4:
    LDY #$F8                    ; the ladder about the player 8 higher
    JSR ladder_near
    BCC ps_fric
    JSR ladder_close
    BCC ps_fric
    JSR sf_ladx               ; x to its middle
    LDA #0                      ; not at a ladder there: y to the ladder's + 14
    LDY #0
    JSR pt_ladder_or_top
    BNE ps_cl5
    LDA LADYL
    CLC
    ADC #14
    STA PYL
    LDA LADYH
    ADC #0
    STA PYH
ps_cl5:
    JSR stop_all
    LDA #ST_CLIMB
    STA PST

; ---- friction (lines 677-779) ----
ps_fric:
    LDA #23                    ;@PROF
    STA MARK                  ;@PROF
    LDA #0                      ; yFric 1
    STA YFRIC
    LDA PST
    CMP #ST_CLIMB
    BNE ps_f0
    LDA #154                    ; climbing: 0.6 each way
    STA XFRIC
    STA YFRIC
    JMP ps_frun
ps_f0:
    LDA RUNK                    ; the run key held 10 steps on the ground: xVel -/+ 0.1,
    BEQ ps_f0n                  ;   xVelLimit 6, frictionRunningFastX 0.98 (lines 685-697)
    JSR on_ground
    BCC ps_f0n
    LDA RUNH
    CMP #10
    BCC ps_f0n
    LDA KEYS
    AND #K_L
    BEQ ps_rfr
    LDA XVL
    SBC #26
    STA XVL
    LDA XVH
    SBC #0
    STA XVH
    JMP ps_rfl
ps_rfr:
    LDA XVL
    CLC
    ADC #26
    STA XVL
    LDA XVH
    ADC #0
    STA XVH
ps_rfl:
    LDA #6
    STA XVLIM
    LDA #251
    STA XFRIC
    BNE ps_frun
ps_f0n:
    LDA PST
    CMP #ST_DUCK
    BNE ps_fair
    JSR abs_xv                  ; MT = |xVel|
    LDA MT1
    CMP #2
    BCC ps_fd2
    LDA XVL                   ; faster: xVel *= 0.8; below 0.5 it stops
    STA MT0
    LDA XVH
    STA MT1
    LDA #205
    JSR mul88
    LDA MT0
    STA XVL
    LDA MT1
    STA XVH
    BMI ps_fd1                  ; (the original tests xVel < 0.5: any leftward speed)
    BNE ps_fd2
    LDA XVL
    CMP #$80
    BCS ps_fd2
ps_fd1:
    JSR sf_xv0                ; xVel 0 (A 0)
ps_fd2:
    LDA #205                    ; (lines 706, 726: image_speed 0.8)
    JSR sf_ims                ; the picture's speed = A
    LDA #51
    STA XFRIC
    LDA #3
    STA XVLIM
    BNE ps_frun
ps_fair:
    LDA #205                    ; 0.8 in the air, 0.6 on the ground
    STA XFRIC
    JSR in_air
    BCS ps_frun
    LDA #154
    STA XFRIC

; ---- line 744 (not climbing): in a web, friction 0.2 each way and fallTimer 0 ----
ps_frun:
    LDA PST
    CMP #ST_CLIMB
    BEQ ps_frun1
    LDA #0
    LDY #0
    JSR pt_set
    LDA #64
    STA CMASK
    JSR cell_at
    ORA PINW
    BEQ ps_frun1
    LDA #51
    STA XFRIC
    STA YFRIC
    LDA #0
    STA FALLT

; ---- running on the ground, the ledge-flip (lines 780-866) ----
ps_frun1:
    LDA #24                    ;@PROF
    STA MARK                  ;@PROF
    JSR on_ground
    BCS ps_fgr
    JMP ps_dth
ps_fgr:
    LDA PST                     ; pushTimer: running into a wall
    CMP #ST_RUN
    BNE ps_pt0
    LDA KEYS
    AND #K_L
    BEQ ps_ptr
    LDA CL
    BNE ps_ptinc
ps_ptr:
    LDA KEYS
    AND #K_R
    BEQ ps_pt0
    LDA CR
    BEQ ps_pt0
ps_ptinc:
    INC PUSHT
    BNE ps_ptc
    DEC PUSHT
ps_ptc:
    LDA PUSHT                   ; line 877: at most 100
    CMP #101
    BCC ps_ptd
    LDA #100
    STA PUSHT
    BNE ps_ptd
ps_pt0:
    LDA #0
    STA PUSHT
ps_ptd:
    LDA KEYS                    ; (line 797: not jumping, ducking or running)
    AND #K_J+K_D
    BNE ps_fr2
    LDA RUNK
    BNE ps_fr2
    LDA #3
    STA XVLIM
ps_fr2:
    LDA PST
    CMP #ST_DUCK
    BNE ps_dth
    JSR abs_xv                  ; MT = |xVel|
    LDA MT1
    CMP #3
    BCS ps_dth
    LDA #0                      ; a solid under the player
    LDY #9
    JSR pt_solid
    BEQ ps_dth
    LDA PFACE
    BNE ps_ffr
    LDA KEYS
    AND #K_L
    BEQ ps_dth
    LDA #$FF                    ; and none a pixel to the left
    LDY #9
    JSR pt_solid
    BNE ps_dth
    BEQ ps_flip
ps_ffr:
    LDA KEYS
    AND #K_R
    BEQ ps_dth
    LDA #1
    LDY #9
    JSR pt_solid
    BNE ps_dth
ps_flip:
    LDA #ST_DTH
    STA PST
ps_dth:
    LDA PST
    CMP #ST_DTH
    BNE ps_limits
    LDA XPRL                    ; back where the step began, still
    STA PXL
    LDA XPRH
    STA PXH
    LDA YPRL
    STA PYL
    LDA YPRH
    STA PYH
    JSR stop_all
    LDA #0
    STA GRAVF

; ---- limits, velocity, friction (lines 879-935) ----
ps_limits:
    LDA #25                    ;@PROF
    STA MARK                  ;@PROF
    LDA CAPEO                   ; the cape open, a parachute: yFric 0.5 (lines 866-875)
    ORA PARAO
    BEQ ps_lm1
    LDA #128
    STA YFRIC
ps_lm1:
    LDX #XAL-XVL                ; xAcc within +-9, yAcc within +-6
    LDA #9
    JSR clamp_vel
    LDX #YAL-XVL
    LDA #6
    JSR clamp_vel
    LDA YVL                     ; yVel += yAcc, then yFric
    CLC
    ADC YAL
    STA MT0
    LDA YVH
    ADC YAH
    STA MT1
    LDA YFRIC
    BEQ ps_y1
    JSR fric_mul
ps_y1:
    LDA MT0
    STA YVL
    LDA MT1
    STA YVH
    LDA XVL                     ; xVel += xAcc, then xFric
    CLC
    ADC XAL
    STA MT0
    LDA XVH
    ADC XAH
    STA MT1
    LDA XFRIC
    JSR fric_mul
    LDA MT0
    STA XVL
    LDA MT1
    STA XVH
    JSR kb_hook                 ; (lines 899-926)
    LDA #0
    STA XAL
    STA XAH
    STA YAL
    STA YAH
    LDX #0                      ; xVel within +-xVelLimit, yVel within +-10
    LDA XVLIM
    JSR clamp_vel
    LDX #2
    LDA #10
    JSR clamp_vel
    LDX #0                      ; approximatelyZero: within 0.1 is 0
    JSR vel_zero
    LDX #2
    JSR vel_zero

; ---- the move (lines 943-1002) ----
    LDA #26                    ;@PROF
    STA MARK                  ;@PROF
    JSR move_x
    JSR move_y
    LDA #8                      ; the bounds back to standing (line 1023)
    STA TBOFF

    JSR pl_sprite               ; characterSprite (line 1004)

; ---- the animation (lines 1011-1031): image_speed by the state (kept otherwise: the
; duck's 0.8, teetering's 0.6, the stun's 0.4 are set earlier), then this step's
; advance. GM8's comes after the end step; nothing reads image_index in between but
; the whip's tests (wh_step, which allow for it). The wrap is at the step's end ----
    LDA #27                    ;@PROF
    STA MARK                  ;@PROF
    LDA PST
    CMP #ST_RUN
    BEQ ps_arun
    CMP #ST_LOOK
    BEQ ps_arun
    CMP #ST_CLIMB
    BNE ps_a4
    LDA YVL                     ; climbing: |yVel| * 0.4 (xVel is 0 on a ladder)
    STA MT0
    LDA YVH
    STA MT1
    JSR abs_mt
    LDA #102
    JSR mul88
    JMP ps_aset
ps_arun:
    JSR abs_xv                  ; running, looking up: |xVel| * 0.1 + 0.1, as
    INC MT1                     ;   (|xVel| + 1) * 205 / 2048, + 3/8 to round (205 is
    LDA #205                    ;   a hair over 204.8: 0.4 comes to 102/256). (0.1 as
    JSR mul88                   ;   26/256 drifted 0.006 a step)
    LDA MT0
    CLC
    ADC #3
    STA MT0
    BCC ps_ar1
    INC MT1
ps_ar1:
    LSR MT1
    ROR MT0
    LSR MT1
    ROR MT0
    LSR MT1
    ROR MT0
ps_aset:
    LDA MT0
    STA IMSL
    LDA MT1
    STA IMSH
ps_a4:
    JSR abs_xv                  ; |xVel| >= 4, or whipping: 1
    LDA MT1
    CMP #4
    BCS ps_a1
    LDA WHIP
    BEQ ps_a5
ps_a1:
    LDA #0
    STA IMSL
    LDA #1
    STA IMSH
ps_a5:
    LDA PST                     ; the ledge-flip: frame 0, 0.8 a step
    CMP #ST_DTH
    BNE ps_a6
    LDA #0
    STA ANIML
    STA ANIMH
    STA IMSH
    LDA #205
    STA IMSL
ps_a6:
    LDA IMSH                    ; at most 1
    BEQ ps_aadd
    LDA #0
    STA IMSL
    LDA #1
    STA IMSH
ps_aadd:
    JSR pl_adv
ps_adone:
    LDA PST1                    ; statePrevPrev, statePrev
    STA PST2
    LDA PST
    STA PST1
    RTS

ps_csnd:                        ; climbing: the sound 8 steps on, unless one is coming
    LDA CLSN
    ASL A
    BNE pcs_r
    LDA CLSN
    ORA #8
    STA CLSN
pcs_r:
    RTS

; characterSprite (the player's branch): the sprite the original shows. Falling keeps
; the last one until three falling steps; pushTimer over 20 shows pushing.
pl_sprite:
    LDA WHIP                    ; whipping: the attack's sprite stays (line 133)
    BEQ sp_go
    RTS
sp_go:
    LDA PST
    CMP #ST_STAND
    BNE sp_1
    LDA #$FE                    ; standing: teetering if no solid at (x-2, y+9)
    LDY #9
    JSR pt_solid
    BNE sp_st
    LDA #154                    ; (image_speed 0.6)
    JSR sf_ims                ; the picture's speed = A
    LDA #SP_WHOA
    JMP sp_set
sp_st:
    LDA #SP_STAND
    JMP sp_set
sp_1:
    CMP #ST_RUN
    BNE sp_2
    LDA KEYS
    AND #K_U
    BEQ sp_run
    LDA #SP_LOOKRUN
    JMP sp_set
sp_run:
    LDA #SP_RUN
    JMP sp_set
sp_2:
    CMP #ST_DUCK
    BNE sp_3
    LDA XVL
    ORA XVH
    BNE sp_2a
    LDA #SP_DUCK
    JMP sp_set
sp_2a:
    JSR xv_under3
    BCC sp_run
    LDA #SP_CRAWL
    BCS sp_set
sp_3:
    CMP #ST_LOOK
    BNE sp_4
    LDA XVL
    ORA XVH
    BEQ sp_look
    LDA #SP_LOOKRUN
    JMP sp_set
sp_look:
    LDA #SP_LOOK
    JMP sp_set
sp_4:
    CMP #ST_JUMP
    BNE sp_5
    LDA #SP_JUMP
    JMP sp_set
sp_5:
    CMP #ST_FALL
    BNE sp_6
    LDA PST1
    CMP #ST_FALL
    BNE sp_push
    LDA PST2
    CMP #ST_FALL
    BNE sp_push
    LDA #SP_FALL
    JMP sp_set
sp_6:
    CMP #ST_HANG
    BNE sp_push
    LDA #SP_HANG
sp_set:
    STA PSPR
sp_push:
    LDA PUSHT
    CMP #21
    BCC sp_cl
    LDA #SP_PUSH
    STA PSPR
sp_cl:
    LDA PST
    CMP #ST_CLIMB
    BNE sp_dth
    LDA RCNT                    ; on a rope (a rope at x, y): sClimbUp2 (sClimbUp3 with
    BEQ sp_lad                  ;   down: the same frames and box), else sClimbUp
    LDA #0
    TAY
    JSR pt_set
    JSR rb_point
    JSR rope_box
    LDA #SP_CLIMBR
    BCS sp_cset
sp_lad:
    LDA #SP_CLIMB
sp_cset:
    STA PSPR
    RTS
sp_dth:
    CMP #ST_DTH
    BNE sp_done
    LDA #SP_DTH
    STA PSPR
sp_done:
    RTS

xv_under3:                      ; carry set: |xVel| < 3
    JSR abs_xv                  ; MT = |xVel|
    LDA MT1
    CMP #3
    BCS xu_no
    SEC
    RTS
xu_no:
    CLC
    RTS

; ---- the ledge-flip plays (oPlayer1's step skips the engine), then its Animation End
    LDA #28                    ;@PROF
    STA MARK                  ;@PROF
; places the player hanging from the ledge below, facing back, or on a ladder there ----
flip_anim:
    JSR pl_adv                  ; 0.8 a frame; 9 frames
    LDA ANIMH
    CMP #9
    BCS fa_end
    RTS
fa_end:
    LDA PYL                     ; y + 16, to a multiple of 8
    CLC
    ADC #16
    STA PYL
    LDA PYH
    ADC #0
    STA PYH
    JSR snap8
    JSR stop_all
    LDA #0
    STA GRAVF
    LDA PFACE                   ; a ladder 8 to the side
    BNE fa_r
    LDA #$F8
    BNE fa_lad
fa_r:
    LDA #8
fa_lad:
    STA T1
    LDY #0
    JSR pt_ladder_or_top
    BEQ fa_hang
    JSR pt_mid                  ; on it, climbing
    LDA #ST_CLIMB
    STA PST
    RTS
fa_hang:
    LDA #ST_HANG
    STA PST
    LDA PFACE
    BNE fa_hl
    LDA #1                      ; was facing left: face right, x - 5
    STA PFACE
    LDA PXL
    SEC
    SBC #5
    STA PXL
    LDA PXH
    SBC #0
    STA PXH
    RTS
fa_hl:
    LDA #0                      ; was facing right: face left, x + 6
    STA PFACE
    LDA PXL
    CLC
    ADC #6
    STA PXL
    LDA PXH
    ADC #0
    STA PXH
    RTS

; ==========================================================================
; helpers
; ==========================================================================
on_ground:                      ; carry set: standing, running, ducking or looking up
    LDA PST
    CMP #ST_STAND
    BCC og_no
    CMP #ST_LOOK+1
    BCS og_no
    SEC
    RTS
og_no:
    CLC
    RTS

in_air:                         ; carry set: jumping or falling
    LDA PST
    CMP #ST_JUMP
    BCC ia_no
    CMP #ST_FALL+1
    BCS ia_no
    SEC
    RTS
ia_no:
    CLC
    RTS

stop_all:                       ; xVel, yVel, xAcc, yAcc = 0
    JSR sf_v0                 ; xVel 0 (A 0)
    STA XAL
    STA XAH
    STA YAL
    STA YAH
    RTS

snap8:                          ; y to the nearest multiple of 8 (halves to even: GM8)
    LDA PYL
    AND #7
    CMP #4
    BCC sn_down
    BNE sn_up
    LDA PYL                     ; exactly half: to the even multiple
    AND #8
    BEQ sn_down
sn_up:
    LDA PYL
    AND #$F8
    CLC
    ADC #8
    STA PYL
    BCC sn_done
    INC PYH
    RTS
sn_down:
    LDA PYL
    AND #$F8
    STA PYL
sn_done:
    RTS

xv_small:                       ; carry set when -0.1 < xVel < 0.1 (|xVel| <= 25/256)
    LDA XVH
    BEQ xs_pos
    CMP #$FF
    BNE xs_no
    LDA XVL
    CMP #$E7                    ; -25 = $FFE7
    BCS xs_yes
xs_no:
    CLC
    RTS
xs_pos:
    LDA XVL
    CMP #26
    BCS xs_no
xs_yes:
    SEC
    RTS

abs_xv:                         ; MT0/MT1 = |xVel| (falls into abs_mt)
    LDA XVL                   ; MT = xVel
    STA MT0
    LDA XVH
    STA MT1
abs_mt:                         ; MT0/MT1 = |MT0/MT1|
    LDA MT1
    BPL am_done
    JSR sf_nmt                ; MT = -MT
am_done:
    RTS

; MT0/MT1 (8.8, signed) times A / 256 -> MT0/MT1, rounded toward zero
mul88:
    STA MT3
    LDA MT1
    STA MSGN
    JSR abs_mt
    LDA #0                      ; 16 x 8 -> 24 bits, the low 8 shifted out: A:MP1
    STA MP1
    LDX #8
mu_l:
    LSR MT3
    BCC mu_n
    CLC
    STA MP2
    LDA MP1
    ADC MT0
    STA MP1
    LDA MP2
    ADC MT1
mu_n:
    ROR A
    ROR MP1
    DEX
    BNE mu_l
    STA MT1
    LDA MP1
    STA MT0
    LDA MSGN
    BPL mu_done
    JSR sf_nmt                ; MT = -MT
mu_done:
    RTS

kb_hook:                        ; Kali's ball holds him (bank 5: src/ball.asm)
    LDA BALLS
    BEQ kbh_r
    LDA #9
    JMP b5_call
kbh_r:
    RTS

clamp_vel:                      ; X = 0 (xVel), 2 (yVel), 4 (xAcc) or 6 (yAcc): within +-A
    STA MT3
    LDA XVH,X
    BMI cv_neg
    CMP MT3
    BCC cv_ok
    BNE cv_hi
    LDA XVL,X
    BEQ cv_ok
cv_hi:
    LDA MT3
    STA XVH,X
    LDA #0
    STA XVL,X
cv_ok:
    RTS
cv_neg:
    LDA #0
    SEC
    SBC MT3
    STA MT2
    LDA XVH,X
    CMP MT2
    BCS cv_ok
    LDA MT2
    STA XVH,X
    LDA #0
    STA XVL,X
    RTS

vel_zero:                       ; X = 0 or 2: within 0.1 of 0 -> 0
    LDA XVH,X
    BEQ vz_pos
    CMP #$FF
    BNE vz_done
    LDA XVL,X
    CMP #$E7
    BCC vz_done
    BCS vz_zero
vz_pos:
    LDA XVL,X
    CMP #26
    BCS vz_done
vz_zero:
    LDA #0
    STA XVL,X
    STA XVH,X
vz_done:
    RTS

; ---- moveTo: whole pixels from a speed, the fraction spread over the steps ----
; n = floor(|v|) + (time mod round(1/frac(|v|)) == 0), with the sign of v; then a
; pixel at a time, stopping at a solid one pixel out (lines of moveTo).
steps_of:                       ; MT0/MT1 = v -> MVN = pixels (0..16)
    JSR abs_mt
    LDA MT1
    STA MVN
    LDA MT0
    BEQ so_done
    TAX
    LDA RINV,X                  ; round(1/frac); 0 for 256
    BNE so_mod
    LDA TIMEL                   ; time mod 256
    BNE so_done
    INC MVN
    RTS
so_mod:
    STA MT3                     ; time mod n, n = 2..255 (1: always)
    CMP #1
    BEQ so_add
    CMP #2                      ; 2: the low bit
    BNE so_m3
    LDA TIMEL
    LSR A
    BCC so_add
    RTS
so_m3:
    LDA TIMEH                   ; TIMEH < n: the remainder so far is TIMEH; TIMEL's 8 bits
    CMP MT3
    BCS so_m16
    LDX TIMEL
    STX MP0
    LDX #8
so_l8:
    ASL MP0
    ROL A
    BCS so_s8
    CMP MT3
    BCC so_n8
so_s8:
    SBC MT3
so_n8:
    DEX
    BNE so_l8
    CMP #0
    BNE so_done
    INC MVN
    RTS
so_m16:
    LDA TIMEH
    STA MP1
    LDA TIMEL
    STA MP0
    LDA #0
    LDX #16
so_l:
    ASL MP0
    ROL MP1
    ROL A
    BCS so_sub
    CMP MT3
    BCC so_n
so_sub:
    SBC MT3
so_n:
    DEX
    BNE so_l
    CMP #0
    BNE so_done
so_add:
    INC MVN
so_done:
    RTS

move_x:                         ; moveTo's x: the side lines from the bounds' top + 5
    LDA XVL                   ; MT = xVel
    STA MT0
    LDA XVH
    STA MT1
    JSR steps_of
    LDA MVN
    BEQ mx_done
    LDA TBOFF                   ; getIdCollisionRight/Left: from tb + 5
    SEC
    SBC #5
    STA VTOP
    LDA XVH
    BMI mx_left
mx_r:
    JSR col_right_v
    BEQ mx_rgo
    CMP #2                      ; a push block (the map's cells come first: older);
    BNE mx_done                 ;   the boulder: as a wall (no push)
    LDA BKHIT
    CMP #$FF
    BEQ mx_done
    LDA #1
    JSR blk_push
    JSR mx_stuck
    BNE mx_done
mx_rgo:
    INC PXL
    BNE mx_r1
    INC PXH
mx_r1:
    DEC MVN
    BNE mx_r
    RTS
mx_left:
    JSR col_left_v
    BEQ mx_lgo
    CMP #2
    BNE mx_done
    LDA BKHIT
    CMP #$FF
    BEQ mx_done
    LDA #$FF
    JSR blk_push
    JSR mx_stuck
    BNE mx_done
mx_lgo:
    LDA PXL
    BNE mx_l1
    DEC PXH
mx_l1:
    DEC PXL
    DEC MVN
    BNE mx_left
mx_done:
    RTS

mx_stuck:                       ; Z clear: at a block that can't move, on the ground with no
    LDA PCRCK                   ;   ceiling right over him, the player stops (bank 0)
    BPL mst_go                  ; (with one, and in the air, he goes on into it)
    LDA PST
    CMP #ST_CLIMB
    BCS mst_go
    JSR col_top
    BNE mst_go
    LDA #126
    JSR b0_call
    LDA #1
    RTS
mst_go:
    LDA #0
    RTS

; (The original's doubles: going up at x.4, a rise begun at -4 or slower is a hair under it,
; round(1 / frac) 3; one begun faster (spring shoes, a web, a stomp) a hair over, 2. Here
; x.4 is 102, RINV 2; 101 gives 3. RISEV: the speed's high byte when last down, still
; (bit 7 clear) or under -4 (set))
move_y:                         ; moveTo's y: down stops at a solid, or on a ledge unless
    LDA YVH                     ;   down is held (and not already inside one); up at a solid
    BPL my_rs
    CMP #$FC
    BCS my_rk
my_rs:
    STA RISEV
    JMP move_ys
my_rk:
    LDA RISEV
    BMI move_ys
    LDA YVL
    CMP #$9A                    ; (-102)
    BNE move_ys
    LDA #$9B
    BNE my_r1
move_ys:                        ; (stunned or dead: bank 0's own run)
    LDA YVL
my_r1:
    STA MT0
    LDA YVH
    STA MT1
    JSR steps_of
    LDA MVN
    BEQ my_done
    LDA YVH
    BMI my_up
my_d:
    JSR col_bot
    BNE my_done
    LDA KEYS
    AND #K_D
    BNE my_d0
    JSR col_plat
    BNE my_d0
    LDA #4
    STA CMASK
    JSR col_bot_m
    BNE my_done
my_d0:
    INC PYL
    BNE my_d1
    INC PYH
my_d1:
    DEC MVN
    BNE my_d
    RTS
my_up:
    JSR col_top
    BNE my_done
    LDA PYL
    BNE my_u1
    DEC PYH
my_u1:
    DEC PYL
    DEC MVN
    BNE my_up
my_done:
    RTS

; ---- collision lines against the logic map ----
; A = non-zero (Z clear) if the line meets a cell with CMASK's bit. The bounds:
; x-5..x+4 across, y-TBOFF..y+7 down; the side lines from y-VTOP.
col_left_v:                     ; column x-6, rows y-VTOP .. y+7, solids
    LDA #1
    STA CMASK
    LDA #$FA                    ; -6
    BNE col_v
col_left2:                      ; isCollisionLeft(2): column x-7
    LDA TBOFF
    STA VTOP
    LDA #1
    STA CMASK
    LDA #$F9
    BNE col_v
col_right2:                     ; isCollisionRight(2): column x+6
    LDA TBOFF
    STA VTOP
    LDA #1
    STA CMASK
    LDA #6
    BNE col_v
col_right_v:                    ; column x+5
    LDA #1
    STA CMASK
    LDA #5
col_v:                          ; A = the column's offset from x. A = 1 for a map cell,
    JSR x_plus                  ;   2 for a push block (BKHIT), 0 for none
    LDA MT0
    STA QX1L
    STA QX2L
    LDA MT1
    STA QX1H
    STA QX2H
    JSR cell_of
    STA CCOL
    LDA PYL                     ; first row: (y - VTOP) >> 4
    SEC
    SBC VTOP
    STA MT0
    STA QY1L
    LDA PYH
    SBC #0
    STA MT1
    STA QY1H
    JSR cell_of
    STA CROW
    JSR cell_at
    BNE cv_ret
    LDA PYL                     ; last row: (y + 7) >> 4
    CLC
    ADC #7
    STA MT0
    STA QY2L
    LDA PYH
    ADC #0
    STA MT1
    STA QY2H
    JSR cell_of
    CMP CROW
    BEQ cv_blk
    STA CROW
    JSR cell_at
    BNE cv_ret
cv_blk:
    LDA CMASK
    CMP #1
    BNE cv_no
    JSR blk_query
    BCC cv_no
    LDA #2
    RTS
cv_no:
    LDA #0
cv_ret:
    RTS

x_plus:                         ; MT0/MT1 = x + A (A signed)
    STA MT2
    CLC
    ADC PXL
    STA MT0
    LDA MT2
    BMI xp_neg
    LDA PXH
    ADC #0
    STA MT1
    RTS
xp_neg:
    LDA PXH
    ADC #$FF
    STA MT1
    RTS
y_plus:                         ; MT0/MT1 = y + A (A signed)
    STA MT2
    CLC
    ADC PYL
    STA MT0
    LDA MT2
    BMI yp_neg
    LDA PYH
    JMP sf_mt1c               ; MT1 = A and the carry
yp_neg:
    LDA PYH
    JMP sf_mt1n               ; MT1 = A less the borrow

col_top:                        ; row y-TBOFF-1, columns x-5 .. x+4, solids
    LDA #1
    STA CMASK
    LDA PYL
    CLC                         ; y - TBOFF - 1
    JSR sf_top                ; MT = PY's A - TBOFF
    JMP col_h
col_bot:                        ; row y+8, solids
    LDA #1
    STA CMASK
col_bot_m:                      ; ... with CMASK's bit
    JSR sf_y8                 ; MT = the player's y + 8
col_h:
    JSR cell_of
    STA CROW
    JSR col_h2
    BNE ch_ret
    LDA CMASK
    CMP #1
    BNE ch_no
    LDA NNEAR                   ; (no push block near, no boulder: none to meet)
    ORA BLS
    BEQ ch_ret
    JSR blk_hline               ; (x - 5 .. x + 4 on the row: 1)
    ASL A
    RTS
ch_no:
    LDA #0
ch_ret:
    RTS
col_plat:                       ; isCollisionPlatform: the bounds overlap a ledge
    LDA #4
    STA CMASK
    LDA PYL                     ; rows (y-TBOFF)>>4 and (y+7)>>4
    SEC
    JSR sf_top                ; MT = PY's A - TBOFF
    JSR cell_of
    STA CROW
    JSR col_h2
    BNE cp_ret
    LDA PYL
    CLC
    ADC #7
    STA MT0
    LDA PYH
    ADC #0
    STA MT1
    JSR cell_of
    CMP CROW
    BEQ cp_no
    STA CROW
    BNE col_h2
cp_no:
    LDA #0
cp_ret:
    RTS
col_h2:                         ; row CROW, columns (x-5)>>4 and (x+4)>>4 (CCOL the last
    LDA PXL                     ;   looked at); MT0/MT1 kept
    EOR PXH
    AND #$F0
    EOR PXH
    ASL A
    ADC #$80
    ROL A
    ASL A
    ADC #$80
    ROL A
    TAX                         ; x's column, by where x is in it
    STA CCOL
    LDA PXL
    AND #15
    CMP #12
    BCC c2_l
    INX
    BCS c2_s
c2_l:
    CMP #5
    BCS c2_s
    DEC CCOL
c2_s:
    STX MT2
    LDX CROW
    LDA LMROWLO,X
    STA PTR3
    LDA LMROWHI,X
    STA PTR3+1
    LDY CCOL
    LDA (PTR3),Y
    AND CMASK
    BNE c2_ret
    LDY MT2
    STY CCOL
    LDA (PTR3),Y
    AND CMASK
c2_ret:
    RTS
col_ladder:                     ; isCollisionLadder: the cells, then the ropes
    JSR col_lcell
    BNE clr_r
    LDA RCNT
    BEQ clr_r
    LDA #$FD                    ; x-3 .. x+3 on row y
    JSR ew_x
    STA RBX0L
    STX RBX0H
    LDA #3
    JSR ew_x
    STA RBX1L
    STX RBX1H
    LDA PYL
    STA RBY0L
    STA RBY1L
    LDA PYH
    STA RBY0H
    STA RBY1H
    JSR rope_box
    LDA #0
    ROL A
clr_r:
    RTS
col_lcell:                      ; x-3..x+3 on row y meets a ladder top,
    LDA PYL                     ;   or a ladder's box (x 1..14 in its cell)
    STA MT0
    LDA PYH
    STA MT1
    JSR cell_of
    STA CROW
    LDA #$FD                    ; the left end: x-3
    JSR x_plus
    LDA MT0
    AND #15
    STA PINX
    JSR cell_of
    STA CCOL
    LDA #6                      ; the right end, x+3
    CLC
    ADC PINX
    STA T1                      ; (its x in the left end's cell; 16+ is the next cell)
    JSR cl_cell
    BNE cl_ret
    LDA T1
    CMP #16
    BCC cl_no
    INC CCOL                    ; the right end's cell: from its x 0 to T1-16
    LDA #0
    STA PINX
    LDA T1
    SBC #16
    STA T1
    JMP cl_cell
cl_no:
    LDA #0
cl_ret:
    RTS
cl_cell:                        ; cell (CROW, CCOL) from x PINX to min(T1, 15)
    LDA #4
    STA CMASK
    JSR cell_at
    BNE cc_yes
    LDA #2
    STA CMASK
    JSR cell_at
    BEQ cc_no
    LDA PINX                    ; a ladder: its box is x 1..14
    CMP #15
    BCS cc_no
    LDA T1
    BEQ cc_no
cc_yes:
    LDA #1
    RTS
cc_no:
    LDA #0
    RTS

pl_cells:                       ; the collision flags' columns and rows (CXM6 .. RYB8)
    LDA PXL                     ; columns x-6, x-5, x+4, x+5: x's, and where x is in it
    STA MT0
    LDA PXH
    STA MT1
    JSR cell_of
    STA CXM6
    STA CXM5
    STA CXP4
    STA CXP5
    LDA PXL
    AND #15
    CMP #11
    BCC plc_1
    INC CXP5
    CMP #12
    BCC plc_3
    INC CXP4
    BCS plc_3
plc_1:
    CMP #6
    BCS plc_3
    DEC CXM6
    CMP #5
    BCS plc_3
    DEC CXM5
plc_3:
    LDA PYL                     ; rows y-TBOFF and the pixel above
    SEC
    JSR sf_top                ; MT = PY's A - TBOFF
    JSR cell_of
    STA RYT
    STA RYT1
    LDA MT0
    AND #15
    BNE plc_4
    DEC RYT1
plc_4:
    LDA PYL                     ; y+7, y+8
    STA MT0
    LDA PYH
    STA MT1
    JSR cell_of
    STA RYB7
    STA RYB8
    LDA PYL
    AND #15
    CMP #8
    BCC plc_5
    INC RYB8
    CMP #9
    BCC plc_5
    INC RYB7
plc_5:
    RTS
ctest:                          ; X = row, Y = column -> A = the logic map's byte
    LDA LMROWLO,X
    STA PTR3
    LDA LMROWHI,X
    STA PTR3+1
    LDA (PTR3),Y
    RTS

blk_hline:                      ; MT0/MT1 = a row's y: A = 1 if a near push block meets
    LDA MT0
    STA QY1L
    STA QY2L
    LDA MT1
    STA QY1H
    STA QY2H
    LDA #$FB
    JSR x_plus
    LDA MT0
    STA QX1L
    LDA MT1
    STA QX1H
    LDA #4
    JSR x_plus
    LDA MT0
    STA QX2L
    LDA MT1
    STA QX2H
    JSR blk_query
    LDA #0
    ROL A
    RTS

cell_of:                        ; MT0/MT1 (pixels) -> A = MT >> 4 (a cell); MT, X, Y kept
    LDA MT0
    EOR MT1
    AND #$F0
    EOR MT1                     ; MT0's high nibble, MT1's low one: swapped
    ASL A
    ADC #$80
    ROL A
    ASL A
    ADC #$80
    ROL A
    RTS
cell_at:                        ; CROW, CCOL -> A = the cell's CMASK bit (Z clear if set)
    LDX CROW
    LDA LMROWLO,X
    STA PTR3
    LDA LMROWHI,X
    STA PTR3+1
    LDY CCOL
    LDA (PTR3),Y
    AND CMASK
    RTS

; ---- points: A = dx, Y = dy (signed) from the player ----
pt_set:                         ; PTX/PTY = x + A, y + Y; CCOL, CROW, PINX
    JSR x_plus
    LDA MT0
    STA PTXL
    AND #15
    STA PINX
    LDA MT1
    STA PTXH
    JSR cell_of
    STA CCOL
    TYA
    STA MT2
    CLC
    ADC PYL
    STA MT0
    STA PTYL
    LDA MT2
    BMI ps_yneg
    LDA PYH
    ADC #0
    JMP ps_yset
ps_yneg:
    LDA PYH
    ADC #$FF
ps_yset:
    STA MT1
    STA PTYH
    JSR cell_of
    STA CROW
    RTS

pt_solid:                       ; Z clear: a solid there (a map cell or a push block)
    JSR pt_set
pts_abs:                        ; (PTX, PTY, CCOL, CROW set: bank 0's eq_pts)
    LDA #1
    STA CMASK
    JSR cell_at
    BNE pts_ret
    LDA PTXL
    STA QX1L
    STA QX2L
    LDA PTXH
    STA QX1H
    STA QX2H
    LDA PTYL
    STA QY1L
    STA QY2L
    LDA PTYH
    STA QY1H
    STA QY2H
    JSR blk_query
    BCC pts_no
    LDA #2
    RTS
pts_no:
    LDA #0
pts_ret:
    RTS

blk_side:                       ; A = 1 if a push block meets column x+A, y-TBOFF..y+7
    JSR x_plus
    LDA MT0
    STA QX1L
    STA QX2L
    LDA MT1
    STA QX1H
    STA QX2H
    LDA PYL
    SEC
    SBC TBOFF
    STA QY1L
    LDA PYH
    SBC #0
    STA QY1H
    LDA PYL
    CLC
    ADC #7
    STA QY2L
    LDA PYH
    ADC #0
    STA QY2H
    JSR blk_query
    LDA #0
    ROL A
    RTS

push10:                         ; pushTimer += 10 (saturating; clamped to 100 later)
    LDA PUSHT
    CLC
    ADC #10
    BCC p10
    LDA #$FF
p10:
    STA PUSHT
    RTS

pt_top:                         ; Z clear: a ladder's top there (its box: the whole cell)
    JSR pt_set
    LDA #4
    STA CMASK
    JMP cell_at

pt_ladder:                      ; Z clear: a ladder there (its box: x 1..14)
    JSR pt_set
pl_lad:
    LDA #2
    STA CMASK
    JSR cell_at
    BEQ plr_rope
    LDA PINX
    BEQ plr_rope
    CMP #15
    BCS plr_rope
    LDA #1
    RTS
plr_rope:
    LDA RCNT                    ; a rope's box there
    BEQ pl_no
    JSR rb_point
    JSR rope_box
    BCC pl_no
    LDA #1
    RTS
pl_no:
    LDA #0
    RTS

pt_ladder_or_top:               ; Z clear: a ladder or its top there
    JSR pt_set
    LDA #4
    STA CMASK
    JSR cell_at
    BNE plt_yes
    BEQ pl_lad
plt_yes:
    LDA #1
    RTS

pt_mid:                         ; x to the middle of the tested point's cell
    LDA PTXL
    AND #$F0
    CLC
    ADC #8
    STA PXL
    LDA PTXH
    ADC #0
    STA PXH
    RTS

ledge_at:                       ; A = dx (+-9): a corner to hang from: a solid at (dx, -5)
    STA T1                      ;   or (dx, -6), none at (dx, -9), none at (0, +9); with
                                ;   gloves and yVel > 0 the first two are enough (line 402)
    LDY #$FB
    JSR pt_solid
    BNE la_1
    LDA T1
    LDY #$FA
    JSR pt_solid
    BEQ la_no
la_1:
    LDA EQF
    AND #$02
    BEQ la_2
    LDA YVH
    BMI la_2
    ORA YVL
    BNE la_yes
la_2:
    LDA T1
    LDY #$F7
    JSR pt_solid
    BNE la_no
    LDA #0
    LDY #9
    JSR pt_solid
    BNE la_no
la_yes:
    LDA #1
    RTS
la_no:
    LDA #0
    RTS

; ---- a stomp's damage, A: with spike shoes 3 times it, and a drop of blood at the player's
; (x, y + 8). The four stomps call it (the enemies', the caveman's, the giant spider's, the
; shopkeeper's); X, Y, T1 not kept ----
st_spk:
    STA T1
    LDA EQF
    AND #$10
    BEQ sps_0
    LDA T1
    ASL A
    ADC T1                      ; (16 * 3 at most: carry clear)
    PHA
    LDA PXL
    STA DZSXL
    LDA PXH
    STA DZSXH
    LDA PYL
    CLC
    ADC #8
    STA DZSYL
    LDA PYH
    ADC #0
    STA DZSYH
    LDA #1                      ; (one; DZ_BLOOD is 1 too)
    STA DZSN
    STA DZSK
    LDA #DZ_SPAWN
    JSR area2
    PLA
    RTS
sps_0:
    LDA T1
    RTS

; instance_place(x, y+Y, oLadder) with the player's box (x-7..x+6, y-8..y+7 there):
; carry set and LADX/LADY = the first (top, then left) ladder cell it meets
ladder_near:
    STY T1
    JSR pl_bx                   ; BXL/BXR: the player's box (X = PSPR)
ln_box:
    LDA PBT,X                   ; rows of y+Y+top .. y+Y+bottom
    CLC
    ADC T1
    TAY
    LDA BXL
    JSR pt_set
    LDA CROW
    STA LADYL                   ; (the first row, kept a moment)
    LDA CCOL
    STA LADXL
    LDA PINX                    ; the box's left edge's x in its cell
    STA MP0
    LDX PSPR
    LDA PBB,X
    CLC
    ADC T1
    TAY
    LDA BXR
    JSR pt_set
    LDA CROW
    STA LADYH                   ; the last row
    LDA CCOL
    STA LADXH                   ; the last column
    LDA PINX
    STA MP1
    LDA LADYL
    STA CROW
ln_row:
    LDA LADXL
    STA CCOL
ln_col:
    LDA #2
    STA CMASK
    JSR cell_at
    BEQ ln_next
    LDA CCOL                    ; the ladder's box x 1..14 against the player's
    CMP LADXL
    BNE ln_c1
    LDA MP0                     ; the first column: the box from MP0 on: needs MP0 <= 14
    CMP #15
    BCS ln_next
ln_c1:
    LDA CCOL
    CMP LADXH
    BNE ln_hit
    LDA MP1                     ; the last column: the box up to MP1: needs MP1 >= 1
    BEQ ln_next
ln_hit:
    LDA CCOL                    ; LADX = column * 16, LADY = row * 16
    STA MT0
    LDA #0
    STA MT1
    LDX #4
ln_s1:
    ASL MT0
    ROL MT1
    DEX
    BNE ln_s1
    LDA MT0
    STA LADXL
    LDA MT1
    STA LADXH
    LDA CROW
    STA MT0
    LDA #0
    STA MT1
    LDX #4
ln_s2:
    ASL MT0
    ROL MT1
    DEX
    BNE ln_s2
    LDA MT0
    STA LADYL
    LDA MT1
    STA LADYH
    SEC
    RTS
ln_next:
    LDA CCOL
    CMP LADXH
    BEQ ln_nrow
    INC CCOL
    JMP ln_col
ln_nrow:
    LDA CROW
    CMP LADYH
    BEQ ln_none
    INC CROW
    JMP ln_row
ln_none:
    LDA RCNT                    ; no ladder cell: a rope? (made after the level's
    BEQ ln_no                   ;   ladders: found only if none is)
    LDA BXL                     ; the box: x + BXL .. x + BXR, y + Y + top .. bottom
    JSR ew_x
    STA RBX0L
    STX RBX0H
    LDA BXR
    JSR ew_x
    STA RBX1L
    STX RBX1H
    LDX PSPR
    LDA PBT,X
    CLC
    ADC T1
    JSR ew_y
    STA RBY0L
    STX RBY0H
    LDX PSPR
    LDA PBB,X
    CLC
    ADC T1
    JSR ew_y
    STA RBY1L
    STX RBY1H
    JMP rope_box
ln_no:
    CLC
    RTS

ladder_close:                   ; carry set: |x - (LADX + 8)| < 4
    LDA LADXL
    CLC
    ADC #8
    STA MT0
    LDA LADXH
    JSR sf_dpx                ; |the player's x - A:MT0|
    BNE lc_no
    LDA MT0
    CMP #4
    BCS lc_no
    SEC
    RTS
lc_no:
    CLC
    RTS

to_ladder:                      ; onto the ladder found: x to its middle, still, climbing
    JSR sf_ladx               ; the player's x = the ladder's + 8
    JSR stop_all
    LDA #ST_CLIMB
    STA PST
    RTS

; ---- the camera follows: 128 of the 320 pixels at each side, 64 of 176 lines ----
camera:
    LDA PXL                   ; x < VX + 128: VX = x - 128
    SEC
    SBC VXL
    STA MT0
    LDA PXH
    SBC VXH
    BMI cam_l
    BNE cam_r
    LDA MT0
    CMP #128
    BCS cam_r
cam_l:
    LDA PXL
    SEC
    SBC #128
    STA VXL
    LDA PXH
    SBC #0
    STA VXH
    JMP cam_xc
cam_r:
    LDA PXL                   ; x > VX + 192: VX = x - 192
    SEC
    SBC VXL
    STA MT0
    LDA PXH
    SBC VXH
    BNE cam_r2
    LDA MT0
    CMP #193
    BCC cam_xc
cam_r2:
    LDA PXL
    SEC
    SBC #192
    STA VXL
    LDA PXH
    SBC #0
    STA VXH
cam_xc:
    LDA VXH                     ; 0 .. 352
    BPL cam_x1
    LDA #0
    STA VXL
    STA VXH
cam_x1:
    LDA VXH
    BEQ cam_x2
    LDA VXL
    CMP #$60                    ; 352 = $160
    BCC cam_x2
    LDA #$60
    STA VXL
cam_x2:
    LDA VXH                     ; CX = VX / 2
    LSR A
    LDA VXL
    ROR A
    STA CX
    LDA PYL                   ; y < CY + 64: CY = y - 64
    SEC
    SBC CYL
    STA MT0
    LDA PYH
    SBC CYH
    BMI cam_u
    BNE cam_d
    LDA MT0
    CMP #64
    BCS cam_d
cam_u:
    LDA PYL
    SEC
    SBC #64
    STA CYL
    LDA PYH
    SBC #0
    STA CYH
    JMP cam_yc
cam_d:
    LDA PYL                   ; y > CY + 112: CY = y - 112
    SEC
    SBC CYL
    STA MT0
    LDA PYH
    SBC CYH
    BNE cam_d2
    LDA MT0
    CMP #113
    BCC cam_yc
cam_d2:
    LDA PYL
    SEC
    SBC #112
    STA CYL
    LDA PYH
    SBC #0
    STA CYH
cam_yc:
    LDA CYH                     ; 0 .. 368
    BPL cam_y1
    LDA #0
    STA CYL
    STA CYH
cam_y1:
    LDA CYH
    BEQ cam_y2
    LDA CYL
    CMP #$71
    BCC cam_y2
    LDA #$70
    STA CYL
cam_y2:
    LDA PYL                   ; the original's view (320 x 240, border OVB: 96, or 0 in a shake
    SEC
    SBC OVYL
    STA MT0
    LDA PYH
    SBC OVYH
                              ;   near the room's top or foot): its y decides which push blocks
                              ;   fall
    BMI ov_u
    BNE ov_d
    LDA MT0
    CMP OVB
    BCS ov_d
ov_u:
    LDA PYL
    SEC
    SBC OVB
    STA OVYL
    LDA PYH
    SBC #0
    STA OVYH
    JMP ov_c
ov_d:
    LDA PYL                   ; y > OVY + 240 - border: OVY = y - (240 - border)
    SEC
    SBC OVYL
    STA MT0
    LDA PYH
    SBC OVYH
    BNE ov_d2
    LDA MT0
    CMP OVD
    BCC ov_c
ov_d2:
    LDA PYL
    SEC
    SBC OVS
    STA OVYL
    LDA PYH
    SBC #0
    STA OVYH
ov_c:
    LDA OVYH                    ; 0 .. 304 (544 - 240)
    BPL ov_1
    LDA #0
    STA OVYL
    STA OVYH
ov_1:
    LDA OVYH
    BEQ ov_2
    LDA OVYL
    CMP #$31                    ; 304 = $130
    BCC ov_2
    LDA #$30
    STA OVYL
ov_2:
    RTS

; ---- which frame to draw: PFR = the frame's number in PFGLO/PFPW/PFPG ----
; left-facing 0 stand, 1 duck, 2-7 run, 8 jump, 9 fall, 10 look up, 11 hang,
; 12-17 climb; 18-35 the same facing right. From the sprite (PSPR): teetering and
; pushing draw standing, crawling and the flip draw ducking, look-running runs.
pl_frame:
    LDX PSPR
    LDA SPFRAME,X
    CMP #2                      ; the run's six frames
    BNE pf_1
    LDA ANIMH
pf_m6:
    CMP #6
    BCC pf_r
    SBC #6
    JMP pf_m6
pf_r:
    CLC
    ADC #2
    JMP pf_set
pf_1:
    CMP #24                     ; the attack's eleven frames
    BNE pf_1c
    LDA ANIMH
    CMP #11
    BCC pf_a
    LDA #10
pf_a:
    CLC
    ADC #24
    JMP pf_set
pf_1c:
    CMP #12                     ; the climb's six frames
    BNE pf_set
    LDA ANIMH
pf_m6c:
    CMP #6
    BCC pf_c
    SBC #6
    JMP pf_m6c
pf_c:
    CLC
    ADC #12
pf_set:
    LDX PFACE                   ; right-facing frames follow the 35 left ones
    BEQ pf_done
    CLC
    ADC #35
pf_done:
    STA PFR
    RTS

; ==========================================================================
; The player's hurt and life (oPlayer1's step around characterStepEvent)
; ==========================================================================

; ---- line 1450: the attack pressed (not ducking or in the ledge-flip, not whipping;
; up or down with it are the rope and the bomb): sAttackLeft from frame 0 at 0.6 (this
; step's advance), whipping. Stunned or dead (line 2019): whipping stops. Then the
; step's Animation End (other 7): past frame 11, whipping stops ----
pl_attack:
    LDA STUNNED                 ; (line 1223: dead or stunned, no attack; only the
    ORA DEAD                    ;   image showed it, G3-9b2)
    BNE pk_end
    LDA KPRS
    AND #K_A
    BEQ pk_end
    LDA KEYS
    AND #K_U+K_D
    BNE pk_end
    LDA WHIP
    BNE pk_end
    LDA PST
    CMP #ST_DUCK
    BEQ pk_end
    CMP #ST_DTH
    BEQ pk_end
    LDA #154                    ; image_index 0, + image_speed 0.6
    STA ANIML
    STA IMSL
    LDA #0
    STA ANIMH
    STA IMSH
    LDA #SP_ATTACK
    STA PSPR
    LDA #1
    STA WHIP
    LDA STUNNED                ; (sound: not dead or stunned, whose whipping stops this
    ORA DEAD                   ;   step, before the original's sound at frame 4)
    BNE pk_end
    LDA #SN_WHIP
    JSR sfx_req
pk_end:
    LDA STUNNED
    ORA DEAD
    BEQ pk_e1
    LDA #0                      ; (line 2019: and the whip goes)
    STA WHIP
    STA WFRONT
pk_e1:
    LDA WHIP
    BEQ pk_r
    LDA ANIMH                   ; the animation's end: image_index past 11 wraps
    CMP #11
    BCC pk_r
    SBC #11
    STA ANIMH
    LDA #0
    STA WHIP
pk_r:
    RTS

; ---- line 1410: down + button 2 pressed (the user's controls), a bomb left, not
; whipping: a bomb at the player, armed (alarms 80 and 10: src/mines.asm), xVel +-8 +
; xVel, yVel -3. Down held 4 steps or more before the press is the original's down +
; bomb: on the ground xVel * 0.1, and yVel 3 ----
pl_bomb:
    LDA DOWNT                   ; down's steps before this one
    STA BDT
    LDA KEYS
    AND #K_D
    BEQ pbm_d0
    INC DOWNT
    BNE pbm_d1
    DEC DOWNT
    JMP pbm_d1
pbm_d0:
    STA DOWNT
pbm_d1:
    LDA PLIFE                   ; (kBombPressed only while life is above 0)
    BEQ pbm_r
    BMI pbm_r
    LDA KPRS
    AND #K_A
    BEQ pbm_r
    LDA KEYS
    AND #K_D
    BEQ pbm_r
    LDA BOMBS
    BEQ pbm_r
    LDA WHIP
    BNE pbm_r
    JSR en_new
    BCS pbm_r
    LDA #3
    JMP b0_call
pbm_r:
    RTS

; ---- line 658: down or up held (on the ground or hanging, neither left nor right):
; after 30 steps the view moves 4 a step (OVY, the original's; the screen's CY with
; it). The camera's follow and the room's edges take it back at the step's end, so
; the things stepping later see it moved, as in the original. ----
pl_look:
    LDA KEYS
    AND #K_L+K_R
    BNE plk_0
    LDA KEYS
    AND #K_D+K_U
    BEQ plk_0
    JSR on_ground
    BCS plk_ok
    LDA PST
    CMP #ST_HANG
    BNE plk_0
plk_ok:
    LDA VIEWC
    CMP #31
    BCS plk_mv
    INC VIEWC
    RTS
plk_mv:
    LDA KEYS                    ; down (first in the original): + 4, else up: - 4
    AND #K_D
    BEQ plk_up
    LDA OVYL
    CLC
    ADC #4
    STA OVYL
    BCC plk_c1
    INC OVYH
plk_c1:
    LDA CYL
    CLC
    ADC #4
    STA CYL
    BCC plk_r
    INC CYH
    RTS
plk_up:
    LDA OVYL
    SEC
    SBC #4
    STA OVYL
    BCS plk_c2
    DEC OVYH
plk_c2:
    LDA CYL
    SEC
    SBC #4
    STA CYL
    BCS plk_r
    DEC CYH
    RTS
plk_0:
    LDA #0
    STA VIEWC
plk_r:
    RTS

; ---- line 1318: a rope (up + button 2, a rope left, not whipping; nothing with a
; ceiling right above): thrown straight up from the player (oRopeThrow, armed, yVel
; -12). The cart keeps RPMAX ropes a level: no throw past them. ----
pl_rope:
    LDA PLIFE                   ; (kRopePressed only while life is above 0)
    BEQ prp_r
    BMI prp_r
    LDA KPRS
    AND #K_A
    BEQ prp_r
    LDA KEYS
    AND #K_U
    BEQ prp_r
    LDA ROPES
    BEQ prp_r
    LDA WHIP
    BNE prp_r
    LDA CT                      ; not kDown and colTop: nothing
    BNE prp_r
    LDA RCNT
    CMP #RPMAX
    BCS prp_r
    JSR en_new
    BCS prp_r
    LDA #6
    JMP b0_call
prp_r:
    RTS

; ---- the ropes as ladders (oRope's box: x + 6 .. x + 9, y - 4 .. y + 3 a segment): the
; box RB against each rope's (x + 6 .. x + 9, y + 4 .. y + 8n + 3). Carry set if one
; meets it: LADX = its x, LADY = the first segment met (instance_place: the oldest) ----
rope_box:
    LDX #0
rb_l:
    CPX RCNT
    BCC rb_one
    CLC
    RTS
rb_one:
    LDA RPN,X
    BNE rb_go
rb_t:
    JMP rb_n
rb_go:
    LDA RPXL,X                  ; x + 6 <= RB's right
    CLC
    ADC #6
    STA MT0
    LDA RPXH,X
    ADC #0
    STA MT1
    LDA RBX1L
    SEC
    SBC MT0
    LDA RBX1H
    SBC MT1
    BMI rb_t
    LDA MT0                     ; RB's left <= x + 9
    CLC
    ADC #3
    STA MT0
    BCC rb_x1
    INC MT1
rb_x1:
    LDA MT0
    SEC
    SBC RBX0L
    LDA MT1
    SBC RBX0H
    BMI rb_t
    LDA RPYL,X                  ; y + 4 <= RB's bottom
    CLC
    ADC #4
    STA MT0
    LDA RPYH,X
    ADC #0
    STA MT1
    LDA RBY1L
    SEC
    SBC MT0
    LDA RBY1H
    SBC MT1
    BMI rb_t
    LDA RBY0L                   ; d = RB's top - y - 3: the first segment met is
    SEC                         ;   i = max(1, ceil(d / 8)), if i <= n
    SBC RPYL,X
    STA MT0
    LDA RBY0H
    SBC RPYH,X
    STA MT1
    LDA MT0
    SEC
    SBC #3
    STA MT0
    LDA MT1
    SBC #0
    BMI rb_i1
    BNE rb_t
    LDA MT0
    BEQ rb_i1
    CLC
    ADC #7
    ROR A
    LSR A
    LSR A
    CMP RPN,X
    BCC rb_hit
    BEQ rb_hit
    BNE rb_n
rb_i1:
    LDA #1
rb_hit:
    ASL A                       ; LADY = y + 8i, LADX = x
    ASL A
    ASL A
    CLC
    ADC RPYL,X
    STA LADYL
    LDA RPYH,X
    ADC #0
    STA LADYH
    LDA RPXL,X
    STA LADXL
    LDA RPXH,X
    STA LADXH
    SEC
    RTS
rb_n:
    INX
    JMP rb_l

rb_point:                       ; RB = the point tested (PTX, PTY)
    LDA PTXL
    STA RBX0L
    STA RBX1L
    LDA PTXH
    STA RBX0H
    STA RBX1H
    LDA PTYL
    STA RBY0L
    STA RBY1L
    LDA PTYH
    STA RBY0H
    STA RBY1H
    RTS

; ---- line 462: burning (50 steps after an explosion): rand(1,5) == 1 makes a flame at
; rand(4,12), rand(4,12) (a particle; its numbers from the level
; stream's, as the reference's) ----
pl_burn:
    LDA BURN
    BEQ pbu_r
    LDA #5
    JSR lr_rand
    CMP #0
    BNE pbu_d
    JSR AREA_PBURN              ; a flame at rand(4,12), rand(4,12) (bank 1)
pbu_d:
    DEC BURN
pbu_r:
    RTS

; ---- the gamepad: this step's stick and button, pressed and released ----
pl_pad:
    LDA #0
    STA T0
    LDA SWCHA                   ; active low: 7 right, 6 left, 5 down, 4 up
    ASL A
    BCS ps_k1
    PHA
    LDA T0
    ORA #K_R
    STA T0
    PLA
ps_k1:
    ASL A
    BCS ps_k2
    PHA
    LDA T0
    ORA #K_L
    STA T0
    PLA
ps_k2:
    ASL A
    BCS ps_k3
    PHA
    LDA T0
    ORA #K_D
    STA T0
    PLA
ps_k3:
    ASL A
    BCS ps_k4
    LDA T0
    ORA #K_U
    STA T0
ps_k4:
    LDA INPT1                   ; button 1 (two-button mode: bit 7 set while held): jump
    BPL ps_k4b
    LDA T0
    ORA #K_J
    STA T0
ps_k4b:
    LDA INPT0                   ; button 2: the attack
    BPL ps_k5
    LDA T0
    ORA #K_A
    STA T0
ps_k5:
    LDA KPREV                   ; pressed and released, from the step before
    EOR #$FF
    AND T0
    STA KPRS
    LDA T0
    EOR #$FF
    AND KPREV
    STA KREL
    LDA T0
    STA KRAW
    STA KPREV
    LDA #76                    ;@PROF
    STA MARK                  ;@PROF
    LDA PFIRE                 ; firing - 1 (line 448: every step)
    BEQ plk_f0
    DEC PFIRE
plk_f0:
    LDA KPRS                  ; im_keys only with a press it reads (K_J, K_A), the WHOA
    AND #K_J+K_A              ;   sprite, or bombs or ropes past 99; otherwise all it does
    BNE plk_go                ;   is the WHOA timer, done here (tests in the caller:
    LDA PSPR                  ;   docs/DISPLAYBANKS.md 6)
    CMP #SP_WHOA
    BEQ plk_go
    LDA BOMBS
    CMP #100
    BCS plk_go
    LDA ROPES
    CMP #100
    BCS plk_go
    LDA #WHOAMAX
    STA WHOAT
    RTS
plk_go:
    LDA #SH_IMKEYS            ; (the items' presses: src/items.asm)
    JMP th_call

; ---- lines 515-571: the stun's timer (while its sprite shows), the fall's timer, the
; long drop: more than 16 falling steps, then on the ground (running, standing, ducking,
; looking up): stunned, a life or more off, a bounce of 3 ----
pl_active:
    LDA PSPR
    CMP #SP_STUN
    BNE pa_fall
    LDA STUNT
    BEQ pa_s1
    DEC STUNT
    LDA #102                    ; (line 518: image_speed 0.4)
    JSR sf_ims                ; the picture's speed = A
pa_s1:
    LDA STUNT
    BNE pa_fall
    LDA #0
    STA STUNNED
pa_fall:
    LDA YVH                     ; yVel > 0, not climbing: falling
    BMI pa_ground
    ORA YVL
    BEQ pa_ground
    LDA PST
    CMP #ST_CLIMB
    BEQ pa_ground
    INC FALLT
    BNE pa_r
    DEC FALLT
pa_r:
    LDA FALLT                   ; past 14 steps with a parachute (G5-5: bank 0's eq_para)
    CMP #15
    BCC pa_r1
    LDA EQF2
    LSR A
    BCC pa_r1
    LDA #96
    JMP b0_call
pa_r1:
    RTS
pa_ground:
    LDA PST
    CMP #ST_RUN
    BEQ pa_g1
    CMP #ST_STAND
    BEQ pa_g1
    CMP #ST_DUCK
    BEQ pa_g1
    CMP #ST_LOOK
    BNE pa_zero
pa_g1:
    LDA FALLT
    CMP #17
    BCC pa_zero
    LDA #1                      ; the long drop
    STA STUNNED
    STA BOUNCED
    LDX #10                     ; over 48: 10 off; over 32: 2; else 1
    LDA FALLT
    CMP #49
    BCS pa_hurt
    LDX #2
    CMP #33
    BCS pa_hurt
    LDX #1
pa_hurt:
    STX T1
    LDA PLIFE
    SEC
    SBC T1
    STA PLIFE
    JSR AREA_PBLIF              ; life under 1: blood (3, bank 1)
    LDA STUNT                   ; stunTimer += 60
    CLC
    ADC #60
    BCC pa_st
    LDA #$FF
pa_st:
    STA STUNT
    LDA #0                      ; yVel = -3
    STA YVL
    LDA #$FD
    STA YVH
pa_zero:
    LDA #0
    STA FALLT
    LDA PARAO                   ; no more falling: the parachute off (line 566)
    BEQ pa_r1
    LDA #99
    JMP b0_call

; ---- lines 602-658: stunned or dead, the player bounces ----

; MP = v * N / D (X: 0 xVel, 2 yVel; A = N, Y = D), its size rounded to the nearest
; 1/256, its sign v's
fric_mul:                       ; MT *= A (8.8): 0.2 (51) exactly, as 1 / 5 (webs, ducking),
    CMP #51                     ;   else mul88
    BNE fm_88
    LDA #1
    LDY #5
    JSR vscale_mt
    LDA MP0
    STA MT0
    LDA MP1
    STA MT1
    RTS
fm_88:
    JMP mul88

vscale_mt:                      ; the same with v in MT0/MT1
    STA VN
    STY VD
    LDA MT1
    JMP vs_mt
vscale:
    STA VN
    STY VD
    LDA XVL,X
    STA MT0
    LDA XVH,X
    STA MT1
vs_mt:
    STA VSG
    JSR abs_mt
    LDA #0
    STA MP0
    STA MP1
    LDY VN
vs_m:
    BEQ vs_d
    LDA MP0
    CLC
    ADC MT0
    STA MP0
    LDA MP1
    ADC MT1
    STA MP1
    DEY
    JMP vs_m
vs_d:
    LDA VD                      ; + D / 2, then / D
    LSR A
    CLC
    ADC MP0
    STA MP0
    LDA MP1
    ADC #0
    STA MP1
    LDA #0
    LDY #16
vs_l:
    ASL MP0
    ROL MP1
    ROL A
    BCS vs_s
    CMP VD
    BCC vs_n
vs_s:
    SBC VD
    INC MP0
vs_n:
    DEY
    BNE vs_l
    LDA VN                      ; (* 0.3 only: 7 * 0.2 is 1.4000000000000001, above)
    CMP #3
    BNE vs_sg
    LDA VD
    CMP #10
    BNE vs_sg
    LDA MP0                     ; x.4 as a double product (8 * 0.3 = 2.4): frac(1.4 ..
    CMP #102                    ;   3.4) is 0.3999999999999999, so moveTo's round(1 /
    BNE vs_sg                   ;   frac) is 3: kept as 101 (RINV 3; 102 gives 2, as
    LDA MP1                     ;   0.4 and 4.4 up)
    BEQ vs_sg
    CMP #4
    BCS vs_sg
    DEC MP0
vs_sg:
    LDA VSG
    BPL vs_p
    LDA #0
    SEC
    SBC MP0
    STA MP0
    LDA #0
    SBC MP1
    STA MP1
vs_p:
    RTS

; ---- lines 2066-2079: stunned or dead, the sprite ----
pl_hurtspr:
    LDA STUNNED
    ORA DEAD
    BEQ phs_done
    LDA XVL
    ORA XVH
    BNE phs_mv
    LDA #SP_DIE                 ; still: dead, or stunned
    LDX DEAD
    BNE phs_set
    LDA #SP_STUN
    JMP phs_set
phs_mv:
    LDA BOUNCED
    BEQ phs_air
    LDA #SP_DIEF                ; bounced: rising or falling
    LDX YVH
    BPL phs_set
    LDA #SP_DIEB
    JMP phs_set
phs_air:
    LDA #SP_DIELR               ; thrown: left or right
    LDX XVH
    BPL phs_set
    LDA #SP_DIELL
phs_set:
    STA PSPR
    LDA WALLH                   ; (line 2088) thrown by the shopkeeper: a wall hurts (bank 1)
    BEQ phs_nw
    JSR AREA_WALLH
phs_nw:
    LDA BOUNCED                 ; (line 2101) a floor now, not bounced yet: bounced
    BNE phs_done
    JSR col_bot
    BEQ phs_done
    JSR AREA_PBNC               ; bounced (and blood: 3, bank 1)
phs_done:
    RTS

; ---- line 337: dead and hidden: xVel, yVel 0, bounced (the bounce then adds 1) ----
pl_hidden:
    LDA DEAD
    BEQ phd_r
    LDA PHIDE
    BEQ phd_r
    JSR sf_v0                 ; xVel 0 (A 0)
    LDA #1
    STA BOUNCED
    LDA #$FF                    ; (vgrav: no run)
    STA PSTRT
phd_r:
    RTS

; ---- line 1757: life under -99 (-128..-100), shown: hidden, and blood.
; Returns Z clear when hidden (line 1763's test: the hazards skipped) ----
pl_gib:
    LDA PHIDE
    BNE pg_r
    LDA PLIFE
    BPL pg_shown
    CMP #$9D                    ; -100 and below: $80..$9C
    BCS pg_shown
    JMP AREA_PGIB               ; hidden (and blood: 3, bank 1)
pg_r:
    RTS
pg_shown:
    LDA #0
    RTS

; ---- line 1765: crushed: the middle in a solid (the boulder, a block that fell or that he walked
; into: tested only then): life - 99 (at least -128), yVel -3, sndDie, hidden, blood 3.
; Z clear when crushed (the hazards after it skipped: hidden) ----
pl_crush:
    LDA BLS
    ORA PCRCK
    BEQ plc_n
    LDA #0
    STA PCRCK
    LDY #0
    JSR pt_solid
    BEQ plc_r
    LDY #SX_CRUSH               ; (alive till now: counted)
    LDA PLIFE
    BEQ plc_c
    BMI plc_c
    JSR st_inc
plc_c:
    LDA PLIFE
    SEC
    SBC #99
    BVC plc_l
    LDA #$80
plc_l:
    STA PLIFE
    LDA #0
    STA YVL
    LDA #$FD
    STA YVH
    LDA #$FF
    STA PSTRT
    LDA #SN_DIE
    JSR sfx_req
    JMP AREA_PGIB               ; (hidden, blood 3; Z clear)
plc_n:
    LDA #0
plc_r:
    RTS

; ---- line 2124: no life left: dead ----
pl_died:
    LDA DEAD
    BNE pd_done
    LDA PLIFE
    BEQ pd_dead
    BPL pd_done
pd_dead:
    LDA #0
    STA PLIFE
    LDA #1
    STA DEAD
    LDA #153                  ; the records (rc_die)
    JSR b0_call
    LDA #SN_DIE               ; (sound)
    JSR sfx_req
pd_done:
    RTS

; ---- line 2201: invincibility (not while dead) and blink ----
pl_count:
    LDA DEAD
    BNE pc_b
    LDA INVINC
    BEQ pc_b
    DEC INVINC
pc_b:
    LDA BLINK
    BEQ pc_b0
    DEC BLINK
    LDA BLTOG
    EOR #1
    STA BLTOG
    RTS
pc_b0:
    STA BLTOG
    RTS

; ---- the collision flags (lines 91-116), from this step's cells ----
pl_flags:
    JSR pl_cells                ; the lines' cells, once: each flag is two lookups
    LDX RYT                     ; row y-TBOFF: columns x-6 (colLeft), x+5 (colRight),
    LDA LMROWLO,X
    STA PTR3
    LDA LMROWHI,X
    STA PTR3+1
    LDY CXM6                    ;   x-5 .. x+4 (colPlat: a ledge in the bounds' cells)
    LDA (PTR3),Y
    STA CL
    LDY CXP5
    LDA (PTR3),Y
    STA CR
    LDY CXM5
    LDA (PTR3),Y
    LDY CXP4
    ORA (PTR3),Y
    STA T1
    LDX RYB7                    ; row y+7: the same
    LDA LMROWLO,X
    STA PTR3
    LDA LMROWHI,X
    STA PTR3+1
    LDY CXM6
    LDA (PTR3),Y
    ORA CL
    AND #1
    STA CL
    LDY CXP5
    LDA (PTR3),Y
    ORA CR
    AND #1
    STA CR
    LDY CXM5
    LDA (PTR3),Y
    LDY CXP4
    ORA (PTR3),Y
    ORA T1
    AND #4
    STA CPL
    LDX RYT1                    ; colTop: row y-TBOFF-1, columns x-5 .. x+4
    LDA LMROWLO,X
    STA PTR3
    LDA LMROWHI,X
    STA PTR3+1
    LDY CXM5
    LDA (PTR3),Y
    LDY CXP4
    ORA (PTR3),Y
    AND #1
    STA CT
    LDX RYB8                    ; colBot: row y+8; colPlatBot: a ledge there
    LDA LMROWLO,X
    STA PTR3
    LDA LMROWHI,X
    STA PTR3+1
    LDY CXM5
    LDA (PTR3),Y
    LDY CXP4
    ORA (PTR3),Y
    TAX
    AND #1
    STA CB
    TXA
    AND #4
    STA CPB
    JSR col_ladder
    STA CLAD
    LDA #0                      ; the push blocks near: colSolidLeft/Right (the side lines'
    STA CSL                     ;   own geometry, so they join colLeft/Right too), and
    STA CSR                     ;   the top and bottom lines
    LDA NNEAR
    BEQ ps_cdone
    LDA #$FA
    JSR blk_side
    STA CSL
    ORA CL
    STA CL
    LDA #5
    JSR blk_side
    STA CSR
    ORA CR
    STA CR
    LDA PYL                     ; row y-TBOFF-1
    CLC
    JSR sf_top                ; MT = PY's A - TBOFF
    JSR blk_hline
    ORA CT
    STA CT
    JSR sf_y8                 ; row y+8
    JSR blk_hline
    ORA CB
    STA CB
ps_cdone:
    RTS

SPFRAME:                        ; SP_* -> the first frame drawn for it (a rope's climb
    .byte 0,0,2,2,1,1,10,8,9,11,0,12,1,18,19,20,21,22,23,24,12   ;   draws the ladder's)
PNFR:                           ; SP_* -> its sprite's frames (GM8's wrap; checked by
    .byte 1,7,6,6,1,10,1,1,1,1,7,6,9,5,1,1,1,1,1,11,12            ;   tools/stbuild.py)

; ---- R7: runs of instructions that stood in several places (build/harness/patch_r7.py). Each
; leaves A, X, Y and the flags as the run did ----
sf_top:                       ; MT = PY's A - TBOFF
    SBC TBOFF
    STA MT0
    LDA PYH
    SBC #0
    STA MT1
    RTS
sf_y8:                        ; MT = the player's y + 8
    LDA PYL
    CLC
    ADC #8
    STA MT0
    LDA PYH
    JMP sf_mt1c               ; MT1 = A and the carry
sf_dpx:                       ; |the player's x - A:MT0|
    ADC #0
    STA MT1
    LDA PXL
    SEC
    SBC MT0
    STA MT0
    LDA PXH
    SBC MT1
    STA MT1
    JSR abs_mt
    LDA MT1
    RTS
sf_xv0:                       ; xVel 0 (A 0)
    LDA #0
    STA XVL
    STA XVH
    RTS
sf_ims:                       ; the picture's speed = A
    STA IMSL
    LDA #0
    STA IMSH
    RTS

; ---- R9: more runs that stood in several places (build/harness/patch_r9.py). Each leaves A, X, Y
; and the flags as the run did ----
sf_bt1:                       ; BT1 and the carry; A = BT0
    ADC #0
    STA BT1
    LDA BT0
    SEC
    RTS
sf_ladx:                      ; the player's x = the ladder's + 8
    LDA LADXL
    CLC
    ADC #8
    STA PXL
    LDA LADXH
    ADC #0
    STA PXH
    RTS
sf_nmt:                       ; MT = -MT
    LDA #0
    SEC
    SBC MT0
    STA MT0
    LDA #0
    SBC MT1
    STA MT1
    RTS
sf_mty:                       ; MT = A and slot X's y's high byte
    STA MT0
    LDA EYH,X
    ADC #0
    STA MT1
    RTS
sf_mt1c:                      ; MT1 = A and the carry
    ADC #0
    STA MT1
    RTS
sf_mt1n:                      ; MT1 = A less the borrow
    ADC #$FF
    STA MT1
    RTS

; ---- R9: more runs that stood in several places (build/harness/patch_r9.py). Each leaves A, X, Y
; and the flags as the run did ----
sf_fall:                      ; falling, gravity on
    LDA #ST_FALL
    STA PST
    LDA YAH
    CLC
    ADC GRAVF
    STA YAH
    RTS
sf_v0:                        ; at rest (A 0)
    JSR sf_xv0
    STA YVL
    STA YVH
    RTS
