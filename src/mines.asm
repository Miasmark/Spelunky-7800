; The Mines' bank (bank 1 of the CPU's half): the Mines' enemies and their logic.
; Assembled at $8000 after the fixed bank, with its symbols (tools/stbuild.py): this
; code calls the fixed bank's routines and reads its tables; the fixed bank calls in
; only through the header. The bank is in all through play (AREA_BANK, selected by
; the fixed bank), so nothing here switches banks.
    .org $8000
    JMP mn_step                 ; AREA_STEP: A = the slot's type
    JMP en_alarms               ; AREA_ALARMS
    JMP en_anim                 ; AREA_ANIM

mn_step:
    CMP #ET_SNAKE
    BNE mn_t2
    JMP snake_step
mn_t2:
    CMP #ET_BAT
    BNE mn_t3
    JMP bat_step
mn_t3:
    CMP #ET_SPHANG
    BNE mn_t4
    JMP sphang_step
mn_t4:
    CMP #ET_SPIDER
    BNE mn_none
    JMP spider_step
mn_none:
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
    LDX EK                      ; inside a solid: hp 0
    LDA #0
    STA EHP,X
snk_hp:
    LDX EK                      ; hp < 1: dead (a stomp too)
    LDA EHP,X
    BMI snk_die
    BNE snk_alive
snk_die:
    LDA #ET_NONE
    STA ETYP,X
    RTS
snk_alive:
    JSR ecol_bot                ; on the ground: yVel = 0
    BEQ snk_st
    LDX EK
    LDA #0
    STA EVYL,X
    STA EVYH,X
    LDA #$FF                    ; (a new run for en_grav)
    STA ESTRT,X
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
    LDX EK
    LDA EFACE,X
    EOR #1
    STA EFACE,X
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
    JMP snk_w3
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
    JMP snk_b2
snk_bl:
    LDA #0
    STA EFACE,X
snk_b2:
    LDA #0
    STA EVXL,X
    STA EVXH,X
    JMP snk_rnd
snk_move:
    LDX EK                      ; walk: 1 a step
    LDA #0
    STA EVXL,X
    LDA EFACE,X
    BNE snk_mr
    LDA #$FF
    STA EVXH,X
    JMP snk_rnd
snk_mr:
    LDA #1
    STA EVXH,X
snk_rnd:
    LDA #<656                   ; rand(1,100) == 1: stop for 20 .. 50 steps
    LDY #>656
    JSR en_chance
    BCS snk_after
    LDA #31                     ; rand(20,50)
    JSR en_rand
    CLC
    ADC #20
    LDX EK
    STA ECNT,X
    LDA #SN_IDLE
    STA ESTAT,X
    LDA #0
    STA EVXL,X
    STA EVXH,X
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
    LDX EK                      ; image_speed 0.2 still, 0.4 walking
    LDA EVXL,X
    ORA EVXH,X
    BEQ snk_a2
    LDA #102
    JMP snk_a3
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
    LDX EK                      ; inside a solid: hp 0
    LDA #0
    STA EHP,X
sph_hp:
    LDX EK                      ; hp < 1: dead (a stomp too)
    LDA EHP,X
    BMI sph_die
    BNE sph_alive
sph_die:
    LDA #ET_NONE
    STA ETYP,X
    RTS
sph_alive:
    LDA #0                      ; no ceiling above: drop
    LDY #$F0
    JSR ept_solid
    BEQ sph_drop
    JSR en_dist90               ; the player below, within 90 and 8 across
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
    JSR en_moveto
    LDA #2                      ; yVel += 0.2, at most 10
    JSR en_grav
    LDA #8                      ; inside a solid: dead
    LDY #8
    JSR ept_solid
    BEQ spd_hp
    LDX EK                      ; inside a solid: hp 0
    LDA #0
    STA EHP,X
spd_hp:
    LDX EK                      ; hp < 1: dead (a stomp too)
    LDA EHP,X
    BMI spd_die
    BNE spd_alive
spd_die:
    LDA #ET_NONE
    STA ETYP,X
    RTS
spd_alive:
    JSR ecol_right              ; walls: xVel 1 off the right one, -1 off the left
    BEQ spd_w1
    LDX EK
    LDA #0
    STA EVXL,X
    LDA #1
    STA EVXH,X
spd_w1:
    JSR ecol_left
    BEQ spd_w2
    LDX EK
    LDA #0
    STA EVXL,X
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
    LDA #0
    STA EVXL,X
    STA EVXH,X
    JMP spd_top
spd_s2:
    CMP #SP_BOUNCE
    BNE spd_s3
    JSR en_dist90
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
    LDA #0
    STA EVXL,X
    STA EVXH,X
    STA EVYL,X
    STA EVYH,X
    LDA #$FF                    ; (a new run for en_grav)
    STA ESTRT,X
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
    STA EVYH,X
    LDA #$FF                    ; (a new run for en_grav)
    STA ESTRT,X
spd_done:
    RTS

spd_hop8:                       ; yVel = -rand(2,5), xVel -2.5 if the player is left of
    LDA #8                      ;   x + 8, else 2.5
    JMP spd_hop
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
    STA ET0                     ; the test's x offset
    LDA #4                      ; rand(2,5)
    JSR en_rand
    CLC
    ADC #2
    EOR #$FF                    ; -n
    CLC
    ADC #1
    LDX EK
    STA EVYH,X
    LDA #0
    STA EVYL,X
    LDA #$FF                    ; (a new run for en_grav)
    STA ESTRT,X
    LDA EXCL                    ; player x < x + offset?
    CLC
    ADC ET0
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
    LDA NSPID                   ; (only spiders have alarms here)
    BNE eal_go
    RTS
eal_go:
    LDX #0
eal_l:
    CPX NEN
    BCC eal_one
    RTS
eal_one:
    STX EK
    LDA EACT,X
    BEQ eal_next
    LDA ETYP,X
    CMP #ET_SPIDER
    BNE eal_next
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
    INX
    JMP eal_l

; ---- the animation phase (after every step): a spider's flip ends after 9 frames ----
en_anim:
    LDA NSPID                   ; (only spiders animate here)
    BNE ean_go
    RTS
ean_go:
    LDX #0
ean_l:
    CPX NEN
    BCC ean_one
    RTS
ean_one:
    LDA EACT,X
    BEQ ean_next
    LDA ETYP,X
    CMP #ET_SPIDER
    BNE ean_next
    LDA ESPR,X
    BNE ean_next
    LDA EANL,X                  ; 0.4 a step
    CLC
    ADC #102
    STA EANL,X
    LDA EANH,X
    ADC #0
    STA EANH,X
    CMP #9
    BCC ean_next
    LDA #1                      ; Animation End: sSpider
    STA ESPR,X
ean_next:
    INX
    JMP ean_l

; ==========================================================================
; The bat. HANG until the player is within 90 and more than 16 below, or the
; ceiling is gone; then ATTACK: within 160 fly at the player (walls turn it
; straight up, down, left or right), beyond it go back up to a ceiling and hang.
; Its speeds are moveTo divisors (en_steps): EVXL/EVYL = N, EVXH/EVYH = sign.
; ==========================================================================
BT_HANG    = 0
BT_ATTACK  = 1
BDXL       = $1FD0            ; the player from the bat's centre: dx, dy
BDXH       = $1FD1
BDYL       = $1FD2
BDYH       = $1FD3
BAX        = $1FD4            ; |dx|, |dy| (under 160 when BFAR is 0)
BAY        = $1FD5
BSL        = $1FD6            ; dx^2 + dy^2
BSH        = $1FD7
BFAR       = $1FD8            ; 1: 160 or more away
BKL        = $1FD9            ; isqrt(4 S), and the division's work
BKH        = $1FDA
BREM       = $1FDB
BV0        = $1FDC            ; isqrt's operand (24 bits) and its work
BV1        = $1FDD
BV2        = $1FDE
BRL        = $1FDF
BRH        = $1FE0
BTL        = $1FE1
BTH        = $1FE2
BRML       = $1FE3
BRMH       = $1FE4

bat_step:
    JSR en_inview
    BCS bat_go
    RTS
bat_go:
    JSR en_moveto
    LDA #8                      ; inside a solid: dead
    LDY #8
    JSR ept_solid
    BEQ bat_hp
    LDX EK                      ; inside a solid: hp 0
    LDA #0
    STA EHP,X
bat_hp:
    LDX EK                      ; hp < 1: dead (a stomp too)
    LDA EHP,X
    BMI bat_die
    BNE bat_alive
bat_die:
    LDA #ET_NONE
    STA ETYP,X
    RTS
bat_alive:
    JSR bat_delta
    LDX EK
    LDA ESTAT,X
    BNE bat_att
    LDA #0                      ; (sBatHang: its box)
    STA ESPR,X
    LDA DEAD                    ; (a dead player wakes no bat)
    BNE bat_hdone
    LDA BFAR                    ; HANG: within 90 and the player below y + 16
    BNE bat_h2
    LDA BSH
    CMP #>8100
    BCC bat_h1
    BNE bat_h2
    LDA BSL
    CMP #<8100
    BCS bat_h2
bat_h1:
    LDA EYCL                    ; player y > y + 16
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
    BCC bat_wake                ; y + 16 < player y
bat_h2:
    LDA #8                      ; or no ceiling at (x + 8, y - 1)
    LDY #$FF
    JSR ept_solid
    BNE bat_hdone
bat_wake:
    LDX EK
    LDA #BT_ATTACK
    STA ESTAT,X
bat_hdone:
    RTS

bat_att:
    LDA DEAD                    ; the player dead: back to a ceiling, or up; the sprite
    BEQ bat_alv                 ;   stays
    LDA #8
    LDY #$FF
    JSR ept_solid
    BEQ bat_dup
    LDX EK
    LDA #BT_HANG
    STA ESTAT,X
    RTS
bat_dup:
    JMP bat_n90
bat_alv:
    LDA BFAR                    ; within 160?
    BNE bat_far
    LDA BSH
    CMP #>25600
    BCS bat_far
    JSR bat_dir                 ; the general direction's divisors
    JSR ecol_right              ; a wall to the right, the player beyond it
    BEQ bat_w1
    LDA BDXH                    ; player x > x + 8: dx > 0
    BMI bat_w1
    ORA BDXL
    BEQ bat_w1
    JSR bat_vert
bat_w1:
    JSR ecol_left               ; a wall to the left, the player beyond it
    BEQ bat_w2
    LDA BDXH                    ; dx < 0
    BPL bat_w2
    JSR bat_vert
bat_w2:
    JSR ecol_top                ; a ceiling, the player above, |px - x| > 8
    BEQ bat_w3
    LDA BDYH                    ; dy < 0
    BPL bat_w3
    JSR bat_away8
    BCC bat_w3
    JSR bat_horiz
bat_w3:
    JSR ecol_bot                ; a floor, the player below, |px - x| > 8
    BEQ bat_face
    LDA BDYH                    ; dy > 0
    BMI bat_face
    ORA BDYL
    BEQ bat_face
    JSR bat_away8
    BCC bat_face
    JSR bat_horiz
    JMP bat_face
bat_far:
    LDA #8                      ; a ceiling: hang; none: up
    LDY #$FF
    JSR ept_solid
    BEQ bat_up
    LDX EK
    LDA #BT_HANG
    STA ESTAT,X
    JMP bat_face
bat_up:
    JSR bat_n90
bat_face:
    LDX EK                      ; facing: left if the player x < x + 8 (dx < 0)
    LDA #1                      ; (sBatLeft / sBatRight: their box)
    STA ESPR,X
    LDA BDXH
    BMI bat_fl
    LDA #1
    STA EFACE,X
    RTS
bat_fl:
    LDA #0
    STA EFACE,X
    RTS

bat_vert:                       ; dir 90 if the player is above y + 8 (dy < 0), else 270
    LDA BDYH
    BMI bat_n90
    LDX EK                      ; 270: down 1
    LDA #0
    STA EVXL,X
    STA EVXH,X
    STA EVYH,X
    LDA #1
    STA EVYL,X
    RTS
bat_n90:
    LDX EK                      ; 90: up 1
    LDA #0
    STA EVXL,X
    STA EVXH,X
    LDA #1
    STA EVYL,X
    LDA #$FF
    STA EVYH,X
    RTS
bat_horiz:                      ; dir 180 if the player x < x + 8 (dx < 0), else 0
    LDX EK
    LDA #0
    STA EVYL,X
    STA EVYH,X
    LDA #1
    STA EVXL,X
    LDA BDXH
    BMI bat_hl
    LDA #0
    STA EVXH,X
    RTS
bat_hl:
    LDA #$FF
    STA EVXH,X
    RTS

bat_away8:                      ; carry set if |player x - x| > 8 (dx + 8 from the centre)
    LDA BDXL
    CLC
    ADC #8
    STA MT0
    LDA BDXH
    ADC #0
    STA MT1
    JSR abs_mt
    LDA MT1
    BNE ba8_yes
    LDA MT0
    CMP #9                      ; 9 or more
    RTS
ba8_yes:
    SEC
    RTS

; ---- dx, dy from the bat's centre (x + 8, y + 8) to the player; |dx|, |dy|; S ----
bat_delta:
    LDA EXCL
    CLC
    ADC #8
    STA MT0
    LDA EXCH
    ADC #0
    STA MT1
    LDA PXL
    SEC
    SBC MT0
    STA BDXL
    LDA PXH
    SBC MT1
    STA BDXH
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
    STA BDYL
    LDA PYH
    SBC MT1
    STA BDYH
    LDA #1
    STA BFAR
    LDA BDXL                    ; |dx|
    STA MT0
    LDA BDXH
    STA MT1
    JSR abs_mt
    LDA MT1
    BNE bd_done
    LDA MT0
    CMP #160
    BCS bd_done
    STA BAX
    LDA BDYL                    ; |dy|
    STA MT0
    LDA BDYH
    STA MT1
    JSR abs_mt
    LDA MT1
    BNE bd_done
    LDA MT0
    CMP #160
    BCS bd_done
    STA BAY
    LDX BAX                     ; S = dx^2 + dy^2
    LDY BAY
    LDA SQL,X
    CLC
    ADC SQL,Y
    STA BSL
    LDA SQH,X
    ADC SQH,Y
    STA BSH
    LDA #0
    STA BFAR
bd_done:
    RTS

; ---- the divisors from dx, dy: N = (floor(K / |d|) + 1) >> 1, K = isqrt(4 S) ----
bat_dir:
    LDA BSL                     ; on the player's point: point_direction is 0, so xVel 1
    ORA BSH
    BNE bdq_go
    LDX EK
    LDA #1
    STA EVXL,X
    LDA #0
    STA EVXH,X
    STA EVYL,X
    STA EVYH,X
    RTS
bdq_go:
    LDA BSL                     ; V = 4 S << 6 = S << 8: the top pair at bits 23, 22
    STA BV1                     ;   (4 S < 2^18)
    LDA BSH
    STA BV2
    LDA #0
    STA BV0
    STA BRL
    STA BRH
    STA BRML
    STA BRMH
    LDX #9
bdq_l:
    ASL BV0                     ; REM = REM << 2 | V's top pair
    ROL BV1
    ROL BV2
    ROL BRML
    ROL BRMH
    ASL BV0
    ROL BV1
    ROL BV2
    ROL BRML
    ROL BRMH
    LDA BRL                     ; T = R << 2 | 1
    ASL A
    STA BTL
    LDA BRH
    ROL A
    STA BTH
    ASL BTL
    ROL BTH
    LDA BTL
    ORA #1
    STA BTL
    ASL BRL                     ; R <<= 1
    ROL BRH
    LDA BRML                    ; REM >= T: REM -= T, R |= 1
    SEC
    SBC BTL
    TAY
    LDA BRMH
    SBC BTH
    BCC bdq_n
    STA BRMH
    STY BRML
    INC BRL
bdq_n:
    DEX
    BNE bdq_l
    LDX EK
    LDA BAX                     ; x: N from |dx| (0: no move), the sign of dx
    JSR bat_n
    STA EVXL,X
    LDA BDXH
    AND #$80
    BEQ bdq_x
    LDA #$FF
bdq_x:
    STA EVXH,X
    LDA BAY
    JSR bat_n
    STA EVYL,X
    LDA BDYH
    AND #$80
    BEQ bdq_y
    LDA #$FF
bdq_y:
    STA EVYH,X
    RTS

bat_n:                          ; A = |d| -> A = (floor(R / |d|) + 1) >> 1, 0 for d = 0
    BEQ bn_done
    STA BREM                    ;   (R = isqrt(4 S) < 512; X kept)
    LDA BRH                     ; BKH:BKL = R << 7: its 9 bits at the top
    LSR A
    LDA BRL
    ROR A
    STA BKH
    LDA #0
    ROR A
    STA BKL
    LDA #0                      ; 9 steps: the quotient into BKH:BKL's low bits
    LDY #9
bn_l:
    ASL BKL
    ROL BKH
    ROL A
    BCS bn_sub
    CMP BREM
    BCC bn_n
bn_sub:
    SBC BREM
    INC BKL
bn_n:
    DEY
    BNE bn_l
    LDA BKL                     ; (q + 1) >> 1, q in BKH:BKL (9 bits)
    CLC
    ADC #1
    STA BKL
    LDA BKH
    ADC #0
    LSR A
    LDA BKL
    ROR A
bn_done:
    RTS

