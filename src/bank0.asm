; The common bank (bank 0 of the CPU's half, from $8000): code every area uses that
; runs rarely (a level's start, a new game, the HUD every 4th step, the player stunned
; or dead), moved out of the fixed bank (O11 in docs/PLAN.md). Assembled with the
; fixed bank's symbols, none redefined; called only through the fixed bank's b0_call
; (A: an entry's offset; X, Y and carry kept; CURBANK 0 while it runs, so area2,
; th_call and dm_call from here come back to this bank). Nothing here reaches the
; area bank's header ($8000 is this bank's own while it is in).
    .org $8000
    JMP pl_still              ; 0: stunned or dead, the player bounces (player.asm's step)
    JMP pbm_go                ; 3: a bomb's slot made (pl_bomb)
    JMP prp_go                ; 6: a rope's slot made (pl_rope)
    JMP hud                   ; 9: the HUD (scrDrawHUD; every 4th step, the shell's)
    JMP gn_init               ; 12: a new game's globals (game_new)
    JMP camera_snap           ; 15: the view at the player at once (a level's start)
    JMP snd_quiet             ; 18: the ring empty, POKEY quiet (the title, a load)
    JMP blk_init              ; 21: the blocks at a level's start (the shell's)
    JMP obj_hide              ; 24: a still sprite hidden (MT0-MT3: its table x, y)
    JMP tr_bank               ; 27: the collected into the money (the exit, the counting)
    JMP bl_make               ; 30: the tiki's alarm 0: the boulder (src/boulder.asm)
    JMP bl_ms                 ; 33: the moving solids' move (the main loop)
    JMP bl_step               ; 36: the boulder's step (bank 1's mn_step: slot EK)
    JMP bl_draw               ; 39: drawn (en_draw: slot EK)
    JMP bl_hole               ; 42: the tiki head's hole drawn (en_draw's end)
    JMP bl_blast              ; 45: an explosion destroys it (bank 1's ex_boulder)
    JMP ks_dm                 ; 48: the damsel's sacrifice (bank 3's dm_step: slot EK)
    JMP ks_en                 ; 51: a body's sacrifice (bank 1's cave_step: slot EK)
    JMP kh_hole               ; 54: the Kali head's hole drawn (en_draw's end)
    JMP kd_defile             ; 57: the altar defiled (bank 4's ex_altar)
    JMP kh_alarm              ; 60: the Kali head's alarm 0 (bank 1's en_alarms)
    JMP sk_step               ; 63: the fake bones' step (the main loop, after the player)
    JMP sk_anim               ; 66: the rise's frame on, the skeleton (bank 1's an_dz)
    JMP gh_game               ; 69: oGame's step: the level's time, the chill, the ghost
    JMP gh_step               ; 72: the ghost's step (the main loop, after the enemies)
    JMP gh_col                ; 75: its collision with the player (after the blasts')
    JMP gh_draw               ; 78: drawn (en_draw's end)
    JMP gh_anim               ; 81: its frame on (bank 1's an_dz)
    JMP tn_run                ; 84: the transition room (the level's end; src/transition.asm)
    JMP eq_jump               ; 87: the cape, the jetpack in the step (ps_jump; src/equip.asm)
    JMP eq_alarm              ; 90: the jetpack's spark, its fuel; the open cape's fall (en_alarms)
    JMP eq_draw               ; 93: the player drawn with either (build_spr)
    JMP eq_para               ; 96: a long fall with a parachute: it opens (pl_active)
    JMP eq_pdrop              ; 99: off: the used one falls (pl_active, pa_nohaz)
    JMP eq_panim              ; 102: its frame on, the used one's step (bank 1's an_dz)
    JMP sb_draw               ; 105: drawn (build_spr, first), the bloodied spikes too
    JMP br_look               ; 108: what is in the bricks: shown? (br_look)
    JMP wh_step               ; 111: the whips, the machete's slash (pl_after; src/equip.asm)
    JMP xt_draw               ; 114: drawn (build_spr), the player leaving too
    JMP mt_end                ; 117: the mattock's hit over: it digs (the main loop)
    JMP mt_nojump             ; 120: cantJump (ps_engine)
    JMP sb_add                ; 123: the spikes at SPHR, SPHC bloodied (banks 1 and 3)
    JMP mx_back               ; 126: the player at a block that can't move (mx_stuck)
    JMP wf_first              ; 129: the web balls and the webs they left (src/webball.asm):
    JMP wf_cont               ; 132:   their step, in turns with bank 1's wf_pass
    JMP wf_cut                ; 135: the webs a slash cuts (jr_whip)
    JMP wf_excut              ; 138: ... an explosion's box meets (ex_webs)
    JMP wf_jump               ; 141: the player jumped out of one (pl_webjump)
    JMP wf_stop               ; 144: a thing's box in one? (wb_box, dm_web)
    JMP wf_spit               ; 147: a giant spider's ball (bank 4's gl_n3)
    JMP wf_gun                ; 150: the web cannon fired (imu_gun)
    JMP rc_die                ; 153: the death: the records (pl_died; src/scores.asm)
    JMP go_step               ; 156: a step while dead: GAME OVER (lv_after)
    JMP sc_run                ; 159: the high scores (the title's SELECT)
    JMP sv_load               ; 162: the boot: the saved records (the shell; src/save.asm)
    JMP sv_over               ; 165: the game over's end: saved, then 159
    JMP sv_tick               ; 168: the death's save: its next bytes (after the flip)

; ---- lines 602-658: stunned or dead, the player bounces (from the fixed bank) ----
pl_still:
    JSR blk_near
    JSR pl_flags
    LDA BOUNCED                 ; yVel += 1 once bounced: exact as it is (the bounces
    BEQ pst_six                 ;   make halves and quarters)
    INC YVH
    JMP pst_top
pst_six:
    LDA YVL                     ; += 0.6: in exact tenths (vgrav) if yVel is a sum of
    STA MT0                     ;   tenths (its fraction one of TENFR's, or 101), else
    LDA YVH                     ;   plain 8.8
    STA MT1
    JSR abs_mt
    LDA MT0
    CMP #101
    BEQ pst_tn
    LDX #9
pst_tl:
    CMP TENFR,X
    BEQ pst_tn
    DEX
    BPL pst_tl
    LDA YVL
    CLC
    ADC #154
    STA YVL
    LDA YVH
    ADC #0
    STA YVH
    JMP pst_top
pst_tn:
    LDA YVL                     ; a yVel set elsewhere starts a new run
    CMP PVGL
    BNE pst_new
    LDA YVH
    CMP PVGH
    BEQ pst_run
pst_new:
    LDA #$FF
    STA PSTRT
pst_run:
    LDA YVL
    STA VGL
    LDA YVH
    STA VGH
    LDA PSTRT
    STA VGS
    LDA #127                    ; (no cap here: the clamp comes after the bounces)
    STA VGCAP
    LDA #6
    JSR vgrav
    LDA VGL
    STA YVL
    STA PVGL
    LDA VGH
    STA YVH
    STA PVGH
    LDA VGS
    STA PSTRT
pst_top:
    LDA CT                      ; a ceiling, rising: yVel = -yVel * 0.8
    BEQ pst_side
    LDA YVH
    BPL pst_side
    LDX #2
    LDA #4
    LDY #5
    JSR vscale
    JSR vneg_set
pst_side:
    LDA CL                      ; a wall: xVel = -xVel * 0.5
    ORA CR
    BEQ pst_bot
    LDX #0
    LDA #1
    LDY #2
    JSR vscale
    JSR vneg_set
pst_bot:
    LDA CB                      ; the floor (or a ledge)
    ORA CPB
    BEQ pst_lim
    LDA YVH                     ; yVel > 1: -yVel * 0.5; else 0
    BMI pst_y0
    CMP #1
    BCC pst_y0
    BNE pst_yb
    LDA YVL
    BEQ pst_y0
pst_yb:
    LDX #2
    LDA #1
    LDY #2
    JSR vscale
    JSR vneg_set
    JMP pst_fr
pst_y0:
    LDA #0
    STA YVL
    STA YVH
pst_fr:
    JSR abs_xv                  ; MT = |xVel|
    LDA MT1
    BNE pst_f3
    LDA MT0
    CMP #26
    BCS pst_f3
    LDA #0
    STA XVL
    STA XVH
    BEQ pst_bnc
pst_f3:
    LDX #0
    LDA #3
    LDY #10
    JSR vscale
    LDA MP0
    STA XVL
    LDA MP1
    STA XVH
pst_bnc:
    LDA #1
    STA BOUNCED
pst_lim:
    JSR kb_hook                 ; Kali's ball
    LDX #0                      ; within +-10
    LDA #10
    JSR clamp_vel
    LDX #2
    LDA #10
    JSR clamp_vel
    JSR move_x                  ; moveTo
    JMP move_ys

vneg_set:                       ; v (X) = -MP
    LDA #0
    SEC
    SBC MP0
    STA XVL,X
    LDA #0
    SBC MP1
    STA XVH,X
    RTS

pbm_go:
    LDA #ET_BOMB
    STA ETYP,X
    LDA PXL                     ; at the player: the slot keeps x - 4, y - 4
    SEC
    SBC #4
    STA EXL,X
    LDA PXH
    JSR s0_y4                 ; slot X's x's high byte, its y the player's - 4
    LDA XVL                     ; xVel: +-8 + the player's
    STA MT0
    LDA XVH
    CLC
    ADC #8
    LDY PFACE
    BNE pbm_x
    SEC
    SBC #16
pbm_x:
    STA MT1
    LDA #$FD                    ; yVel -3
    STA EVYH,X
    LDA BDT
    CMP #4
    BCC pbm_set
    LDA #3                      ; dropped: yVel 3; on the ground xVel * 0.1
    STA EVYH,X
    JSR on_ground
    BCC pbm_set
    STX BDT
    LDA #1
    LDY #10
    JSR vscale_mt
    LDX BDT
    LDA MP0
    STA MT0
    LDA MP1
    STA MT1
pbm_set:
    LDA MT0
    STA EVXL,X
    LDA MT1
    STA EVXH,X
    LDA #0
    STA EVYL,X
    STA EANL,X
    STA EANH,X
    STA ESPR,X                  ; (the fuse's speed: 0 slow, 1 fast)
    STA EAL1,X
    LDA #$FF
    STA ESTRT,X
    LDA #80                     ; alarm[0] 80, alarm[2] 10 (safe till then)
    STA EAL0,X
    LDA #10
    STA ECNT,X
    LDA #$81                    ; new this step (its first step is the next), safe
    STA ESTAT,X
    LDA EQF2                    ; with paste: sticky (EHP bit 7; G5-7)
    AND #2
    BEQ pbm_ns
    LDA #$80
    STA EHP,X
pbm_ns:
    LDA BMGLO
    STA EN0GLO,X
    LDA BMPW
    STA EN0PW,X
    LDA BMPG
    STA EN0PG,X
    INC NITEM
    DEC BOMBS
    LDA #SN_THROW               ; (sound)
    JMP sfx_req

prp_go:
    LDA #ET_ROPE
    STA ETYP,X
    LDA PXL                     ; at the player: the slot keeps x - 4, y - 4
    STA EAL0,X                  ; (px)
    SEC
    SBC #4
    STA EXL,X
    LDA PXH
    STA EAL1,X
    JSR s0_y4                 ; slot X's x's high byte, its y the player's - 4
    LDA #$F4                    ; yVel -12
    STA EVYH,X
    LDA #$FF
    STA ESTRT,X
    LDA #1                      ; armed
    STA EFACE,X
    LDA #$80                    ; new this step (its first step is the next)
    STA ESTAT,X
    LDA REGLO
    STA EN0GLO,X
    LDA REPW
    STA EN0PW,X
    LDA REPG
    STA EN0PG,X
    INC NITEM
    DEC ROPES
    LDA #SN_THROW               ; (sound)
    JMP sfx_req

; ---- the HUD (scrDrawHUD): life, bombs, ropes, money (from the fixed bank) ----
hud:
    LDA #HUDDBG ;@MEASURE
    BEQ hud_g ;@MEASURE
    JMP hud_dbg ;@MEASURE
hud_g:
    LDA PLIFE                 ; life below 0 shows 0
    BPL hg_1
    LDA #0
hg_1:
    LDX #1
    JSR hud_n2
    LDA BOMBS
    LDX #4
    JSR hud_n2
    LDA ROPES
    LDX #7
    JSR hud_n2
    LDX #10                   ; money: six BCD digits, no leading zeros
    LDY #0
    LDA MONEY2
    JSR hud_bcd
    LDA MONEY1
    JSR hud_bcd
    LDA MONEY0
    JSR hud_bcd
    CPX #10
    BNE hg_f
    LDA #DIGBASE              ; (none: "0")
    STA HUDMAP,X
    INX
hg_f:
    CPX #16
    BEQ hg_r
    LDA #0
    STA HUDMAP,X
    INX
    JMP hg_f
hg_r:
; ---- the equipment (G5-11), when it changed: up to ten small icons in two lines at the
; right end, in the original's order (scrDrawHUD), in both sets' lists after the 20 bytes
; of the groups' headers. With paste the sticky bomb for the bomb: a header of its icon
; alone, its number's after the groups'. The list ends after the last (MARIA would read
; headers off the screen too) ----
hud_eq:
    LDA #31                   ; HUKEY: the arrows, with a bow in hand (19 shown at most),
    LDX HOLD
    BEQ hk_n
    LDY ETYP-1,X
    CPY #ET_BOW
    BNE hk_n
    LDA ARROWS
    CMP #20
    BCC hk_n
    LDA #19
hk_n:
    STA MT0
    LDA BLOODL                ; and the Kapala's picture, (blood + 1) / 2, in bits 5-7
    CLC
    ADC #1
    LSR A
    LSR A
    ROR A
    ROR A
    ROR A
    ORA MT0
    TAX
    CPX HUKEY
    BNE he_go
    LDA EQF2
    CMP HUEQ+1
    BNE he_go
    LDA EQF
    CMP HUEQ
    BNE he_go
    RTS
he_go:
    STX HUKEY
    LDA EQF
    STA HUEQ
    LDX #0                    ; X the kind, Y the bytes so far, MT0 the next's x, MT1 how
    LDY #0                    ;   many
    LDA EQF2
    STA HUEQ+1
    LSR A                     ; bit 1: paste
    LSR A
    BCS he_s
    LDA #24                   ; the bomb (character 12), its number with it
    STA HUDMAP+3
    LDA #HUDBP
    BNE he_b
he_s:
    LDA HEDIG,Y
    STA $1914,Y
    STA $2214,Y
    INY
    CPY #5
    BNE he_s
    LDA #30                   ; the sticky one (15)
    STA HUDMAP+3
    LDA #HUDSP
he_b:
    STA $1908
    STA $2208
    LDA #125
    STA MT0
    LDA #0
    STA MT1
he_l:
    CPX #11                   ; (the last: the arrows)
    BCC he_k
    LDA HUKEY
    AND #31
    CMP #31
    BNE he_3
    BEQ he_n
he_k:
    LDA EQF
    CPX #2                    ; (0, 1, 10: EQF2's)
    BCC he_2
    CPX #10
    BCC he_1
he_2:
    LDA EQF2
he_1:
    AND HEMSK,X
    BEQ he_n
he_3:
    LDA MT1                   ; (ten shown at most)
    CMP #10
    BCS he_n
    LDA HUKEY                 ; its art: the kind's, the blood's or the arrows'
    CPX #11
    BCS he_a
    CPX #1
    BNE he_x1
    LSR A
    LSR A
    LSR A
    LSR A
    LSR A
    CLC
    ADC #HSBLD
    BNE he_p
he_x1:
    TXA
    BPL he_p
he_a:
    AND #31
    CLC
    ADC #HSARR
he_p:
    PHA                       ; its column: 2 an icon, the second line's after the first's
    LDA MT1
    CMP #5
    PLA
    BCC he_c
    ADC #HSN-1                ; (carry set)
he_c:
    ASL A
    STA $1914,Y
    STA $2214,Y
    LDA HEPAL,X
    STA $1915,Y
    STA $2215,Y
    LDA #$90
    STA $1916,Y
    STA $2216,Y
    LDA MT0
    STA $1917,Y
    STA $2217,Y
    CLC
    ADC #7
    CMP #160                  ; (the first line full: the second)
    BCC he_x
    LDA #125
he_x:
    STA MT0
    INC MT1
    INY
    INY
    INY
    INY
he_n:
    INX
    CPX #12
    BEQ he_e
    JMP he_l
he_e:
    LDA #0                    ; the end
    STA $1915,Y
    STA $2215,Y
    RTS
HEDIG:                        ; the bombs' number: its two characters
    .byte <HUDMAP+4,$60,>HUDMAP+4,HUDDP,32
; the Udjat eye, the Kapala, spectacles, gloves, mitt, spring shoes, spike shoes, cape,
; jetpack, compass, parachute (tools/area.py's HUD_SMALL)
HEMSK:
    .byte $04,$08,$01,$02,$04,$08,$10,$20,$40,$80,$01
HEPAL:
    .byte HEP0,HEP1,HEP2,HEP3,HEP4,HEP5,HEP6,HEP7,HEP8,HEP9,HEP10,HEP11
hud_bcd:                      ; two BCD digits of A
    PHA
    LSR A
    LSR A
    LSR A
    LSR A
    JSR hud_d
    PLA
    AND #$0F
hud_d:                        ; a digit (Z set if 0): at X, after the first non-zero (Y)
    BNE hd_put
    CPY #0
    BEQ hd_r
hd_put:
    LDY #1
    ASL A
    CLC
    ADC #DIGBASE
    STA HUDMAP,X
    INX
hd_r:
    RTS
hud_n2:                       ; A (0-99) at X: one digit and a blank, or two
    CMP #100
    BCC hn_ok
    LDA #99
hn_ok:
    LDY #0
hn_10:
    CMP #10
    BCC hn_1
    SBC #10
    INY
    JMP hn_10
hn_1:
    ASL A
    CLC
    ADC #DIGBASE
    PHA
    TYA
    BEQ hn_one
    ASL A
    CLC
    ADC #DIGBASE
    STA HUDMAP,X
    PLA
    STA HUDMAP+1,X
    RTS
hn_one:
    PLA
    STA HUDMAP,X
    LDA #0
    STA HUDMAP+1,X
    RTS

; ---- a new game's globals (game_new's body, from the fixed bank) ----
gn_init:
    LDA #GSLV                 ; (1; a test cart's own)
    STA GLV
    LDA #GSND
    STA NDARK
    LDA #4                    ; global.plife, bombs, rope: 4 at a game's start; no money
    STA PLIFE
    STA BOMBS
    LDA #GSROPE               ; (a test's ropes: SPL_ROPES; else 4)
    STA ROPES
    LDA #GSM0                 ; (a test's money: SPL_MONEY; else none)
    STA MONEY0
    LDA #GSM1
    STA MONEY1
    LDA #GSM2
    STA MONEY2
    LDA #0
    STA COLL0
    STA COLL1
    STA COLL2
    STA CCNT
    STA BLOODL
    STA CARRY                 ; (global.pickupItem "")
    LDA #GSARR                ; (global.arrows 0; a test's: SPL_ARROWS)
    STA ARROWS
    LDA #0
    STA DMSAVED
    STA SHTOG                 ; (global.shakeToggle false)
    LDA #GSCARRY              ; (a test's carried item: SPL_CARRY, the kind + 1)
    STA CARRY
    LDA #GSEQ0                ; (the equipment: none; a test's: SPL_EQUIP)
    STA EQF
    LDA #GSEQ1
    STA EQF2
    LDA #GSCRIME              ; (not a murderer, no thief; a test's: SPL_CRIME)
    STA SKCRIME
    LDA #GSFAVL               ; (global.favor, kaliGift: 0; a test's: SPL_FAVOR)
    STA FAVORL
    LDA #GSFAVH
    STA FAVORH
    LDA #GSKG
    STA KGIFT
    LDA #GSKPUN               ; (global.kaliPunish: 0; a test's: SPL_KPUN)
    STA KPUN
    LDA #0
    LDX #TSAV-CNT             ; (the counters, the times, xmoney, kills, saves: 0)
gni_c:
    STA CNT,X
    DEX
    BPL gni_c
    RTS

camera_snap:                    ; the level's start: the room's view (0, 0), then the
    LDA #0                      ;   follow's borders (the original's view; the screen's
    STA VXL                     ;   y starts on the player)
    STA VXH
    STA OVYL
    STA OVYH
    LDA PYL
    SEC
    SBC #88
    STA CYL
    LDA PYH
    SBC #0
    STA CYH
    JMP camera

snd_quiet:
    LDA #0
    STA SNCNT
    STA SNRD
    STA SNWR
    STA SFXRQ
    STA SFXRQ+1
    STA SFXRQ+2
    STA SFXID
    STA SFXID+1
    STA SFXID+2
    STA TSH+4                 ; (the TIA's volumes)
    STA TSH+5
    STA TIAAUD+4
    STA TIAAUD+5
    STA AUDCTL
    STA AUDF1+1
    STA AUDF1+3
    STA AUDF1+5
    STA AUDF1+7
    LDA #3                    ; (out of its reset: no change if it already is)
    STA SKCTL
    RTS

; ---- the blocks at a level's start (from the fixed bank) ----
blk_init:
    LDX LVNPB
    STX NBK
    DEX
    BMI kbi_done
kbi_l:
    LDA PB0XL,X
    STA BKXL,X
    LDA PB0XH,X
    STA BKXH,X
    LDA PB0YL,X
    STA BKYL,X
    LDA PB0YH,X
    STA BKYH,X
    LDA #0
    STA BKV,X
    STA BREST,X
    DEX
    BPL kbi_l
kbi_done:
    RTS

; ---- the still sprite at (MT0/MT1, MT2/MT3) hidden (from the fixed bank) ----
obj_hide:
    LDX #0
tc_l:
    CPX LVNOBJ
    BEQ tc_r
    LDA OXL,X
    CMP MT0
    BNE tc_n
    LDA OXH,X
    EOR MT1                   ; (but its brick's bits: br_look)
    AND #$CF
    BNE tc_n
    LDA OYL,X
    CMP MT2
    BNE tc_n
    LDA OYH,X
    CMP MT3
    BNE tc_n
    LDA #$40                  ; off to the right: never drawn
    STA OXH,X
    RTS
tc_n:
    INX
    JMP tc_l
tc_r:
    RTS

; ---- what is in the bricks (G5-8): the builder leaves each still thing in a brick hidden
; (OXH bit 5, a treasure's bit 4: x far to the right, never drawn), as the original's depth
; 101 behind the bricks' 100. Shown: with spectacles all of it (oItem 60, oTreasure 86), with
; the Udjat eye the treasure, and what has lost its brick. A level's start, a blast or the
; boulder that took a solid, an item had (bank 3's sk_got). ----
br_look:
    LDA EQF                   ; the spectacles
    LSR A
    LDA #$30
    BCS brl_m
    LDA EQF2                  ; the Udjat eye (bit 2)
    AND #4
    ASL A
    ASL A
brl_m:
    STA MT2                   ; the bits shown wherever they are
    LDX LVNOBJ
    BNE brl_l
brl_r:
    RTS
brl_n:
    CPX #0
    BEQ brl_r
brl_l:
    DEX
    LDA OXH,X
    BMI brl_n                 ; (left of the level)
    AND #$30
    BEQ brl_n
    AND MT2
    BNE brl_sh
    LDA OXH,X                 ; its cell: column (x / 2 + 2) / 8, row (y + 4) / 16
    LSR A
    LDA OXL,X
    ROR A                     ; (x / 4: + 1, / 4)
    CLC
    ADC #1
    LSR A
    LSR A
    TAY
    LDA OYL,X
    CLC
    ADC #4
    STA MT0
    LDA OYH,X
    ADC #0
    LSR A
    ROR MT0
    LSR A
    LDA MT0
    ROR A
    LSR A
    LSR A
    STX MT1
    TAX
    LDA LMROWLO,X
    STA PTR
    LDA LMROWHI,X
    STA PTR+1
    LDX MT1
    LDA (PTR),Y
    LSR A
    BCS brl_n                 ; (still solid)
brl_sh:
    LDA OXH,X
    AND #$CF
    STA OXH,X
    JMP brl_n

; ---- spikes bloodied (oSpikes' sprite to sSpikesBlood): the logic map's bit 32 (their box
; a pixel lower), and the picture drawn over their characters: a row of the background has
; two palettes, neither with a red. Three at most; a fourth takes the first's place ----
SPHR       = $4E85            ; (src/mines.asm's: the cell's row, column)
SPHC       = $4E86
SBROW      = $7E38            ; (3) the rows
SBCOL      = $7E3B            ; (3) the columns
sb_add:
    LDX SPHR
    LDA LMROWLO,X
    STA PTR3
    LDA LMROWHI,X
    STA PTR3+1
    LDY SPHC
    LDA (PTR3),Y
    TAX
    ORA #32
    STA (PTR3),Y
    TXA
    AND #32
    BNE sba_r                 ; (already)
    LDX SBN
    CPX #3
    BCC sba_1
    LDX SBROW+1               ; full: the first out
    STX SBROW
    LDX SBROW+2
    STX SBROW+1
    LDX SBCOL+1
    STX SBCOL
    LDX SBCOL+2
    STX SBCOL+1
    LDX #2
    STX SBN
sba_1:
    TYA
    STA SBCOL,X
    LDA SPHR
    STA SBROW,X
    INC SBN
sba_r:
    RTS

; ---- the player stopped at a block that can't move. The original lifts him 5 pixels before
; moveTo (maxSlope 4; with a ceiling right over him not at all), so that he can walk up a slope.
; Over the block he can't come down again: he has gone further than k, his step, and moveTo is
; done once more with round(k * 0.9 k / sqrt(k k + 25)): 0, 1, 1, then k - 2. d of the k
; pixels are done when he meets it: back to that many ----
mx_back:
    LDA #0
    STA PCRCK
    LDA MVN                   ; (k - d)
    PHA
    LDA XVL
    STA MT0
    LDA XVH
    STA MT1
    JSR steps_of
    PLA
    STA MT2
    LDA MVN
    SEC
    SBC MT2
    BEQ mxb_r                 ; (d 0)
    STA MT3
    LDX MVN
    DEX
    DEX
    BNE mxb_1
    INX
mxb_1:
    STX MT2
    LDA MT3
    SEC
    SBC MT2
    BCC mxb_r
    BEQ mxb_r
    TAX
mxb_l:
    LDA XVH
    BMI mxb_right             ; (going left)
    LDA PXL
    BNE mxb_l1
    DEC PXH
mxb_l1:
    DEC PXL
    JMP mxb_n
mxb_right:
    INC PXL
    BNE mxb_n
    INC PXH
mxb_n:
    DEX
    BNE mxb_l
mxb_r:
    RTS
sb_draw:
    LDX SBN
    BEQ sbd_pa
sbd_l:
    DEX
    LDY SBROW,X
    LDA LMROWLO,Y
    STA PTR3
    LDA LMROWHI,Y
    STA PTR3+1
    TYA                       ; y = 16 row, x = 8 column (halved)
    LDY SBCOL,X
    ASL A
    ASL A
    ASL A
    ASL A
    STA SYL
    LDA #0
    ROL A
    STA SYH
    LDA (PTR3),Y              ; (gone since: a blast)
    AND #32
    BEQ sbd_n
    LDA #0
    STA SXH
    TYA
    ASL A
    ASL A
    ASL A
    ROL SXH
    STA SXL
    LDA #SB_GLO
    STA SGLO
    LDA #SB_PW
    STA SPW
    LDA #SB_PG
    STA SPG
    TXA
    PHA
    JSR spr_emit
    PLA
    TAX
sbd_n:
    TXA
    BNE sbd_l
sbd_pa:
    LDA PARAO
    ORA PARAU
    BNE sbd_pd
    JMP wf_dwebs
sbd_pd:
    JSR eq_pdraw
    JMP wf_dwebs

; ---- the player leaving by the exit (sPExit, mirrored facing right), over the damsel
; (depth 1000 to his 999): its frame from the steps left (31 - 2 i at the first), with the
; jetpack or the cape (eq_draw) ----
xt_draw:
    JSR wf_dballs
    LDA PEXIT
    BEQ xtd_w
    LDA PXL
    SEC
    SBC #8
    STA SXL
    LDA PXH
    SBC #0
    LSR A
    STA SXH
    ROR SXL
    LDA PYL
    SEC
    SBC #8
    STA SYL
    LDA PYH
    SBC #0
    STA SYH
    LDA #32
    SEC
    SBC PEXIT
    LSR A
    LDX PFACE                 ; mirrored, an odd frame is the odd one beside it (1 and 3,
    BEQ xtd_f                 ;   5 and 7 ..), an even one itself
    LSR A
    BCC xtd_e
    EOR #1
xtd_e:
    ROL A
xtd_f:
    TAX
    LDA XTGLO,X
    STA SGLO
    LDA #XT_PW
    STA SPW
    LDA #XT_PG
    STA SPG
    LDA EQF
    AND #$60
    BEQ xtd_p
    JSR eq_draw
    JMP xtd_w
xtd_p:
    JSR spr_emit
xtd_w:
    JMP wh_draw

; ---- the collected into the money (from the fixed bank) ----
tr_bank:                      ; the collected into the money (the exit; the counting)
    SED
    CLC
    LDA MONEY0
    ADC COLL0
    STA MONEY0
    LDA MONEY1
    ADC COLL1
    STA MONEY1
    LDA MONEY2
    ADC COLL2
    STA MONEY2
    CLC                       ; (global.xmoney too)
    LDA XMON0
    ADC COLL0
    STA XMON0
    LDA XMON1
    ADC COLL1
    STA XMON1
    LDA XMON2
    ADC COLL2
    STA XMON2
    CLD
    LDA #0
    STA COLL0
    STA COLL1
    STA COLL2
    RTS
