; The Mines' bank (bank 1 of the CPU's half): the Mines' enemies and their logic.
; Assembled at $8000 after the fixed bank, with its symbols (tools/stbuild.py): this
; code calls the fixed bank's routines and reads its tables; the fixed bank calls in
; only through the header. The bank is in all through play (AREA_BANK, selected by
; the fixed bank), so nothing here switches banks.
    .org $8000
    JMP mn_step                 ; AREA_STEP: A = the slot's type
    JMP en_alarms               ; AREA_ALARMS
    JMP an_dz                   ; AREA_ANIM (then the particles' step)
    JMP ex_all                  ; AREA_EXPL
    JMP ex_draw                 ; AREA_XDRAW
    JMP ex_player               ; AREA_BLAST
    JMP rd_far                  ; AREA_RDRAW (bank 4)
    JMP pl_spikes               ; AREA_SPIKE
    JMP pl_spkdead              ; AREA_SPKD
    JMP traps_coll              ; AREA_TRAPS
    JMP pl_arrows               ; AREA_ARROW
    JMP cv_col                  ; AREA_CVCOL
    JMP cv_whip                 ; AREA_CVWHIP
    JMP en_einit                ; AREA_EINIT
    JMP pl_webjump              ; AREA_WEBJ
    JMP jr_whip                 ; AREA_JWHIP
    JMP dm_whipc                ; AREA_DMWHIP
    JMP pl_bnc                  ; AREA_PBNC
    JMP pl_gibd                 ; AREA_PGIB
    JMP pl_blif                 ; AREA_PBLIF
    JMP pl_burnf                ; AREA_PBURN
    JMP pl_wallh                ; AREA_WALLH
    JMP rub_solid               ; AREA_RUB (b1_call: bank 4's ex_rub)
    JMP rub_big                 ; AREA_RUBB (bank 0's bl_blast)
    JMP rub_small               ; AREA_RUBS
    JMP ba_draw                 ; AREA_BADRAW

mn_step:
    CMP #ET_SNAKE
    BNE mn_tsk
    JMP snake_step
mn_tsk:
    CMP #ET_SKEL                ; the skeleton (G3-7)
    BNE mn_t2
    JMP skel_step
mn_t2:
    CMP #ET_BAT                 ; the bat: bank 4
    BNE mn_t3
    LDA #39
    JMP area2
mn_t3:
    CMP #ET_SPHANG
    BNE mn_t4
    JMP sphang_step
mn_t4:
    CMP #ET_SPIDER
    BNE mn_t4c
    JMP spider_step
mn_t4c:
    CMP #ET_CAVE
    BEQ mn_cv
    CMP #ET_SHOP                ; (the shopkeeper: the caveman's body)
    BNE mn_t4g
mn_cv:
    JMP cave_step
mn_t4g:
    CMP #ET_GSPH                ; giant spiders: bank 4
    BEQ mn_gs
    CMP #ET_GSP
    BNE mn_t4s
mn_gs:
    LDA #0
    JMP area2
mn_t4s:
    CMP #ET_SCAR                ; the scarab: bank 4
    BNE mn_t5
    LDA #18
    JMP area2
mn_t5:
    CMP #ET_ROCK                ; items: a rock; a skull or a jar
    BCC mn_t5t
    BNE mn_t5j
    JMP rock_step
mn_t5j:
    CMP #ET_JAR+1
    BCS mn_t5h
    JMP jar_step
mn_t5h:
    CMP #ET_DAMSEL              ; the damsel: oItem's step, then hers (bank 3); her
    BCS mn_dm                   ;   "HELP!" (bank 3)
mn_hv:
    JMP hv_step
mn_dm:
    BNE mn_hl
    JSR hv_step
    LDA #0
    JMP dm_call
mn_hl:
    CMP #ET_DICE                ; a die: oItem's flight as oDice's, then its roll (bank 3;
    BEQ mn_dc                   ;   not in the step its slot was made)
    CMP #ET_IDOL                ; the idol: oItem's step, then its own (bank 3)
    BEQ mn_id
    CMP #ET_BOULDER             ; the boulder: its step held back (en_step runs it,
    BNE mn_hl2                  ;   after the level's treasure)
    LDX EK
    LDA #1
    STA EAL1,X
    RTS
mn_hl2:
    CMP #ET_BALL                ; Kali's ball: oItem's step, then its own (bank 5); never at
    BNE mn_hl3                  ;   rest
    LDX EK
    LDA ESTAT,X
    BMI mn_hv
    JSR hv_step
    LDX EK
    JSR sb_esbf               ; slot X's state's bit 6 clear
    LDA #6
    JMP b5_call
mn_hl3:
    CMP #ET_GUN                 ; (a shotgun, G1's kinds: oItem's flight)
    BCS mn_hv
    LDA #15
    JMP dm_call
mn_dc:
    LDX EK
    LDA ESTAT,X
    BMI mn_hv
    JSR hv_step
    LDA #114
    JMP dm_call
mn_id:
    LDX EK
    LDA ESTAT,X
    BMI mn_hv
    JSR hv_step
    LDA #120
    JMP dm_call
mn_t5t:
    CMP #ET_TRS                 ; moving treasure: bank 2
    BCC mn_t5b
    LDA #SH_TRBODY
    JMP th_call
mn_t5b:
    CMP #ET_BOMB
    BNE mn_t7
    JMP bomb_step
mn_t7:
    CMP #ET_ROPE
    BNE mn_t8
    JMP rope_step
mn_t8:
    CMP #ET_ARROW
    BNE mn_none
    JMP arrow_step
mn_none:
    RTS

; ==========================================================================
; The skeleton (oSkeleton, after oEnemy's step: its view test, spikes; G3-7). IDLE (0)
; counts ECNT down from 20, then WALK (1) at xVel +-1, turning at a wall (not when walled
; both sides within 4); ESPR 0 standing, 1 walking (its boxes); EANL/EANH the walk's
; image_index (speed 0.5, 5 frames, each drawn). Dead: 3 oBones (particles:
; DZ_BONE) and an oSkull at (x + 8, y + 8), yVel -rand(1,3), xVel rand(0,3) - rand(0,3) (its
; own stream), and gone.
; ==========================================================================
SKL_WALK   = 1
SKMXL      = $4F0C            ; (src/items.asm's IMQXL .. IMQK: the skull made)
SKMXH      = $4F0D
SKMYL      = $4F0E
SKMYH      = $4F0F
SKMK       = $4F10
SKQ0       = $4F12            ; (the skull's slot, a number)
SKQ1       = $4F13
skel_step:
    JSR en_inview
    BCS skl_go
    RTS
skl_go:
    JSR en_spikes               ; oEnemy's step (line 171): spikes
    JSR en_moveto
    LDA #6                      ; yVel += 0.6, at most 10
    JSR en_grav
    LDA #8                      ; in a solid at (x + 8, y + 8): hp 0
    LDY #8
    JSR ept_solid
    BEQ skl_hp
    JSR sb_hp0                ; slot EK's life 0 (A 0)
skl_hp:
    LDX EK
    LDA EHP,X
    BMI skl_die
    BNE skl_alive
skl_die:
    JMP skl_dead
skl_alive:
    JSR ecol_bot                ; on the ground: yVel 0
    BEQ skl_st
    JSR sb_vy0                ; slot X's yVel = A (both bytes), its ground looked for again
skl_st:
    LDX EK
    LDA ESTAT,X
    BNE skl_w
    LDA ECNT,X                  ; IDLE: the counter down; at 0, WALK
    BEQ skl_i0
    DEC ECNT,X
    BNE skl_sol
skl_i0:
    LDA #SKL_WALK
    STA ESTAT,X
    JMP skl_sol
skl_w:
    CMP #SKL_WALK
    BNE skl_sol
    LDA EBT                     ; walled within 4 both sides (isCollisionLeft(4) and
    STA ET0                     ;   isCollisionRight(4)): nothing
    LDA EBL
    SEC
    SBC #4
    JSR eline_v
    BEQ skl_w1
    LDA EBT
    STA ET0
    LDA EBR
    CLC
    ADC #3
    JSR eline_v
    BNE skl_w3
skl_w1:
    JSR ecol_left               ; else a wall at 1 either side: turn
    BNE skl_turn
    JSR ecol_right
    BEQ skl_w3
skl_turn:
    JSR sb_turn               ; slot EK turned round
skl_w3:
    JSR sb_vxl0               ; xVel: -1 facing left, 1 right
    LDA EFACE,X
    BNE skl_x1
    LDA #$FF
    BNE skl_x2
skl_x1:
    LDA #1
skl_x2:
    STA EVXH,X
skl_sol:
    JSR ecol_solid              ; in a solid: y - 2
    BEQ skl_look
    LDA EYCL
    SEC
    SBC #2
    STA EYCL
    BCS skl_look
    DEC EYCH
skl_look:
    LDX EK                      ; its look: the stand (art 6) or the walk's frame (7-11),
    LDA ESTAT,X                 ;   facing right + 6
    CMP #SKL_WALK
    BEQ skl_lw
    LDA #0
    STA ESPR,X
    LDY #6
    BNE skl_lf
skl_lw:
    LDA #1
    STA ESPR,X
    LDA EANL,X                  ; image_index + 0.5, mod 5
    CLC
    ADC #$80
    STA EANL,X
    LDA EANH,X
    ADC #0
    CMP #5
    BCC skl_la
    LDA #0
skl_la:
    STA EANH,X
    CLC
    ADC #7
    TAY
skl_lf:
    LDA EFACE,X
    BEQ skl_lg
    TYA
    CLC
    ADC #6
    TAY
skl_lg:
    LDA SKGLO,Y                 ; (from the level's art's column)
    CLC
    ADC LVART
    STA EN0GLO,X
    LDA SKPW,Y
    STA EN0PW,X
    LDA SKPG,Y
    STA EN0PG,X
    RTS
skl_dead:
    LDA #3                      ; 3 bones at (x + 8, y + 8) (the particles)
    STA DZSN
    LDA #DZ_BONE
    STA DZSK
    LDA #8
    TAY
    JSR dz_exc
    LDA EXCL                    ; the skull at (x + 8, y + 8)
    CLC
    ADC #8
    STA SKMXL
    LDA EXCH
    ADC #0
    STA SKMXH
    LDA EYCL
    CLC
    ADC #8
    STA SKMYL
    LDA EYCH
    ADC #0
    STA SKMYH
    LDA #1                      ; (the skull's kind)
    STA SKMK
    LDA #SH_IMMAKE
    JSR th_call
    BCS skl_gone
    STX SKQ0
    LDA #3                      ; yVel = -rand(1,3)
    JSR en_rand
    CLC
    ADC #1
    EOR #$FF
    CLC
    ADC #1
    LDX SKQ0
    STA EVYH,X
    LDA #0
    STA EVYL,X
    LDA #4                      ; xVel = rand(0,3) - rand(0,3)
    JSR en_rand
    STA SKQ1
    LDA #4
    JSR en_rand
    STA MT2
    LDA SKQ1
    SEC
    SBC MT2
    LDX SKQ0
    STA EVXH,X
    LDA #0
    STA EVXL,X
skl_gone:
    LDX EK
    LDA #KC_SKELETONS           ; (counted: countsAsKill)
    JSR kc_kill
    LDA #ET_NONE
    STA ETYP,X
    RTS

; ---- the snake ----
; ==========================================================================
; The snake (oSnake's step, after oEnemy's: the parts of oEnemy's that matter here are
; its own view test; water, lava, spikes, the altar and being thrown come later)
; ==========================================================================
SN_IDLE    = 0
SN_WALK    = 1

snake_step:
    JSR en_inview
    BCS snk_go
    RTS
snk_go:
    JSR en_spikes               ; oEnemy's step (line 171): spikes
    LDA #42                    ;@PROF
    STA MARK                  ;@PROF
    JSR en_moveto
    LDA #43                    ;@PROF
    STA MARK                  ;@PROF
    LDA #6                      ; yVel += 0.6, at most 10
    JSR en_grav
    LDA #44                    ;@PROF
    STA MARK                  ;@PROF
    LDA #8                      ; inside a solid: dead
    LDY #8
    JSR ept_solid
    BEQ snk_hp
    JSR sb_hp0                ; inside a solid: hp 0
snk_hp:
    LDX EK                      ; hp < 1: dead (a stomp too)
    LDA EHP,X
    BMI snk_die
    BNE snk_alive
snk_die:
    JMP en_bleed                ; gone, its blood
snk_alive:
    JSR ecol_bot                ; on the ground: yVel = 0
    BEQ snk_st
    LDX EK
    LDA #0
    STA EVYL,X
    JSR sb_vyst2              ; slot X's yVel's high byte; its ground looked for again
snk_st:
    LDX EK
    LDA ESTAT,X
    CMP #SN_IDLE
    BNE snk_walk
    LDA ECNT,X                  ; idle: count down, then face a random way and walk
    BEQ snk_i1
    DEC ECNT,X
    JMP snk_after
snk_i1:
    LDA #2                      ; rand(0,1)
    JSR en_rand
    LDX EK
    STA EFACE,X
    LDA #SN_WALK
    STA ESTAT,X
    JMP snk_after
snk_walk:
    CMP #SN_WALK
    BEQ snk_w0
    JMP snk_after
snk_w0:
    JSR ecol_left               ; a wall either side: turn
    BNE snk_turn
    JSR ecol_right
    BEQ snk_w1
snk_turn:
    JSR sb_turn               ; slot EK turned round
snk_w1:
    LDX EK                      ; no floor ahead: turn
    LDA EFACE,X
    BNE snk_w2
    LDA #$FF
    LDY #16
    JSR ept_solid
    BNE snk_w3
    LDX EK
    LDA #1
    STA EFACE,X
    BNE snk_w3
snk_w2:
    LDA #16
    LDY #16
    JSR ept_solid
    BNE snk_w3
    LDX EK
    LDA #0
    STA EFACE,X
snk_w3:
    LDA #$FF                    ; boxed in both ways (no floor or a wall, each side):
    LDY #16                     ;   stand, facing away from a wall on the left
    JSR ept_solid
    BEQ snk_lok
    LDA #$FF
    LDY #0
    JSR ept_solid
    BEQ snk_move
snk_lok:
    LDA #16
    LDY #16
    JSR ept_solid
    BEQ snk_rok
    LDA #16
    LDY #0
    JSR ept_solid
    BEQ snk_move
snk_rok:
    LDA #$FF
    LDY #0
    JSR ept_solid
    LDX EK
    CMP #0
    BEQ snk_bl
    LDA #1
    STA EFACE,X
    BNE snk_b2
snk_bl:
    LDA #0
    STA EFACE,X
snk_b2:
    JSR sb_vx0                ; slot X's xVel 0 (A 0)
    JMP snk_rnd
snk_move:
    JSR sb_vxl0               ; walk: 1 a step
    LDA EFACE,X
    BNE snk_mr
    LDA #$FF
    STA EVXH,X
    BNE snk_rnd
snk_mr:
    LDA #1
    STA EVXH,X
snk_rnd:
    LDA #<656                   ; rand(1,100) == 1: stop for 20 .. 50 steps
    LDY #>656
    JSR en_chance
    BCS snk_after
    JSR sb_cnt                ; rand(20,50)
    LDA #SN_IDLE
    STA ESTAT,X
    JSR sb_vx0                ; slot X's xVel 0 (A 0)
snk_after:
    LDA #45                    ;@PROF
    STA MARK                  ;@PROF
    JSR ecol_solid              ; inside a solid: up 2
    BEQ snk_anim
    LDA EYCL
    SEC
    SBC #2
    STA EYCL
    LDA EYCH
    SBC #0
    STA EYCH
snk_anim:
    LDA #46                    ;@PROF
    STA MARK                  ;@PROF
    JSR sb_vxq                ; image_speed 0.2 still, 0.4 walking
    BEQ snk_a2
    LDA #102
    BNE snk_a3
snk_a2:
    LDA #51
snk_a3:
    CLC
    ADC EANL,X
    STA EANL,X
    BCC snk_done
    INC EANH,X
snk_done:
    RTS


; ==========================================================================
; The spiders. oSpiderHang waits on the ceiling until the ceiling is gone or the
; player passes below within 90, then becomes an oSpider in the same slot (with its
; random stream). oSpider flips down (sSpiderFlip, 9 frames at 0.4), then hops at
; the player: an alarm 5-20 steps on, bounces of 2-5 up while within 90, 1 in 4
; a rest.
; ==========================================================================
SP_IDLE    = 0
SP_BOUNCE  = 1
SP_RECOVER = 2
SP_DROWNED = 4

sphang_step:
    JSR en_inview
    BCS sph_go
    RTS
sph_go:
    LDA #8                      ; inside a solid: dead
    LDY #4
    JSR ept_solid
    BEQ sph_hp
    JSR sb_hp0                ; inside a solid: hp 0
sph_hp:
    LDX EK                      ; hp < 1: dead (a stomp too)
    LDA EHP,X
    BMI sph_die
    BNE sph_alive
sph_die:
    JMP en_bleed                ; gone, its blood
sph_alive:
    LDA #0                      ; no ceiling above: drop
    LDY #$F0
    JSR ept_solid
    BEQ sph_drop
    LDA #66
    JSR area2               ; the player below, within 90 and 8 across
    BCC sph_done
    LDA PYH                     ; player y > y
    CMP EYCH
    BCC sph_done
    BNE sph_x
    LDA EYCL
    CMP PYL
    BCS sph_done
sph_x:
    LDA EXCL                    ; |px - (x + 8)| < 8
    CLC
    ADC #8
    STA ET0
    LDA EXCH
    ADC #0
    STA ET1
    LDA PXL
    SEC
    SBC ET0
    STA MT0
    LDA PXH
    SBC ET1
    STA MT1
    JSR abs_mt
    LDA MT1
    BNE sph_done
    LDA MT0
    CMP #8
    BCS sph_done
sph_drop:
    LDX EK                      ; an oSpider in this slot: idle, still, flipping
    LDA #ET_SPIDER
    STA ETYP,X
    STA NSPID
    LDA #0
    STA ESTAT,X
    STA EVXL,X
    STA EVXH,X
    STA EVYL,X
    STA EVYH,X
    STA ESPR,X
    STA EANL,X
    STA EANH,X
    STA EAL0,X
    LDA #$FF                    ; (a new run for en_grav)
    STA ESTRT,X
sph_done:
    RTS

spider_step:
    JSR en_inview
    BCS spd_go
    RTS
spd_go:
    JSR en_spikes               ; oEnemy's step (line 171): spikes
    JSR en_moveto
    LDA #2                      ; yVel += 0.2, at most 10
    JSR en_grav
    LDA #8                      ; inside a solid: dead
    LDY #8
    JSR ept_solid
    BEQ spd_hp
    JSR sb_hp0                ; inside a solid: hp 0
spd_hp:
    LDX EK                      ; hp < 1: dead (a stomp too)
    LDA EHP,X
    BMI spd_die
    BNE spd_alive
spd_die:
    JMP en_bleed                ; gone, its blood
spd_alive:
    JSR ecol_right              ; walls: xVel 1 off the right one, -1 off the left
    BEQ spd_w1
    JSR sb_vxl0               ; slot EK's xVel's low byte 0 (A 0)
    LDA #1
    STA EVXH,X
spd_w1:
    JSR ecol_left
    BEQ spd_w2
    JSR sb_vxl0               ; slot EK's xVel's low byte 0 (A 0)
    LDA #$FF
    STA EVXH,X
spd_w2:
    LDX EK
    LDA ESTAT,X
    CMP #SP_IDLE
    BNE spd_s1
    LDA #16                     ; idle: alarm 0 in rand(5,20), recover
    JSR en_rand
    CLC
    ADC #5
    LDX EK
    STA EAL0,X
    LDA #SP_RECOVER
    STA ESTAT,X
    JMP spd_top
spd_s1:
    CMP #SP_RECOVER
    BNE spd_s2
    JSR ecol_bot                ; recovering: still on the ground
    BEQ spd_top
    LDX EK
    JSR sb_vx0                ; slot X's xVel 0 (A 0)
    JMP spd_top
spd_s2:
    CMP #SP_BOUNCE
    BNE spd_s3
    LDA #66
    JSR area2
    BCC spd_s3b
    JSR ecol_bot                ; bouncing within 90: hop at the player
    BEQ spd_top
    JSR spd_hop8
    LDA #<16384                 ; rand(1,4) == 1: rest
    LDY #>16384
    JSR en_chance
    BCS spd_top
    LDX EK
    LDA #SP_IDLE
    STA ESTAT,X
    JSR sb_vx0                ; slot X's xVel 0 (A 0)
    JSR sb_vyst               ; (a new run for en_grav)
    JMP spd_top
spd_s3b:
    LDX EK
    LDA ESTAT,X
spd_s3:
    CMP #SP_DROWNED
    BEQ spd_top
    LDA #SP_IDLE
    STA ESTAT,X
spd_top:
    JSR ecol_top                ; a ceiling: yVel = 1
    BEQ spd_done
    LDX EK
    LDA #0
    STA EVYL,X
    LDA #1
    JSR sb_vyst2              ; (a new run for en_grav)
spd_done:
    RTS

spd_hop8:                       ; yVel = -rand(2,5), xVel -2.5 if the player is left of
    LDA #8                      ;   x + 8, else 2.5
    BNE spd_hop
spider_alarm0:                  ; alarm 0: bounce; on the ground, a hop (player left of x)
    LDX EK
    LDA #SP_BOUNCE
    STA ESTAT,X
    JSR ecol_bot
    BNE spa_hop
    RTS
spa_hop:
    LDA #0
spd_hop:
    PHA                         ; the test's x offset (kept: en_rand uses ET0)
    LDA #4                      ; rand(2,5)
    JSR en_rand
    CLC
    ADC #2
    EOR #$FF                    ; -n
    CLC
    ADC #1
    LDX EK
    JSR sb_vyh0               ; (a new run for en_grav)
    PLA                         ; player x < x + offset?
    CLC
    ADC EXCL
    STA MT0
    LDA EXCH
    ADC #0
    STA MT1
    LDA PXL
    SEC
    SBC MT0
    LDA PXH
    SBC MT1
    BMI sph_left
    LDA #$80                    ; 2.5
    STA EVXL,X
    LDA #2
    STA EVXH,X
    RTS
sph_left:
    LDA #$80                    ; -2.5 = $FD80
    STA EVXL,X
    LDA #$FD
    STA EVXH,X
    RTS

; ---- the alarm phase (before every step): alarm 0 of each active spider ----
en_alarms:
    LDA EQF                     ; the player's: the jetpack's spark, its fuel, the cape's
    AND #$60                    ;   fall, the parachute's (bank 0)
    ORA PARAO
    BEQ eal_j
    LDA #90
    JSR b0_call
eal_j:
    LDA TIKIT                   ; the armed tiki head's alarm 0: the boulder (bank 4)
    BEQ eal_t
    DEC TIKIT
    BNE eal_t
    LDA #30
    JSR b0_call
eal_t:
    LDA KALIT                   ; the Kali head's alarm 0: the hole, its spiders (bank 0)
    BEQ eal_k
    DEC KALIT
    BNE eal_k
    LDA #60
    JSR b0_call
eal_k:
    LDA FLAL                    ; the flare crate (W1: oFlareCrate's alarm 0, a level
    BEQ eal_f                   ;   object's: before every slot), active (the last step's
    LDA FLACT                   ;   activation): every 2nd step a spark, its 4 rand(0,3)
    BEQ eal_f                   ;   from the level stream (the spark itself cosmetic: not
    DEC FLAL                    ;   made)
    BNE eal_f
    LDA #2
    STA FLAL
    JSR eal_spk
    JMP eal_f
eal_spk:                        ; a spark's 4 numbers
    LDX #4
eal_fs:
    LSR LRNH                    ; (lr_rand's LFSR step)
    ROR LRNL
    BCC eal_fn
    LDA LRNH
    EOR #$B4
    STA LRNH
eal_fn:
    DEX
    BNE eal_fs
    RTS
eal_f:
    LDA NSPID                   ; (only spiders, giant spiders, the shopkeeper (NCAVE) and
    ORA NGSP                    ;   things have alarms here)
    ORA NITEM
    ORA NCAVE
    BNE eal_go
    RTS
eal_go:
    LDX #$FF
eal_nx:
    INX
    CPX NEN
    BCC eal_one
    RTS
eal_one:
    LDA EACT,X
    BEQ eal_nx
    STX EK
    LDA ETYP,X
    CMP #ET_TRS                 ; moving treasure: alarm[0] (canCollect at 0)
    BCS eal_a0
    CMP #ET_SHOP                ; the shopkeeper: alarm[0] (whipped at 0)
    BNE eal_b
eal_a0:
    LDA EAL0,X
    BEQ eal_nx
    DEC EAL0,X
    BNE eal_nx
    LDA ETYP,X                  ; a flare's (oFlare's): a spark every 2nd step
    CMP #ET_FLARE
    BNE eal_next
    LDA #2
    STA EAL0,X
    JSR eal_spk
    JMP eal_next
eal_ba:                         ; an arrow: a bomb arrow's alarm 1 (EAL1; 0 in the others)
    JSR ba_1
    JMP eal_next
eal_b:
    CMP #ET_ARROW
    BEQ eal_ba
    CMP #ET_BOMB
    BNE eal_sp
    JSR bomb_alarms
    JMP eal_next
eal_sp:
    CMP #ET_GSP
    BNE eal_sp2
    LDA EAL0,X
    BEQ eal_next
    DEC EAL0,X
    BNE eal_next
    JSR en_load
    JSR en_near
    LDA #12
    JSR area2
    JSR en_store
    JMP eal_next
eal_sp2:
    CMP #ET_SPIDER
    BNE eal_nx
    LDA EAL0,X
    BEQ eal_next
    DEC EAL0,X
    BNE eal_next
    JSR en_load
    JSR en_near
    JSR spider_alarm0
    JSR en_store
eal_next:
    LDX EK
    JMP eal_nx

; ---- the animation phase (after every step): a spider's flip ends after 9 frames ----
; ---- the player's blood (the particles: bank 4) ----
pl_bnc:                         ; the first landing dead or stunned: bounced, blood 3
    LDA #1
    STA BOUNCED
    BNE pl_bleed3
pl_gibd:                        ; life under -99, shown: hidden, blood 3 (Z clear after)
    LDA #1
    STA PHIDE
    JSR pl_bleed3
    LDA #1
    RTS
pl_blif:                        ; life under 1 (the long drop): blood 3
    LDA #SN_THUD                ; (the long drop: sndThud)
    JSR sfx_req
    LDA PLIFE
    BEQ plb_f
    BPL plb_r
plb_f:
    LDY #SX_FALL
    JSR st_inc
pl_bleed3:                      ; 3 drops at the player's (x, y)
    LDA #3
pl_bleedn:                      ; A drops ...
    JSR sb_dzb                ; A drops of blood
    LDA PXL
    STA DZSXL
    LDA PXH
    STA DZSXH
    LDA PYL
    STA DZSYL
    LDA PYH
    STA DZSYH
    LDA #DZ_SPAWN
    JMP area2
plb_r:
    RTS
; ---- (WALLH, stunned or dead) oPlayer1 lines 2088-2099, the throw's wallHurt: a wall or
; a floor beside him: a life off, blood 3, sndHurt, once; fallen over 16 steps (line 530,
; earlier this step): none ----
pl_wallh:
    LDA FALLT
    CMP #17
    BCS pwh_0
    LDA TBOFF
    STA VTOP
    JSR col_right_v
    BNE pwh_hit
    JSR col_left_v
    BNE pwh_hit
    JSR col_bot
    BEQ pwh_r
pwh_hit:
    DEC PLIFE
    LDA #SN_HURT
    JSR sfx_req
    JSR pl_bleed3
pwh_0:
    LDA #0
    STA WALLH
pwh_r:
    RTS

pl_burnf:
    LDA #78
    JMP area2

; ---- the animation phase, then the particles' step (bank 4) ----
an_dz:
    LDA PARAO                   ; the parachute: hit by an item, its frame on, the used
    BEQ and_np                  ;   one's fall (bank 0)
    JSR pr_items
and_np:
    LDA PARAO
    ORA PARAU
    BEQ and_pa
    LDA #102
    JSR b0_call
and_pa:
    LDA GHS                     ; the ghost's frame on (bank 0)
    BEQ and_gh
    LDA #81
    JSR b0_call
and_gh:
    LDA FBE                     ; the fake bones rising: a frame on (bank 0)
    BEQ and_fb
    LDA #66
    JSR b0_call
and_fb:
    JSR en_anim
    LDA DZN                     ; (none: nothing to do)
    BEQ and_r
    LDA #DZ_STEP
    JMP area2
and_r:
    RTS

; ---- the enemy being run (slot EK, its place in EXC/EYC) is dead: gone, and its blood,
; 3 at (x + 8, y + 8) (the particles: bank 4); X: EK after ----
en_bleed:
    LDX EK                      ; (counted: a snake, a spider with countsAsKill; a hanging
    LDA ETYP,X                  ;   spider always; not a caveman or the shopkeeper here)
    CMP #ET_SPHANG
    BNE enb_k
    LDA #KC_SPIDERS
    JSR kc_inc
    JMP enb_g
enb_k:
    LDY #KC_SNAKES
    CMP #ET_SNAKE
    BEQ enb_kk
    LDY #KC_SPIDERS
    CMP #ET_SPIDER
    BNE enb_g
enb_kk:
    TYA
    JSR kc_kill
enb_g:
    LDX EK
    LDA #ET_NONE
    STA ETYP,X
    LDA #3
    JSR sb_dzb                ; A drops of blood
    LDA #8
    TAY
dz_exc:                         ; DZSN of kind DZSK at (x + A, y + Y) of the one being run
    CLC                         ;   (A, Y: 0 .. 127); X: EK after
    ADC EXCL
    STA DZSXL
    LDA EXCH
    ADC #0
    STA DZSXH
    TYA
    CLC
    ADC EYCL
    STA DZSYL
    LDA EYCH
    ADC #0
    STA DZSYH
    LDA #DZ_SPAWN
    JSR area2
    LDX EK
    RTS

cv_bld1:                        ; a drop of blood at slot X's (x + 8, y + 8) (X kept)
    LDA #1
    JSR sb_dzb                ; A drops of blood
    LDA EXL,X
    CLC
    ADC #8
    JSR sb_dzx                ; the particles' x: A and slot X's; A = its y, C clear
    ADC #8
    STA DZSYL
    LDA EYH,X
    ADC #0
    STA DZSYH
    TXA
    PHA
    LDA #DZ_SPAWN
    JSR area2
    PLA
    TAX
    RTS

en_anim:
    LDA NSPID                   ; (spiders, cavemen, giant spiders, scarabs, things
    ORA NCAVE                   ;   animate here)
    ORA NGSP
    ORA NSCAR
    ORA NITEM
    BNE ean_go
    RTS
ean_go:
    LDX #$FF
ean_next:
    INX
    CPX NEN
    BCC ean_one
    RTS
ean_one:
    LDA EACT,X
    BEQ ean_next
    LDA ETYP,X                  ; a thrown thing's alarm[2] (src/items.asm im_throw: ESTAT
    CMP #ET_BOMB                ;   bits 1-4): at 0, no longer safe (bit 0). Not the
    BCC ean_t                   ;   damsel or HELP: their ESTAT is a status
    CMP #ET_DAMSEL
    BEQ ean_t
    CMP #ET_HELP
    BEQ ean_t
    LDA ESTAT,X
    AND #$1E
    BEQ ean_t
    LDA ESTAT,X
    SEC
    SBC #2
    STA ESTAT,X
    AND #$1E
    BNE ean_t
    LDA ESTAT,X
    AND #$FE
    STA ESTAT,X
ean_t:
    LDA ETYP,X
    CMP #ET_TRS                 ; (of the things from there on the damsel only)
    BCC ean_lo
    CMP #ET_DAMSEL              ; the damsel, the shopkeeper (bank 3)
    BNE ean_next
    BEQ ean_dm
ean_lo:
    CMP #ET_SPHANG              ; (a snake, a bat: nothing)
    BCC ean_next
    CMP #ET_SHOP
    BNE ean_bm
    LDA #39
    BNE ean_dc
ean_dm:
    LDA #3
ean_dc:
    STX EK
    JSR dm_call
    LDX EK
    JMP ean_next
ean_bm:
    CMP #ET_BOMB
    BNE ean_ex
    JSR bomb_anim
    JMP ean_next
ean_ex:
    CMP #ET_EXPL
    BNE ean_cv
    JSR expl_anim
    JMP ean_next
ean_cv:
    CMP #ET_CAVE
    BNE ean_gs
    JSR cv_anim
    JMP ean_next
ean_gs:
    CMP #ET_GSP
    BNE ean_sc
    LDA #3
    BNE ean_a2
ean_sc:
    CMP #ET_SCAR
    BNE ean_sp
    LDA #24
ean_a2:
    STX EK
    JSR area2
    LDX EK
    JMP ean_next
ean_sp:
    CMP #ET_SPIDER
    BNE ean_nj
    LDA EANL,X                  ; 0.4 a step
    CLC
    ADC #102
    STA EANL,X
    LDA EANH,X
    ADC #0
    LDY ESPR,X
    BNE ean_spw
    CMP #9
    BCC ean_sps
    SBC #9                      ; Animation End: sSpider (image_index wraps)
    INC ESPR,X
    BNE ean_sps
ean_spw:
    AND #3                      ; sSpider's 4 frames, looping
ean_sps:
    STA EANH,X
ean_nj:
    JMP ean_next

; ==========================================================================
; The bomb (oBomb, an oItem): thrown or dropped by the player (pl_bomb). The slot
; keeps x - 4, y - 4, so its bounds (setCollisionBounds(-4,-4,4,4)) are 0..8 as the
; enemies' are. Each step in view (x within the view +-16), as oItem's step:
; - its middle not in a solid: moveTo; yVel += 0.6 off the ground, at most 8; a
;   wall: xVel = -xVel * 0.5; the ground: yVel = -yVel * 0.5 if over 1 (else 0), xVel
;   * 0.3 (0 under 0.1), and under 1 settled a pixel up if it can be; pushed off a
;   wall a pixel; a ceiling: yVel = -yVel * 0.8 rising, else down a pixel;
; - in a solid: out a pixel (up, right, left), else still.
; Its alarms: [0] 80 steps, then the fast fuse and [1] 40; [1] the explosion (part 2:
; the bomb goes); [2] 10, then it isn't safe. ESTAT bit 7: made this step (the
; original steps an instance from the step after its creation), bit 0 safe.
; ==========================================================================
BFL        = $4E25            ; the step's collisions: left, right, bottom, top
BFR        = $4E26
BFB        = $4E27
BFT        = $4E28

bomb_step:
    LDX EK
    LDA ESTAT,X
    BPL bm_old
    JMP sb_es7                ; slot X's state = A less bit 7
bm_old:
    JSR bm_core                 ; oItem's step, then oBomb's: in a shop, near its
    LDA #63                     ;   keeper: his anger (bank 3)
    JMP dm_call
bm_core:
    JSR it_inview
    BCS bm_go
    RTS
bm_go:
    JSR it_held                 ; held: at the player's hand
    BCC bm_go1
    LDA #SH_IMHOLD
    JMP th_call
bm_go1:
    JSR sb_grav               ; myGrav 0.6
    JSR bm_body                 ; its flight (lines 55-270), then the hits (312)
    JMP bomb_hits
bm_body:
    JSR it_org                  ; its middle (its place: the origin) in a solid?
    JSR ept_solid
    BEQ bm_free
    JSR sb_diceq              ; (a die: no such branch, oDice's step)
    BEQ bm_free
    JMP bm_in
bm_free:
    JSR en_moveto
    JSR bm_flags
    LDX EK                      ; an arrow: stuck (ESTAT bit 5) cleared when no wall is
    LDA ETYP,X                  ;   met; stuck, no gravity (oItem line 136)
    CMP #ET_ARROW
    BNE bmf_g
    LDA BFL
    ORA BFR
    BNE bmf_s
    LDA ESTAT,X
    AND #$DF
    STA ESTAT,X
bmf_s:
    LDA ESTAT,X
    AND #$20
    BNE bm_cap
bmf_g:
    LDA BFB                     ; off the ground: yVel += 0.6, in exact tenths (vgrav) if
    BNE bm_cap                  ;   yVel is a sum of tenths (its fraction one of TENFR's,
    JSR sb_diceq
                              ; or 101), else plain 8.8 (a bounce's halves); a die only while yVel
                              ;   is under 6 (oDice's step)
    BNE bmf_g2
    LDA EVYH,X
    BMI bmf_g2
    CMP #6
    BCS bm_cap
bmf_g2:
    JSR sb_vyam               ; slot X's yVel to MT
    LDA MT0
    CMP #101
    BEQ bm_gt
    LDX #9
bm_gl:
    CMP TENFR,X
    BEQ bm_gt
    DEX
    BPL bm_gl
    LDX EK
    LDA EVYL,X
    CLC
    ADC BGRF
    JSR sb_vadd               ; (not a run of tenths)
    BNE bm_cap
bm_gt:
    LDA BGRT
    JSR en_grav
bm_cap:
    JSR sb_diceq              ; at most 8 (a die: no cap, oDice's step)
    BEQ bm_wall
    LDA EVYH,X
    BMI bm_wall
    CMP #8
    BCC bm_wall
    BNE bm_c8
    LDA EVYL,X
    BEQ bm_wall
bm_c8:
    LDA #8
    JSR sb_vyh0               ; slot X's yVel = A:00, its ground looked for again
bm_wall:
    LDA BFL                     ; a wall: xVel = -xVel * 0.5
    ORA BFR
    BEQ bm_ground
    JSR bm_vx
    LDA #1
    LDY #2
    JSR vscale_mt
    JSR bm_negx
bm_ground:
    LDA BFB
    BNE bm_g0
    JMP bm_side
bm_g0:
    LDX EK                      ; yVel over 1: -yVel * 0.5; else 0
    LDA EVYH,X
    BMI bm_y0
    CMP #1
    BCC bm_y0
    BNE bm_yb
    LDA EVYL,X
    BEQ bm_y0
bm_yb:
    JSR sb_vymt               ; slot X's yVel to MT
    LDA #1
    LDY #2
    JSR sb_vyneg              ; yVel = -(MT scaled: vscale_mt)
    STA EVYH,X
    JMP bm_ys
bm_y0:
    LDA #0
    STA EVYL,X
    STA EVYH,X
bm_ys:
    LDA #$FF
    STA ESTRT,X
    JSR bm_vx                   ; |xVel| under 0.1: 0; else * 0.3
    JSR abs_mt
    LDA MT1
    BNE bm_f3
    LDA MT0
    CMP #26
    BCS bm_f3
    LDX EK
    JSR sb_vx0                ; slot X's xVel 0 (A 0)
    JMP bm_f9
bm_f3:
    JSR bm_vx
    JSR sb_v03                ; slot X's xVel = MP
bm_f9:
    LDX EK                      ; |yVel| under 1: a pixel up if it can't stay a pixel
    LDA EVYH,X                  ;   lower; yVel 0
    BEQ bm_up
    CMP #$FF
    BNE bm_side
    LDA EVYL,X
    BEQ bm_side
bm_up:
    LDA EYCL
    BNE bm_u1
    DEC EYCH
bm_u1:
    DEC EYCL
    JSR ecol_bot
    BNE bm_u2
    INC EYCL
    BNE bm_u2
    INC EYCH
bm_u2:
    JSR sb_vy0                ; slot X's yVel = A (both bytes), its ground looked for again
bm_side:                        ; an arrow over 6 (after a wall's halving): at a wall,
    LDX EK                      ;   2 pixels out of it and still; stuck. Stuck: no
    LDA ETYP,X                  ;   pixel off a wall
    CMP #ET_ARROW
    BNE bm_side0
    LDA EVXH,X
    BMI bms_m
    CMP #6
    BCC bms_slow
    BNE bms_fast
    LDA EVXL,X
    BEQ bms_slow
    BNE bms_fast
bms_m:
    CMP #$FA                    ; (under -6: high byte $F9 or less)
    BCS bms_slow
bms_fast:
    LDA BFL
    BEQ bms_r
    LDA EXCL
    SEC
    SBC #2
    STA EXCL
    BCS bms_0
    DEC EXCH
    BCC bms_0
bms_r:
    LDA BFR
    BEQ bms_st
    LDA EXCL
    CLC
    ADC #2
    STA EXCL
    BCC bms_0
    INC EXCH
bms_0:
    LDX EK
    JSR sb_vx0                ; slot X's xVel 0 (A 0)
    JSR sb_vyst               ; slot X's yVel = A (both bytes), its ground looked for again
bms_st:
    LDX EK
    LDA ESTAT,X
    ORA #$20
    STA ESTAT,X
    JMP bm_top
bms_slow:
    LDA ESTAT,X
    AND #$20
    BNE bm_top
bm_side0:
    JSR bh_sty                  ; a sticky bomb (line 168): still at whatever it meets, a
    BPL bm_side1                ;   pixel into the ground; no ceiling's bounce
    LDA BFL
    ORA BFR
    ORA BFB
    ORA BFT
    BEQ bms_sr
    JSR bm_i3
    LDA BFB
    BNE bm_t1
bms_sr:
    RTS
bm_side1:
    LDA BFL                     ; pushed off a wall: right a pixel (not walled both
    BEQ bm_sr                   ;   sides), or left
    LDA BFR
    BNE bm_top
    INC EXCL
    BNE bm_top
    INC EXCH
    JMP bm_top
bm_sr:
    LDA BFR
    BEQ bm_top
    LDA EXCL
    BNE bm_s1
    DEC EXCH
bm_s1:
    DEC EXCL
bm_top:
    JSR ecol_top                ; a ceiling: rising, yVel = -yVel * 0.8; else down a pixel
    BEQ bm_r
    LDX EK
    LDA EVYH,X
    BPL bm_t1
    JSR sb_vymt               ; slot X's yVel to MT
    LDA #4
    LDY #5
    JSR sb_vyneg              ; yVel = -(MT scaled: vscale_mt)
    JSR sb_vyst2              ; slot X's yVel's high byte; its ground looked for again
    RTS
bm_t1:
    INC EYCL
    BNE bm_r
    INC EYCH
bm_r:
    RTS
bm_in:                          ; in a solid: out a pixel (up, right, left), else still
    JSR bm_flags
    LDA BFT
    BEQ bm_i1
    LDA BFB
    BNE bm_i1
    INC EYCL
    BNE bm_ir
    INC EYCH
bm_ir:
    RTS
bm_i1:
    LDA BFL
    BEQ bm_i2
    LDA BFR
    BNE bm_i3
    INC EXCL
    BNE bm_ir
    INC EXCH
    RTS
bm_i2:
    LDA BFR
    BEQ bm_i3
    LDA EXCL
    BNE bm_i4
    DEC EXCH
bm_i4:
    DEC EXCL
    RTS
bm_i3:
    LDX EK
    JSR sb_vx0                ; slot X's xVel 0 (A 0)
    JMP sb_vyst               ; slot X's yVel = A (both bytes), its ground looked for again

bm_flags:                       ; the four collisions, a pixel out
    JSR ecol_left
    STA BFL
    JSR ecol_right
    STA BFR
    JSR ecol_bot
    STA BFB
    JSR ecol_top
    STA BFT
    RTS
bm_vx:                          ; MT = the slot's xVel
    JMP sb_vxmt               ; slot EK's xVel to MT
bm_negx:                        ; xVel = -MP
    JMP sb_vxneg              ; slot EK's xVel = -MP

; ---- oItem line 312: thrown (|xVel| or |yVel| over 2), its box (x - 2 .. x + 2, y - 2
; .. y + 2) meeting an enemy's: the nearest enemy (instance_nearest, from x, y) is hit.
; The ported ones (snake, bat, spiders: hp 1) lose 1 and die in their next step; the
; xVel * 0.3 the hit gives them moves them in that step before they go, so it isn't
; kept. Not ported: nothing yet (their boxes 16 x 16, as the explosion's). ----
bomb_hits:
    JSR sb_diceq              ; (a die: over 3, oDice's step)
    BNE bmh_2
    LDY EVXL,X
    LDA EVXH,X
    JSR bh_fast3
    BCS bh_go
    LDX EK
    LDY EVYL,X
    LDA EVYH,X
    JSR bh_fast3
    BCS bh_go
    RTS
bmh_2:
    JSR sb_vxf                ; slot X's xVel fast? (bh_fast)
    BCS bh_go
    JSR sb_vyf                ; slot EK's yVel fast? (bh_fast)
    BCS bh_go
    RTS
bh_go:
    LDA EXCL                    ; the box: the slot's x + 2 .. x + 6 (x - 4 kept), y alike
    CLC
    ADC #2
    STA CPLL
    LDA EXCH
    ADC #0
    STA CPLH
    LDA EXCL
    CLC
    ADC #6
    STA CPRL
    LDA EXCH
    ADC #0
    STA CPRH
    LDA EYCL
    CLC
    ADC #2
    STA CPTL
    LDA EYCH
    ADC #0
    STA CPTH
    LDA EYCL
    CLC
    ADC #6
    STA CPBL
    LDA EYCH
    ADC #0
    STA CPBH
    JSR bh_sty                  ; a sticky bomb on something already: nothing
    BPL bhd_s
    LDA EFACE,Y
    BNE bhd_r
bhd_s:
    JSR bh_scan                 ; the enemies (line 313), then the damsel (line 420; not
    PHP                         ;   itself): carry set if either was hit
    LDA EK
    JSR dm_meet
    BCC bhd_n
    JSR bh_sty                  ; (sticky: on her, unless on an enemy just now)
    BPL bhd_h
    LDA EFACE,Y
    BNE bhd_n
    PLP
    JMP bh_att
bhd_h:
    LDA #30
    JSR dm_call
    BCC bhd_n
    PLP
    SEC
    RTS
bhd_n:
    PLP
bhd_r:
    RTS

; ---- paste (G5-7; oItem lines 272-309, oBomb's end step): a bomb made with it, EHP bit 7;
; on an enemy or the damsel: bits 0-4 her slot, EFACE its type (0: on nothing), ERNL, ERNH
; the bomb's x, y less its ----
bh_sty:                         ; slot EK (in Y) a sticky bomb: N set
    LDY EK
    LDA ETYP,Y
    CMP #ET_BOMB
    BNE bst_n
    LDA EHP,Y
    RTS
bst_n:
    LDA #0
    RTS
bh_att:                         ; bomb slot EK (its place in EXC, EYC) onto slot X
    LDY EK
    TXA
    ORA #$80
    STA EHP,Y
    LDA ETYP,X
    STA EFACE,Y
    LDA EXCL
    SEC
    SBC EXL,X
    STA ERNL,Y
    LDA EYCL
    SEC
    SBC EYL,X
    STA ERNH,Y
    SEC
    RTS
bm_stick:                       ; the end step, bomb slot X (kept): with what it's on,
    LDA EHP,X                   ;   unless that's gone (its slot another's) or not active
    AND #$1F
    TAY
    LDA EFACE,X
    CMP ETYP,Y
    BNE bsk_off
    LDA EACT,Y
    BEQ bsk_off
    LDA EXL,Y
    CLC
    ADC ERNL,X
    STA EXL,X
    LDA EXH,Y
    ADC #0
    STA EXH,X
    LDA ERNL,X
    BPL bsk_y
    DEC EXH,X
bsk_y:
    LDA EYL,Y
    CLC
    ADC ERNH,X
    STA EYL,X
    LDA EYH,Y
    ADC #0
    STA EYH,X
    LDA ERNH,X
    BPL bsk_r
    DEC EYH,X
bsk_r:
    RTS
bsk_off:
    LDA #0
    STA EFACE,X
    RTS

bh_scan:                        ; (the box set: CPL .. CPB)
    LDA #0
    STA EXQ
    LDA #$FF                    ; the nearest so far: none
    STA EXI
    STA TRDL
    STA TRDH
    LDX #0
bh_l:
    CPX NEN
    BCC bh_one
    JMP bh_end
bh_one:
    STX EXR
    LDY ETYP,X
    BNE mfb_011
    JMP bh_n
mfb_011:
    CPY #ET_OTHER               ; not ported: a 16 x 16 box (active or not, as the
    BEQ bh_oth                  ;   explosion takes them)
    CPY #ET_BOMB                ; (enemies only)
    BCC mfb_012
    BCS bh_n
mfb_012:
    LDA EACT,X
    BNE mfb_013
    BEQ bh_n
mfb_013:
    LDA EBOXB,Y
    CLC
    ADC ESPR,X
    TAY
    JMP bh_box
bh_oth:
    LDY #6
bh_box:
    JSR ecl_box
    BCC bh_d
    LDA #1                      ; met
    STA EXQ
bh_d:
    LDX EXR                     ; its distance squared from x, y (the slot's + 4)
    JSR sb_xc4                ; MT = EXCL/EXCH + 4
    LDA MT0
    SEC
    SBC EXL,X
    STA MT0
    LDA MT1
    SBC EXH,X
    JSR sb_sq0                ; TRD = A squared (exl_abs)
    LDA EYCL
    CLC
    ADC #4
    STA MT0
    LDA EYCH
    ADC #0
    STA MT1
    LDA MT0
    SEC
    SBC EYL,X
    STA MT0
    LDA MT1
    SBC EYH,X
    JSR sb_sqadd              ; nearer than the nearest so far (the first of equals)
    BCS bh_n
    LDA TRDX
    STA TRDL
    LDA TRDY
    STA TRDH
    STX EXI
bh_n:
    LDX EXR
    INX
    JMP bh_l
bh_end:
    LDA EXQ
    BEQ bh_no
    LDX EXI
    JSR bh_sty                  ; (a sticky bomb: on it)
    BPL bh_en
    JMP bh_att
bh_en:
    LDA ETYP,X
    CMP #ET_BOMB                ; not ported ($FF): nothing yet
    BCS bh_hit
    CMP #ET_CAVE
    BNE bh_sk
    JSR cv_thrown               ; (the caveman's)
    JMP bh_hit
bh_sk:
    CMP #ET_SHOP
    BNE bh_gs
    JSR sk_thrown               ; (the shopkeeper's)
    JMP bh_hit
bh_gs:
    CMP #ET_GSP
    BNE bh_dec
    JSR gs_hit                  ; (the giant spider's: unless whipped lately)
    JMP bh_hit
bh_dec:
    DEC EHP,X                   ; hp - 1
    LDA ETYP,X                  ; (the skeleton: the hit's xVel * 0.3 moves it before
    CMP #ET_SKEL                ;   its skull is made)
    BNE bh_hit
    JSR bh_x03
bh_hit:
    SEC                         ; (carry set: it hit one)
    RTS
bh_no:
    CLC
    RTS

bh_x03:                         ; slot X's xVel = the thrown thing's (slot EK) * 0.3
    STX MT2                     ;   (x 77, >> 8: 8.8, signed; truncated)
    LDY EK
    LDA EVXL,Y
    STA MT0
    LDA EVXH,Y
    STA MT1
    STA ET0                     ; (its sign)
    BPL bx3_p
    JSR sb_nmt                ; A = -MT0 (C: the borrow, for MT1)
    STA MT0
    LDA #0
    SBC MT1
    STA MT1
bx3_p:
    LDA #0
    STA SKQ0
    STA SKQ1
    STA MT3
    LDA #77
    STA ET1
    LDX #8
bx3_l:
    ASL SKQ0
    ROL SKQ1
    ROL MT3
    ASL ET1
    BCC bx3_n
    LDA SKQ0
    CLC
    ADC MT0
    STA SKQ0
    LDA SKQ1
    ADC MT1
    STA SKQ1
    BCC bx3_n
    INC MT3
bx3_n:
    DEX
    BNE bx3_l
    LDA ET0
    BPL bx3_s
    LDA #0
    SEC
    SBC SKQ1
    STA SKQ1
    LDA #0
    SBC MT3
    STA MT3
bx3_s:
    LDX MT2
    LDA SKQ1
    STA EVXL,X
    LDA MT3
    STA EVXH,X
    RTS

bh_fast:                        ; A:Y (8.8): carry set if |v| > 2
    BMI bhf_neg
    CMP #2
    BCC bhf_no
    BNE bhf_yes
    CPY #1                      ; 2 and a fraction
    RTS
bhf_neg:
    CMP #$FE                    ; below -2: high byte $FD or less
    BCC bhf_yes
bhf_no:
    CLC
    RTS
bhf_yes:
    SEC
    RTS
bh_fast3:                       ; A:Y (8.8): carry set if |v| > 3 (a die's)
    BMI bf3_neg
    CMP #3
    BCC bhf_no
    BNE bhf_yes
    CPY #1                      ; 3 and a fraction
    RTS
bf3_neg:
    CMP #$FD                    ; below -3: high byte $FC or less
    BCC bhf_yes
    CLC
    RTS

; ==========================================================================
; The thrown rope (oRopeThrow, an oItem: the item's step, then its own). Armed (EFACE
; 1) until yVel >= 0: then to the grid (move_snap 16), 8 to the side the player wasn't
; (or back if a solid is there), the rope's top made there (a new rope in the list,
; EHP its number), falling (EFACE 2): each step y + 8, then gone at the ground or after
; 17 steps, else one more segment (oRope, a ladder). EAL0/EAL1: px, the player's x.
; ==========================================================================
rope_step:
    LDX EK
    LDA ESTAT,X                 ; new this step: from the next
    BPL rp_old
    JMP sb_es7                ; slot X's state = A less bit 7
rp_old:
                                ; the item's step: its flight, its hits (a rope's out of
                                ;   the view too: `or type == "Rope"`)
    JSR sb_grav               ; myGrav 0.6
    JSR bm_body
    JSR bomb_hits
    LDX EK
    LDA EFACE,X
    CMP #1
    BNE rp_fall
    LDA EVYH,X                  ; armed and yVel >= 0 (over 0: the original's -12 + 20 x 0.6
    BMI rp_r                    ;   is -4E-15, a step more at the top)
    ORA EVYL,X
    BEQ rp_r
    JSR rp_arm
rp_fall:
    LDX EK
    LDA EFACE,X
    CMP #2
    BNE rp_r
    JSR sb_vx0                ; still; y + 8
    STA EVYL,X
    STA EVYH,X
    LDA EYCL
    CLC
    ADC #8
    STA EYCL
    BCC rp_f1
    INC EYCH
rp_f1:
    INC ECNT,X                  ; fallCount
    JSR ecol_bot                ; the ground: done
    CMP #0
    BNE rp_end
    LDX EK
    LDA ECNT,X                  ; over 16: done
    CMP #17
    BCS rp_end
    LDY EHP,X                   ; else a segment (oRope at x - 8, y)
    LDA RPN,Y
    ADC #1
    STA RPN,Y
rp_r:
    RTS
rp_end:
    LDX EK                      ; gone
    JMP sb_gone               ; slot X empty, a thing less

rp_arm:                         ; move_snap(16, 1): x (the slot's + 4) to 16s, y to 1s
    JSR sb_xc4                ; MT = EXCL/EXCH + 4
    JSR snap16
    LDA MT0
    SEC
    SBC #4
    STA EXCL
    LDA MT1
    SBC #0
    STA EXCH
    LDX EK                      ; (y to the grid of 1: it is whole already)
                                ; px < x: to the left (x - 8) unless a solid is there
    JSR sb_xc4                ; MT = EXCL/EXCH + 4
    LDA EAL0,X
    CMP MT0
    LDA EAL1,X
    SBC MT1
    BCS rpa_r
    LDA #$FC                    ; collision_point(x - 8, y)
    LDY #4
    JSR ept_solid
    BNE rpa_p8
rpa_m8:
    LDA EXCL
    SEC
    SBC #8
    STA EXCL
    BCS rpa_top
    DEC EXCH
    BCC rpa_top
rpa_r:
    LDA #12                     ; collision_point(x + 8, y)
    LDY #4
    JSR ept_solid
    BNE rpa_m8
rpa_p8:
    LDA EXCL
    CLC
    ADC #8
    STA EXCL
    BCC rpa_top
    INC EXCH
rpa_top:
    LDY RCNT                    ; the top (oRopeTop) at x, y: a rope at x - 8, no
    TYA                         ;   segments yet
    LDX EK
    STA EHP,X
    LDA EXCL
    SEC
    SBC #4
    STA RPXL,Y
    LDA EXCH
    SBC #0
    STA RPXH,Y
    LDA EYCL
    CLC
    ADC #4
    STA RPYL,Y
    LDA EYCH
    ADC #0
    STA RPYH,Y
    LDA #0
    STA RPN,Y
    INC RCNT
    LDA #2                      ; falling
    STA EFACE,X
    RTS

snap16:                         ; MT to the nearest multiple of 16 (halves to even: GM8)
    LDA MT0
    AND #15
    CMP #8
    BCC s16_dn
    BNE s16_up
    LDA MT0
    AND #16
    BEQ s16_dn
s16_up:
    LDA MT0
    AND #$F0
    CLC
    ADC #16
    STA MT0
    BCC s16_r
    INC MT1
    RTS
s16_dn:
    LDA MT0
    AND #$F0
    STA MT0
s16_r:
    RTS

rd_far:                         ; the ropes' draw: bank 4's rope_draw
    LDA #36
    JMP area2

; ==========================================================================
; Arrow traps (oArrowTrapLeft/Right, solids) and their trigger boxes (oArrowTrapTest:
; made by the trap's alarm 1 in the level's first step). Left: the first solid in
; the 6 cells to the left (k = 1 .. 6; none: 7) gives x - 16k + 15 .. x - 2 (k 1:
; x - 16 .. x - 1). Right: k = 1 .. 6 (none: 6) gives x + 16 .. x + 16k - 1 (k 1:
; .. x + 31). Rows y + 1 .. y + 14. A moving thing in one: its trap fires (once), the
; box goes. TTF: bit 0 facing right, 6 fired (or the trap gone), 7 the box gone; this
; step (lv_step, bank 4): 4 the box outside oLevel's region (not met), 3 the trap
; outside it (a box met goes without firing).
; ==========================================================================
TTMAX      = 12
TTI        = $4E8F
BGRT       = $4E90            ; the items' myGrav: tenths (en_grav), and 8.8's fraction
BGRF       = $4E91
ARFF       = $4FBE            ; (arrow_step's: its first fall this step)
TBX        = $4E92            ; tt_build's cell, kind, step, count
TBY        = $4E93
TBK        = $4E94
TBN        = $4E95
TBCL       = $4E96
TBCH       = $4E97
ARQ        = $4E98            ; pl_arrows: met, the slot looked at, the nearest
ARI        = $4E99
ARN        = $4E9A
TTX0L      = $4EA0            ; each box: x0, x1 (inclusive); the trap's y, flags, cell
TTX0H      = $4EAC
TTX1L      = $4EB8
TTX1H      = $4EC4
TTYL       = $4ED0
TTYH       = $4EDC
TTF        = $4EE8
TTC        = $4EF4
TTR        = $4F00
TTMS       = $4F0C            ; (the collision pass's, after sg_step: tt_mark's first box,
TMY0L      = $4F0D            ;   a box's y range for the thing met)
TMY0H      = $4F0E
TMY1L      = $4F0F
TMY1H      = $4F10

; (tt_build, the boxes made on the level's first step: src/mines2.asm, entry 60)
tt_x16:                         ; MT *= 16
    JSR sb_mt4                ; MT x 4
    JSR sb_mt4                ; MT x 4
    RTS

; ---- the collision phase: each box still there, against a moving thing ----
traps_coll:
    LDX HOLD                    ; a held key only (im_lock's own first test, in the
    BEQ trc_nk                  ;   caller: docs/DISPLAYBANKS.md 6)
    LDA ETYP-1,X
    CMP #ET_KEY
    BNE trc_nk
    LDA #SH_IMLOCK              ; (the locked chests' collision with the held key)
    JSR th_call
trc_nk:
    LDA #77                    ;@PROF
    STA MARK                  ;@PROF
    JSR sg_step
    LDA #78                    ;@PROF
    STA MARK                  ;@PROF
    JSR wb_coll
    LDA NWB                     ; the web balls and the webs they left
    BEQ trc_nw
    JSR wf_pass
trc_nw:
    LDA #79                    ;@PROF
    STA MARK                  ;@PROF
    LDA TTINIT
    BNE ttc_go
    INC TTINIT
    LDA #60                     ; (the boxes made: bank 4)
    JSR area2
ttc_go:
    LDX TTN                     ; any box left?
ttc_any:
    DEX
    BPL ttc_any1
    RTS
ttc_any1:
    LDA TTF,X
    BMI ttc_any
    LDA #0                      ; each moving thing's box once, against every box (TTF
    STA TTMS                    ;   bit 5: met)
    LDA XVL                     ; the player (oCharacter): moving, or the ledge-flip
    ORA XVH                     ;   past frame 6
    ORA YVL
    ORA YVH
    BNE tth_pm
    LDA PST
    CMP #ST_DTH
    BNE tth_sl
    LDA ANIMH
    CMP #7
    BCS tth_pm
    CMP #6
    BNE tth_sl
    LDA ANIML
    BEQ tth_sl
tth_pm:
    JSR sb_pbob               ; the player's box (ecl_pbox) as OB0L .. OC1H
    LDA CPBH
    STA OC1H
    JSR tt_mark
tth_sl:
    LDX NBK                     ; the push blocks (oMoveableSolid): only a falling one moves
tth_bk:                         ;   by a speed (pushed, its x is set); BKV bit 7: asleep
    DEX
    BMI tth_th
    LDA BKV,X
    BEQ tth_bk
    BMI tth_bk
    STX ARI
    LDA BKXL,X                  ; x .. x + 15, y .. y + 15
    STA OB0L
    CLC
    ADC #15
    STA OB1L
    LDA BKXH,X
    STA OB0H
    ADC #0
    STA OB1H
    LDA BKYL,X
    STA OC0L
    CLC
    ADC #15
    STA OC1L
    LDA BKYH,X
    STA OC0H
    ADC #0
    STA OC1H
    JSR tt_mark
    LDX ARI
    BPL tth_bk
tth_th:
    LDX #$FF                    ; the slots: enemies and things, active and moving
tts_nx:
    INX
    CPX NEN
    BCS ttc_fire
    LDA EACT,X
    BEQ tts_nx
    LDA EVXL,X                ; (in place, not sb_vany: most calls of it are here)
    ORA EVXH,X
    ORA EVYL,X
    ORA EVYH,X
    BEQ tts_nx
    JSR rp_flags                ; no trap box in its rows
    AND #2
    BEQ tts_nx
    LDY ETYP,X
    BEQ tts_nx
    STX ARI
    CPY #ET_BOMB
    BCS tts_th
    LDA EBOXB,Y                 ; an enemy: its sprite's box
    ADC ESPR,X
    TAY
    JSR exe_bx
    JMP tts_t
tts_th:
    CPY #ET_EXPL
    BEQ tts_n
    CPY #ET_HELP                ; (no oItem, nor treasure; the shopkeeper's bullet, oBullet,
    BEQ tts_n                   ;   neither)
    CPY #ET_BULLET
    BEQ tts_n
    JSR it_box                  ; any item, moving treasure, the boulder
tts_t:
    JSR tt_mark
tts_n:
    LDX ARI
    JMP tts_nx
ttc_fire:                       ; the boxes met go, in their order; each trap fires if it
    LDX #0                      ;   hasn't
ttc_l:
    CPX TTN
    BCC ttc_one
ttc_r:
    RTS
ttc_one:
    STX TTI
    LDA TTF,X
    AND #$20
    BEQ ttc_n
    LDA TTF,X
    EOR #$A0                    ; (bit 5 off, bit 7 on: gone)
    STA TTF,X
    AND #$48                    ; (fired, or its trap deactivated: no arrow)
    BNE ttc_n
    LDA TTF,X
    ORA #$40
    STA TTF,X
    LDA #$FF
    STA ARI
    JSR tt_fire
    LDX ARI                     ; its arrow (active, moving) against the boxes after it
    BMI ttc_n
    LDY #ET_ARROW
    JSR it_box
    LDX TTI
    INX
    STX TTMS
    JSR tt_mark
ttc_n:
    LDX TTI
    INX
    JMP ttc_l

tt_mark:                        ; the boxes from TTMS on, not gone, that OB0 .. OB1, OC0 ..
    LDA OC0L                    ;   OC1 meets (inclusive; a box's rows y + 1 .. y + 14):
    SEC                         ;   TTF bit 5
    SBC #14
    STA TMY0L
    LDA OC0H
    SBC #0
    STA TMY0H
    LDA OC1L
    SEC
    SBC #1
    STA TMY1L
    LDA OC1H
    SBC #0
    STA TMY1H
    LDX TTMS
ttm_l:
    CPX TTN
    BCS ttm_r
    LDA TTF,X
    AND #$B0
    BNE ttm_n
    LDA TTYL,X                  ; y >= OC0 - 14
    CMP TMY0L
    LDA TTYH,X
    SBC TMY0H
    BMI ttm_n
    LDA TMY1L                   ; y <= OC1 - 1
    CMP TTYL,X
    LDA TMY1H
    SBC TTYH,X
    BMI ttm_n
    LDA TTX1L,X                 ; OB0 <= x1
    CMP OB0L
    LDA TTX1H,X
    SBC OB0H
    BMI ttm_n
    LDA OB1L                    ; x0 <= OB1
    CMP TTX0L,X
    LDA OB1H
    SBC TTX0H,X
    BMI ttm_n
    LDA TTF,X
    ORA #$20
    STA TTF,X
ttm_n:
    INX
    JMP ttm_l
ttm_r:
    RTS

it_box:                         ; slot X's thing (type Y): its sprite's box in OB, OC
    JSR sb_obxy               ; a box of slot X's point: OB0L .. OC1H
    CPY #ET_DAMSEL              ; (hers by her sprite, DS_*)
    BNE itb_y
    LDA EAL1,X
    TAY
    LDA DMBX0,Y
    JSR ex_ob0
    LDA DMBX1,Y
    JSR ex_ob1
    LDA DMBY0,Y
    JSR ex_oc0
    LDA DMBY1,Y
    JMP ex_oc1
itb_y:
    TYA
    SEC
    SBC #ET_BOMB
    TAY
    LDA ITBX0,Y
    JSR ex_ob0
    LDA ITBX1,Y
    JSR ex_ob1
    LDA ITBY0,Y
    JSR ex_oc0
    LDA ITBY1,Y
    JMP ex_oc1
DMBX0:                          ; the damsel's by sprite (src/damsel.asm's DS_*), from the slot
    .byte 2,1,2,0,2,1,1,0,0,2,2,2,0
DMBX1:
    .byte 13,15,15,15,14,13,15,15,15,14,13,13,14
DMBY0:
    .byte 0,0,0,0,0,0,1,5,6,1,0,0,0
DMBY1:
    .byte 15,15,15,15,14,15,15,14,15,14,15,15,15
ITBX0:                          ; from the slot (x - 4, y - 4): sBombArmed, -, sRopeEnd,
    .byte 1,0,0,0,0,0,0,0,1,0,3,3,2,1,2,2,2,1,2,0,2,2,1,2,1,2,0,0,3,3,1,2,1,1,0,1,2,2,0,2,3,2,0,1,0,1,1,2,3 ; sArrowRight; treasure from x, y less its
ITBX1:                          ;   origin: small, big, the gold bars, a gold bar (its
    .byte 7,0,7,7,3,7,15,7,7,7,12,14,13,14,13,13,13,14,13,15,5,14,14,13,14,12,15,15,15,11,14,13,14,14,15,12,13,14,15,14,14,13,31,14,7,14,14,13,12 ; sprite's box); a rock, a skull,
ITBY0:                          ;   a jar; a crate, a chest, a locked chest, a key, a
    .byte 1,0,0,3,0,0,6,3,1,1,5,6,8,6,4,0,1,5,0,0,2,1,0,3,1,1,1,4,0,1,2,0,0,0,4,2,0,0,1,2,6,1,0,2,0,0,0,2,6 ;   bomb bag, a rope pile, a bomb box;
ITBY1:                          ;   a damsel, "HELP!", a bullet, a shotgun
    .byte 7,0,7,7,3,7,15,7,7,7,13,15,15,15,11,11,9,15,15,15,5,7,11,15,15,15,15,11,6,6,15,11,11,11,8,12,11,11,11,15,15,15,31,15,7,15,15,7,15
ITOX:                           ; the things' origins (types 16 on: the slot keeps x, y less
    .byte 4,0,4,4,2,4,8,4,4,4,8,8,8,8,8,8,8,8,8,8,4,8,8,8,8,8,8,8,8,8,8,8,8,8,8,8,8,8,8,8,8,8,16,8,4,8,8,8,8 ;   them; a damsel, "HELP!", a bullet, a gun)
ITOY:
    .byte 4,0,4,4,2,4,8,4,4,4,8,8,8,8,8,6,5,8,8,8,0,4,6,8,8,12,8,6,4,4,8,6,6,6,6,8,6,6,6,8,8,12,16,8,4,12,12,4,10

ar_box:                         ; slot X's arrow: its box in EXA .. EYA? no: OB, OC
    LDY #ET_ARROW
    JMP it_box

tt_fire:                        ; box TTI's trap fires: an arrow at (x - 2, y + 4), xVel -8,
    JSR en_new                  ;   or (x + 18, y + 4), xVel 8
    BCC ttf_go
    RTS
ttf_go:
    LDA #SN_ARROWTRAP               ; (sound)
    JSR sfx_req
    LDY TTI
    LDA #ET_ARROW
    STA ETYP,X
    LDA TTYL,Y                  ; the slot's y: y + 4 - 4
    STA EYL,X
    LDA TTYH,Y
    STA EYH,X
    LDA TTX0L,Y                 ; the trap's x again: x0 + (x - x0)... from its cell
    LDA TTC,Y
    STA MT0
    LDA #0
    STA MT1
    STX ARI
    JSR tt_x16
    LDX ARI
    LDY TTI
    LDA TTF,Y
    AND #1
    BNE ttf_r
    LDA MT0                     ; left: the slot's x = x - 2 - 4
    SEC
    SBC #6
    STA EXL,X
    LDA MT1
    SBC #0
    STA EXH,X
    LDA #$F8
    BNE ttf_v
ttf_r:
    LDA MT0                     ; right: x + 18 - 4
    CLC
    ADC #14
    STA EXL,X
    LDA MT1
    ADC #0
    STA EXH,X
    LDA #8
ttf_v:
    STA EVXH,X
    JSR ar_new                  ; (made in the collision phase, after the steps: its own
    LDA #0                      ;   step comes next; tt_gone's, made among the steps,
    STA ESTAT,X                 ;   waits one)
    RTS

ar_new:                        ; slot X: a new arrow (its speeds set): new this step,
    LDA #$FF                    ;   active (makeActive), drawn pointing right till its
    STA ESTRT,X                 ;   first step
    LDA #$80
    STA ESTAT,X
    LDA #1
    STA EACT,X
    LDA ARGLO
    JSR sb_arrow              ; slot X's art: A and the arrow's page
    INC NITEM
    RTS

; ---- the arrow (oArrow: an oItem at myGrav 0.2; its hit on an enemy ends it), then its
; direction (image_angle: one of eight frames; the original's falling-right arrow
; points up-right, as its arctan gives) ----
arrow_step:
    LDX EK
    LDA ESTAT,X
    BPL ar_old
    JMP sb_es7                ; slot X's state = A less bit 7
ar_old:
    JSR it_inview
    BCC ar_dir
    JSR it_held                 ; held: at the player's hand
    BCC ar_fly
    LDA #SH_IMHOLD
    JSR th_call
    JMP ar_dir
ar_fly:
    LDX EK                      ; myGrav 0.2 (its create event) for its first flight
    LDA ESTAT,X                 ;   step, then 0.6 (oItem's step sets it each step out
    AND #$40                    ;   of lava): ESTAT bit 6 once it has flown
    BNE ar_g6
    LDA #2
    STA BGRT
    LDA #51
    STA BGRF
    LDA #0
    STA ARFF
    LDA #4                      ; (it flies unless its middle is in a solid)
    LDY #4
    JSR ept_solid
    BNE ar_body
    LDX EK
    JSR sb_es40               ; slot X's state's bit 6 set
    INC ARFF
    JMP ar_body
ar_g6:
    LDA #0
    STA ARFF
    JSR sb_grav               ; BGRT 6, BGRF 154
ar_body:
    JSR bm_body
    LDA ARFF                    ; its first fall (0.2 from 0): its run 17, the noise
    BEQ ar_hit                  ;   of 0.2 then 0.6s (stbuild noise_table)
    LDX EK
    LDA ESTRT,X
    CMP #6
    BNE ar_hit
    LDA #17
    STA ESTRT,X
ar_hit:
    JSR bomb_hits
    BCC ar_dir
    LDX EK                      ; it hit one: gone; a bomb arrow (ESPR) on an enemy: its
    LDA ESPR,X                  ;   explosion (oItem line 407; not on the damsel)
    BEQ arh_g
    LDA EXQ
    BEQ arh_g
    JSR en_store
    JSR bomb_blow
    JMP en_load                 ; (the explosion may have its slot: ens_st)
arh_g:
    JMP sb_gone               ; slot X empty, a thing less
ar_dir:
    JSR sb_vxmt               ; |x|, |y| (8.8): MT, MP
    JSR abs_mt
    LDA MT0
    STA MP0
    LDA MT1
    STA MP1
    JSR sb_vyam               ; slot X's yVel to MT
    LDY #0                      ; the angle's eighth from the axis: 0 (|y| * 2 < |x|),
    LDA MT0                     ;   2 (|x| * 2 < |y|), else 1
    ASL A
    STA MT2
    LDA MT1
    ROL A
    STA MT3
    LDA MT2
    CMP MP0
    LDA MT3
    SBC MP1
    BCC ard_q
    LDY #2
    LDA MP0
    ASL A
    STA MT2
    LDA MP1
    ROL A
    STA MT3
    LDA MT2
    CMP MT0
    LDA MT3
    SBC MT1
    BCC ard_q
    LDY #1
ard_q:
    STY TBN
    JSR sb_vxq                ; the quarter: xVel, yVel's signs
    BEQ ard_x0
    LDA EVYL,X
    ORA EVYH,X
    BEQ ard_y0
    LDA EVXH,X
    BMI ard_l
    LDA TBN                     ; right, up or down: theta (up)
    JMP ard_set
ard_l:
    LDA EVYH,X
    BMI ard_lu
    LDA TBN                     ; left and down: 180 + theta
    CLC
    ADC #4
    JMP ard_set
ard_lu:
    LDA #4                      ; left and up: 180 - theta
    SEC
    SBC TBN
    JMP ard_set
ard_y0:
    LDA EVXH,X                  ; (yVel 0: xVel < 0 points left)
    BPL ard_x0
    LDA #4
    BNE ard_set
ard_x0:
    LDA #0                      ; (xVel 0, or not moving: right)
ard_set:
    AND #7
    TAY
    LDA ESPR,X                  ; a bomb arrow's: 1 + the eighth (bank 3's ba_draw)
    BEQ ard_n
    INY
    TYA
    STA ESPR,X
    DEY
ard_n:
    LDA ARGLO,Y
    JSR sb_arrow              ; slot X's art: A and the arrow's page
    RTS

; ---- oPlayer1 line 1786 (the hazards): the box x - 8 .. x + 8 by y - 8 .. y + 8 meets
; an arrow's; the nearest arrow, if |xVel| > 3 and not safe: life - 2 (if above 0),
; xVel the arrow's, yVel -4, the arrow gone, stunned for 20 ----
pl_arrows:
    LDA NITEM
    BNE pla_go
    RTS
pla_go:
    LDA #0
    STA ARQ
    LDA #$FF
    STA ARN
    STA TRDL
    STA TRDH
    LDX #$FF
pla_nx:
    INX
    CPX NEN
    BCC pla_one
    JMP pla_end
pla_one:
    LDA ETYP,X
    CMP #ET_ARROW
    BNE pla_nx
    STX ARI
    JSR ar_box                  ; its box into OB, OC; the player's into EXA, EYA
    LDA PXL
    SEC
    SBC #8
    STA EXA0L
    LDA PXH
    SBC #0
    STA EXA0H
    LDA PXL
    CLC
    ADC #8
    STA EXA1L
    LDA PXH
    ADC #0
    STA EXA1H
    LDA PYL
    SEC
    SBC #8
    STA EYA0L
    LDA PYH
    SBC #0
    STA EYA0H
    LDA PYL
    CLC
    ADC #8
    STA EYA1L
    LDA PYH
    ADC #0
    STA EYA1H
    JSR ex_meet
    BCC pla_d
    LDA #1
    STA ARQ
pla_d:
    LDX ARI                     ; its distance from the player (x, y: the slot's + 4)
    LDA EXL,X
    CLC
    ADC #4
    JSR sb_mtx                ; MT = A and slot X's x's high byte
    LDA PXL
    SEC
    SBC MT0
    STA MT0
    LDA PXH
    SBC MT1
    JSR sb_sq0                ; TRD = A squared (exl_abs)
    LDX ARI
    LDA EYL,X
    CLC
    ADC #4
    JSR sb_mty                ; MT = A and slot X's y's high byte
    LDA PYL
    SEC
    SBC MT0
    STA MT0
    LDA PYH
    SBC MT1
    JSR sb_sqadd              ; TRDX/TRDY + the square of A (exl_abs), against TRDL/TRDH
    BCS pla_n
    LDA TRDX
    STA TRDL
    LDA TRDY
    STA TRDH
    LDA ARI
    STA ARN
pla_n:
    LDX ARI
    JMP pla_nx
pla_end:
    LDA ARQ
    BEQ pla_r
    LDX ARN
    JSR pla_bow
    BCS pla_r
    LDA ESTAT,X                 ; safe: no
    AND #1
    BNE pla_r
    LDA EVXH,X                  ; |xVel| > 3
    BMI pla_neg
    CMP #3
    BCC pla_r
    BNE pla_hit
    LDA EVXL,X
    BEQ pla_r
    BNE pla_hit
pla_neg:
    CMP #$FD
    BCS pla_r
pla_hit:
    LDA #SN_HURT               ; (sound)
    JSR sfx_req
    LDY #SX_ARROW               ; life - 2, if above 0
    LDA #2
    JSR pl_off
    LDA EVXL,X                  ; xVel the arrow's, yVel -4
    STA XVL
    LDA EVXH,X
    STA XVH
    LDA #0
    STA YVL
    LDA #$FC
    STA YVH
    LDA #$FF
    STA PSTRT
    JSR sb_gone               ; the arrow gone
    LDA #1                      ; stunned for 20
    STA STUNNED
    LDA #20
    STA STUNT
    JMP pl_bleed3               ; blood: 3
pla_r:
    RTS

; ==========================================================================
; The caveman (oCaveman, after oEnemy's step: its view test, spikes, a stunned
; enemy as a projectile). Statuses: 0 idle, 1 walking, 2 attacking (its sight met the
; player), 98 stunned, 99 dead. Sprites (ESPR, its box EBOXB + ESPR, its frames CVFB):
; 0 sCavemanLeft, 1 RunLeft, 2 StunL, 3 BounceL, 4 FallL, 5 DieLL, 6 DieLR, 7 DeadL.
; ECNT: counter; EAL0: sightCounter; EFACE 0 left, 1 right; ECFL: bit 0 bounced, 1 dead,
; 2 image_speed 1 (else 0.5), 3 its bounds (2, 6, 14, 16) once stunned
; (scrCheckCollisions), 4 no gravity (spikes). ECXS: xVel's start in tenths, for the
; friction in doubles ($80: not a run of tenths).
; ==========================================================================
CV_STUN    = 98
CV_DEAD    = 99
ECFL       = $4F20            ; 32 each
ECXS       = $4F40
SGN        = $4F60            ; the sights (oEnemySight): up to 16, each x, y, facing
SGXL       = $4F61
SGXH       = $4F71
SGYL       = $4F81
SGYH       = $4F91
SGD        = $4FA1
NCAVE      = $4FB1            ; the level's cavemen (the animation phase runs for them)
NGSP       = $4FBB            ; the level's giant spiders (the same)
NSCAR      = $4DDC            ; the level's scarabs (the same)
TRMXL      = $4F14            ; (a treasure made: src/things.asm's)
TRMXH      = $4F15
TRMYL      = $4F16
TRMYH      = $4F17
TRMK       = $4F18
TRMVX      = $4F19
TRMVY      = $4F1A
TK_CHUNK   = 5                ; (the kinds made in play: stbuild's TK tables)
TK_NUGGET  = 6
ECYL       = $4FC0            ; yVel in 1/320ths (ECFL bit 5: kept), 32 each
ECYH       = $4FE0
CYT0       = $4FB2            ; (cv_ysetx's)
CYT1       = $4FB3
CVK        = $4E9C            ; (temporaries)
CVJ        = $4E9D
CVS        = $4E9E
CVT        = $4E9F

en_einit:                       ; (bank 4's, entry 75)
    LDA #75
    JMP area2

cave_step:
    JSR en_inview               ; oEnemy's step: in the view (active)
    BCS cv_go
    RTS
cv_go:
    LDA #0                      ; held (oEnemy's step): by the player, still
    STA CVHELD
    LDA HOLD
    BEQ cv_nh
    SEC
    SBC #1
    CMP EK
    BNE cv_nh
    INC CVHELD
    LDA #SH_ENHELD
    JSR th_call
    LDX EK
    JSR sb_vx0                ; slot X's xVel 0 (A 0)
    STA ECXS,X
    JSR cv_ysetx
cv_nh:
    JSR en_spikes               ; oEnemy line 171
    JSR sb_stunq
                              ; oEnemy's sacrifice: a body (stunned or dead) on the altar (bank
                              ;   0's ks_en); gone: no more
    BCC cv_ns
    LDA #51
    JSR b0_call
    LDX EK
    LDA ETYP,X
    BNE cv_ns
    RTS
cv_ns:
    JSR cv_proj                 ; oEnemy: stunned and fast, it hits an enemy
    LDX EK
    LDA ECFL,X                  ; its bounds since its first stun
    AND #8
    BEQ cv_b
    LDA #6
    STA EBT
cv_b:
    JSR en_moveto
    LDX EK                      ; yVel += myGrav (0.6; 0 on spikes), at most 10; held: none
    LDA CVHELD
    BNE cv_ng
    LDA ECFL,X
    AND #16
    BNE cv_ng
    JSR cv_ugrav                ; (its units: + 192 always)
    LDX EK
    LDA ECFL,X                  ; after an exact bounce: from the units, else en_grav
    AND #32
    BEQ cv_g8
    JSR cv_yfromu
    JMP cv_ng
cv_ugrav:
    LDA ECYL,X                  ; (exact: + 192, at most 3200)
    CLC
    ADC #192
    STA ECYL,X
    LDA ECYH,X
    ADC #0
    STA ECYH,X
    BMI cv_gu
    CMP #>3200
    BCC cv_gu
    BNE cv_gc
    LDA ECYL,X
    CMP #<3200+1
    BCC cv_gu
cv_gc:
    LDA #<3200
    STA ECYL,X
    LDA #>3200
    STA ECYH,X
cv_gu:
    RTS
cv_g8:
    LDA #6
    JSR en_grav
cv_ng:
    JSR bm_flags                ; colLeft, colRight, colBot, colTop (BFL .. BFT)
    LDX EK                      ; in a solid: gone ((x + 8, y + 12) stunned or dead,
    LDY #8                      ;   else (x + 8, y + 8))
    LDA ESTAT,X
    CMP #CV_STUN
    BCC cv_in
    LDY #12
cv_in:
    LDA #8
    JSR ept_solid
    BEQ cv_alive
    JSR sb_shpq               ; slot EK the shopkeeper? (Z)
    BNE cv_cry
    LDA #45                     ; (the shopkeeper's: a murderer, his gun)
    JSR dm_call
    BCS cv_alive
    LDX EK                      ; (in a solid with hp > 0: counted)
    LDA EHP,X
    BMI cv_cry
    BEQ cv_cry
    LDA #KC_SHOPKEEPERS
    JSR kc_inc
cv_cry:
    LDA #SN_CAVEMANDIE               ; (sound)
    JSR sfx_req
    JSR en_bleed                ; gone, its blood (3)
    LDA CVHELD                  ; (held: the hold too)
    BEQ cv_gr
    LDA #0
    STA HOLD
cv_gr:
    RTS
cv_alive:
    JSR sb_stunq              ; not stunned or dead, hp < 1: dead
    BCS cv_s1
    LDA EHP,X
    BEQ cv_dd
    BPL cv_s1
cv_dd:
    LDA #CV_DEAD
    STA ESTAT,X
cv_s1:
    LDA BFB                     ; on the ground, not stunned: yVel 0
    BEQ cv_s2
    LDA ESTAT,X
    CMP #CV_STUN
    BEQ cv_s2
    JSR cv_yv0
cv_s2:
    JSR sb_shpq               ; the shopkeeper: his states (bank 3)
    BNE cv_s2c
    LDA #36
    JSR dm_call
    JMP cv_after
cv_s2c:
    LDA ESTAT,X
    BNE cv_n0
    JSR cv_idle
    JMP cv_after
cv_n0:
    CMP #1
    BNE cv_n1
    JSR cv_walk
    JMP cv_after
cv_n1:
    CMP #2
    BNE cv_n2
    JSR cv_attack
    JMP cv_after
cv_n2:
    CMP #CV_STUN
    BNE cv_n3
    JSR cv_stun
    JMP cv_after
cv_n3:
    CMP #CV_DEAD
    BNE cv_after
    JSR cv_dead
cv_after:
    JSR sb_stunq              ; stunned or dead: scrCheckCollisions; still with hp < 1: dead
    BCC cv_fr
    JSR cv_check
    LDX EK
    JSR sb_vany               ; slot X moving at all? (Z)
    BNE cv_fr
    LDA EHP,X
    BEQ cv_d2
    BPL cv_fr
cv_d2:
    LDA #CV_DEAD
    STA ESTAT,X
cv_fr:
    JSR cv_fric                 ; xVel 0.1 toward 0; under 0.5: 0
    JSR sb_stunq              ; alive: running or standing (the shopkeeper throwing: his throw)
    BCS cv_hs
    CMP #3
    BNE cv_sr
    LDA ETYP,X
    CMP #ET_SHOP
    BEQ cv_hs
cv_sr:
    LDA EVXL,X
    ORA EVXH,X
    BEQ cv_st
    LDA #1
    BNE cv_sp
cv_st:
    LDA #0
cv_sp:
    STA ESPR,X
cv_hs:
    LDA CVHELD                  ; held: HeldL with hp left, else DHeldL
    BEQ cv_r
    LDA #8
    LDY EHP,X
    BEQ cv_hd
    BPL cv_h1
cv_hd:
    LDA #9
cv_h1:
    STA ESPR,X
cv_r:
    RTS

cv_yv0:                         ; slot EK's yVel 0
    LDA #0
cv_yset:                        ; slot EK's yVel = A (whole, signed), its units A * 320
    LDX EK
cv_ysetx:                       ; (slot X)
    STA EVYH,X
    STA CVT
    STA ECYH,X                  ; A * 320 = A * 256 + A * 64
    STA CYT0                    ; A * 64: (A << 6) with the sign
    LDA #$FF
    STA ESTRT,X
    LDA #0
    STA EVYL,X
    STA ECYL,X
    BIT CVT
    BPL cvy_p
    LDA #$FF
cvy_p:
    STA CYT1
    LDY #6
cvy_s:
    ASL CYT0
    ROL CYT1
    DEY
    BNE cvy_s
    LDA ECYL,X
    CLC
    ADC CYT0
    STA ECYL,X
    LDA ECYH,X
    ADC CYT1
    STA ECYH,X
    LDA ECFL,X                  ; exact units (bit 6); 8.8 by en_grav (bit 5 clear)
    AND #$DF
    ORA #64
    STA ECFL,X
    RTS

cv_yfromu:                      ; slot EK's yVel (8.8) from its units: round(u * 4 / 5)
    LDX EK
    LDA ECYL,X
    STA MT0
    LDA ECYH,X
    STA MT1
    STA CVS
    JSR abs_mt
    JSR sb_mt4                ; |u| * 4 + 2
    LDA MT0
    CLC
    ADC #2
    STA MT0
    BCC cvu_d
    INC MT1
cvu_d:
    LDA #0                      ; / 5
    LDY #16
cvu_l:
    ASL MT0
    ROL MT1
    ROL A
    CMP #5
    BCC cvu_n
    SBC #5
    INC MT0
cvu_n:
    DEY
    BNE cvu_l
    LDX EK
    LDA CVS
    BPL cvu_p
    JSR sb_nmt                ; A = -MT0 (C: the borrow, for MT1)
    STA EVYL,X
    LDA #0
    SBC MT1
    STA EVYH,X
    JMP cvu_r
cvu_p:
    LDA MT0
    STA EVYL,X
    LDA MT1
    STA EVYH,X
cvu_r:
    LDA #$FE                    ; (not en_grav's run)
    STA ESTRT,X
    RTS

cv_xv:                          ; slot EK's xVel = A (whole, signed), its run A * 10
    LDX EK
    STA EVXH,X
    STA CVT                     ; (tenths: A * 10)
    LDA #0
    STA EVXL,X
    LDA CVT
    ASL A
    STA CVS
    ASL A
    ASL A
    CLC
    ADC CVS
    STA ECXS,X
    RTS

cv_idle:
    LDX EK                      ; bounced = false
    LDA ECFL,X
    AND #$FE
    STA ECFL,X
    LDA BFB                     ; on the ground, a wall at (x - 1, y) or (x + 16, y): a
    BEQ ci_1                    ;   hop: yVel -6, xVel +-1, counter - 10
    LDA #$FF
    LDY #0
    JSR ept_solid
    BNE ci_hop
    LDA #16
    LDY #0
    JSR ept_solid
    BEQ ci_1
ci_hop:
    LDA #$FA                    ; yVel -6
    JSR cv_yset
    LDA EFACE,X
    BNE ci_hr
    LDA #$FF
    JSR cv_xv
    JMP ci_hc
ci_hr:
    LDA #1
    JSR cv_xv
ci_hc:
    LDX EK                      ; (counter under 1 is all that matters: kept at 0)
    LDA ECNT,X
    SEC
    SBC #10
    BCS ci_hc2
    LDA #0
ci_hc2:
    STA ECNT,X
ci_1:
    LDX EK                      ; rising into a ceiling: yVel 0
    LDA EVYH,X
    BPL ci_2
    LDA BFT
    BEQ ci_2
    JSR cv_yv0
ci_2:
    LDX EK                      ; on the ground: counter - 1
    LDA BFB
    BEQ ci_3
    LDA ECNT,X
    BEQ ci_3
    DEC ECNT,X
ci_3:
    LDA ECNT,X                  ; counter under 1: facing rand(0,1), walking
    BNE ci_4
    LDA #2
    JSR en_rand
    LDX EK
    STA EFACE,X
    LDA #1
    STA ESTAT,X
ci_4:
    JMP cv_sight

cv_walk:
    LDA BFL                     ; a wall: turn
    ORA BFR
    BEQ cw_1
    JSR sb_turn               ; slot EK turned round
cw_1:
    LDX EK
    LDA EFACE,X
    BNE cw_r
    LDA #$FF                    ; left: no ground at (x - 1, y + 16): idle
    LDY #16
    JSR ept_solid
    BNE cw_l2
    JSR cv_toidle
cw_l2:
    LDX EK                      ; xVel -1.5
    LDA #$80
    STA EVXL,X
    LDA #$FE
    STA EVXH,X
    LDA #$F1                    ; (-15 tenths)
    STA ECXS,X
    BNE cw_3
cw_r:
    LDA #16                     ; right: no ground at (x + 16, y + 16): idle
    LDY #16
    JSR ept_solid
    BNE cw_r2
    JSR cv_toidle
cw_r2:
    LDX EK                      ; xVel 1.5
    LDA #$80
    STA EVXL,X
    LDA #1
    STA EVXH,X
    LDA #15
    STA ECXS,X
cw_3:
    LDA #100                    ; rand(1,100) == 1: idle
    JSR en_rand
    CMP #0
    BNE cw_4
    JSR cv_toidle
cw_4:
    JMP cv_sight

cv_toidle:                      ; idle: counter rand(20,50), xVel 0
    LDX EK
    LDA #0
    STA ESTAT,X
    JSR sb_cnt                ; slot EK's count 20 .. 50
    LDA #0
    JMP cv_xv

cv_attack:
    LDX EK                      ; image_speed 1
    LDA ECFL,X
    ORA #4
    STA ECFL,X
    LDA BFL                     ; a wall: turn
    ORA BFR
    BEQ ca_1
    LDA EFACE,X
    EOR #1
    STA EFACE,X
ca_1:
    LDA EFACE,X                 ; xVel +-3
    BNE ca_r
    LDA #$FD
    JMP cv_xv
ca_r:
    LDA #3
    JMP cv_xv

cv_stun:
    JSR sb_vxq
                              ; its sprite: still with hp left: StunL; bounced: BounceL rising,
                              ;   FallL; else DieLL moving, DieLR
    BNE cs_1
    LDA EHP,X
    BEQ cs_1
    BMI cs_1
    LDA #2
    BNE cs_spr
cs_1:
    LDA ECFL,X
    AND #1
    BEQ cs_nb
    LDA EVYH,X
    BPL cs_fall
    LDA #3
    BNE cs_spr
cs_fall:
    LDA #4
    BNE cs_spr
cs_nb:
    LDA EVXL,X
    ORA EVXH,X
    BEQ cs_lr
    LDA #5
    BNE cs_spr
cs_lr:
    LDA #6
cs_spr:
    STA ESPR,X
    LDA BFB                     ; landing: bounced (the first: a drop of blood)
    BEQ cs_hd
    LDA ECFL,X
    AND #1
    BNE cs_b1
    LDA #1
    JSR sb_dzb                ; A drops of blood
    LDA #8
    TAY
    JSR dz_exc
cs_b1:
    LDA ECFL,X
    ORA #1
    STA ECFL,X
    JMP cs_cn
cs_hd:
    LDA CVHELD
    BEQ cs_r
cs_cn:
    LDA ECNT,X                  ; on the ground or held: counter - 1; at 0 with hp left:
    BEQ cs_up
    DEC ECNT,X
    RTS
cs_up:
    LDA EHP,X                   ;   idle (held: dropped)
    BEQ cs_r
    BMI cs_r
    LDA #0
    STA ESTAT,X
    LDA CVHELD
    BEQ cs_r
    LDA #0
    STA HOLD
    STA CVHELD
cs_r:
    RTS

cv_dead:
    LDX EK                      ; dead; DeadL; moving: stunned (a body thrown)
    LDA ECFL,X
    AND #2                      ; (not dead before: its cry)
    BNE cvd_d
    LDA #SN_CAVEMANDIE               ; (sound)
    JSR sfx_req
    LDX EK                      ; (dead the first time: counted with countsAsKill; the
    LDA #KC_CAVEMEN             ;   shopkeeper's own step is src/shopkeeper.asm's sk_dead)
    JSR kc_kill
cvd_d:
    LDA ECFL,X
    ORA #2
    STA ECFL,X
    LDA #7
    STA ESPR,X
    JSR sb_vany               ; slot X moving at all? (Z)
    BEQ cd_r
    LDA #CV_STUN
    STA ESTAT,X
cd_r:
    RTS

; ---- scrCheckCollisions (stunned or dead): its bounds (2, 6, 14, 16) from now; off a
; wall a pixel, xVel * -0.5; under a ceiling a pixel down; on the ground: yVel > 1:
; * -0.5, |yVel| < 1: 0; xVel under 0.1: 0, else * 0.3 ----
cv_check:
    LDX EK
    LDA ECFL,X
    ORA #8
    STA ECFL,X
    LDA BFL
    BEQ cck_r1
    LDA BFR
    BNE cck_r1
    INC EXCL                    ; colLeft only: x + 1
    BNE cck_x
    INC EXCH
    JMP cck_x
cck_r1:
    LDA BFR
    BEQ cck_x
    LDA EXCL                    ; colRight: x - 1
    BNE cck_r2
    DEC EXCH
cck_r2:
    DEC EXCL
cck_x:
    LDA BFL
    ORA BFR
    BEQ cck_y
    LDA #1                      ; xVel * -0.5
    LDY #2
    JSR cv_xscale
    JSR cv_xneg
cck_y:
    LDA BFT
    BEQ cck_b
    LDA BFB
    BNE cck_b
    INC EYCL                    ; colTop only: y + 1
    BEQ mfb_014
    RTS
mfb_014:
    INC EYCH
    RTS
cck_b:
    LDA BFB
    BNE mfb_025
    RTS
mfb_025:
    LDX EK                      ; yVel > 1: * -0.5
    LDA EVYH,X
    BMI cck_yn
    CMP #1
    BCC cck_y0
    BNE cck_yb
    LDA EVYL,X
    BEQ cck_fr
cck_yb:
    LDA ECFL,X                  ; exact and even: -u / 2, and 8.8 from the units after
    AND #64
    BEQ cck_y8
    LDA ECYL,X
    LSR A
    BCS cck_y8
    LDA ECYH,X                  ; u / 2 (u > 0 here), then negated
    LSR A
    STA MT1
    LDA ECYL,X
    ROR A
    STA MT0
    JSR sb_nmt                ; A = -MT0 (C: the borrow, for MT1)
    STA ECYL,X
    LDA #0
    SBC MT1
    STA ECYH,X
    LDA ECFL,X
    ORA #32
    STA ECFL,X
    JSR cv_yfromu
    JMP cck_fr
cck_y8:
    LDA ECFL,X                  ; (the units no longer exact)
    AND #$9F
    STA ECFL,X
    JSR sb_vymt               ; slot X's yVel to MT
    LDA #1
    LDY #2
    JSR sb_vyneg              ; yVel = -(MT scaled: vscale_mt)
    JSR sb_vyst2              ; slot X's yVel's high byte; its ground looked for again
    BNE cck_fr
cck_yn:
    CMP #$FF                    ; |yVel| < 1: 0
    BNE cck_fr
    LDA EVYL,X
    BEQ cck_fr
cck_y0:
    JSR cv_yv0
cck_fr:
    JSR sb_vxam               ; friction: under 0.1 stops, else * 0.3
    BNE cck_f3
    LDA MT0
    CMP #26
    BCS cck_f3
    LDA #0
    JMP cv_xv
cck_f3:
    LDA #3
    LDY #10
    JSR cv_xscale
    LDX EK
    JSR sb_vxmp               ; slot X's xVel = MP
cck_r:
    RTS

cv_xscale:                      ; MP = xVel * A / Y; xVel's run: none
    PHA
    JSR sb_vxmt               ; slot EK's xVel to MT
    LDA #$80
    STA ECXS,X
    PLA
    JMP vscale_mt
cv_xneg:                        ; xVel = -MP
    JMP sb_vxneg              ; slot EK's xVel = -MP

; ---- the friction (every step): xVel 0.1 toward 0, under 0.5 it stops. In doubles, from
; the run's start (ECXS, tenths): CXT says at k.4 whether moveTo takes 3 steps (the
; fraction kept as 101) and whether 0.5 came out just under (stopped) ----
cv_fric:
    JSR sb_vxq                ; slot EK moving across? (Z)
    BNE cf_go
    RTS
cf_go:
    LDA EVXL,X
    STA MT0
    LDA EVXH,X
    STA MT1
    STA CVS                     ; (the sign)
    JSR abs_mt
    LDX EK
    LDA ECXS,X
    CMP #$81                    ; (the shopkeeper's FOLLOW: its friction in the
    BNE cf_n81                  ;   speed already: none this step)
    LDA #$80
    STA ECXS,X
    RTS
cf_n81:
    CMP #$80
    BNE mfb_015
    JMP cf_plain
mfb_015:
    LDA MT0                     ; |xVel| in tenths: its fraction one of TENFR's (or 101)
    CMP #101
    BEQ cf_t4
    LDY #9
cf_tl:
    CMP TENFR,Y
    BEQ cf_tf
    DEY
    BPL cf_tl
    JMP cf_plain
cf_t4:
    LDY #4
cf_tf:
    STY CVT
    LDA MT1
    CMP #11
    BCS cf_plain
    ASL A
    STA CVK
    ASL A
    ASL A
    CLC
    ADC CVK
    ADC CVT
    SEC                         ; one tenth less
    SBC #1
    CMP #5
    BCC cf_zero
    BNE cf_set
    JSR cf_bits                 ; 0.5: just under it, from that start? stopped
    AND #1
    BNE cf_zero
    LDA #5
cf_set:
    LDY #0                      ; whole and tenth
cf_dv:
    CMP #10
    BCC cf_dd
    SBC #10
    INY
    JMP cf_dv
cf_dd:
    STY MT1
    TAY
    LDA TENFR,Y
    STA MT0
    CPY #4
    BNE cf_sgn
    JSR cf_bits                 ; k.4: below it in doubles: 101 (three steps)
    LDY MT1
    AND BIT8,Y
    BEQ cf_sgn
    DEC MT0
cf_sgn:
    LDX EK
    LDA CVS
    BPL cf_pos
    JSR sb_nmt                ; A = -MT0 (C: the borrow, for MT1)
    STA EVXL,X
    LDA #0
    SBC MT1
    STA EVXH,X
    RTS
cf_pos:
    LDA MT0
    STA EVXL,X
    LDA MT1
    STA EVXH,X
    RTS
cf_zero:
    LDX EK
    JMP sb_vx0                ; slot X's xVel 0 (A 0)
cf_plain:
    LDA MT0                     ; not a run of tenths: 26/256 off
    SEC
    SBC #26
    STA MT0
    LDA MT1
    SBC #0
    STA MT1
    BMI cf_zero
    BNE cf_sgn
    LDA MT0
    CMP #128
    BCC cf_zero
    BCS cf_sgn
cf_bits:                        ; A = CXT[|ECXS|] (X: EK; the original's table is
    LDX EK                      ;   symmetric about 0, so only its half from 0 is kept)
    LDA ECXS,X
    BPL cfb_p
    EOR #$FF
    CLC
    ADC #1
cfb_p:
    TAX
    LDA CXT,X
    RTS

; ---- oEnemy (status 98): stunned and moving fast (|xVel| or |yVel| over 2), its box
; (x .. x + 16, y .. y + 16) meets an enemy: the first is hit. Its xVel (if not stunned)
; becomes this one's; a caveman not stunned: hp - 1, stunned, yVel -6; the others hp - 1
; (not ported: nothing yet) ----
cv_proj:
    JSR sb_stunq              ; slot EK stunned? (Z)
    BEQ cp_go
cp_r:
    RTS
cp_go:
    JSR sb_vxf                ; slot X's xVel fast? (bh_fast)
    BCS cp_box
    JSR sb_vyf                ; slot EK's yVel fast? (bh_fast)
    BCC cp_r
cp_box:
    LDA EXCL
    STA CPLL
    CLC
    ADC #16
    STA CPRL
    LDA EXCH
    STA CPLH
    ADC #0
    STA CPRH
    LDA EYCL
    STA CPTL
    CLC
    ADC #16
    STA CPBL
    LDA EYCH
    STA CPTH
    ADC #0
    STA CPBH
    LDX #0
cp_l:
    CPX NEN
    BCC cp_one
    RTS
cp_one:
    STX CVJ
    CPX EK
    BEQ cp_n
    LDY ETYP,X
    BEQ cp_n
    CPY #ET_OTHER
    BEQ cp_oth
    CPY #ET_BOMB
    BCS cp_n
    LDA EACT,X
    BEQ cp_n
    LDA EBOXB,Y
    ADC ESPR,X
    TAY
    JMP cp_t
cp_oth:
    LDY #6
cp_t:
    JSR ecl_box
    BCS cp_hit
cp_n:
    LDX CVJ
    INX
    JMP cp_l
cp_hit:
    LDX CVJ
    LDA ETYP,X
    CMP #ET_OTHER               ; not ported: nothing yet
    BNE mfb_016
    RTS
mfb_016:
    CMP #ET_SHOP
    BEQ cp_cv
    CMP #ET_CAVE
    BNE cp_dec
cp_cv:
    LDA ESTAT,X                 ; a caveman: not stunned, its xVel this one's
    CMP #CV_STUN
    BCC mfb_017
    RTS
mfb_017:
    LDY EK
    LDA EVXL,Y
    STA EVXL,X
    LDA EVXH,Y
    STA EVXH,X
    LDA ECXS,Y
    STA ECXS,X
    LDA ETYP,X                  ; the shopkeeper: his own (bank 3)
    CMP #ET_SHOP
    BNE cp_cvh
    LDA #54
    JMP dm_call
cp_cvh:
    DEC EHP,X                   ; hp - 1, stunned, counter 200, yVel -6
    JSR sb_stun               ; slot X stunned, 200 steps
    LDA #$FA
    JMP cv_ysetx
cp_dec:
    CMP #ET_GSP
    BEQ gs_hit
    DEC EHP,X                   ; the others: hp - 1 (they die in their step)
    RTS
gs_hit:                         ; a loose giant spider (slot X) hit: unless whipped lately,
    LDA EAL1,X                  ;   hp - 1, whipped for 10
    BNE gsh_r
    DEC EHP,X
    LDA #10
    STA EAL1,X
gsh_r:
    RTS

; ---- the sight: every 5 steps idle or walking, one from (x, y) at 10 a step ----
cv_sight:
    LDX EK
    LDA EAL0,X
    BEQ csg_new
    DEC EAL0,X
    RTS
csg_new:
    LDA #5
    STA EAL0,X
    LDY SGN
    CPY #16
    BCS csg_r
    LDA EXCL
    STA SGXL,Y
    LDA EXCH
    STA SGXH,Y
    LDA EYCL
    STA SGYL,Y
    LDA EYCH
    STA SGYH,Y
    LDA EFACE,X
    STA SGD,Y
    INC SGN
csg_r:
    RTS

; ---- the sights (the motion phase, then their collision events): 10 along; meeting
; the player, every caveman within 100 of it, not stunned, attacks; meeting a solid,
; gone (push blocks: not yet) ----
sg_step:
    LDA SGN
    BNE sgs_go
    RTS
sgs_go:
    JSR sb_pbob               ; the player's box (CP), and in OB, OC
    LDA CPBH
    STA OC1H
    LDX #0
sgs_l:
    CPX SGN
    BCC sgs_one
    RTS
sgs_one:
    STX CVK
    LDA SGD,X
    BEQ sgs_lf
    LDA SGXL,X
    CLC
    ADC #10
    STA SGXL,X
    BCC sgs_t
    INC SGXH,X
    BCS sgs_t
sgs_lf:
    LDA SGXL,X
    SEC
    SBC #10
    STA SGXL,X
    BCS sgs_t
    DEC SGXH,X
sgs_t:
    LDA SGXL,X                  ; its box: x .. x + 15, y .. y + 15
    STA EXA0L
    CLC
    ADC #15
    STA EXA1L
    LDA SGXH,X
    STA EXA0H
    ADC #0
    STA EXA1H
    LDA SGYL,X
    STA EYA0L
    CLC
    ADC #15
    STA EYA1L
    LDA SGYH,X
    STA EYA0H
    ADC #0
    STA EYA1H
    JSR ex_meet
    BCC sgs_sol
    JSR cv_alert
sgs_sol:
    JSR sg_solid
    BEQ sgs_n
    LDX CVK                     ; gone: the rest down one
sgs_dl:
    INX
    CPX SGN
    BCS sgs_dd
    LDA SGXL,X
    STA SGXL-1,X
    LDA SGXH,X
    STA SGXH-1,X
    LDA SGYL,X
    STA SGYL-1,X
    LDA SGYH,X
    STA SGYH-1,X
    LDA SGD,X
    STA SGD-1,X
    JMP sgs_dl
sgs_dd:
    DEC SGN
    LDX CVK
    JMP sgs_l
sgs_n:
    LDX CVK
    INX
    JMP sgs_l

sg_solid:                       ; a solid cell in the box EXA .. EYA: Z clear
    LDA EXA0L
    STA MT0
    LDA EXA0H
    STA MT1
    JSR cell_of
    STA SPC0
    LDA EXA1L
    STA MT0
    LDA EXA1H
    STA MT1
    JSR cell_of
    STA SPC1
    LDA EYA0L
    STA MT0
    LDA EYA0H
    STA MT1
    JSR cell_of
    STA SPR0
    LDA EYA1L
    STA MT0
    LDA EYA1H
    STA MT1
    JSR cell_of
    STA SPR1
sgo_r:
    LDX SPR0
    CPX #LH
    BCS sgo_no
    JSR sb_lmr                ; PTR3 = the map's row X
    LDY SPC0
sgo_c:
    CPY #LW
    BCS sgo_nr
    LDA (PTR3),Y
    AND #1
    BNE sgo_r1
    CPY SPC1
    BCS sgo_nr
    INY
    BCC sgo_c
sgo_nr:
    LDA SPR0
    CMP SPR1
    BCS sgo_no
    INC SPR0
    BCC sgo_r
sgo_no:
    LDA #0
sgo_r1:
    RTS

cv_alert:                       ; every caveman, active, not stunned, its box within 100
    LDX #0                      ;   of the player's (CP): attacks
cva_l:
    CPX NEN
    BCC cva_one
    RTS
cva_one:
    STX CVJ
    LDA ETYP,X
    CMP #ET_CAVE
    BEQ mfb_018
    JMP cva_n
mfb_018:
    LDA EACT,X
    BNE mfb_019
    JMP cva_n
mfb_019:
    LDA ESTAT,X
    CMP #CV_STUN
    BCC mfb_020
    JMP cva_n
mfb_020:
    LDA EBOXB+ET_CAVE           ; its box
    CLC
    ADC ESPR,X
    TAY
    LDA EXL,X                   ; dx = max(pL - cR, cL - pR, 0)
    CLC
    ADC EBX1,Y
    JSR sb_mtx                ; MT = A and slot X's x's high byte
    LDA CPLL
    SEC
    SBC MT0
    STA MT2
    LDA CPLH
    SBC MT1
    BPL cva_dx
    LDA EXL,X
    CLC
    ADC EBX0,Y
    JSR sb_mtx                ; MT = A and slot X's x's high byte
    LDA MT0
    SEC
    SBC CPRL
    STA MT2
    LDA MT1
    SBC CPRH
    BPL cva_dx
    LDA #0
    STA MT2
cva_dx:
    BEQ mfb_021                   ; (100 or more apart: no)
    JMP cva_n
mfb_021:
    LDA MT2
    CMP #100
    BCS cva_n
    STA CVS
    LDA EYL,X                   ; dy the same way
    ADC EBY1,Y
    JSR sb_mty                ; MT = A and slot X's y's high byte
    LDA CPTL
    SEC
    SBC MT0
    STA MT2
    LDA CPTH
    SBC MT1
    BPL cva_dy
    LDA EYL,X
    CLC
    ADC EBY0,Y
    JSR sb_mty                ; MT = A and slot X's y's high byte
    LDA MT0
    SEC
    SBC CPBL
    STA MT2
    LDA MT1
    SBC CPBH
    BPL cva_dy
    LDA #0
    STA MT2
cva_dy:
    BNE cva_n
    LDA MT2
    CMP #100
    BCS cva_n
    TAY                         ; dx^2 + dy^2 < 10000
    LDA SQL,Y
    STA MT0
    LDA SQH,Y
    STA MT1
    LDY CVS
    LDA SQL,Y
    ADC MT0
    STA MT0
    LDA SQH,Y
    ADC MT1
    STA MT1
    LDA MT0
    CMP #<10000
    LDA MT1
    SBC #>10000
    BCS cva_n
    LDX CVJ
    LDA #2
    STA ESTAT,X
cva_n:
    LDX CVJ
    INX
    JMP cva_l

; ---- the caveman's own collision with the player (its boxes meet): within 8 of its
; middle; jumped on (not dead, jumping or falling, above y + 5): if not stunned, the
; player bounces (-6 - 0.2 yVel), hp - (fallTimer / 16 + 1), stunned for 200, yVel -6,
; xVel 1 away; else, the player not invincible and it not stunned: the hurt (above
; it: yVel -6) ----
cv_col:
    JSR sb_shpq               ; (the shopkeeper's: bank 3)
    BNE cvc_cv
    LDA #48
    JMP dm_call
cvc_cv:
    LDA EXL,X
    CLC
    ADC #8
    JSR sb_mtx                ; MT = A and slot X's x's high byte
    LDA PXL
    SEC
    SBC MT0
    STA MT0
    LDA PXH
    SBC MT1
    STA MT1
    JSR abs_mt
    LDA MT1
    BNE cvc_r
    LDA MT0
    CMP #9
    BCC cvc_in
cvc_r:
    RTS
cvc_in:
    LDA DEAD
    BEQ mfb_022
    JMP cvc_hurt
mfb_022:
    LDA PST
    CMP #ST_JUMP
    BEQ cvc_j
    CMP #ST_FALL
    BEQ mfb_023
    JMP cvc_hurt
mfb_023:
cvc_j:
    LDX EK
    LDA EYL,X
    CLC
    ADC #5
    JSR sb_mty                ; MT = A and slot X's y's high byte
    LDA PYL
    CMP MT0
    LDA PYH
    SBC MT1
    BCC mfb_024
    JMP cvc_hurt
mfb_024:
    JSR sb_stunq              ; jumped on: only while not stunned
    BCS cvc_r
    LDA #SN_HIT               ; (sound)
    JSR sfx_req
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
    LDA FALLT                   ; hp -= floor(fallTimer / 16) + 1; fallTimer = 0
    LSR A
    LSR A
    LSR A
    LSR A
    CLC
    ADC #1
    JSR st_spk
    STA CVT
    LDX EK
    LDA EHP,X
    SEC
    SBC CVT
    STA EHP,X
    LDA #0
    STA FALLT
    JSR sb_stun               ; stunned for 200, yVel -6
    LDA #$FA
    JSR cv_ysetx
    LDA ECFL,X                  ; image_speed 0.5
    AND #$FB
    STA ECFL,X
    LDA EXL,X                   ; the player left of its middle: xVel + 1, else - 1
    CLC
    ADC #8
    JSR sb_mtx                ; MT = A and slot X's x's high byte
    LDA PXL
    CMP MT0
    LDA PXH
    SBC MT1
    LDA #1
    LDY #10
    BCC cvc_add
    LDA #$FF
    LDY #$F6
cvc_add:
    STY CVT
    CLC
    ADC EVXH,X
    STA EVXH,X
    LDA ECXS,X                  ; (its run: one more whole, if it is one)
    CMP #$80
    BEQ cvc_r2
    CLC
    ADC CVT
    STA ECXS,X
cvc_r2:
    RTS
cvc_hurt:
    LDA INVINC
    BNE cvc_r2
    JSR sb_stunq              ; slot EK stunned? (Z)
    BCS cvc_r2
    LDA #30
    STA BLINK
    STA INVINC
    LDA PYL                     ; the player above its y: yVel -6
    CMP EYL,X
    LDA PYH
    SBC EYH,X
    BCS cvc_h1
    LDA #0
    STA YVL
    LDA #$FA
    STA YVH
cvc_h1:
    LDA PXL                     ; the player left of its x: xVel -6, else 6
    CMP EXL,X
    LDA PXH
    SBC EXH,X
    LDA #0
    STA XVL
    LDA #6
    BCS cvc_h2
    LDA #$FA
cvc_h2:
    STA XVH
    LDA #SN_HURT               ; (sound)
    JSR sfx_req
    LDY #SX_ECAVE               ; a life off, if any left
    LDA #1
    JMP pl_off

; ---- the whip (oWhip, oWhipPre: kind EWK) on a caveman not stunned (the machete, kinds 4
; up: any, hp - 2; hp stops at -100: a body can be struck without end): hp - 1, stunned
; for 200, yVel -3, xVel 2 away from the whip's x (the player's + WOFF) ----
cv_whip:
    JSR sb_shpq               ; (the shopkeeper's: bank 3)
    BNE cwh_cv
    LDA #51
    JMP dm_call
cwh_cv:
    LDA EWK                     ; (kinds 4-7: the machete's)
    AND #4
    BNE cwh_mach
    LDA ESTAT,X
    CMP #CV_STUN
    BCC cwh_nst
    RTS
cwh_nst:
    LDA EWK                     ; (8 up: the mattock's, 2)
    CMP #8
    BCC cwh_go
    BCS cwh_m1
cwh_mach:
    LDA EHP,X
    BPL cwh_m1
    CMP #$9C
    BCC cwh_hit
cwh_m1:
    DEC EHP,X
cwh_go:
    DEC EHP,X
cwh_hit:
    LDA #SN_HIT               ; (sound)
    JSR sfx_req
    JSR cv_bld1                 ; a drop of blood
    JSR sb_stun               ; slot X stunned, 200 steps
    LDA #$FD                    ; yVel -3
    JSR cv_ysetx
    LDA ECFL,X
    AND #$FB
    STA ECFL,X
    LDY EWK                     ; the whip's x: x + WOFF (signed)
    LDA WOFF,Y
    LDX #0
    CMP #$80
    BCC cwh_p
    DEX
cwh_p:
    CLC
    ADC PXL
    STA MT0
    TXA
    ADC PXH
    STA MT1
    LDX EK                      ; whip x < its x + 8: xVel 2, else -2
    LDA EXL,X
    CLC
    ADC #8
    STA MT2
    LDA EXH,X
    ADC #0
    STA CVT
    LDA MT0
    CMP MT2
    LDA MT1
    SBC CVT
    LDA #2
    BCC cwh_x
    LDA #$FE
cwh_x:
    JMP cv_xv

; ---- the player's bullets' hits on enemies (oBullet's collision with oEnemy: other.xVel =
; xVel, other.yVel = -4, hp - 4; a caveman or the shopkeeper not dead: stunned, counter
; 20), queued by bank 3's skc_en this collision phase (BHQ: slot, xVel), in their order.
; hp stops at -128. The others' speeds aren't kept: hp 1 - 4, they die in their next step
; (the bat, the giant spider and the scarab move by them first, then go) ----
bul_hits:
    LDY #0
bht_l:
    CPY BHQN
    BCS bht_e
    STY BHQI
    LDA BHQ,Y
    TAX
    LDA EHP,X
    SEC
    SBC #4
    BVC bht_h
    LDA #$80
bht_h:
    STA EHP,X
    LDA ETYP,X
    CMP #ET_CAVE
    BEQ bht_cv
    CMP #ET_SHOP
    BNE bht_n
bht_cv:
    LDA BHQ+1,Y                 ; xVel the bullet's (not a run of tenths)
    STA EVXL,X
    LDA BHQ+2,Y
    STA EVXH,X
    LDA #$80
    STA ECXS,X
    LDA #$FC                    ; yVel -4
    JSR cv_ysetx
    LDY BHQI
    LDA BHQ,Y
    TAX
    LDA ESTAT,X                 ; not dead: stunned for 20
    CMP #CV_DEAD
    BEQ bht_n
    LDA #CV_STUN
    STA ESTAT,X
    LDA #20
    STA ECNT,X
bht_n:
    LDY BHQI
    INY
    INY
    INY
    JMP bht_l
bht_e:
    LDA #0
    STA BHQN
    RTS

; ---- a thrown thing hits it (oItem line 312, slot X): not stunned: hp - 1, stunned
; for 200, yVel -6; its xVel the thing's * 0.3 ----
cv_thrown:
    STX CVJ
    LDA ESTAT,X
    CMP #CV_STUN
    BEQ cvt_x
    DEC EHP,X
    JSR cv_bld1                 ; a drop of blood (oItem line 331)
    JSR sb_stun               ; slot X stunned, 200 steps
    LDA #$FA                    ; yVel -6
    JSR cv_ysetx
cvt_x:
    JSR sb_vxmt               ; slot EK's xVel to MT
    LDA #3
    LDY #10
    JSR vscale_mt
    LDX CVJ
    JSR sb_vxmp               ; slot X's xVel = MP
    LDA #$80
    STA ECXS,X
    RTS

sk_thrown:                      ; (slot X) his own (bank 3), then xVel the thing's * 0.3
    STX CVJ
    LDA #54
    JSR dm_call
    JMP cvt_x

; ---- the animation (after the step): 0.5 a step (1 attacking), its sprite's frames; the
; frame drawn (mirrored facing right) ----
cv_anim:
    STX CVJ
    LDA ECFL,X
    AND #4
    BEQ cva_h
    INC EANH,X
    JMP cva_w
cva_h:
    LDA EANL,X
    CLC
    ADC #128
    STA EANL,X
    BCC cva_w
    INC EANH,X
cva_w:
    LDY ESPR,X
    LDA EANH,X
cva_wl:
    CMP CVNF,Y
    BCC cva_f
    SBC CVNF,Y
    JMP cva_wl
cva_f:
    STA EANH,X
    CLC
    ADC CVFB,Y
    LDY EFACE,X
    BEQ cva_lf
    CLC
    ADC #17                     ; (17 frames: stbuild checks)
cva_lf:
    TAY
    LDA CVGLO,Y
    STA EN0GLO,X
    LDA #CVPW0
    STA EN0PW,X
    LDA #CVPG0
    STA EN0PG,X
    LDX CVJ
    RTS

; ==========================================================================
; Rocks, skulls and jars (slots 24-26, made by src/items.asm when they move; held ones
; placed there too). The rock flies as oItem; the skull and the jar have their own step
; (no view test) and break: the jar's contents, the skull's bones (particles).
; ECNT the GOFF entry, EAL1 the last step's collisions (bit 0 left, 1 right, 2 top: the
; destroy event's pieces read them).
; ==========================================================================
IMI        = $4E2A            ; (src/items.asm's: an entry's number)
JBXL       = $4F0C            ; (the giant spider's temporaries: never at once) the broken
JBXH       = $4F0D            ;   one's x, y, collisions, type, made among the steps
JBYL       = $4F0E
JBYH       = $4F0F
JBF        = $4F10
JBT        = $4F11
JBNEW      = $4F12
JBK        = $4F13
JBVX       = $4F14            ; (a treasure's TRMXL, TRMXH: made after) a piece's speeds
JBVY       = $4F15

it_org:                         ; slot EK's origin: A its x, Y its y
    LDX EK
    LDA ETYP,X
    SEC
    SBC #16
    TAX
    LDA ITOY,X
    TAY
    LDA ITOX,X
    RTS

; ---- oItem's step for the origin-8 things (crates, chests, keys, the bags): as the
; rock's, the view test and the hits about x, y (EXC shifted by the origin less 4 for
; them); new this step (made by the player): its own from the next ----
hv_step:
    LDX EK
    LDA ESTAT,X
    BPL hv_old
    JMP sb_es7                ; slot X's state = A less bit 7
hv_old:
    AND #$40                    ; at rest (ESTAT bit 6; not the damsel: hers is a status),
    BEQ hv_full                 ;   nothing about it changed (EANL = ENVG, speeds 0, not
    LDA ETYP,X                  ;   for sale, not held): as the last step
    CMP #ET_DAMSEL
    BEQ hv_full
    LDA EANL,X
    CMP ENVG
    BNE hv_unr
    JSR sb_vany               ; slot X moving at all? (Z)
    BNE hv_unr
    LDA EFACE,X                 ; (bit 7: for sale)
    BMI hv_unr
    INX
    CPX HOLD
    BEQ hv_unr
    RTS
hv_unr:
    LDX EK
    JSR sb_esbf               ; slot X's state's bit 6 clear
hv_full:
    LDA #1
    JSR hv_shift
    JSR it_inview
    PHP
    LDA #$FF
    JSR hv_shift
    PLP
    BCS hv_go
    RTS
hv_go:
    JSR sb_diceq
                              ; a die (oDice's step, not oItem's): out of the shop, the anger
                              ;   (bank 3)
    BNE hv_go1
    LDA #111
    JSR dm_call
    JMP hv_go2
hv_go1:
    LDX EK                      ; goods (or the damsel) for sale (oItem line 63): bank 4
    LDA EFACE,X
    BMI hv_sk
    LDA ETYP,X
    CMP #ET_DAMSEL
    BNE hv_go2
    LDA ECFL,X
    AND #32                     ; (her DF_SALE)
    BEQ hv_go2
hv_sk:
    LDA #75
    JSR dm_call
hv_go2:
    JSR it_held
    BCC hv_fly
    LDA #SH_IMHOLD
    JSR th_call
    JSR sb_diceq
                              ; a die held keeps its speeds (oDice's step): its hits too, about
                              ;   its held place
    BNE hvh_r
    BEQ hvf_nr
hvh_r:
    RTS
hv_fly:
    JSR sb_grav               ; BGRT 6, BGRF 154
    LDX EK                      ; (the damsel on spikes: myGrav 0 for a step; it_held
    LDA ETYP,X                  ;   leaves X past the slot)
    CMP #ET_DAMSEL
    BNE hvf_g
    LDA ECFL,X
    AND #64
    BEQ hvf_g
    LDA #0
    STA BGRT
    STA BGRF
hvf_g:
    JSR sb_hvs                ; (x, y before: at rest if nothing changes)
    JSR bm_body
    LDX EK
    LDA ETYP,X
    CMP #ET_DAMSEL
    BEQ hvf_nr
    LDA EXCL
    CMP HVS0
    BNE hvf_nr
    LDA EXCH
    CMP HVS1
    BNE hvf_nr
    LDA EYCL
    CMP HVS2
    BNE hvf_nr
    LDA EYCH
    CMP HVS3
    BNE hvf_nr
    JSR sb_vany               ; slot X moving at all? (Z)
    BNE hvf_nr
    LDA ESTRT,X
    CMP #$FF
    BNE hvf_nr
    JSR sb_es40               ; slot X's state's bit 6 set
    LDA ENVG
    STA EANL,X
hvf_nr:
    LDA #1
    JSR hv_shift
    JSR bomb_hits
    PHP
    LDA #$FF
    JSR hv_shift
    PLP
    RTS
HVS0       = $7F98            ; (things.asm's TBS0-3: x, y before the step; never at once)
HVS1       = $7F99
HVS2       = $7F9A
HVS3       = $7F9B
hv_shift:                       ; A 1: EXC, EYC + (the origin - 4); $FF: back
    STA MT3
    JSR it_org
    CMP #4                      ; (an origin of 4, 4, a flare's: nothing to add)
    BNE hvs_do
    CPY #4
    BEQ hvs_r
hvs_do:
    STY MT2                     ; (its y)
    JSR hvs_n                   ; x: EXC + the signed amount
    LDX #0
    CMP #$80
    BCC hvs_xp
    DEX
hvs_xp:
    CLC
    ADC EXCL
    STA EXCL
    TXA
    ADC EXCH
    STA EXCH
    LDA MT2                     ; y alike
    JSR hvs_n
    LDX #0
    CMP #$80
    BCC hvs_yp
    DEX
hvs_yp:
    CLC
    ADC EYCL
    STA EYCL
    TXA
    ADC EYCH
    STA EYCH
    RTS
hvs_n:                          ; A - 4, negated when MT3 is $FF
    SEC
    SBC #4
    BIT MT3
    BPL hvs_r
    EOR #$FF
    CLC
    ADC #1
hvs_r:
    RTS

it_held:                        ; slot EK held: carry set
    LDX EK
    INX
    CPX HOLD
    BEQ ith_y
    CLC
    RTS
ith_y:
    SEC
    RTS

rock_step:
    JSR it_inview
    BCS rk_go
    RTS
rk_go:
    JSR it_held
    BCC rk_fly
    LDA #SH_IMHOLD
    JMP th_call
rk_fly:
    JSR sb_grav               ; myGrav 0.6
    JSR bm_body
    JMP bomb_hits

; ---- the jar's and skull's step ----
jar_step:
    LDX EK                      ; new this step (made among the steps): from the next
    LDA ESTAT,X
    BPL jr_old
    JMP sb_es7                ; slot X's state = A less bit 7
jr_old:
    JSR it_held
    BCC jr_free
    LDX EK                      ; (held: no longer at rest)
    JSR sb_esbf               ; slot X's state's bit 6 clear
    LDA #SH_IMHOLD
    JMP th_call
jr_free:
    LDX EK                      ; at rest (bit 6), nothing about it changed (ENVG + RGV as
    LDA ESTAT,X                 ;   then, still): this step would end as it began
    AND #$40
    BEQ jr_go
    LDA ENVG
    CLC
    ADC RGV
    CMP EANL,X
    BNE jr_unr
    JSR sb_vany               ; slot X moving at all? (Z)
    BNE jr_unr
    RTS
jr_unr:
    JSR sb_esbf               ; slot X's state's bit 6 clear
jr_go:
    JSR sb_vany               ; (JRS: began moving; HVS0-3: its place as it began)
    STA JRS
    LDA ESTRT,X
    EOR #$FF
    ORA JRS
    STA JRS
    JSR sb_hvs                ; EXCL .. EYCH kept in HVS0-3
    LDA #0
    STA JBST
    JSR en_near                 ; (no view test: the push blocks about it found here)
    JSR en_moveto
    LDX EK                      ; yVel under 6: + 0.6
    LDA EVYH,X
    BMI jr_g
    CMP #6
    BCS jr_ng
jr_g:
    JSR jr_grav
jr_ng:
    JSR bm_flags
    LDX EK                      ; the destroy event's collisions
    LDA BFL
    BEQ jr_f1
    LDA #1
jr_f1:
    STA MT0
    LDA BFR
    BEQ jr_f2
    LDA #2
    ORA MT0
    STA MT0
jr_f2:
    LDA BFT
    BEQ jr_f3
    LDA #4
    ORA MT0
    STA MT0
jr_f3:
    LDA MT0
    STA EAL1,X
    LDA BFT                     ; a ceiling, rising: the jar faster than 3 breaks (the
    BEQ jr_w                    ;   skull always); yVel = -yVel * 0.8
    LDA EVYH,X
    BPL jr_w
    LDA ETYP,X
    CMP #ET_SKULL
    BEQ jr_tb
    LDA EVYH,X
    CMP #$FD
    BCS jr_tv
jr_tb:
    INC JBST
jr_tv:
    LDA #4
    LDY #5
    JSR jr_negscale_y
jr_w:
    LDA BFL                     ; a wall: faster than 3 (the skull 2) breaks; xVel =
    ORA BFR                     ;   -xVel * 0.5
    BEQ jr_in
    LDX EK
    LDA #3
    LDY ETYP,X
    CPY #ET_SKULL
    BNE jr_w3
    LDA #2
jr_w3:
    JSR jr_xover
    BCC jr_wh
    INC JBST
jr_wh:
    JSR sb_vxmt               ; slot EK's xVel to MT
    LDA #1
    LDY #2
    JSR vscale_mt
    JSR sb_vxneg              ; slot EK's xVel = -MP
jr_in:
    LDX EK                      ; the jar in a solid at (x, y): breaks
    LDA ETYP,X
    CMP #ET_JAR
    BNE jr_bot
    LDA #8
    LDY #8
    JSR ept_solid
    BEQ jr_bot
    INC JBST
jr_bot:
    LDA BFB                     ; the floor: faster than 3 breaks; over 1 bounces (* -0.5),
    BNE jr_b0                   ;   else 0; friction 0.3 (0 under 0.1)
    BEQ jr_side
jr_b0:
    LDX EK
    LDA EVYH,X
    BMI jr_b1
    CMP #3
    BCC jr_b1
    BNE jr_bb
    LDA EVYL,X
    BEQ jr_b1
jr_bb:
    INC JBST
jr_b1:
    LDX EK
    LDA EVYH,X
    BMI jr_b0y
    CMP #1
    BCC jr_b0y
    BNE jr_bbn
    LDA EVYL,X
    BEQ jr_b0y
jr_bbn:
    LDA #1
    LDY #2
    JSR jr_negscale_y
    JMP jr_fr
jr_b0y:
    JSR sb_vy0                ; slot X's yVel = A (both bytes), its ground looked for again
jr_fr:
    JSR sb_vxam               ; slot EK's xVel to MT
    BNE jr_f03
    LDA MT0
    CMP #26
    BCS jr_f03
    LDX EK
    JSR sb_vx0                ; slot X's xVel 0 (A 0)
    JMP jr_side
jr_f03:
    JSR sb_vxmt               ; slot EK's xVel to MT
    JSR sb_v03                ; slot X's xVel = MP
jr_side:
    LDA BFL                     ; a wall on the left: right a pixel (not both), yVel 0; on
    BEQ jr_sr                   ;   the right: left a pixel, yVel 0
    LDA BFR
    BNE jr_sy
    INC EXCL
    BNE jr_sy
    INC EXCH
    JMP jr_sy
jr_sr:
    LDA BFR
    BEQ jr_up
    LDA EXCL
    BNE jr_s1
    DEC EXCH
jr_s1:
    DEC EXCL
jr_sy:
    JSR sb_vy0                ; slot X's yVel = A (both bytes), its ground looked for again
jr_up:
    LDA EBB                     ; isCollisionBottom(0) and |yVel| under 1: up a pixel, 0
    SEC
    SBC #1
    JSR eline_h
    BEQ jr_hit
    LDX EK
    LDA EVYH,X
    BEQ jr_u1
    CMP #$FF
    BNE jr_hit
    LDA EVYL,X
    BEQ jr_hit
jr_u1:
    LDA EYCL
    BNE jr_u2
    DEC EYCH
jr_u2:
    DEC EYCL
    JSR sb_vy0                ; slot X's yVel = A (both bytes), its ground looked for again
jr_hit:
    LDX EK                      ; fast, its box (x - 3 .. x + 3) meeting an enemy: that
    JSR sb_vxf                ; enemy hit, it breaks
    BCS jr_hgo
    JSR sb_vyf                ; slot EK's yVel fast? (bh_fast)
    BCC jr_end
jr_hgo:
    JSR jr_mid                  ; (x, y)
    LDA JBXL
    SEC
    SBC #3
    STA CPLL
    LDA JBXH
    SBC #0
    STA CPLH
    LDA JBXL
    CLC
    ADC #3
    STA CPRL
    LDA JBXH
    ADC #0
    STA CPRH
    LDA JBYL
    SEC
    SBC #3
    STA CPTL
    LDA JBYH
    SBC #0
    STA CPTH
    LDA JBYL
    CLC
    ADC #3
    STA CPBL
    LDA JBYH
    ADC #0
    STA CPBH
    JSR bh_scan
    BCC jr_dm
    INC JBST
jr_dm:
    LDA EK                      ; the damsel (line 197): hit, it breaks
    JSR dm_meet
    BCC jr_end
    LDA #33
    JSR dm_call
    INC JBST
jr_end:
    LDA JBST
    BNE jr_brk
    LDA JRS                     ; began and ended still, unmoved: at rest
    BNE jr_er
    LDA EXCL
    CMP HVS0
    BNE jr_er
    LDA EXCH
    CMP HVS1
    BNE jr_er
    LDA EYCL
    CMP HVS2
    BNE jr_er
    LDA EYCH
    CMP HVS3
    BNE jr_er
    LDX EK
    JSR sb_vany               ; slot X moving at all? (Z)
    BNE jr_er
    LDA ESTRT,X
    CMP #$FF
    BNE jr_er
    JSR sb_es40               ; slot X's state's bit 6 set
    LDA ENVG
    CLC
    ADC RGV
    STA EANL,X
jr_er:
    RTS
jr_brk:
    JSR jr_mid                  ; broken: its smoke puff, its pieces, its contents, gone
    LDX EK
    LDA EAL1,X
    STA JBF
    LDA ETYP,X
    STA JBT
    LDA #1
    STA JBNEW
    JSR jar_break
    LDX EK
    JMP it_gone

jr_mid:                         ; slot EK's x, y (its EXC, EYC + the origin): JBX, JBY
    LDX EK
    LDA #4
    LDY ETYP,X
    CPY #ET_JAR
    BNE jrm_o
    LDA #8
jrm_o:
    STA MT0
    LDA EXCL
    CLC
    ADC MT0
    STA JBXL
    LDA EXCH
    ADC #0
    STA JBXH
    LDA EYCL
    CLC
    ADC MT0
    STA JBYL
    LDA EYCH
    ADC #0
    STA JBYH
    RTS

jr_xover:                       ; |xVel| of slot EK over A (whole): carry set
    STA MT2
    JSR sb_vxam               ; slot EK's xVel to MT
    CMP MT2
    BCC jrx_no
    BNE jrx_y
    LDA MT0
    BEQ jrx_no
jrx_y:
    SEC
    RTS
jrx_no:
    CLC
    RTS

jr_negscale_y:                  ; yVel = -yVel * A / Y (a new run)
    STA MT2
    STY MT3
    LDX EK
    JSR sb_vymt               ; slot X's yVel to MT
    LDA MT2
    LDY MT3
    JSR sb_vyneg              ; yVel = -(MT scaled: vscale_mt)
    JSR sb_vyst2              ; slot X's yVel's high byte; its ground looked for again
    RTS

jr_grav:                        ; yVel + 0.6: exact tenths (en_grav) if a sum of tenths
    JSR sb_vyam               ; slot X's yVel to MT
    LDA MT0
    CMP #101
    BEQ jrg_t
    LDX #9
jrg_l:
    CMP TENFR,X
    BEQ jrg_t
    DEX
    BPL jrg_l
    JSR jrg_a
    TAY
    LDA EVYL,X
    CLC
    ADC JRGF,Y
    JSR sb_vadd               ; slot X's yVel's carry; its ground not looked for
    RTS
jrg_t:
    JSR jrg_a
    TAY
    LDA JRGT,Y
    JMP en_grav
jrg_a:                          ; 0; 1 thrown with the mitt (0.1 while it flies); X the slot
    LDX EK
    LDA ESTAT,X
    AND #$20
    BEQ jrg_0
    LDA #1
jrg_0:
    RTS
JRGF:
    .byte 154,26
JRGT:
    .byte 6,1

; ---- the whip's box (CPL .. CPB, set by en_whip) against each jar's (still or moved):
; oJar's collision with oWhip: 3 rubble pieces (xVel rand(1,3) - rand(1,3): 6 numbers),
; its contents; then its destroy event (any break's) ----
jr_whip:
    LDA NWBW                    ; (the slash cuts the free webs: bank 0's wf_cut)
    BEQ jw_nw
    LDA EWK
    AND #4
    BEQ jw_nw
    LDA #135
    JSR b0_call
jw_nw:
    JSR wb_first
    LDA EXN
    BNE jw_l
    RTS
jw_n:
    LDA PTR2                    ; (wb_next, in place)
    CLC
    ADC #6
    STA PTR2
    BCC jw_nc
    INC PTR2+1
jw_nc:
    DEC EXN
    BNE jw_l
    RTS
jw_l:
    LDY #0
    LDA (PTR2),Y
    CMP #GO_JAR
    BEQ jw_st
    CMP #GO_JAR+$80
    BEQ jw_mv
    CMP #GO_WEB                 ; a web: the machete's slash cuts it (oWeb's oSlash event)
    BNE jw_n
    LDA EWK
    AND #4
    BEQ jw_n1
    JSR wb_is
    BNE jw_n1
    JSR ex_thing_box
    JSR jw_meet
    BCC jw_n1
    JSR wb_gone
jw_n1:
    JMP jw_n
jw_st:
    JSR ex_thing_box
    JSR jw_meet
    BCC jw_n
jw_st1:
    JSR ex_tplace
    LDA #0
    STA JBF
    JSR jw_brk
    JSR ex_hide_thing
    JMP jw_n
jw_mv:
    JSR sb_itbox              ; the thing at (PTR2)'s box against slot X's type (it_box)
    JSR jw_meet
    BCC jw_n
    LDX ARI
    LDA EAL1,X
    STA JBF
    JSR sb_xyc                ; slot X's x, y to EXCL .. EYCH
    LDA EK
    PHA
    STX EK
    JSR jr_mid
    PLA
    STA EK
    JSR jw_brk
    LDX ARI
    JSR it_gone
    JMP jw_n
jw_brk:                         ; the whip's event, then the destroy event
    LDA #ET_JAR
    STA JBT
    LDA #0
    STA JBNEW
    LDA #3
    STA JBK
jwb_l:                          ; (three pieces: xVel rand(1,3) - rand(1,3), yVel 0)
    JSR jb_pvx
    LDA #0
    STA JBVY
    LDA #DZ_RUBBLE
    JSR jb_fly
    DEC JBK
    BNE jwb_l
    JSR jb_cont
    JMP jar_break
; ---- the damsel's slot (active, not slot A) whose box meets CPL .. CPB: X, carry set ----
dm_meet:
    STA EXR
    LDX #0
dmm_l:
    CPX NEN
    BCS dmm_no
    LDA ETYP,X
    CMP #ET_DAMSEL
    BNE dmm_n
    CPX EXR
    BEQ dmm_n
    LDA EACT,X
    BEQ dmm_n
    STX ARI
    LDY #ET_DAMSEL
    JSR it_box
    JSR jw_meet
    LDX ARI
    BCS dmm_r
dmm_n:
    INX
    BNE dmm_l
dmm_no:
    CLC
dmm_r:
    RTS

; ---- the whip's box (CPL .. CPB, en_whip's) meeting the damsel: bank 3's dm_whipped ----
dm_whipc:
    LDA #$FF
    JSR dm_meet
    BCC dmw_r
    LDA #24
    JMP dm_call
dmw_r:
    RTS

; ---- oParachute's collision with oItem: one moving right or down that meets it: gone
; (PARAO $FF: bank 0's eq_panim leaves the used one there). Its box: x - 7 .. x + 6,
; y - 16 .. y - 1 of the player's ----
pr_items:
    LDA PXL
    SEC
    SBC #7
    STA CPLL
    LDA PXH
    SBC #0
    STA CPLH
    LDA PXL
    CLC
    ADC #6
    STA CPRL
    LDA PXH
    ADC #0
    STA CPRH
    LDA PYL
    SEC
    SBC #16
    STA CPTL
    LDA PYH
    SBC #0
    STA CPTH
    LDA PYL
    SEC
    SBC #1
    STA CPBL
    LDA PYH
    SBC #0
    STA CPBH
    LDX #0
    STX WBC1                    ; (1: a web ball's, wf_pass: every one, carry set if met)
pri_l:
    CPX NEN
    BCS pri_e
    LDY ETYP,X
    CPY #ET_BOMB
    BCC pri_n
    CPY #ET_BALL+1
    BCS pri_n
    CPY #ET_EXPL                ; (no oItem: these, a rope moving down, treasure)
    BEQ pri_n
    CPY #ET_ROPE
    BEQ pri_n
    CPY #ET_HELP
    BEQ pri_n
    CPY #ET_BULLET
    BEQ pri_n
    CPY #ET_BOULDER
    BEQ pri_n
    CPY #ET_TRS
    BCC pri_i
    CPY #ET_TRBAR+1
    BCC pri_n
pri_i:
    LDA WBC1
    BEQ pri_i1
    LDA EACT,X
    BEQ pri_n
    BNE pri_v
pri_i1:
    INX                         ; (the held one: still)
    CPX HOLD
    BEQ pri_n1
    DEX
    LDA EVXH,X                  ; xVel > 0 or yVel > 0
    BMI pri_y
    ORA EVXL,X
    BNE pri_v
pri_y:
    LDA EVYH,X
    BMI pri_n
    ORA EVYL,X
    BEQ pri_n
pri_v:
    STX ARI
    JSR it_box
    JSR jw_meet
    LDX ARI
    BCC pri_n
    LDA WBC1
    BNE pri_r
    LDA #$FF
    STA PARAO
pri_e:
    CLC
pri_r:
    RTS
pri_n:
    INX
pri_n1:
    JMP pri_l

jw_meet:                        ; OB0 .. OB1, OC0 .. OC1 against CPL .. CPR, CPT .. CPB
    LDA CPRL                    ;   (inclusive): carry set if they meet
    CMP OB0L
    LDA CPRH
    SBC OB0H
    BCC jwm_no
    LDA OB1L
    CMP CPLL
    LDA OB1H
    SBC CPLH
    BCC jwm_no
    LDA CPBL
    CMP OC0L
    LDA CPBH
    SBC OC0H
    BCC jwm_no
    LDA OC1L
    CMP CPTL
    LDA OC1H
    SBC CPTH
    BCC jwm_no
    RTS
jwm_no:
    CLC
    RTS

it_gone:                        ; item slot X gone: its GOFF entry (ECNT, unless $FF: no
    TXA                         ;   entry, made in play) too; not held
    PHA
    LDA ECNT,X
    CMP #$FF
    BEQ itg_ne
    JSR it_goff
    LDY #0
    TYA
    STA (PTR3),Y
itg_ne:
    PLA
    TAX
    JSR sb_gone               ; slot X empty, a thing less
    INX
    CPX HOLD
    BNE itg_r
    LDA #0
    STA HOLD
itg_r:
    RTS
it_goff:                        ; GOFF entry A: PTR3
    STA MT0
    LDA #0
    STA MT1
    ASL MT0                     ; * 6 = * 4 + * 2
    ROL MT1
    LDA MT0
    STA MT2
    LDA MT1
    STA MT3
    ASL MT0
    ROL MT1
    LDA MT0
    CLC
    ADC MT2
    STA MT0
    LDA MT1
    ADC MT3
    STA MT1
    LDA MT0
    CLC
    ADC #<GOFF
    STA PTR3
    LDA MT1
    ADC #>GOFF
    STA PTR3+1
    RTS

; ---- broken (oJar's, oSkull's destroy event) at JBX, JBY with collisions JBF, type
; JBT: its smoke puff; the jar 3 pieces of rubble, the skull rand(1,2) bones (particles, at
; the speeds of the numbers drawn); the jar's
; contents: rand(1,3) a gold chunk, rand(1,6) a nugget, rand(1,12) each big gem,
; rand(1,6) a spider (x - 8, y - 8), rand(1,12) a snake ----
jar_break:
    LDA #SN_BREAK               ; (sound)
    JSR sfx_req
    LDX #0
    LDA #DZ_SMOKE
    JSR jb_one
    LDA JBT
    CMP #ET_SKULL
    BEQ jb_skull
    LDA #3
    STA JBK
jb_rub:
    JSR jb_piece
    LDA #DZ_RUBBLE
    JSR jb_fly
    DEC JBK
    BNE jb_rub
jb_cont:                        ; (the contents alone: the whip's event)
    LDA #3                      ; rand(1,3) == 1: a gold chunk
    JSR lr_rand
    BNE jb_c2
    LDA #TK_CHUNK
    JMP jb_tr
jb_c2:
    LDA #6
    JSR lr_rand
    BNE jb_c3
    LDA #TK_NUGGET
    JMP jb_tr
jb_c3:
    LDA #12
    JSR lr_rand
    BNE jb_c4
    LDA #4                      ; (a big emerald)
    JMP jb_tr
jb_c4:
    LDA #12
    JSR lr_rand
    BNE jb_c5
    LDA #3                      ; (a big sapphire)
    JMP jb_tr
jb_c5:
    LDA #12
    JSR lr_rand
    BNE jb_c6
    LDA #2                      ; (a big ruby)
    JMP jb_tr
jb_c6:
    LDA #6
    JSR lr_rand
    BNE jb_c7
    LDA #ET_SPIDER
    LDY #$F8
    JMP jb_en
jb_c7:
    LDA #12
    JSR lr_rand
    BNE jb_r
    LDY #$F8                    ; a snake: x - 8; a wall left: x; right: x - 16
    LDA JBF
    LSR A
    BCC jb_s1
    LDY #0
    BEQ jb_s2
jb_s1:
    LSR A
    BCC jb_s2
    LDY #$F0
jb_s2:
    LDA #ET_SNAKE
    JMP jb_en
jb_r:
    RTS
jb_skull:
    LDA #0                      ; for (i = 0; i < rand(1,2); i += 1): a bone each
    STA JBK
jbs_l:
    LDA #2
    JSR lr_rand
    CLC
    ADC #1
    CMP JBK
    BEQ jbs_r
    BCC jbs_r
    JSR jb_piece
    LDA #DZ_BONE
    JSR jb_fly
    INC JBK
    JMP jbs_l
jbs_r:
    RTS
jb_one:                         ; a particle of kind A at (x - X, y - X)
    STA DZSK
    STX DZT0
    LDA JBXL
    SEC
    SBC DZT0
    STA DZSXL
    LDA JBXH
    SBC #0
    STA DZSXH
    LDA JBYL
    SEC
    SBC DZT0
    STA DZSYL
    LDA JBYH
    SBC #0
    STA DZSYH
    LDA #1
    STA DZSN
    LDA #DZ_SPAWN
    JMP area2
jb_fly:                         ; a piece (kind A) at (x - 2, y - 2), its speeds JBVX, JBVY
    LDX #2
    JSR jb_one
    LDX DZNX                    ; (the one made: before the next in turn)
    DEX
    TXA
    AND #7
    TAX
    LDA JBVX
    STA DZVXH,X
    LDA JBVY
    STA DZVYH,X
    LDA #0
    STA DZVXL,X
    STA DZVYL,X
    RTS
jb_piece:                       ; a piece's numbers: JBVX a wall left: rand(1,3), right:
    LDA JBF                     ;   -rand(1,3), none: rand(1,3) - rand(1,3); JBVY
    AND #3                      ;   -rand(0,3), a ceiling: rand(0,3)
    BEQ jbp_0
    LDA #$FF
    JSR jbp_v
    JMP jbp_1
jb_pvx:                         ; JBVX = rand(1,3) - rand(1,3)
    LDA #3
    JSR lr_rand
jbp_v:
    STA JBVX
    LDA #3
    JSR lr_rand
    EOR #$FF                    ; (the first less the second; a wall: -1 less it, so
    SEC                         ;   -rand(1,3))
    ADC JBVX
    STA JBVX
    RTS
jbp_0:
    JSR jb_pvx
jbp_1:
    LDA JBF                     ; (left: the other sign)
    LSR A
    BCC jbp_2
    LDA #0
    SBC JBVX
    STA JBVX
jbp_2:
    LDA #4
    JSR lr_rand
    STA JBVY
    LDA JBF
    AND #4
    BNE jbp_r
    LDA #0
    SEC
    SBC JBVY
    STA JBVY
jbp_r:
    RTS

; ==========================================================================
; Rubble (oRubble, oRubbleSmall: particles, DZ_RUBBLE): each at the place its four numbers of
; the level's stream give, as the original's, while a particle is free (a blast's flames and
; what flies already stay). Its picture (DZAN): $00 small, $10 big; brown, + $20 grey.
; ==========================================================================
; ---- a destroyed solid's: at (x + 8, y + 8), + rand(0,8) - rand(0,8) each way: the big
; one, then two small ones; a blast's solids the big one only (8 particles, up to 25
; solids). The solid: the cell EXQ, EXR, its kind EXT (GK_PUSH: push block EXI). EXN: the
; numbers left of its 12, for the caller to step over (bank 4's ex_rub) ----
rub_solid:
    LDA #12
    STA EXN
    LDX #7                      ; (none free: at once)
rbs_f:
    LDA DZK,X
    BEQ rbs_go
    DEX
    BPL rbs_f
rbs_r:
    RTS
rbs_go:
    LDA EXT
    AND #31
    CMP #GK_PUSH
    BEQ rbs_push
    LDX #0
    CMP #GK_BRICK+1             ; brown (brick), or grey (the rest)
    BCC rbs_c
    CMP #GK_SMOOTH
    BEQ rbs_c
    LDX #$20
rbs_c:
    STX DZSK
    LDA EXQ
    LDX #0
    JSR rbs_16
    LDA EXR
    LDX #2
    JSR rbs_16
    JMP rbs_n
rbs_push:
    LDA #$20
    STA DZSK
    LDX EXI
    LDA BKXL,X
    CLC
    ADC #8
    STA DZSXL
    LDA BKXH,X
    ADC #0
    STA DZSXH
    LDA BKYL,X
    CLC
    ADC #8
    STA DZSYL
    LDA BKYH,X
    ADC #0
    STA DZSYH
rbs_n:
    LDA #9
    STA DZT1
    LDX #1
    LDA BLCOL                   ; (0: a blast's)
    BEQ rbs_1
    LDX #3
rbs_1:
    STX DZSN
    LDA #$10
    JSR rub_one
    JMP rbs_e
rbs_l:
    LDA #0
    JSR rub_one
rbs_e:
    BCS rbs_r
    LDA EXN
    SBC #3                      ; (carry clear: less 4)
    STA EXN
    DEC DZSN
    BNE rbs_l
    RTS
rbs_16:                         ; DZSX or DZSY (X 0, 2) = A * 16 + 8
    STA DZSXL,X
    LDA #0
    STA DZSXH,X
    LDY #4
rbs_16l:
    ASL DZSXL,X
    ROL DZSXH,X
    DEY
    BNE rbs_16l
    LDA DZSXL,X
    ORA #8
    STA DZSXL,X
    RTS

; ---- the boulder's: a big or a small one at DZSX, DZSY + rand(0,15) - rand(0,15); its four
; numbers drawn in any case ----
rub_big:
    LDA #$10
    BNE rbb_1
rub_small:
    LDA #0
rbb_1:
    LDX #$20
    STX DZSK
    LDX #16
    STX DZT1
    JSR rub_one
    BCC rbb_r
    LDA #4
    STA DZSN
rbb_l:
    LDA #16
    JSR lr_rand
    DEC DZSN
    BNE rbb_l
rbb_r:
    RTS

; ---- one piece, picture A + DZSK, at DZSX, DZSY + r - r (r: rand of DZT1 numbers), still:
; carry set, nothing drawn: no free particle ----
rub_one:
    LDX #7
rbo_f:
    LDY DZK,X
    BEQ rbo_got
    DEX
    BPL rbo_f
    SEC
    RTS
rbo_got:
    ORA DZSK
    STA DZAN,X
    LDA #DZ_RUBBLE
    STA DZK,X
    STA DZN                     ; (in use)
    LDA #0
    STA DZXF,X
    STA DZYF,X
    STA DZVXL,X
    STA DZVXH,X
    STA DZVYL,X
    STA DZVYH,X
    STX DZI
    JSR rub_rr
    LDX DZI
    CLC
    ADC DZSXL
    STA DZXL,X
    TYA
    ADC DZSXH
    STA DZXH,X
    JSR rub_rr
    LDX DZI
    CLC
    ADC DZSYL
    STA DZYL,X
    TYA
    ADC DZSYH
    STA DZYH,X
    CLC
    RTS
rub_rr:                         ; A = r - r, Y its sign
    LDA DZT1
    JSR lr_rand
    STA DZT0
    LDA DZT1
    JSR lr_rand
    STA DZU1
    LDY #0
    LDA DZT0
    SEC
    SBC DZU1
    BCS rrr_r
    DEY
rrr_r:
    RTS

jb_tr:                          ; a treasure of kind A at (x, y), still
    STA TRMK
    LDA JBXL
    STA TRMXL
    LDA JBXH
    STA TRMXH
    LDA JBYL
    STA TRMYL
    LDA JBYH
    STA TRMYH
    LDA #0
    STA TRMVX
    STA TRMVY
    LDA #SH_TRMAKE
    JSR th_call
    BCS jbt_r
    LDA JBNEW                   ; (made among the steps: its own from the next)
    BEQ jbt_r
    LDA #$80
    STA ESTAT,X
jbt_r:
    RTS

jb_en:                          ; an enemy of type A at (x + Y, y - 8): its stream the
    STA MT2                     ;   level stream's state now; not active till the next
    STY MT3                     ;   step's activation (made among the steps)
    JSR en_new
    BCS jbe_r
    LDA MT2
    STA ETYP,X
    LDA JBXL
    ADC MT3
    STA EXL,X
    LDA JBXH
    ADC #$FF
    STA EXH,X
    LDA MT3
    BNE jbe_y
jbe_x0:
    LDA JBXH                    ; (+ 0: no borrow)
    STA EXH,X
jbe_y:
    LDA JBYL
    SEC
    SBC #8
    STA EYL,X
    LDA JBYH
    SBC #0
    STA EYH,X
    LDA LRNL
    STA ERNL,X
    LDA LRNH
    STA ERNH,X
    LDA #1
    STA EHP,X
    LDA #$FF
    STA ESTRT,X
    LDY #0                      ; its look: the level's snake's or hanging spider's
    LDA MT2
    CMP #ET_SNAKE
    BNE jbe_sp
    LDA #$80                    ; a snake: xVel 2.5, facing right
    STA EVXL,X
    LDA #2
    STA EVXH,X
    LDA #1
    STA EFACE,X
    LDY #1
    BNE jbe_look
jbe_sp:
    STA NSPID
jbe_look:
    LDA JSGLO,Y
    STA EN0GLO,X
    LDA JSPW,Y
    STA EN0PW,X
    LDA #JSPG0
    STA EN0PG,X
jbe_r:
    RTS

; ==========================================================================
; Webs (oWeb, on the grid: a GOFF thing GO_WEB with no offset; the logic map's bit 64
; under it). Its life (12) is its entry's spare byte: the jumps out of it so far.
; ==========================================================================
WBR        = $4FB4            ; (wb_coll's)
WBC0       = $4FB5
WBC1       = $4FB6
WBR0       = $4FB7
WBR1       = $4FB8
NWEB       = $4FBF            ; the webs the level was made with (none: no web pass)

wb_first:                       ; PTR2 = the things (GOFF), EXN their count: Z set if none
    LDA #<GOFF
    STA PTR2
    LDA #>GOFF
    STA PTR2+1
    LDA GNOFF
    STA EXN
    RTS
wb_next:                        ; the next thing: Z set past the last
    LDA PTR2
    CLC
    ADC #6
    STA PTR2
    BCC wbn_c
    INC PTR2+1
wbn_c:
    DEC EXN
    RTS
wb_is:                          ; (PTR2) a web on the grid: Z set
    LDY #0
    LDA (PTR2),Y
    CMP #GO_WEB
    BNE wbs_r
    LDY #4
    LDA (PTR2),Y
    INY
    ORA (PTR2),Y
    AND #15
wbs_r:
    RTS
wb_clear:                       ; the web at (CFX, CFY) gone: its bit
    LDX CFY
    JSR sb_lmr                ; PTR3 = the map's row X
    LDY CFX
    LDA (PTR3),Y
    AND #$BF
    STA (PTR3),Y
    RTS

; ---- characterStepEvent line 294: the jump pressed with (x, y) in a web: the web's life
; - 1 (gone at 1), yAcc + initialJumpAcc * 2, yVel - 3, xAcc + xVel / 2, jumping ----
pl_webjump:
    LDA #0
    LDY #0
    JSR pt_set
    LDA #64
    STA CMASK
    JSR cell_at
    BNE pwj_in
    LDA PINW                    ; a free one (bank 0's wf_jump)
    BNE pwj_fw
    CLC
    RTS
pwj_fw:
    LDA #141
    JSR b0_call
    JMP pwj_go
pwj_in:
    JSR wb_first                ; its entry: the web at (CCOL, CROW)
    BEQ pwj_go
pwj_l:
    JSR wb_is
    BNE pwj_n
    LDY #2
    LDA (PTR2),Y
    CMP CCOL
    BNE pwj_n
    INY
    LDA (PTR2),Y
    CMP CROW
    BNE pwj_n
    LDY #1                      ; one jump more; 11 (life 1): gone
    LDA (PTR2),Y
    CLC
    ADC #1
    STA (PTR2),Y
    CMP #11
    BCC pwj_go
    JSR wb_gone
    JMP pwj_go
pwj_n:
    JSR wb_next
    BNE pwj_l
pwj_go:
    LDA #$80                    ; (a rise from -7, though the web's friction makes it -1.4
    STA RISEV                   ;   before the move: move_y)
    LDA YAH                     ; yAcc += initialJumpAcc * 2 (-4)
    SEC
    SBC #4
    STA YAH
    LDA YVH                     ; yVel -= 3
    SEC
    SBC #3
    STA YVH
    LDA XVH                     ; xAcc += xVel / 2
    CMP #$80
    ROR A
    STA MT1
    LDA XVL
    ROR A
    CLC
    ADC XAL
    STA XAL
    LDA MT1
    ADC XAH
    STA XAH
    LDA #1                      ; grav = gravNorm; jumping
    STA GRAVF
    LDA #ST_JUMP
    STA PST
    LDA #0
    STA JBREL
    STA JTIME
    SEC
    RTS

wb_gone:                        ; the web (PTR2) gone: the thing, its overlay, its bit,
    JSR sb_cfxy               ; its cell drawn again
wbg_o:
    DEX
    CPX #$FF
    BEQ wbg_fix
    LDA OVX,X
    CMP CFX
    BNE wbg_o
    LDA OVY,X
    CMP CFY
    BNE wbg_o
    LDA OVL,X
    CMP #WEBLY
    BNE wbg_o
    LDA #$FF
    STA OVY,X
wbg_fix:
    JSR wb_clear
    JMP cell_fix

; ---- the webs' collision events: an enemy (not a spider), treasure or an item (not a rope;
; not one held) whose box meets a web: stopped. (Not the explosion, "HELP!", a bullet, the
; boulder) ----
wb_coll:
    LDA NWEB
    ORA NWBW
    BNE wbc_go
    RTS
wbc_go:
    LDX #$FF
wbc_nx:
    INX
    CPX NEN
    BCC wbc_one
    RTS
wbc_one:
    LDA EACT,X
    BEQ wbc_nx
    JSR rp_flags                ; no web in its rows (a free one: anywhere)
    AND #1
    ORA NWBW
    BEQ wbc_nx
    LDY ETYP,X
    BEQ wbc_nx
    STX WBR
    CPY #ET_BOMB
    BCS wbc_th
    CPY #ET_SPIDER
    BEQ wbc_nx
    CPY #ET_GSP
    BEQ wbc_nx
    LDA EBOXB,Y                 ; an enemy's box
    CLC
    ADC ESPR,X
    TAY
    JSR exe_bx
    JMP wbc_t
wbc_n1:
    JMP wbc_n
wbc_th:
    CPY #ET_ROPE
    BEQ wbc_n1
    CPY #ET_EXPL
    BEQ wbc_n1
    CPY #ET_OTHER
    BEQ wbc_n1
    CPY #ET_HELP
    BEQ wbc_n1
    CPY #ET_BULLET
    BEQ wbc_n1
    CPY #ET_BOULDER
    BEQ wbc_n1
    CPY #ET_TRS                 ; (a thing lying still: nothing to stop)
    BCC wbc_th1
    JSR sb_vany               ; slot X moving at all? (Z)
    BEQ wbc_n
wbc_th1:
    INX                         ; (not the one held)
    CPX HOLD
    BEQ wbc_n
    DEX
    JSR it_box                  ; a thing's
wbc_t:
    JSR wb_box
    BEQ wbc_n
    LDX WBR                     ; stopped
    JSR sb_vx0                ; slot X's xVel 0 (A 0)
    LDY ETYP,X
    CPY #ET_TRS
    BCS wbc_it
    STA ECXS,X
    JSR cv_ysetx
    LDX WBR                     ; (the shopkeeper, alive: he attacks)
    LDA ETYP,X
    CMP #ET_SHOP
    BNE wbc_n
    LDA EHP,X
    BEQ wbc_n
    BMI wbc_n
    LDA #2
    STA ESTAT,X
    BNE wbc_n
wbc_it:                         ; (treasure, items: 8.8 only; ECFL is the damsel's own)
    JSR sb_vyst               ; slot X's yVel = A (both bytes), its ground looked for again
wbc_n:
    LDX WBR
    JMP wbc_nx

rp_flags:                       ; slot X's rows (y / 16 - 1 .. + 2): their pairs' WRP
    LDA EYH,X                   ;   bits (above the level: all); X kept, Y lost
    BMI rpf_all
    EOR EYL,X                   ; (y / 16: cell_of's way)
    AND #$0F
    EOR EYL,X
    ASL A
    ADC #$80
    ROL A
    ASL A
    ADC #$80
    ROL A
    SEC
    SBC #1
    BCS rpf_1
    LDA #0
rpf_1:
    LSR A
    TAY
    LDA WRP,Y
    ORA WRP+1,Y
    ORA WRP+2,Y
    RTS
rpf_all:
    LDA #$FF
    RTS

wb_box:                         ; a web's bit in a cell the box OB .. OC meets: Z clear
    LDA OB0L                   ; (WBC0 = OB0 >> 4: cell_of, in place)
    EOR OB0H
    AND #$F0
    EOR OB0H
    ASL A
    ADC #$80
    ROL A
    ASL A
    ADC #$80
    ROL A
    STA WBC0
    LDA OB1L                   ; (WBC1 = OB1 >> 4: cell_of, in place)
    EOR OB1H
    AND #$F0
    EOR OB1H
    ASL A
    ADC #$80
    ROL A
    ASL A
    ADC #$80
    ROL A
    STA WBC1
    LDA OC0L                   ; (WBR0 = OC0 >> 4: cell_of, in place)
    EOR OC0H
    AND #$F0
    EOR OC0H
    ASL A
    ADC #$80
    ROL A
    ASL A
    ADC #$80
    ROL A
    STA WBR0
    LDA OC1L                   ; (WBR1 = OC1 >> 4: cell_of, in place)
    EOR OC1H
    AND #$F0
    EOR OC1H
    ASL A
    ADC #$80
    ROL A
    ASL A
    ADC #$80
    ROL A
    STA WBR1
wbb_r:
    LDX WBR0
    CPX #LH
    BCS wbb_no
    LDA LMROWLO,X             ; PTR3 = the map's row X
    STA PTR3
    LDA LMROWHI,X
    STA PTR3+1
    LDY WBC0
wbb_c:
    CPY #LW
    BCS wbb_nr
    LDA (PTR3),Y
    AND #64
    BNE wbb_r1
    CPY WBC1
    BCS wbb_nr
    INY
    BCC wbb_c
wbb_nr:
    LDA WBR0
    CMP WBR1
    BCS wbb_no
    INC WBR0
    BCC wbb_r
wbb_no:
    LDA NWBW                    ; a free one (bank 0's wf_stop: carry)
    BEQ wbb_r1
    LDA #144
    JSR b0_call
    LDA #0
    ROL A
wbb_r1:
    RTS

; ---- the web balls' step and their collisions with the items, each in turn (bank 0's
; wf_first, wf_cont: carry set, one to look at in CPL .. CPB; then set if it met one) ----
wf_pass:
    LDA #129
wfp_l:
    JSR b0_call
    BCC wfp_r
    LDA #1                      ; the slots (pr_items' loop, the held one too)
    STA WBC1
    LDX #0
    JSR pri_l
    BCS wfp_m
    JSR wb_first                ; the level's things still in its list
    LDA EXN
    BEQ wfp_n
wfp_t:
    LDY #0
    LDA (PTR2),Y
    BMI wfp_tn
    TAY
    LDA TITEM,Y
    AND #3
    BEQ wfp_tn
    JSR ex_thing_box
    JSR jw_meet
    BCS wfp_m
wfp_tn:
    JSR wb_next
    BNE wfp_t
wfp_n:
    CLC
wfp_m:
    LDA #132
    BNE wfp_l
wfp_r:
    RTS

; ==========================================================================
; Spikes (oSpikes: the logic map's bit 16; bit 32 bloodied, sSpikesBlood). Their box:
; the cell's x .. x + 15 by y + 3 .. y + 15 (y + 4 bloodied).
; ==========================================================================
SPXL       = $4E81            ; a point tested (spk_at)
SPXH       = $4E82
SPYL       = $4E83
SPYH       = $4E84
SPHR       = $4E85            ; the cell found: row, column
SPHC       = $4E86
SPR0       = $4E87            ; pl_spikes' rows and columns
SPR1       = $4E88
SPC0       = $4E89
SPC1       = $4E8A
SPRR       = $4E8B
SPHIT      = $4E8C

spk_at:                         ; (SPX, SPY) in a spike's box: carry set, SPHR/SPHC
    LDA SPXL                    ;   the cell, PTR3 its row
    STA MT0
    LDA SPXH
    STA MT1
    JSR cell_of
    STA SPHC
    LDA SPYL
    STA MT0
    LDA SPYH
    STA MT1
    JSR cell_of
    STA SPHR
    TAX
    CPX #LH
    BCS ska_no
    JSR sb_lmr                ; PTR3 = the map's row X
    LDY SPHC
    CPY #LW
    BCS ska_no
    LDA (PTR3),Y
    AND #16
    BEQ ska_no
    JSR spk_top                 ; y within the cell from the box's top
    LDA SPYL
    AND #15
    CMP MT2
    RTS
ska_no:
    CLC
    RTS

spk_top:                        ; MT2 = the box's top in the cell (PTR3),Y: 3, or 4
    LDA (PTR3),Y                ;   bloodied
    AND #32
    BEQ skt_3
    LDA #4
    STA MT2
    RTS
skt_3:
    LDA #3
    STA MT2
    RTS

spk_blood:                      ; the cell found bloodied (sSpikesBlood: bank 0's sb_add)
    LDA #123
    JMP b0_call

; ---- oPlayer1 lines 1955-1985 (in the hazards' block): colSpikes, the box x - 4 ..
; x + 4 by y - 4 .. y + 8 meeting a spike's. Dead on them, nothing solid at (x, y + 9):
; y + 0.05 a step (SPKF). Falling (yVel > 0) with fallTimer over 4, or stunned: alive,
; life - 99 and still; the spikes bloodied (the first met: the original takes
; instance_place with the sprite's box) ----
pl_spikes:
    LDA PYL                     ; rows (y - 4) >> 4 .. (y + 8) >> 4: y's, by where y is in
    STA MT0                     ;   it
    LDA PYH
    STA MT1
    JSR cell_of
    STA SPR0
    STA SPR1
    LDA PYL
    AND #15
    CMP #8
    BCC psk_y
    INC SPR1
psk_y:
    CMP #4
    BCS psk_y1
    DEC SPR0
psk_y1:
    LDA PXL                     ; columns (x - 4) >> 4 .. (x + 4) >> 4
    STA MT0
    LDA PXH
    STA MT1
    JSR cell_of
    STA SPC0
    STA SPC1
    LDA PXL
    AND #15
    CMP #12
    BCC psk_x
    INC SPC1
psk_x:
    CMP #4
    BCS psk_x1
    DEC SPC0
psk_x1:
    LDA #0
    STA SPHIT
    LDA SPR0
    STA SPRR
psk_r:
    LDX SPRR
    CPX #LH
    BCS psk_end
    LDA LMROWLO,X             ; PTR3 = the map's row X
    STA PTR3
    LDA LMROWHI,X
    STA PTR3+1
    LDY SPC0
psk_c:
    CPY #LW
    BCS psk_nr
    LDA (PTR3),Y
    AND #16
    BEQ psk_nc
    CPX SPR1                    ; the lowest row: its box's top <= y + 8
    BNE psk_hit
    JSR spk_top
    LDA PYL
    CLC
    ADC #8
    AND #15
    CMP MT2
    BCC psk_nc
psk_hit:
    LDA SPHIT
    BNE psk_nc
    INC SPHIT
    STX SPHR
    STY SPHC
psk_nc:
    CPY SPC1
    BCS psk_nr
    INY
    BCC psk_c
psk_nr:
    LDA SPRR
    CMP SPR1
    BCS psk_end
    INC SPRR
    BCC psk_r
psk_end:
    LDA SPHIT
    BEQ psk_r0
    LDA DEAD                    ; dead on them, in the air: y + 0.05
    BEQ psk_fall
    LDA #0
    LDY #9
    JSR pt_solid
    BNE psk_fall
    LDA SPKF
    CLC
    ADC #13
    STA SPKF
    BCC psk_fall
    INC PYL
    BNE psk_fall
    INC PYH
psk_fall:
    LDA YVH                     ; yVel > 0
    BMI psk_r0
    ORA YVL
    BEQ psk_r0
    LDA FALLT                   ; fallTimer > 4, or stunned
    CMP #5
    BCS psk_kill
    LDA STUNNED
    BEQ psk_r0
psk_kill:
    LDA DEAD
    BNE psk_bl
    LDY #SX_SPIKES
    JSR st_inc
    LDA PLIFE                   ; life - 99, still
    SEC
    SBC #99
    STA PLIFE
    LDA #0
    STA XVL
    STA XVH
    STA YVL
    STA YVH
    LDA #$FF
    STA PSTRT
psk_bl:
    JMP spk_blood
psk_r0:
    RTS

; ---- line 2083 (dead or stunned): dead, yVel not 0, (x, y) in spikes: rand(1,8) for
; its blood (the level stream's number; no blood drawn) ----
pl_spkdead:
    LDA DEAD
    BEQ psd_r
    LDA YVL
    ORA YVH
    BEQ psd_r
    LDA PXL
    STA SPXL
    LDA PXH
    STA SPXH
    LDA PYL
    STA SPYL
    LDA PYH
    STA SPYH
    JSR spk_at
    BCC psd_r
    LDA #8
    JSR lr_rand
    CMP #0
    BNE psd_r
    LDA #1                      ; rand(1,8) == 1: a drop of blood
    JMP pl_bleedn
psd_r:
    RTS

; ---- oEnemy line 171 (the snake's and the spider's step first): (x + 8, y + 16) in
; spikes and yVel > 2: hp 0, xVel 0, yVel 0.2 (it dies at the step's hp test); the
; spikes bloodied (the cell of that point: the original's instance_place at y + 14) ----
en_spikes:
    LDX EK
    LDA EVYH,X                  ; yVel > 2
    BMI ens_rr
    CMP #2
    BCC ens_rr
    BNE ens_go
    LDA EVYL,X
    BNE ens_go
ens_rr:
    RTS
ens_go:
    LDA EXCL
    CLC
    ADC #8
    STA SPXL
    LDA EXCH
    ADC #0
    STA SPXH
    LDA EYCL
    CLC
    ADC #16
    STA SPYL
    LDA EYCH
    ADC #0
    STA SPYH
    JSR spk_at
    BCC ens_r
    JSR spk_blood
    LDX EK
    LDA EHP,X                   ; (hp > 0: countsAsKill false)
    BMI ens_k
    BEQ ens_k
    LDA #1
    STA EN0T,X
ens_k:
    LDA #0
    STA EHP,X
    STA EVXL,X
    STA EVXH,X
    STA EVYH,X
    LDA #51                     ; 0.2
    STA EVYL,X
    LDA #$FF
    STA ESTRT,X
    LDA ETYP,X                  ; a caveman (a shopkeeper): status 99, myGrav 0
    CMP #ET_CAVE
    BEQ ens_cv
    CMP #ET_SHOP
    BNE ens_r
ens_cv:
    LDA #99
    STA ESTAT,X
    LDA #64                     ; (yVel 0.2: 64/320)
    STA ECYL,X
    LDA #0
    STA ECYH,X
    LDA ECFL,X
    AND #$DF
    ORA #16+64
    STA ECFL,X
    LDA #0
    STA ECXS,X
ens_r:
    RTS

; the item's view test (oItem: x within the view -16 .. +336, y -16 .. +256): with
; the slot's x - 4, y - 4, x - (VX - 19) in 0 .. 350 and y - (OVY - 19) in 0 .. 270
it_inview:
    LDA EXCL
    SEC
    SBC IVXL
    STA ET0
    LDA EXCH
    SBC IVXH
    BMI iiv_no
    BEQ iiv_y
    CMP #1
    BNE iiv_no
    LDA ET0
    CMP #$5F
    BCS iiv_no
iiv_y:
    LDA EYCL
    SEC
    SBC IVYL
    STA ET0
    LDA EYCH
    SBC IVYH
    BMI iiv_no
    BEQ iiv_yes
    CMP #1
    BNE iiv_no
    LDA ET0
    CMP #$0F
    BCS iiv_no
iiv_yes:
    JSR en_nearv
    SEC
    RTS
iiv_no:
    CLC
    RTS

bomb_alarms:                    ; slot X's alarms 0, 1, 2 in order
    LDA EAL0,X
    BEQ ba_1
    DEC EAL0,X
    BNE ba_1
    LDA #1                      ; [0]: the fast fuse; [1] 40
    STA ESPR,X
    LDA #40
    STA EAL1,X
ba_1:
    LDA EAL1,X
    BEQ ba_2
    DEC EAL1,X
    BNE ba_2
    BEQ bomb_blow               ; [1]: the explosion; the bomb goes
ba_2:
    LDA ECNT,X
    BEQ ba_r
    DEC ECNT,X
    BNE ba_r
    LDA ESTAT,X                 ; [2]: no longer safe
    AND #$FE
    STA ESTAT,X
ba_r:
    RTS

bomb_anim:                      ; slot X (kept): sBombArmed at 0.2, then 1 (its 2 frames)
    LDA EFACE,X                 ; (stuck to something: with it)
    BEQ bn_0
    JSR bm_stick
bn_0:
    LDA ESPR,X
    BNE bn_1
    LDA EANL,X
    CLC
    ADC #51
    STA EANL,X
    BCC bn_f
    INC EANH,X
    BCS bn_f
bn_1:
    INC EANH,X
bn_f:
    LDA EANH,X
    AND #1
    TAY
    LDA BMGLO,Y
    STA EN0GLO,X
    LDA BMPW,Y
    STA EN0PW,X
    LDA BMPG,Y
    STA EN0PG,X
    RTS

; ==========================================================================
; The explosion (oExplosion): made where a bomb's alarm 1 goes off. The slot keeps
; its sprite's corner (x - 24, y - 24); its box (sExplosion's, as the reference takes
; it) is x - 24 .. x + 23 by y - 22 .. y + 21. It lasts while its image runs at 0.8
; a step through 10 frames (13 steps), and in each step's collision phase, after the
; older instances' (oExplosion's events in order):
; - webs in it go (their cell drawn again);
; - things (oItem) in it: a jar or a skull goes; another thing is thrown (a number
;   from the level stream; the cart's things don't move yet); a bomb gets alarm 1
;   rand(4,8) and is thrown (-rand(2,4) up if above, +-rand(2,4) away);
; - enemies in it: hp - 30, thrown (a number); one not ported is gone;
; - in view: solids in it, in the order made: the overhangs above and below go, and
;   one not invincible is destroyed (its rubble's 12 numbers, a gold brick's gold
;   21 or 28 more; spikes on it go), its cell drawn again; push blocks the same.
; The player's part (line 1887) is ex_player, in the player's step.
; ==========================================================================
EXA0L      = $4E2B            ; the box: x0, x1, y0, y1 (inclusive)
EXA0H      = $4E2C
EXA1L      = $4E2D
EXA1H      = $4E2E
EYA0L      = $4E2F
EYA0H      = $4E30
EYA1L      = $4E31
EYA1H      = $4E32
EXCX0      = $4E33            ; its cells: columns, rows (inclusive)
EXCX1      = $4E34
EXCY0      = $4E35
EXCY1      = $4E36
EXT        = $4E37            ; a thing's offset in GOFF; the solids left
EXN        = $4E38
EXSL       = $4E39            ; GSOL's pointer
EXSH       = $4E3A
EXCHG      = $4E3B            ; the terrain changed
OB0L       = $4E3C            ; another box (inclusive): x0, x1, y0, y1
OB0H       = $4E3D
OB1L       = $4E3E
OB1H       = $4E3F
OC0L       = $4E40
OC0H       = $4E41
OC1L       = $4E42
OC1H       = $4E43
EXQ        = $4E44            ; a cell's column, row
EXR        = $4E45
EXI        = $4E46            ; the slot looked at

; ---- made from bomb slot X (its alarm 1): the bomb goes, the explosion is the newest
bomb_blow:
    LDA #81
    JMP area2

; ---- the animation phase: 0.8 a step; past frame 10 it's gone (slot X, kept) ----
expl_anim:
    LDA EANL,X
    CLC
    ADC #205
    STA EANL,X
    LDA EANH,X
    ADC #0
    STA EANH,X
    CMP #10
    BCC ea_r
    JSR sb_gone               ; slot X empty, a thing less
ea_r:
    RTS

; ---- drawn: its frame's three 16-line parts (AREA_XDRAW, from en_draw: slot EK) ----
ex_draw:
    LDX EK
    LDA EANH,X
    CMP #10
    BCC exd_f
    LDA #9
exd_f:
    STA EXQ                     ; frame * 3
    ASL A
    CLC
    ADC EXQ
    STA EXQ
    LDA #0
    STA EXR
exd_l:
    LDX EK
    LDA EXH,X
    LSR A
    STA SXH
    LDA EXL,X
    ROR A
    STA SXL
    LDA EXR                     ; y + 16 a part
    ASL A
    ASL A
    ASL A
    ASL A
    CLC
    ADC EYL,X
    STA SYL
    LDA EYH,X
    ADC #0
    STA SYH
    LDA EXQ
    CLC
    ADC EXR
    TAY
    LDA EXGLO,Y
    STA SGLO
    LDA EXPW,Y
    STA SPW
    LDA #EXPG0
    STA SPG
    JSR spr_emit
    INC EXR
    LDA EXR
    CMP #3
    BCC exd_l
    RTS

; ---- the collision phase's explosions (AREA_EXPL, after en_collide) ----
ex_all:
    LDA SKBUL                   ; the shopkeeper's bullets' collision events (bank 3)
    BEQ exa_0
    JSR jr_bul                  ; (the jars' and skulls' events with them first: older)
    LDA #60
    JSR dm_call
    JSR bul_hits                ; (the player's bullets' hits, queued there)
exa_0:
    LDA EXPF
    BNE exa_go
    RTS
exa_go:
    LDX #0
exa_l:
    CPX NEN
    BCC exa_one
    RTS
exa_one:
    STX EK
    LDA ETYP,X
    CMP #ET_EXPL
    BNE exa_n
    LDA EACT,X
    BEQ exa_n
    JSR ex_one
exa_n:
    LDX EK
    INX
    JMP exa_l

ex_one:
    JSR ex_one_box              ; the box (X = EK)
    LDA #0
    STA EXCHG
    LDA #30                     ; the things near it (bank 4)
    JSR area2
    LDA #83                    ;@PROF
    STA MARK                  ;@PROF
    JSR ex_webs
    LDA #84                    ;@PROF
    STA MARK                  ;@PROF
    JSR ex_damsel
    JSR ex_boulder
    LDA #85                    ;@PROF
    STA MARK                  ;@PROF
    JSR ex_items
    LDA #86                    ;@PROF
    STA MARK                  ;@PROF
    JSR ex_bombs
    JSR ex_guns                 ; (a shotgun: an item with no level entry)
    LDA #87                    ;@PROF
    STA MARK                  ;@PROF
    JSR ex_enemies
    LDA #88                    ;@PROF
    STA MARK                  ;@PROF
    LDA #72                     ; the solids in it (bank 4)
    JSR area2
    LDA #89                    ;@PROF
    STA MARK                  ;@PROF
    LDA EXCHG                   ; the terrain changed: the caches
    BEQ exo_r
    LDA #108                    ; what was in a brick now gone (bank 0's br_look)
    JSR b0_call
    INC ENVG                    ; (things at rest step again)
    LDA #$FF                    ; the enemies' cell cache
    STA NBCX
    LDX #15                     ; no block rests now
    LDA #0
exo_b:
    STA BREST,X
    DEX
    BPL exo_b
exo_r:
    RTS

; the box (OB0..OB1, OC0..OC1, inclusive) against the explosion's: carry set if they meet
ex_meet:
    LDA EXA1L                   ; ob0 <= ex1
    CMP OB0L
    LDA EXA1H
    SBC OB0H
    BMI exm_no
    LDA OB1L                    ; ex0 <= ob1
    CMP EXA0L
    LDA OB1H
    SBC EXA0H
    BMI exm_no
    LDA EYA1L
    CMP OC0L
    LDA EYA1H
    SBC OC0H
    BMI exm_no
    LDA OC1L
    CMP EYA0L
    LDA OC1H
    SBC EYA0H
    BMI exm_no
    SEC
    RTS
exm_no:
    CLC
    RTS

; a thing's place (GOFF entry at EXSL/EXSH): OB0 = x + IBX0[kind] .. (and y), A = kind
ex_thing_box:
    LDY #2                      ; x = 16 cx + dx
    LDA (PTR2),Y
    JSR ex_m16
    STA OB0L
    STX OB0H
    LDY #4
    LDA (PTR2),Y
    JSR ex_addsx
    LDY #3
    LDA (PTR2),Y
    JSR ex_m16
    STA OC0L
    STX OC0H
    LDY #5
    LDA (PTR2),Y
    JSR ex_addsy
    LDA OB0L                    ; the box from the place
    STA OB1L
    LDA OB0H
    STA OB1H
    LDA OC0L
    STA OC1L
    LDA OC0H
    STA OC1H
    LDY #0
    LDA (PTR2),Y
    TAY
    LDA IBX0,Y
    JSR ex_ob0
    LDA IBX1,Y
    JSR ex_ob1
    LDA IBY0,Y
    JSR ex_oc0
    LDA IBY1,Y
    JMP ex_oc1
ex_m16:                         ; A * 16: A low, X high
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
    RTS
ex_addsx:                       ; OB0 += A (signed)
    LDX #0
    CMP #$80
    BCC exs_p
    DEX
exs_p:
    CLC
    ADC OB0L
    STA OB0L
    TXA
    ADC OB0H
    STA OB0H
    RTS
ex_addsy:
    LDX #0
    CMP #$80
    BCC exy_p
    DEX
exy_p:
    CLC
    ADC OC0L
    STA OC0L
    TXA
    ADC OC0H
    STA OC0H
    RTS
ex_ob0:                         ; OB0 += A (signed)
    JMP ex_addsx
ex_ob1:
    LDX #0
    CMP #$80
    BCC eo1_p
    DEX
eo1_p:
    CLC
    ADC OB1L
    STA OB1L
    TXA
    ADC OB1H
    STA OB1H
    RTS
ex_oc0:
    JMP ex_addsy
ex_oc1:
    LDX #0
    CMP #$80
    BCC ec1_p
    DEX
ec1_p:
    CLC
    ADC OC1L
    STA OC1L
    TXA
    ADC OC1H
    STA OC1H
    RTS

; ---- webs in it go ----
; ---- the things near the explosion (ex_near's list; the whole list if it overflowed),
; in their order: PTR2 to each, EXN left (Z set at the end), exn_idx its number ----
exn_first:
    LDA XNN
    BPL exnf_l
    JMP wb_first
exnf_l:
    STA EXN
    LDA #0
    STA XNI
    LDA EXN
    BNE exn_ptr
    RTS
exn_next:
    LDA XNN
    BPL exnn_l
    JMP wb_next
exnn_l:
    INC XNI
    DEC EXN
    BEQ exnn_r
    JSR exn_ptr
    LDA #1
exnn_r:
    RTS
exn_ptr:
    STX XNX
    LDX XNI
    LDA XNLL,X
    STA PTR2
    LDA XNLH,X
    STA PTR2+1
    LDX XNX
    RTS
exn_idx:
    LDA XNN
    BPL exni_l
    LDA GNOFF
    SEC
    SBC EXN
    RTS
exni_l:
    STX XNX
    LDX XNI
    LDA XNLI,X
    LDX XNX
    RTS

ex_webs:
    LDA NWBW                    ; (the free ones: bank 0's wf_excut)
    BEQ exw_nw
    LDA #138
    JSR b0_call
exw_nw:
    JSR exn_first
    LDA EXN
    BEQ exw_r
exw_l:
    LDY #0
    LDA (PTR2),Y
    CMP #GO_WEB
    BNE exw_n
    LDY #4                      ; (on the grid: in a cell)
    LDA (PTR2),Y
    INY
    ORA (PTR2),Y
    AND #15
    BNE exw_n
    JSR ex_thing_box
    JSR ex_meet
    BCC exw_n
    JSR sb_cfxy               ; gone: the thing, its overlay, its cell drawn again
exw_o:
    DEX
    CPX #$FF
    BEQ exw_fix
    LDA OVX,X
    CMP CFX
    BNE exw_o
    LDA OVY,X
    CMP CFY
    BNE exw_o
    LDA OVL,X
    CMP #WEBLY
    BNE exw_o
    LDA #$FF
    STA OVY,X
exw_fix:
    JSR wb_clear
    JSR cell_fix
exw_n:
    JSR exn_next
    BNE exw_l
exw_r:
    RTS

; ---- the damsel in it (oExplosion's collision with oDamsel; its oItem event is
; ex_items'): her slot's box meeting it, bank 3's dm_blast. (Still in the level's list,
; not a slot: its number only) ----
ex_damsel:
    JSR exn_first
    LDA EXN
    BEQ exdm_r
exdm_l:
    LDY #0
    LDA (PTR2),Y
    BMI exdm_mv
    TAY
    LDA TITEM,Y
    AND #4
    BEQ exdm_n
    JSR ex_thing_box
    JSR ex_meet
    BCC exdm_n
    LDA #3
    JSR lr_rand
    JMP exdm_n
exdm_mv:
    LDY #1                      ; a moved one: her slot?
    LDA (PTR2),Y
    TAX
    LDA ETYP,X
    CMP #ET_DAMSEL
    BNE exdm_n
    STX ARI
    TAY
    JSR it_box
    JSR ex_meet
    BCC exdm_n
    LDX ARI
    LDA #27
    JSR dm_call
exdm_n:
    JSR exn_next
    BNE exdm_l
exdm_r:
    RTS

; ---- the boulder in it (oExplosion's collision with oBoulder): its rubble, rocks,
; gone (bank 0's bl_blast) ----
ex_boulder:
    LDX BLS
    BEQ exbl_r
    DEX
    LDY #ET_BOULDER
    JSR it_box
    JSR ex_meet
    BCC exbl_r
    LDX #7                      ; (its nine pieces: room made, all but the flames gone)
exbl_c:
    LDA DZK,X
    CMP #DZ_FLAME
    BEQ exbl_k
    LDA #0
    STA DZK,X
exbl_k:
    DEX
    BPL exbl_c
    LDX BLS                     ; its x, y (the slot + 16): the rubble's
    DEX
    LDA EXL,X
    CLC
    ADC #16
    JSR sb_dzx                ; the particles' x: A and slot X's; A = its y, C clear
    ADC #16
    STA DZSYL
    LDA EYH,X
    ADC #0
    STA DZSYH
    LDA #45
    JSR b0_call
    LDA #1                      ; (a solid gone: what rests on it steps again)
    STA EXCHG
exbl_r:
    RTS

; ---- things (oItem) in it: a jar or a skull goes, another is thrown (a number) ----
ex_items:
    JSR exn_first
    LDA EXN
    BNE mfb_026
    RTS
mfb_026:
exi_l:
    LDY #0
    LDA (PTR2),Y
    BNE exi_k
    JMP exi_n
exi_k:
    BPL exi_st
    BMI exi_mv
exi_st:
    TAY
    LDA TITEM,Y
    AND #3
    BNE exi_s1
    JMP exi_n
exi_s1:
    JSR ex_thing_box
    JSR ex_meet
    BCS exi_s2
    JMP exi_n
exi_s2:
    LDY #0
    LDA (PTR2),Y
    CMP #GO_JAR                 ; a jar or a skull, still: broken there
    BEQ exi_brk
    CMP #GO_SKULL
    BEQ exi_brk
    TAY                         ; an item kind (TITEM bit 3: a rock, crate, chest, bag,
    LDA TITEM,Y                 ;   pile, box, shotgun, G1's kinds): its slot made, thrown
    AND #8
    BNE exi_rock
    LDA #3                      ; (another item: its number; not yet a slot)
    JSR lr_rand
    JMP exi_n
exi_rock:
    JSR exn_idx                 ; (its entry's number)
    STA IMI
    LDA #SH_IMCVP
    JSR th_call
    BCC mfb_027
    BCS exi_n
mfb_027:
    JSR ex_throw
    JMP exi_n
exi_brk:
    PHA
    JSR ex_tplace               ; (x, y) from the entry
    PLA
    LDY #ET_JAR
    CMP #GO_JAR
    BEQ exi_b1
    LDY #ET_SKULL
exi_b1:
    JSR sb_jbt                ; the thing's jar broken (its place in Y), the thing hidden
    JMP exi_n
exi_mv:
    JSR sb_itbox              ; a moved one: its slot
    JSR ex_meet
    BCC exi_n
    LDX ARI
    LDA ETYP,X
    CMP #ET_SKULL               ; (a skull or a jar breaks; the rest are thrown)
    BEQ exi_mb
    CMP #ET_JAR
    BEQ exi_mb
    JSR ex_throw
    JMP exi_n
exi_mb:
    JSR sb_jbs
                              ; a jar or a skull: broken slot X's x, y to EXCL .. EYCH (EK is the
                              ;   blast's: kept)
    PHA
    STX EK
    JSR jr_mid
    JSR jar_break
    PLA
    STA EK
    LDX ARI
    JSR it_gone
    LDX ARI
exi_n:
    JSR exn_next
    BEQ mfb_028
    JMP exi_l
mfb_028:
exi_r:
    RTS

; ---- a bullet (oBullet, every one, his too) meeting a jar or a skull (oJar's, oSkull's
; collision with oBullet: instance_destroy, its destroy event: jar_break), still or moved,
; in the things' order; the bullet goes on ----
jr_bul:
    JSR wb_first
    LDA EXN
    BNE jbl_l
    RTS
jbl_l:
    LDY #0
    LDA (PTR2),Y
    CMP #GO_JAR
    BEQ jbl_st
    CMP #GO_SKULL
    BEQ jbl_st
    CMP #GO_JAR+$80
    BEQ jbl_mv
    CMP #GO_SKULL+$80
    BEQ jbl_mv
    BNE jbl_n
jbl_st:
    JSR ex_thing_box            ; still: its box from the entry
    JSR bul_meet
    BCC jbl_n
    JSR ex_tplace               ; (x, y) from the entry
    LDY #0
    LDA (PTR2),Y
    LDY #ET_JAR
    CMP #GO_JAR
    BEQ jbl_s1
    LDY #ET_SKULL
jbl_s1:
    JSR sb_jbt                ; the thing's jar broken (its place in Y), the thing hidden
    JMP jbl_n
jbl_mv:
    JSR sb_itbox              ; moved: its slot
    JSR bul_meet
    BCC jbl_n
    LDX ARI
    LDA ETYP,X
    JSR sb_jbs                ; slot X's x, y to EXCL .. EYCH
    PHA
    STX EK
    JSR jr_mid
    JSR jar_break
    PLA
    STA EK
    LDX ARI
    JSR it_gone
jbl_n:
    JSR wb_next
    BEQ jbl_r
    JMP jbl_l
jbl_r:
    RTS

; ---- any active bullet whose box (x + 2 .. x + 5, y + 2 .. y + 5; + 1 with a fraction:
; bank 3's skc_box) meets OB0 .. OB1, OC0 .. OC1: carry set (the box in CPL .. CPB) ----
bul_meet:
    LDX #0
blm_l:
    CPX NEN
    BCS blm_no
    LDA ETYP,X
    CMP #ET_BULLET
    BNE blm_n
    LDA EACT,X
    BEQ blm_n
    LDA EXL,X
    CLC
    ADC #2
    STA CPLL
    LDA EXH,X
    ADC #0
    STA CPLH
    LDA EANH,X
    CMP #1                      ; (carry set with an x fraction)
    LDA CPLL
    ADC #3
    STA CPRL
    LDA CPLH
    ADC #0
    STA CPRH
    LDA EYL,X
    CLC
    ADC #2
    STA CPTL
    LDA EYH,X
    ADC #0
    STA CPTH
    LDA EANL,X
    CMP #1                      ; (carry set with a y fraction)
    LDA CPTL
    ADC #3
    STA CPBL
    LDA CPTH
    ADC #0
    STA CPBH
    JSR jw_meet                 ; (X kept)
    BCS blm_r
blm_n:
    INX
    BNE blm_l
blm_no:
    CLC
blm_r:
    RTS

ex_tplace:                      ; the entry at PTR2's x, y: JBX, JBY
    LDY #2
    LDA (PTR2),Y
    JSR ex_m16
    STA JBXL
    STX JBXH
    LDY #4
    LDA (PTR2),Y
    PHA
    CLC
    ADC JBXL
    STA JBXL
    PLA
    BPL ext_px
    LDA JBXH
    ADC #$FF
    STA JBXH
    JMP ext_y
ext_px:
    LDA JBXH
    ADC #0
    STA JBXH
ext_y:
    LDY #3
    LDA (PTR2),Y
    JSR ex_m16
    STA JBYL
    STX JBYH
    LDY #5
    LDA (PTR2),Y
    PHA
    CLC
    ADC JBYL
    STA JBYL
    PLA
    BPL ext_py
    LDA JBYH
    ADC #$FF
    STA JBYH
    RTS
ext_py:
    LDA JBYH
    ADC #0
    STA JBYH
    RTS

; ---- an item slot X in the blast (oExplosion's collision with oItem, the rest): above
; the blast's middle yVel - 6, else + 6; left of it xVel - rand(4,6), else +; no longer
; held ----
ex_throw:
    STX ARI
    LDA ETYP,X                  ; its x, y (the slot's + its origin)
    SEC
    SBC #16
    TAY
    LDA ITOY,Y
    STA MT3
    LDX EK                      ; the blast's middle: its slot + 24
    LDA EYL,X
    CLC
    ADC #24
    JSR sb_mty                ; MT = A and slot X's y's high byte
    LDX ARI
    LDA EYL,X
    CLC
    ADC MT3
    STA MT2
    LDA EYH,X
    ADC #0
    CMP MT1                     ; its y < the blast's: up
    BCC ext_up
    BNE ext_dn
    LDA MT2
    CMP MT0
    BCC ext_up
ext_dn:
    LDA EVYH,X
    CLC
    ADC #6
    JMP ext_ys
ext_up:
    LDA EVYH,X
    SEC
    SBC #6
ext_ys:
    JSR sb_vyst2              ; slot X's yVel's high byte; its ground looked for again
    LDA #3                      ; rand(4,6)
    JSR lr_rand
    CLC
    ADC #4
    STA MT2
    LDX EK                      ; the blast's x > its x: xVel - n
    LDA EXL,X
    CLC
    ADC #24
    JSR sb_mtx                ; MT = A and slot X's x's high byte
    LDX ARI
    LDA ETYP,X
    SEC
    SBC #16
    TAY
    LDA ITOX,Y
    CLC
    ADC EXL,X
    TAY
    LDA EXH,X
    ADC #0
    CMP MT1
    BCC ext_l
    BNE ext_r
    CPY MT0
    BCS ext_r
ext_l:
    LDA EVXH,X
    SEC
    SBC MT2
    JMP ext_xs
ext_r:
    LDA EVXH,X
    CLC
    ADC MT2
ext_xs:
    STA EVXH,X
    INX
    CPX HOLD
    BNE ext_rt
    LDA #0
    STA HOLD
ext_rt:
    LDX ARI
    RTS

ex_hide_thing:                  ; the thing at PTR2 goes: kind 0, its sprite hidden
    LDY #0
    LDA (PTR2),Y
    TAX
    LDA #0
    STA (PTR2),Y
    LDA OB0L                    ; its table entry: x (x - ox) / 2, y - oy: the box's
    SEC                         ;   corner less the box's offset gives x, y back
    SBC IBX0,X
    STA MT0
    LDA OB0H
    SBC #0
    STA MT1
    LDA IBX0,X
    BPL ehx_p
    INC MT1
ehx_p:
    LDA MT0
    SEC
    SBC IOX,X
    STA MT0
    LDA MT1
    SBC #0
    CMP #$80
    ROR A
    STA MT1
    ROR MT0
    LDA OC0L
    SEC
    SBC IBY0,X
    STA MT2
    LDA OC0H
    SBC #0
    STA MT3
    LDA IBY0,X
    BPL ehy_p
    INC MT3
ehy_p:
    LDA MT2
    SEC
    SBC IOY,X
    STA MT2
    LDA MT3
    SBC #0
    STA MT3
    LDA #24
    JMP b0_call

; ---- bombs in it: alarm 1 rand(4,8), the fast fuse, thrown ----
ex_bombs:
    LDX #0
exb_l:
    CPX NEN
    BCC exb_one
    RTS
exb_one:
    STX EXI
    LDA ETYP,X
    CMP #ET_ARROW               ; an arrow: gone
    BNE exb_nar
    JSR ar_box
    JSR ex_meet
    BCC exb_nar0
    LDX EXI
    JSR sb_gone               ; slot X empty, a thing less
exb_nar0:
    LDX EXI
    JMP exb_n
exb_nar:
    CMP #ET_BOMB
    BEQ mfb_001
    JMP exb_n
mfb_001:
    LDA EACT,X
    BNE mfb_002
    JMP exb_n
mfb_002:
    LDA EXL,X                   ; its box: x - 3 .. x + 3 (the slot's + 1 .. + 7)
    CLC
    ADC #1
    STA OB0L
    LDA EXH,X
    ADC #0
    STA OB0H
    LDA EXL,X
    CLC
    ADC #7
    STA OB1L
    LDA EXH,X
    ADC #0
    STA OB1H
    LDA EYL,X
    CLC
    ADC #1
    STA OC0L
    LDA EYH,X
    ADC #0
    STA OC0H
    LDA EYL,X
    CLC
    ADC #7
    STA OC1L
    LDA EYH,X
    ADC #0
    STA OC1H
    JSR ex_meet
    BCS mfb_003
    JMP exb_n
mfb_003:
    LDA #5                      ; alarm[1] = rand(4,8); the fast fuse
    JSR lr_rand
    LDX EXI
    CLC
    ADC #4
    STA EAL1,X
    LDA #0                      ; (a stuck one: off what it's on)
    STA EFACE,X
    LDA #1
    STA ESPR,X
    LDA EYA0L                   ; above it (its y < the explosion's: slot y + 4 <
    CLC                         ;   EYA0 + 22): yVel = -rand(2,4)
    ADC #18
    STA MT1
    LDA EYA0H
    ADC #0
    STA MT2
    LDA EYL,X
    CMP MT1
    LDA EYH,X
    SBC MT2
    BPL exb_xs
    JSR sb_r24                ; MT0 = 2 .. 4 at random; X = EXI
    JSR sb_nmt                ; A = -MT0 (C: the borrow, for MT1)
    JSR sb_vyh0               ; slot X's yVel = A:00, its ground looked for again
exb_xs:
    JSR sb_r24                ; xVel: -rand(2,4) left of it (slot x + 4 < EXA0 + 24), else rand(2,4)
    LDA #0
    STA EVXL,X
    LDA EXA0L
    CLC
    ADC #20
    STA MT1
    LDA EXA0H
    ADC #0
    STA MT2
    LDA EXL,X
    CMP MT1
    LDA EXH,X
    SBC MT2
    BPL exb_right
    JSR sb_nmt                ; A = -MT0 (C: the borrow, for MT1)
    STA EVXH,X
    JMP exb_n
exb_right:
    LDA MT0
    STA EVXH,X
exb_n:
    LDX EXI
    INX
    JMP exb_l

; ---- shotguns in it (slots with no level entry: ex_items doesn't see them): thrown, as
; oItem's are; a rope thrown up too, until it comes down ----
ex_guns:
    LDX #0
exgn_l:
    CPX NEN
    BCC exgn_1
    RTS
exgn_1:
    LDA ETYP,X
    CMP #ET_ROPE
    BNE exgn_2
    LDA EFACE,X                 ; (2: falling)
    CMP #2
    BNE exgn_3
    BEQ exgn_n
exgn_2:                         ; an item slot with no level entry (ECNT $FF: im_make's):
    CMP #ET_ROCK                ;   24, 27-33, 37 on (not the jar and skull, 34-36)
    BCC exgn_n
    CMP #ET_SKULL
    BEQ exgn_n
    CMP #ET_JAR
    BEQ exgn_n
    CMP #ET_DAMSEL
    BCC exgn_it
    CMP #ET_GUN
    BCC exgn_n
exgn_it:
    LDA ECNT,X
    CMP #$FF
    BNE exgn_n
exgn_3:
    LDA EACT,X
    BEQ exgn_n
    STX ARI
    LDY ETYP,X
    JSR it_box
    JSR ex_meet
    BCC exgn_n0
    LDX ARI
    JSR ex_throw
exgn_n0:
    LDX ARI
exgn_n:
    INX
    JMP exgn_l

; ---- enemies in it: hp - 30, thrown (rand(4,6)); one not ported is gone ----
ex_enemies:
    LDX #0
exe_l:
    CPX NEN
    BCC exe_one
    RTS
exe_one:
    STX EXI
    LDA ETYP,X
    BNE mfb_004
    JMP exe_n
mfb_004:
    CMP #ET_OTHER
    BEQ exe_oth
    CMP #ET_BOMB
    BCC mfb_005
    JMP exe_n
mfb_005:
    LDA EACT,X
    BNE mfb_006
    JMP exe_n
mfb_006:
    LDY ETYP,X                  ; its box (as en_collide's): EBOXB + its sprite
    LDA EBOXB,Y
    CLC
    ADC ESPR,X
    TAY
    LDA EBX0,Y
    JSR exe_bx
    JMP exe_test
exe_oth:
    LDY #0                      ; not ported: a 16 x 16 box from its place
exe_bx16:
    JSR sb_obxy               ; a box of slot X's point: OB0L .. OC1H
    LDA #15
    JSR ex_ob1
    LDA #15
    JSR ex_oc1
    JMP exe_meet
exe_bx:                         ; the box from the slot: EBX0..EBX1, EBY0..EBY1 (Y; none is
                                ;   negative: stbuild.py)
    LDA EXL,X
    CLC
    ADC EBX0,Y
    STA OB0L
    LDA EXH,X
    ADC #0
    STA OB0H
    LDA EXL,X
    CLC
    ADC EBX1,Y
    STA OB1L
    LDA EXH,X
    ADC #0
    STA OB1H
    LDA EYL,X
    CLC
    ADC EBY0,Y
    STA OC0L
    LDA EYH,X
    ADC #0
    STA OC0H
    LDA EYL,X
    CLC
    ADC EBY1,Y
    STA OC1L
    LDA EYH,X
    ADC #0
    STA OC1H
    RTS
exe_test:
exe_meet:
    JSR ex_meet
    BCS exe_go
    JMP exe_n
exe_go:
    LDA #3                      ; rand(4,6)
    JSR lr_rand
    LDX EXI
    LDY ETYP,X
    CPY #ET_OTHER
    BNE exe_hit
    LDA #ET_NONE                ; not ported: gone (its sprite stays: not yet)
    STA ETYP,X
    JMP exe_n
exe_hit:
    CLC
    ADC #4
    STA MT0
    LDA EHP,X                   ; hp - 30 (at -128 it stops: the original's is a float, and
    SEC                         ;   an explosion hits every step it lasts), burning 50
    SBC #30
    BVC exe_hp
    LDA #$80
exe_hp:
    STA EHP,X
    LDA ETYP,X                  ; (a caveman, the shopkeeper: their bodies burn)
    CMP #ET_CAVE
    BEQ exe_bu
    CMP #ET_SHOP
    BNE exe_nb
exe_bu:
    LDA #50
    STA EBURN,X
exe_nb:
    LDA #0
    STA EVXL,X
    LDA #$FA                    ; yVel -6 (and in 1/320ths, a caveman's)
    JSR cv_ysetx
    LDA EXA0L                   ; the explosion's x (EXA0 + 24) < its x: rand(4,6), else -
    CLC
    ADC #24
    STA MT1
    LDA EXA0H
    ADC #0
    STA MT2
    LDA MT1
    CMP EXL,X
    LDA MT2
    SBC EXH,X
    BMI exe_pos
    JSR sb_nmt                ; A = -MT0 (C: the borrow, for MT1)
    STA EVXH,X
    JMP exe_xs
exe_pos:
    LDA MT0
    STA EVXH,X
    JMP exe_xs
exe_xs:
    LDA MT0                     ; (xVel's tenths, for the caveman's friction: +-10 rand)
    ASL A
    STA MT1
    ASL A
    ASL A
    CLC
    ADC MT1
    LDY EVXH,X
    BPL exe_xp
    EOR #$FF
    CLC
    ADC #1
exe_xp:
    STA ECXS,X
exe_n:
    LDX EXI
    INX
    JMP exe_l

ex_player:                      ; (bank 4's, only with an explosion active)
    LDA EXPF
    BEQ expl_r
    LDX #0
expl_l:
    CPX NEN
    BCS expl_r
    LDA ETYP,X
    CMP #ET_EXPL
    BNE expl_n
    LDA EACT,X
    BEQ expl_n
    LDA #84
    JMP area2
expl_n:
    INX
    BNE expl_l
expl_r:
    RTS

exl_abs:                        ; |A:MT0| to 159 (N: A's; MT1 lost)
    BPL exla_p
    STA MT1
    JSR sb_nmt                ; A = -MT0 (C: the borrow, for MT1)
    STA MT0
    LDA #0
    SBC MT1
exla_p:
    BNE exla_big
    LDA MT0
    CMP #160
    BCC exla_r
exla_big:
    LDA #159
exla_r:
    RTS

ex_one_box:                     ; slot EK's box into EXA0..EYA1
    LDX EK
    LDA EXL,X
    STA EXA0L
    CLC
    ADC #47
    STA EXA1L
    LDA EXH,X
    STA EXA0H
    ADC #0
    STA EXA1H
    LDA EYL,X
    CLC
    ADC #2
    STA EYA0L
    LDA EYH,X
    ADC #0
    STA EYA0H
    LDA EYL,X
    CLC
    ADC #45
    STA EYA1L
    LDA EYH,X
    ADC #0
    STA EYA1H
    RTS


; (from the fixed bank: only this bank calls it)
; ---- rand(1, n) == 1, from the slot's stream: carry CLEAR if s < A:Y = ceil(65536 / n)
; (the snake's 1 in 100: 656; the spider's 1 in 4: 16384) ----
en_chance:
    STA ET0
    STY ET1
    LDX EK
    LSR ERNH,X
    ROR ERNL,X
    BCC enc_c
    LDA ERNH,X
    EOR #$B4
    STA ERNH,X
enc_c:
    LDA ERNL,X
    CMP ET0
    LDA ERNH,X
    SBC ET1
    RTS

; ---- R6: runs of instructions that stood in several places. Each leaves A, X, Y and the
; flags as the run did ----
sb_pbob:                      ; the player's box (ecl_pbox) as OB0L .. OC1H
    JSR ecl_pbox
    LDA CPLL
    STA OB0L
    LDA CPLH
    STA OB0H
    LDA CPRL
    STA OB1L
    LDA CPRH
    STA OB1H
    LDA CPTL
    STA OC0L
    LDA CPTH
    STA OC0H
    LDA CPBL
    STA OC1L
    RTS
sb_obxy:                      ; a box of slot X's point: OB0L .. OC1H
    LDA EXL,X
    STA OB0L
    STA OB1L
    LDA EXH,X
    STA OB0H
    STA OB1H
    LDA EYL,X
    STA OC0L
    STA OC1L
    LDA EYH,X
    STA OC0H
    STA OC1H
    RTS
sb_xyc:                       ; slot X's x, y to EXCL .. EYCH
    LDA EXL,X
    STA EXCL
    LDA EXH,X
    STA EXCH
    LDA EYL,X
    STA EYCL
    LDA EYH,X
    STA EYCH
    RTS
sb_sqadd:                     ; TRDX/TRDY + the square of A (exl_abs), against TRDL/TRDH
    JSR exl_abs
    TAY
    LDA SQL,Y
    CLC
    ADC TRDX
    STA TRDX
    LDA SQH,Y
    ADC TRDY
    STA TRDY
    LDA TRDX
    CMP TRDL
    LDA TRDY
    SBC TRDH
    RTS
sb_vyneg:                     ; yVel = -(MT scaled: vscale_mt)
    JSR vscale_mt
    LDX EK
    LDA #0
    SEC
    SBC MP0
    STA EVYL,X
    LDA #0
    SBC MP1
    RTS
sb_vxneg:                     ; slot EK's xVel = -MP
    LDX EK
    LDA #0
    SEC
    SBC MP0
    STA EVXL,X
    LDA #0
    SBC MP1
    STA EVXH,X
    RTS
sb_vxmp:                      ; slot X's xVel = MP
    LDA MP0
    STA EVXL,X
    LDA MP1
    STA EVXH,X
    RTS
sb_vxmt:                      ; slot EK's xVel to MT
    LDX EK
    LDA EVXL,X
    STA MT0
    LDA EVXH,X
    STA MT1
    RTS
sb_vymt:                      ; slot X's yVel to MT
    LDA EVYL,X
    STA MT0
    LDA EVYH,X
    STA MT1
    RTS
sb_vany:                      ; slot X moving at all? (Z)
    LDA EVXL,X
    ORA EVXH,X
    ORA EVYL,X
    ORA EVYH,X
    RTS
sb_vyst:                      ; slot X's yVel = A (both bytes), its ground looked for again
    STA EVYL,X
sb_vyst2:                     ; its high byte only
    STA EVYH,X
    LDA #$FF
    STA ESTRT,X
    RTS
sb_vx0:                       ; slot X's xVel 0 (A 0)
    LDA #0
    STA EVXL,X
    STA EVXH,X
    RTS
sb_stunq:                     ; slot EK stunned? (Z)
    LDX EK
    LDA ESTAT,X
    CMP #CV_STUN
    RTS
sb_stun:                      ; slot X stunned, 200 steps
    LDA #CV_STUN
    STA ESTAT,X
    LDA #200
    STA ECNT,X
    RTS
sb_grav:                      ; BGRT 6, BGRF 154; thrown with the mitt (ESTAT bit 5; not an
    LDX EK                    ;   arrow, a bow): 0.1 for its first step, a die for good
    LDA ESTAT,X
    AND #$20
    BNE sbg_m
sbg_6:
    LDA #6
    STA BGRT
    LDA #154
    STA BGRF
    RTS
sbg_m:
    LDA ETYP,X
    CMP #ET_DAMSEL
    BEQ sbg_6
    CMP #ET_ARROW
    BEQ sbg_6
    CMP #ET_BOW
    BEQ sbg_6
    CMP #ET_DICE
    BEQ sbg_1
    LDA ESTAT,X
    AND #$DF
    STA ESTAT,X
sbg_1:
    LDA #1
    STA BGRT
    LDA #26
    STA BGRF
    RTS
pla_bow:                      ; (pl_arrows: X the nearest arrow) carry: picked up
    LDY HOLD                    ; line 2244: a bow held: a resting arrow (each speed under
    BEQ plb_n                   ;   1, not stuck) is his
    LDA ETYP-1,Y
    CMP #ET_BOW
    BNE plb_n
    LDA DEAD
    ORA STUNNED
    BNE plb_n
    LDA ESTAT,X
    AND #$20
    BNE plb_n
    LDA EVXH,X
    LDY EVXL,X
    JSR pla_u1
    BCC plb_n
    LDA EVYH,X
    LDY EVYL,X
    JSR pla_u1
    BCC plb_n
    INC ARROWS
    JSR sb_gone
    LDA #SN_PICKUP
    JSR sfx_req
    SEC
    RTS
plb_n:
    CLC
    RTS
pla_u1:                         ; |A:Y| under 1: carry set
    CMP #0
    BEQ plu_y
    CMP #$FF
    BNE plu_n
    CPY #1                      ; (-1 itself: no)
    RTS
plu_n:
    CLC
plu_y:
    RTS
sb_diceq:                     ; slot EK dice? (Z)
    LDX EK
    LDA ETYP,X
    CMP #ET_DICE
    RTS
sb_gone:                      ; slot X empty, a thing less
    LDA #ET_NONE
    STA ETYP,X
    DEC NITEM
    RTS
sb_xc4:                       ; MT = EXCL/EXCH + 4
    LDA EXCL
    CLC
    ADC #4
    STA MT0
    LDA EXCH
    ADC #0
    STA MT1
    RTS
sb_itbox:                     ; the thing at (PTR2)'s box against slot X's type (it_box)
    LDY #1
    LDA (PTR2),Y
    TAX
    STX ARI
    LDY ETYP,X
    JMP it_box
sb_hvs:                       ; EXCL .. EYCH kept in HVS0-3
    LDA EXCL
    STA HVS0
    LDA EXCH
    STA HVS1
    LDA EYCL
    STA HVS2
    LDA EYCH
    STA HVS3
    RTS

; ---- slot EK a bomb arrow, or the bow with one: the bomb (sBombArmed's two frames in turn)
; over the arrow's tip, 4 from its middle; in the hand the arrow's at x +- 4, y + 2 ----
ba_draw:
    LDA EN0GLO,X                ; (SX, SY set) the slot itself
    STA SGLO
    LDA EN0PW,X
    STA SPW
    LDA EN0PG,X
    STA SPG
    JSR spr_emit
    LDX EK
    LDA ETYP,X
    CMP #ET_BOW
    BEQ bad_h
    LDA EXL,X
    STA MT0
    LDA EXH,X
    STA MT1
    LDA EYL,X
    STA MT2
    LDA EYH,X
    STA MT3
    LDY ESPR,X
    LDX BATIP+1,Y             ; (y: a quarter on)
    LDA BATIP-1,Y
    JMP bad_x
bad_h:
    INX
    CPX HOLD
    BNE bad_r
    LDA PXL
    STA MT0
    LDA PXH
    STA MT1
    LDA PYL
    STA MT2
    LDA PYH
    STA MT3
    LDX #$FE
    LDY PFACE
    LDA BAHX,Y
bad_x:
    JSR bad_sum
    LSR A
    STA SXH
    LDA MT0
    ROR A
    STA SXL
    LDA MT2
    STA MT0
    LDA MT3
    STA MT1
    TXA
    JSR bad_sum
    STA SYH
    LDA MT0
    STA SYL
    LDA LSTEPL
    AND #1
    TAX
    LDA BMGLO,X
    STA SGLO
    LDA BMPW,X
    STA SPW
    LDA BMPG,X
    STA SPG
    JMP spr_emit
bad_r:
    RTS
bad_sum:                      ; MT0/MT1 + A (signed); A the high byte
    LDY #0
    CMP #$80
    BCC bad_p
    DEY
bad_p:
    CLC
    ADC MT0
    STA MT0
    TYA
    ADC MT1
    STA MT1
    RTS
BATIP:                        ; 4 cos of the eighth, 0-9
    .byte 4,3,0,$FD,$FC,$FD,0,3,4,3
BAHX:                         ; the slot's x from his, facing left, right
    .byte $F4,4

; ---- R9: more runs that stood in several places (build/harness/patch_r9.py). Each leaves A, X, Y
; and the flags as the run did ----
sb_cfxy:                      ; the thing at (PTR2) gone; CFX, CFY its cell, X the overlays' count
    LDY #0
    LDA #0
    STA (PTR2),Y
    LDY #2
    LDA (PTR2),Y
    STA CFX
    LDY #3
    LDA (PTR2),Y
    STA CFY
    LDX NOV
    RTS
sb_jbs:                       ; a jar broken by slot X: JBT, JBF, JBNEW; its place; A = EK
    STA JBT
    LDA EAL1,X
    STA JBF
    LDA #0
    STA JBNEW
    JSR sb_xyc
    LDA EK
    RTS
sb_jbt:                       ; the thing's jar broken (its place in Y), the thing hidden
    STY JBT
    LDA #0
    STA JBF
    STA JBNEW
    JSR jar_break
    JMP ex_hide_thing
sb_vyh0:                      ; slot X's yVel = A:00, its ground looked for again
    STA EVYH,X
    LDA #0
    STA EVYL,X
    LDA #$FF
    STA ESTRT,X
    RTS
sb_vy0:                       ; slot EK's yVel 0, its ground looked for again
    LDX EK
    LDA #0
    JMP sb_vyst
sb_lmr:                       ; PTR3 = the map's row X
    LDA LMROWLO,X
    STA PTR3
    LDA LMROWHI,X
    STA PTR3+1
    RTS
sb_mtx:                       ; MT = A and slot X's x's high byte
    STA MT0
    LDA EXH,X
    ADC #0
    STA MT1
    RTS
sb_mty:                       ; MT = A and slot X's y's high byte
    STA MT0
    LDA EYH,X
    ADC #0
    STA MT1
    RTS
sb_vyf:                       ; slot EK's yVel fast? (bh_fast)
    LDX EK
    LDY EVYL,X
    LDA EVYH,X
    JMP bh_fast
sb_vxf:                       ; slot X's xVel fast? (bh_fast)
    LDY EVXL,X
    LDA EVXH,X
    JMP bh_fast
sb_vxq:                       ; slot EK moving across? (Z)
    LDX EK
    LDA EVXL,X
    ORA EVXH,X
    RTS
sb_turn:                      ; slot EK turned round
    LDX EK
    LDA EFACE,X
    EOR #1
    STA EFACE,X
    RTS
sb_es7:                       ; slot X's state = A less bit 7
    AND #$7F
    STA ESTAT,X
    RTS
sb_hp0:                       ; slot EK's life 0 (A 0)
    LDX EK
    LDA #0
    STA EHP,X
    RTS
sb_vxl0:                      ; slot EK's xVel's low byte 0 (A 0)
    LDX EK
    LDA #0
    STA EVXL,X
    RTS
sb_dzb:                       ; A drops of blood
    STA DZSN
    LDA #DZ_BLOOD
    STA DZSK
    RTS
sb_shpq:                      ; slot EK the shopkeeper? (Z)
    LDX EK
    LDA ETYP,X
    CMP #ET_SHOP
    RTS
sb_nmt:                       ; A = -MT0 (C: the borrow, for MT1)
    LDA #0
    SEC
    SBC MT0
    RTS
sb_vyam:                      ; slot EK's |yVel| in MT
    LDX EK
    JSR sb_vymt
    JMP abs_mt
sb_vxam:                      ; slot EK's |xVel| in MT, A its high byte
    JSR sb_vxmt
    JSR abs_mt
    LDA MT1
    RTS
sb_vadd:                      ; slot X's yVel's carry; its ground not looked for
    STA EVYL,X
    LDA EVYH,X
    ADC #0
    STA EVYH,X
    LDA #$FE
    STA ESTRT,X
    RTS
sb_sq0:                       ; TRD = A squared (exl_abs)
    JSR exl_abs
    TAY
    LDA SQL,Y
    STA TRDX
    LDA SQH,Y
    STA TRDY
    RTS
sb_dzx:                       ; the particles' x: A and slot X's; A = its y, C clear
    STA DZSXL
    LDA EXH,X
    ADC #0
    STA DZSXH
    LDA EYL,X
    CLC
    RTS
sb_mt4:                       ; MT x 4
    ASL MT0
    ROL MT1
    ASL MT0
    ROL MT1
    RTS
sb_cnt:                       ; slot EK's count 20 .. 50
    LDA #31
    JSR en_rand
    CLC
    ADC #20
    LDX EK
    STA ECNT,X
    RTS
sb_arrow:                     ; slot X's art: A and the arrow's page
    STA EN0GLO,X
    LDA #ARPW0
    STA EN0PW,X
    LDA #ARPG0
    STA EN0PG,X
    RTS
sb_es40:                      ; slot X's state's bit 6 set
    LDA ESTAT,X
    ORA #$40
    STA ESTAT,X
    RTS
sb_esbf:                      ; slot X's state's bit 6 clear
    LDA ESTAT,X
    AND #$BF
    STA ESTAT,X
    RTS
sb_v03:                       ; slot EK's xVel x 0.3
    LDA #3
    LDY #10
    JSR vscale_mt
    LDX EK
    JMP sb_vxmp
sb_r24:                       ; MT0 = 2 .. 4 at random; X = EXI
    LDA #3
    JSR lr_rand
    LDX EXI
    CLC
    ADC #2
    STA MT0
    RTS
