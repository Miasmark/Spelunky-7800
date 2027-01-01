;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
; Items the player carries (bank 2, after src/things.asm; called through th_call).
; docs/GAME.md "Rocks, jars and skulls".
;
; The level's rocks, skulls and jars are GOFF things, still, until they move: then a
; slot (types 24 rock, 25 skull, 26 jar: x, y less the sprite's origin kept; ECNT the
; GOFF entry's number), and the entry's kind gets bit 7 with the slot in its spare byte,
; so the blast still meets it in the order made. Bombs and arrows (slots 16, 19) can be
; picked up too (they are oItems). HOLD: the held slot + 1 (0: none); WHOAT whoaTimer.
;
; The port's controls (the user's): ducking + button 1 with an item in reach or held is
; the original's attack (pick up, put down); up + button 2 holding (or on a chest) and
; button 2 alone holding are too. im_keys turns those presses into K_I (KPRS bit 6) at
; the step's start; im_use acts on it after the bomb (oPlayer1 line 1476 on).
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

IMQXL      = $4F0C            ; (the giant spider's temporaries: never at once) an item's
IMQXH      = $4F0D            ;   x, y, kind
IMQYL      = $4F0E
IMQYH      = $4F0F
IMQK       = $4F10
IMBDL      = $4F11            ; the nearest: its distance squared, its number (GOFF entry,
IMBDH      = $4F12            ;   or $80 + slot)
IMBI       = $4F13
IMN        = $4E29            ; (a loop's count)
IMI        = $4E2A            ; (an entry's number)
IK_FLARE   = 35               ; oFlare's kind
IKN        = 39               ; the item kinds (IK* tables; 12 the damsel, 13 the shotgun,
                              ;   14-31 G1's, 32 the dice: tools/g1kinds.py; TYK: a slot
                              ;   type's kind)
ECFL       = $4F20            ; (the caveman's flags, xVel's tenths, yVel's units: as in
ECXS       = $4F40            ;   src/mines.asm)
ECYL       = $4FC0
ECYH       = $4FE0

; ---- the step's start (pl_pad's end): the presses that are the original's attack ----
im_keys:
    LDA BOMBS                 ; bombs and ropes at most 99 (oPlayer1 lines 283-284, the
    CMP #100                  ;   step's start)
    BCC imk_b
    LDA #99
    STA BOMBS
imk_b:
    LDA ROPES
    CMP #100
    BCC imk_rp
    LDA #99
    STA ROPES
imk_rp:
    LDA PSPR                  ; WHOA (line 425): teetering for whoaTimer steps drops it
    CMP #SP_WHOA
    BNE imk_w0
    LDA WHOAT
    BEQ imk_wd
    DEC WHOAT
    JMP imk_j
imk_wd:
    LDA HOLD
    BEQ imk_j
    TAX
    DEX
    JSR im_release
    LDA #<512                 ; xVel 2 the way it faces
    STA EVXL,X
    LDA #2
    LDY PFACE
    BNE imk_wr
    LDA #$FE
imk_wr:
    STA EVXH,X
    LDA ETYP,X                ; (the damsel: her scream)
    CMP #ET_DAMSEL
    BNE imk_we
    LDA #SN_DAMSEL
    JSR sfx_req
    JMP imk_j
imk_we:
    CMP #ET_BOMB              ; (an enemy: its tenths)
    BCS imk_j
    JSR ien_xs
    JMP imk_j
imk_w0:
    LDA #WHOAMAX
    STA WHOAT
imk_j:
    LDA KPRS                  ; ducking + button 1, holding or an item in reach
    AND #K_J
    BEQ imk_a
    LDA KRAW
    AND #K_D
    BEQ imk_a
    LDA PST
    CMP #ST_DUCK
    BNE imk_a
    LDA HOLD
    BNE imk_jj
    JSR im_reach
    BCS imk_jj
    JSR im_enlift             ; (an enemy to lift)
    BCC imk_a
imk_jj:
    LDA KPRS
    AND #$FF-K_J
    ORA #K_I
    STA KPRS
imk_a:
    LDA KPRS                  ; button 2: up with it holding; alone holding
    AND #K_A
    BEQ imk_r
    LDA KRAW
    AND #K_D
    BNE imk_r                 ; (down: the bomb, held or not)
    LDA HOLD
    BEQ imk_nh
    LDA KRAW                  ; holding goods for sale, with up: the pay key (kPay)
    AND #K_U
    BEQ imk_cv
    LDX HOLD
    LDA EFACE-1,X
    BMI imk_pay
    JSR imk_kz                ; (the damsel for sale: buying her)
    BCC imk_cv
imk_pay:
    LDA KPRS
    AND #$FF-K_A
    ORA #K_P
    STA KPRS
    RTS
imk_kz:
    LDA #87                   ; (bank 4's kz_near: carry set, the kissing parlour's pay)
    JMP dm_call
imk_nh:
    LDA KRAW                  ; up: the kissing parlour's kiss; standing in a chest, a
    AND #K_U                  ;   crate or a flare crate (oPlayer1 line 834): opening it
    BEQ imk_r
    JSR imk_kz
    BCS imk_pay
    JSR im_onchest
    BCC imk_r
imk_cv:
    LDA KPRS
    AND #$FF-K_A
    ORA #K_I
    STA KPRS
imk_r:
    RTS

; ---- after the bomb: dead or stunned, the held item falls; the attack holding uses it
; (scrUseItem: thrown, or put down with down); not holding, with down: picked up ----
im_use:
    LDA HOLD                  ; nothing held: no theft (sk_theft's kz_hsale test, in the
    BEQ imu_go                ;   caller: docs/DISPLAYBANKS.md 6)
    LDA #72                   ; goods held out of the shop: stolen (bank 4; carry
    JSR dm_call                 ;   set: used up)
    BCC imu_go
    LDX HOLD
    DEX
    JSR im_gone
imu_go:
    JSR imu_chain
    JSR im_dmdoor
    LDA KPRS                  ; the pay key (bank 3: sk_pay)
    AND #K_P
    BEQ imu_bg
    LDA #66                   ; (bank 4: carry set, the goods used up)
    JSR dm_call
    BCC imu_bg
    LDX HOLD
    DEX
    JSR im_gone
imu_bg:
    JMP im_bags
imu_chain:
    LDA HOLD
    BEQ imu_op
    LDA DEAD
    ORA STUNNED
    BEQ imu_op
    LDX HOLD
    DEX
    JMP im_release
imu_op:
    LDA KPRS                  ; up with it: a chest, a crate (lines 834-940)
    AND #K_I
    BEQ imu_hk
    LDA KRAW
    AND #K_U
    BEQ imu_hk
    JSR im_open
imu_hk:
    LDA HOLD
    BEQ imu_free
imu_k:
    LDA KPRS
    AND #K_I
    BEQ imu_r1
    LDA KPRS                  ; (the bomb this step: the chain's earlier branch)
    AND #K_A
    BEQ imu_t
    LDA KRAW
    AND #K_D
    BNE imu_r1
imu_t:
    LDX HOLD                  ; a weapon (IKFL bit 3): its own branch, not the throw
    DEX
    JSR im_kind
    LDY IMQK
    LDA IKFL,Y
    AND #8
    BEQ imu_t2
    LDA KRAW                  ; down (ducking): put down; else its use
    AND #K_D
    BEQ imu_use
    JMP im_wput
imu_use:                      ; a gun (G2): bank 3's pl_fire (X the held slot); the other
    LDA ETYP,X                ;   weapons: G5, G7
    CMP #ET_MACHETE
    BEQ imu_mj
    CMP #ET_MATTOCK
    BEQ imu_mj
    CMP #ET_WEB               ; the web cannon: bank 0's wf_gun
    BNE imu_gun
    LDA #150
    JMP b0_call
imu_mj:
    JMP imu_mach
imu_gun:
    LDA #108
    JMP dm_call
imu_t2:
    JSR im_throw
    LDA #SN_THROW               ; (sound)
    JSR sfx_req
    LDX IMI                   ; (an enemy: its speeds in the caveman's units)
    LDA ETYP,X
    CMP #ET_BOMB
    BCS imu_r1
    JMP im_enthr
imu_r1:
    RTS
imu_en:
    JSR im_enlift             ; (line 1573: no item; an enemy, stunned or dead)
    BCC imu_r1
    BCS imu_hold
imu_free:
    LDA DEAD                  ; (dead or stunned: nothing picked up, oPlayer1 line 1223)
    ORA STUNNED
    BNE imu_r1
    LDA KPRS
    AND #K_I
    BEQ imu_r1
    LDA KRAW
    AND #K_D
    BEQ imu_r1
    JSR im_reach              ; (line 1479: an item's box in x - 8 .. x + 8, y .. y + 8)
    BCC imu_en
    JSR im_nearest            ; the nearest item (instance_nearest), if it can be held
    BCC imu_r1
    JSR im_qsolid             ; (not in a solid)
    BCS imu_r1
    LDA IMBI
    BMI imu_slot
    STA IMI                   ; a level thing (entry IMBI): its slot now
    JSR im_ptr
    JSR im_load
    BCC imu_r1
imu_cv:
    JSR im_conv
    BCS imu_r1
    BCC imu_hold
imu_slot:
    AND #$7F
    TAX
imu_hold:
    INX
    STX HOLD
    DEX
    JSR s2_v0                 ; slot X at rest
    LDA ETYP,X                ; (the damsel: sDamselHoldL)
    CMP #ET_DAMSEL
    BNE imu_id
    LDA #6
    JSR dm_call
    JMP imu_wh
imu_id:
    CMP #ET_IDOL              ; (the idol with its trigger: the trap armed)
    BNE imu_wh
    JSR im_idgrab
imu_wh:
    LDA #WHOAMAX
    STA WHOAT
    LDX HOLD                  ; picked up at cost 0 (oPlayer1 line 1570): scrStealItem
    DEX                       ;   (bank 3's sk_got: used up, it's gone)
    LDA ETYP,X
    CMP #ET_BBAG
    BCC imu_r
    LDA EFACE,X
    BMI imu_r
    LDA #105
    JSR dm_call
    BCC imu_r
    LDX HOLD
    DEX
    JMP im_gone
imu_r:
    RTS

imu_mach:                     ; the machete (scrUseItem line 121): not ducking or whipping:
    LDA WHIP                  ;   sAttackLeft from frame 0 at 1 (this step's advance), the
    BNE imu_r                ;   machete not seen while it lasts (WHIP 2)
    LDA PST
    CMP #ST_DUCK
    BEQ imu_r
    CMP #ST_DTH
    BEQ imu_r
    LDY #0
    LDA ETYP,X
    CMP #ET_MATTOCK
    BNE imm_ma
    LDA PST                   ; the mattock (line 195): on the ground only, at 0.2, no jump
    CMP #ST_LOOK+1            ;   for 20 steps
    BCS imu_r
    LDA #20
    STA CANTJ
    LDA #51
    BNE imm_sp
imm_ma:
    INY
    LDA #0
imm_sp:
    STA ANIML
    STA IMSL
    STY ANIMH
    STY IMSH
    LDA #SP_ATTACK
    STA PSPR
    LDA #2
    STA WHIP
    CPY #0                    ; (the mattock's sound at its hits: bank 0's wh_step)
    BEQ imm_r
    LDA #SN_WHIP              ; (sound; the original's at the slash)
    JMP sfx_req
imm_r:
    RTS

; ---- (imu_hold: slot X the idol, just picked up; oPlayer1 lines 1495-1503, the Mines)
; its trigger on: off; the tiki head (the first: one a level, as the nearest to x, y - 64)
; armed, alarm 100 (en_alarms counts it); scrShake(100) ----
im_idgrab:
    LDA EFACE,X
    AND #$20
    BNE imig_r
    LDA EFACE,X
    ORA #$20
    STA EFACE,X
    LDY #SX_IDGRAB
    JSR st_inc
    JSR im_first
    BEQ imig_s
imig_l:
    LDY #0
    LDA (PTR2),Y
    CMP #GO_TIKI
    BEQ imig_t
    JSR im_next
    BNE imig_l
    BEQ imig_s
imig_t:
    LDA IMI
    STA TIKIE
    LDA #100
    STA TIKIT
imig_s:
    LDA SHAKE                 ; scrShake(100)
    CMP #100
    BCS imig_r
    LDA #100
    STA SHAKE
imig_r:
    LDX HOLD
    DEX
    RTS

; ---- the idol's money (Mines: levelType 0, so value 5000): collect + 5000 and
; collectCounter + 20 (carried onto the exit), or the money + 5000 (up at the exit); the
; coin's sound; the idol gone (slot X) ----
im_idcol:
    LDY #SX_IDCONV
    JSR st_inc
    LDA #KC_IDOLS             ; (global.idols + 1: G3-9)
    JSR kc_inc
    SED
    CLC
    LDA COLL1
    ADC #$50
    JSR s2_col                ; the collected count's carry; CCNT + 20 past 100? (C)
    BCC imic_c
    LDA #100
imic_c:
    STA CCNT
    JMP imic_g
im_idmon:
    SED
    CLC
    LDA MONEY1
    ADC #$50
    STA MONEY1
    LDA MONEY2
    ADC #0
    STA MONEY2
    CLD
imic_g:
    LDA #SN_COIN
    JSR sfx_req
    LDX HOLD                  ; (oBigCollect: at the idol, he holds it at his x +- 4, his y)
    DEX
    LDY #DZ_COIN
    LDA #DZ_GET
    JSR area2
    LDX HOLD
    DEX
    JMP im_gone

im_release:                   ; slot X no longer held (A 0)
    LDA BOWN                  ; (the bow drawn: it shoots, scrFireBow: bank 3)
    BEQ imr_0
    TXA
    PHA
    LDA #132
    JSR dm_call
    PLA
    TAX
imr_0:
    LDA #0
    STA HOLD
    RTS

; ---- (SH_IMHURT) oPlayer1 lines 1987-2008: stunned or dead at the step's end with a thing
; still held (an arrow, a blast, spikes since im_chain's test, line 594): let go at the
; player's xVel, yVel -6; the damsel THROWN, her counter left as it is ----
im_hurt:
    LDX HOLD
    DEX
    JSR im_release
    STA EVYL,X                  ; (A 0)
    LDA #$FA
    STA EVYH,X
    LDA XVL
    STA EVXL,X
    LDA XVH
    STA EVXH,X
    LDA #$FF
    STA ESTRT,X
    LDA ETYP,X
    CMP #ET_DAMSEL
    BNE imh_r1
    LDA #2                      ; (THROWN)
    STA ESTAT,X
    RTS
imh_r1:
    CMP #ET_BOMB                ; (an enemy: its speeds in the caveman's units)
    BCS imh_r2
    STX IMI
    JMP im_enthr
imh_r2:
    RTS

; ---- a weapon put down (scrUseItem 123-145, each weapon's copy): no longer held, safe
; 10 steps, xVel = (+-8, heavy +-4, + the player's xVel) * 0.4, yVel 0.5; no y - 2, no
; wall nudge, no sound (the throw's down case has them) ----
im_wput:
    JSR s2_rel                ; the held thing let go
    LDY IMQK
    LDA #8
    LDX IKHV,Y
    BEQ imwp_l
    LDA #4
imwp_l:
    LDY PFACE                 ; facing left: -8 + xVel; right: 8 + xVel (8.8: MT0/MT1)
    BNE imwp_r
    STA MT2
    LDA XVL
    STA MT0
    LDA XVH
    SEC
    SBC MT2
    STA MT1
    JMP imwp_s
imwp_r:
    CLC
    ADC XVH
    STA MT1
    LDA XVL
    STA MT0
imwp_s:
    LDA #2                    ; * 0.4
    LDY #5
    JSR vscale_mt
    LDX IMI
    LDA MP0
    JSR s2_vup                ; yVel 0.5
    JSR s2_vyst               ; slot X's yVel's high byte; its ground looked for again
    LDA ESTAT,X               ; safe, alarm[2] 10 (ESTAT bit 0, bits 1-4 the steps: as
    AND #$E0                  ;   im_throw)
    ORA #$15
    STA ESTAT,X
    RTS

; ---- scrUseItem's last branch: the held item (slot HOLD - 1) thrown: 8 the way the
; player faces (+ its xVel), -3; up -9; down on the ground put down (y - 2, xVel * 0.6,
; yVel 0.5), in the air 3; a wall at head height by the throw: flat, 1 more along ----
im_throw:
    JSR imt_all
    LDA EQF                   ; the pitcher's mitt, not ducking: xVel 6 more; yVel -0.4,
    AND #4                    ;   down 6 (up: as it was); myGrav 0.1 (ESTAT bit 5: for its
    BEQ immt_r                 ;   first step, a jar, skull or die for good; an arrow's bit
    LDA PSPR                  ;   is "stuck", so not an arrow)
    CMP #SP_DUCK
    BEQ immt_r
    CMP #SP_CRAWL
    BEQ immt_r
    LDX IMI
    LDA #6
    LDY EVXH,X
    BPL immt_x
    LDA #$FA
immt_x:
    CLC
    ADC EVXH,X
    STA EVXH,X
    LDA ETYP,X
    CMP #ET_BOMB
    BCC immt_y
    CMP #ET_DAMSEL
    BEQ immt_y
    CMP #ET_ARROW
    BEQ immt_y
    LDA ESTAT,X
    ORA #$20
    STA ESTAT,X
immt_y:
    LDA KRAW
    AND #K_U
    BNE immt_r
    LDA KRAW
    AND #K_D
    BEQ immt_f
    LDA #0
    STA EVYL,X
    LDA #6
    BNE immt_s
immt_f:
    LDA #154
    STA EVYL,X
    LDA #$FF
immt_s:
    STA EVYH,X
immt_r:
    RTS
imt_all:
    JSR s2_rel                ; heavy: 4 along, yVel -2, up -4; else 8, -3, -9
    LDA ETYP,X                ; (the damsel: THROWN, stunned 120, y - 4)
    CMP #ET_DAMSEL
    BNE imt_nd
    LDA #9
    JSR dm_call
imt_nd:
    LDY IMQK
    LDA #8
    STA IMQXL
    LDA #$FD
    STA IMQXH
    LDA #$F7
    STA IMQYL
    LDA IKHV,Y
    BEQ imt_lt
    LDA #4
    STA IMQXL
    LDA #$FE
    STA IMQXH
    LDA #$FC
    STA IMQYL
imt_lt:
    LDX IMI
    LDA PFACE
    BNE imt_r
    LDA XVL                   ; left: -8 + xVel; a wall at (x - 8, y): x + 8
    STA EVXL,X
    LDA XVH
    SEC
    SBC IMQXL
    STA EVXH,X
    LDA #$F8
    LDY #0
    JSR im_psolid
    BCC imt_y
    LDX IMI
    LDA EXL,X
    CLC
    ADC #8
    STA EXL,X
    BCC imt_y
    INC EXH,X
    BCS imt_y
imt_r:
    LDA XVL                   ; right: 8 + xVel; a wall at (x + 8, y): x - 8
    STA EVXL,X
    LDA XVH
    CLC
    ADC IMQXL
    STA EVXH,X
    LDA #8
    LDY #0
    JSR im_psolid
    BCC imt_y
    LDX IMI
    LDA EXL,X
    SBC #8
    STA EXL,X
    BCS imt_y
    DEC EXH,X
imt_y:
    LDX IMI
    LDA ETYP,X                ; safe, alarm[2] 10 (scrUseItem line 606): ESTAT bit 0, and
    CMP #ET_BOMB              ;   bits 1-4 the steps left (en_anim counts them). Not an
    BCC imt_y1                ;   enemy (a caveman, the shopkeeper) or the damsel: their
    CMP #ET_DAMSEL            ;   ESTAT is their status
    BEQ imt_y1
    LDA ESTAT,X
    AND #$E0
    ORA #$15
    STA ESTAT,X
imt_y1:
    LDA #0                    ; yVel -3; up: -9
    STA EVYL,X
    LDA IMQXH
    JSR s2_vyst               ; slot X's yVel's high byte; its ground looked for again
    LDA KRAW
    AND #K_U
    BEQ imt_d
    LDA IMQYL
    STA EVYH,X
imt_d:
    LDA KRAW
    AND #K_D
    BEQ imt_head
    JSR on_ground
    LDX IMI
    BCC imt_air
    LDA EYL,X                 ; put down: y - 2, xVel * 0.6, yVel 0.5
    SBC #2
    STA EYL,X
    BCS imt_d1
    DEC EYH,X
imt_d1:
    JSR s2_vxmt               ; slot X's xVel to MT
    LDA #3
    LDY #5
    JSR vscale_mt
    LDX IMI
    LDA MP0                   ; (+-4 * 0.6 is just under 2.4 in the original's doubles:
    LDY MP1                   ;   moveTo's round(1 / frac) is 3 there, as the fraction
    CPY #2                    ;   101's; RINV takes 102 for 0.4 exactly, 2)
    BNE imt_dn
    CMP #102
    BNE imt_d2
    LDA #101
    BNE imt_d2
imt_dn:
    CPY #$FD
    BNE imt_d2
    CMP #154
    BNE imt_d2
    LDA #155
imt_d2:
    JSR s2_vup                ; slot X's xVel A:MP1's, its yVel's low byte 128, A 0
    STA EVYH,X
    RTS
imt_air:
    LDA #0                    ; in the air: yVel 3
    STA EVYL,X
    LDA #3
    STA EVYH,X
    RTS
imt_head:
    LDA EQF                   ; (not with the mitt)
    AND #4
    BNE imt_hx
    LDA PFACE                 ; a wall at (x -+ 8, y - 10): yVel 0, xVel 1 further
    BNE imt_hr
    LDA #$F8
    LDY #$F6
    JSR im_psolid
    BCC imt_hx
    LDX IMI
    LDA #0
    STA EVYL,X
    STA EVYH,X
    DEC EVXH,X
    RTS
imt_hr:
    LDA #8
    LDY #$F6
    JSR im_psolid
    BCC imt_hx
    LDX IMI
    LDA #0
    STA EVYL,X
    STA EVYH,X
    INC EVXH,X
imt_hx:
    RTS

; ---- oPlayer1 line 1573: an active enemy's box meets x - 8 .. x + 8, y .. y + 8, and the
; nearest active enemy (instance_nearest: strictly nearer, the first found) is stunned
; or dead (status 98 or 99: the caveman): carry set, X its slot. The box in CPL .. CPB
; (en_collide makes the player's again) ----
im_enlift:
    LDA PXL
    SEC
    SBC #8
    STA CPLL
    LDA PXH
    SBC #0
    STA CPLH
    LDA PXL
    CLC
    ADC #8
    STA CPRL
    LDA PXH
    ADC #0
    STA CPRH
    LDA PYL
    STA CPTL
    CLC
    ADC #8
    STA CPBL
    LDA PYH
    STA CPTH
    ADC #0
    STA CPBH
    JSR iel_find
    BCS iel_near
iel_no:
    CLC
    RTS

iel_find:                    ; the first active enemy whose box meets CPL .. CPB: X, carry
    LDX #0                    ;   set
iel_l:
    CPX NEN
    BCS iel_no
    LDA EACT,X
    BEQ iel_n
    LDY ETYP,X
    BEQ iel_n
    CPY #ET_BOMB
    BCS iel_n
    LDA EBOXB,Y
    ADC ESPR,X
    TAY
    JSR ecl_box
    BCS iel_r
iel_n:
    INX
    BNE iel_l
iel_r:
    RTS
iel_near:
    LDA #$FF
    STA IMBDL
    STA IMBDH
    STA IMBI
    LDX #0
ien_l:
    CPX NEN
    BCS ien_d
    LDA EACT,X
    BEQ ien_n
    LDY ETYP,X
    BEQ ien_n
    CPY #ET_BOMB
    BCS ien_n
    LDA EXL,X
    STA IMQXL
    LDA EXH,X
    STA IMQXH
    LDA EYL,X
    STA IMQYL
    LDA EYH,X
    STA IMQYH
    TXA
    PHA
    JSR im_cand
    PLA
    TAX
ien_n:
    INX
    BNE ien_l
ien_d:
    LDX IMBI
    BMI iel_no
    LDA ETYP,X
    CMP #ET_CAVE
    BNE iel_no
    LDA ESTAT,X
    CMP #98
    BCC iel_no
    RTS

; ---- the exit (SH_IMEXIT; oPlayer1 line 1040): global.pickupItem the held item's kind
; if it's light (it goes, no pieces: made again at the next level's start); heavy, or an
; enemy: dropped ----
im_exit:
    LDA #0
    STA CARRY
    LDX HOLD
    BEQ imx_r
    DEX
    JSR im_kind
    LDY IMQK
    LDA IKHV,Y
    BNE imx_d
    LDA IKFL,Y                ; not re-made (bit 4): the bomb let go (armed), the rest
    AND #16                   ;   gone, nothing carried (oPlayer1 lines 1094-1122)
    BEQ imx_cy
    CPY #3
    BEQ imx_d0
    JMP im_gone
imx_cy:
    INY
    STY CARRY
    JMP im_gone
imx_d:
    LDA ETYP,X                ; the damsel: through the door with the player (line 1055);
    CMP #ET_IDOL              ;   the idol: the money + 5000 (line 1044)
    BNE imx_dd
    JMP im_idmon
imx_dd:
    CMP #ET_DAMSEL
    BNE imx_d0
    LDA #12
    JMP dm_call
imx_d0:
    LDA #0
    STA HOLD
imx_r:
    RTS

; ---- a level's start (SH_IMCARRY; oLevel's create, scrHoldItem): the carried item made at
; the player's place, held; it steps from the first step (made before it) ----
im_carry:
    LDA CARRY
    BEQ imy_r
    LDA PXL
    STA IMQXL
    LDA PXH
    STA IMQXH
    LDA PYL
    STA IMQYL
    LDA PYH
    STA IMQYH
    LDA NITEM
    STA IMT0
    LDA CARRY
    SEC
    SBC #1
    JSR im_make
    LDA NITEM
    CMP IMT0
    BEQ imy_r                 ; (no slot left)
    LDA #0
    LDY CARRY                 ; (a bow: its arrows had already, ESTAT bit 5)
    CPY #KI_BOW+1
    BNE imy_n
    LDA #$20
imy_n:
    STA ESTAT,X
    INX
    STX HOLD
    LDA #WHOAMAX
    STA WHOAT
imy_r:
    RTS
IMT0       = $4F14            ; (im_carry's: NITEM before)

; ---- oEnemy's step, held (SH_ENHELD; slot EK, its EXC/EYC): x = px - 12 facing left
; (its facing 0), px - 4 right (1); y = py - 10 ducking and |xVel| < 2, else py - 12 ----
en_held:
    LDX EK
    LDA PFACE
    BNE enh_r
    LDA #0
    STA EFACE,X
    LDA #12
    BNE enh_x
enh_r:
    LDA #1
    STA EFACE,X
    LDA #4
enh_x:
    STA MT0
    LDA PXL
    SEC
    SBC MT0
    STA EXCL
    LDA PXH
    SBC #0
    STA EXCH
    LDY #12
    LDA PST
    CMP #ST_DUCK
    BNE enh_y
    LDA XVH                   ; |xVel| < 2
    BPL enh_p
    CMP #$FF
    BEQ enh_s
    CMP #$FE
    BNE enh_y
    LDA XVL
    BEQ enh_y
    BNE enh_s
enh_p:
    CMP #2
    BCS enh_y
enh_s:
    LDY #10
enh_y:
    STY MT0
    LDA PYL
    SEC
    SBC MT0
    STA EYCL
    LDA PYH
    SBC #0
    STA EYCH
    RTS

; ---- an enemy (slot X) thrown, put down: its speeds in the caveman's units. yVel
; (whole, or 0.5 put down) * 320, a new run (cv_ysetx's flags); xVel's tenths: the
; player still, 10 x its whole part (24, -24 put down), else plain ($80) ----
im_enthr:
    LDA EVYH,X
    STA MT0
    LDA #0
    BIT MT0
    BPL iet_p
    LDA #$FF
iet_p:
    STA MT1
    LDY #6
iet_s:
    ASL MT0
    ROL MT1
    DEY
    BNE iet_s
    LDA MT1
    CLC
    ADC EVYH,X
    STA MT1
    LDA EVYL,X
    BEQ iet_u
    LDA MT0
    CLC
    ADC #160
    STA MT0
    LDA MT1
    ADC #0
    STA MT1
iet_u:
    LDA MT0
    STA ECYL,X
    LDA MT1
    STA ECYH,X
    LDA #$FF
    STA ESTRT,X
    LDA ECFL,X
    AND #$DF
    ORA #64
    STA ECFL,X
    LDA XVL
    ORA XVH
    BNE ien_pl
    LDA EVXL,X
    BEQ ien_xs
    LDA EVXH,X
    CMP #2
    BNE iet_m
    LDA #24
    BNE ien_st
iet_m:
    CMP #$FD
    BNE ien_pl
    LDA #$E8
    BNE ien_st
ien_xs:                       ; xVel whole: 10 x it; else plain
    LDA EVXL,X
    BNE ien_pl
    LDA EVXH,X
    ASL A
    STA MT0
    ASL A
    ASL A
    CLC
    ADC MT0
    JMP ien_st
ien_pl:
    LDA #$80
ien_st:
    STA ECXS,X
    RTS

; ---- a held item's place (oItem line 92; the jar's and skull's own): x -+ 4 by the
; player's facing; y + 4 ducking (and slower than 2), else + 2 (+ 0 a jar or a skull);
; still. Slot EK, its EXC/EYC (en_store keeps them) ----
im_hold:
    LDX EK
    JSR im_kind
    LDY #GNKN                 ; a key, shotgun, mattock, web cannon, pistol, machete or
imh_k:                        ;   bow held faces as the player does (each object's step:
    LDA IMQK                  ;   s...Left, s...Right; let go, its look as it was)
    CMP GNK,Y
    BEQ imh_f
    DEY
    BPL imh_k
    BMI imh_g
imh_f:
    TYA                       ; its row: 6 x, + 3 facing right
    ASL A
    STA MT0
    ASL A
    ADC MT0
    LDX PFACE
    BEQ imh_gl
    ADC #3
imh_gl:
    TAY
    LDX EK
    LDA GNHB,Y
    STA EN0GLO,X
    LDA GNHB+1,Y
    STA EN0PW,X
    LDA GNHB+2,Y
    STA EN0PG,X
imh_g:
    LDA BOWN                  ; the bow drawn: its look (bank 3)
    BEQ imh_g1
    LDA #135
    JSR dm_call
imh_g1:
    LDA PXL
    LDY PFACE
    BNE imh_r
    SEC
    SBC #4
    STA EXCL
    LDA PXH
    SBC #0
    STA EXCH
    JMP imh_y
imh_r:
    CLC
    ADC #4
    STA EXCL
    LDA PXH
    ADC #0
    STA EXCH
imh_y:
    LDY IMQK
    LDA IKHY,Y
    STA MT0
    LDA PST                   ; ducking and |xVel| under 2: + 4
    CMP #ST_DUCK
    BNE imh_y1
    LDA XVH
    BPL imh_xp
    CMP #$FE
    BCC imh_y1
    BNE imh_d
    LDA XVL
    BEQ imh_y1
    BNE imh_d
imh_xp:
    CMP #2
    BCS imh_y1
imh_d:
    LDY IMQK                  ; (ducking: + 4; heavy - 2)
    LDA IKHD,Y
    STA MT0
imh_y1:
    LDX #0
    LDA MT0
    BPL imh_yp
    DEX
imh_yp:
    CLC
    ADC PYL
    STA EYCL
    TXA
    ADC PYH
    STA EYCH
    LDY IMQK                  ; less the origin
    LDA EXCL
    SEC
    SBC IKOX,Y
    STA EXCL
    BCS imh_o1
    DEC EXCH
imh_o1:
    LDA EYCL
    SEC
    SBC IKOY,Y
    STA EYCL
    BCS imh_o2
    DEC EYCH
imh_o2:
    LDX EK
    LDA ETYP,X                ; (a die keeps its speeds: oDice's held branch)
    CMP #ET_DICE
    BEQ imh_dk
    JSR s2_v0                 ; slot X at rest
imh_dk:
    RTS

im_kind:                      ; slot X's item kind: IMQK (0 rock, 1 skull, 2 jar, 3 bomb,
    LDA ETYP,X                ;   4 arrow, 5 crate, 6 chest, 7 locked chest, 8 key, 9 bomb
    LDY #5                    ;   bag, 10 rope pile, 11 bomb box); an enemy: 5 (heavy)
    CMP #ET_BOMB
    BCC imkd_f
    CMP #ET_BOMB+49           ; (TYK: the type's kind, 16-64; $FF or past it: 0)
    BCS imkd_0
    TAY
    LDA TYK-ET_BOMB,Y
    TAY
    BPL imkd_f
imkd_0:
    LDY #0
imkd_f:
    STY IMQK
    RTS

; ---- an item's box (its sprite's) meets x - 8 .. x + 8, y .. y + 8: carry set. The
; level's rocks, skulls and jars (still or moving), and bombs and arrows ----
im_reach:
    JSR im_first
    BEQ imr_s
imr_l:
    JSR im_load
    BCC imr_n
    JSR im_inrect
    BCS imr_yes
imr_n:
    JSR im_next
    BNE imr_l
imr_s:
    LDX #0
imr_sl:
    CPX NEN
    BCS imr_no
    STX IMI
    JSR im_sload
    BCC imr_sn
    JSR im_inrect
    BCS imr_yes
imr_sn:
    LDX IMI
    INX
    BNE imr_sl
imr_no:
    CLC
    RTS
imr_yes:
    SEC
    RTS

im_inrect:                    ; IMQ's box against px - 8 .. px + 8, py .. py + 8: carry
    LDY IMQK                  ;   set if they meet (all within 64 of the player)
    JSR s2_dx                 ; dx = x - px, within -64 .. 63
    JSR im_near64
    BCS imi_no
    JSR s2_dy                 ; the thing's y less the player's (Y low, A high)
    JSR im_near64y
    BCS imi_no
    LDY IMQK
    CPY #12                   ; (the damsel, always a slot: her box by her sprite)
    BEQ imi_dm
    LDA MT0                   ; x + x0 <= px + 8 and x + x1 >= px - 8 (dx + 128 form)
    CLC
    ADC IKX0,Y
    EOR #$80
    CMP #137
    BCS imi_no
    LDA MT0
    ADC IKX1,Y
    EOR #$80
    CMP #120
    BCC imi_no
    LDA MT1                   ; y + y0 <= py + 8 and y + y1 >= py
    CLC
    ADC IKY0,Y
    EOR #$80
    CMP #137
    BCS imi_no
    LDA MT1
    ADC IKY1,Y
    EOR #$80
    CMP #128
    BCC imi_no
    RTS
imi_no:
    CLC
    RTS
imi_dm:
    LDX IMI
    LDY EAL1,X
    LDA MT0
    CLC
    ADC IMDX0,Y
    EOR #$80
    CMP #137
    BCS imi_no
    LDA MT0
    ADC IMDX1,Y
    EOR #$80
    CMP #120
    BCC imi_no
    LDA MT1
    CLC
    ADC IMDY0,Y
    EOR #$80
    CMP #137
    BCS imi_no
    LDA MT1
    ADC IMDY1,Y
    EOR #$80
    CMP #128
    RTS                       ; (carry set: they meet)
IMDX0:                        ; her sprites' boxes from (x, y) (src/damsel.asm's DS_*)
    .byte $FA,$F9,$FA,$F8,$FA,$F9,$F9,$F8,$F8,$FA,$FA,$FA,$F8
IMDX1:
    .byte $05,$07,$07,$07,$06,$05,$07,$07,$07,$06,$05,$05,$06
IMDY0:
    .byte $F8,$F8,$F8,$F8,$F8,$F8,$F9,$FD,$FE,$F9,$F8,$F8,$F8
IMDY1:
    .byte $07,$07,$07,$07,$06,$07,$07,$06,$07,$06,$07,$07,$07

im_near64:                    ; A:MT0 a 16-bit difference: carry clear if -64 .. 63
    LDY MT0
im_near64y:                   ; (A high, Y low)
    CMP #0
    BEQ imn_p
    CMP #$FF
    BNE imn_far
    CPY #$C0
    BCC imn_far
    CLC
    RTS
imn_p:
    CPY #64
    RTS
imn_far:
    SEC
    RTS

; ---- the nearest item (instance_nearest from x, y: the first made of equals): IMBI,
; carry set if any within 31 (one in reach is within 13) ----
im_nearest:
    LDA #$FF
    STA IMBDL
    STA IMBDH
    STA IMBI
    JSR im_first
    BEQ imnr_s
imnr_l:
    JSR im_load
    BCC imnr_n
    LDA IMI
    JSR im_cand
imnr_n:
    JSR im_next
    BNE imnr_l
imnr_s:
    LDX #0
imnr_sl:
    CPX NEN
    BCS imnr_e
    STX IMI
    JSR im_sload
    BCC imnr_sn
    LDA IMI
    ORA #$80
    JSR im_cand
imnr_sn:
    LDX IMI
    INX
    BNE imnr_sl
imnr_e:
    LDA IMBI
    CMP #$FF
    BEQ imnr_no
    SEC
    RTS
imnr_no:
    CLC
    RTS

im_cand:                      ; IMQ (number A) nearer than the nearest so far?
    PHA
    JSR s2_dx                 ; the thing's x less the player's (MT0, A)
    LDY MT0
    JSR tr_near
    BCS imc_no
    JSR s2_dy                 ; the thing's y less the player's (Y low, A high)
    JSR tr_near
    BCS imc_no
    LDA MT0
    JSR s2_abs                ; |A| squared, low (Y |A|)
    STA MT2
    LDA SQH,Y
    STA MT3
    LDA MT1
    JSR s2_abs                ; |A| squared, low (Y |A|)
    CLC
    ADC MT2
    STA MT2
    LDA SQH,Y
    ADC MT3
    STA MT3
    LDA MT2                   ; strictly nearer (equals: the first, found first)
    CMP IMBDL
    LDA MT3
    SBC IMBDH
    BCS imc_no
    LDA MT2
    STA IMBDL
    LDA MT3
    STA IMBDH
    PLA
    STA IMBI
    JMP s2_imt                ; (its place, for the solid test)
imc_no:
    PLA
    RTS
IMTXL      = $4F14            ; (the nearest's place: things.asm's TRM*, never at once)
IMTXH      = $4F15
IMTYL      = $4F16
IMTYH      = $4F17

im_qsolid:                    ; the nearest's place (IMT) in a solid: carry set
    LDA IMTXL
    STA MT0
    LDA IMTXH
    STA MT1
    LDA IMTYL
    STA MT2
    LDA IMTYH
    STA MT3
    JMP im_solid
im_psolid:                    ; (px + A, py + Y) in a solid (A, Y signed): carry set
    STA MT0
    STY MT2
    LDX #0
    TAY
    BPL imp_x
    DEX
imp_x:
    LDA MT0
    CLC
    ADC PXL
    STA MT0
    TXA
    ADC PXH
    STA MT1
    LDX #0
    LDA MT2
    BPL imp_y
    DEX
imp_y:
    CLC
    ADC PYL
    STA MT2
    TXA
    ADC PYH
    STA MT3
im_solid:                    ; (MT0/MT1, MT2/MT3) in a solid: a push block (x .. x + 15, y
    LDX NBK                   ;   alike), or the logic map's bit 0
imo_l:
    DEX
    BMI imo_map
    LDA MT0
    SEC
    SBC BKXL,X
    TAY
    LDA MT1
    SBC BKXH,X
    BNE imo_l
    CPY #16
    BCS imo_l
    LDA MT2
    SEC
    SBC BKYL,X
    TAY
    LDA MT3
    SBC BKYH,X
    BNE imo_l
    CPY #16
    BCS imo_l
    SEC
    RTS
imo_map:
    LDA MT1                   ; x / 16
    BMI ims_no
    LSR A
    ROR MT0
    LSR A
    ROR MT0
    LSR A
    ROR MT0
    LSR A
    ROR MT0
    CMP #0                    ; (the high byte's rest: none)
    BNE ims_no
    LDA MT0
    CMP #LW
    BCS ims_no
    STA MT0
    LDA MT3                   ; y / 16
    BMI ims_no
    LSR A
    ROR MT2
    LSR A
    ROR MT2
    LSR A
    ROR MT2
    LSR A
    ROR MT2
    CMP #0
    BNE ims_no
    LDX MT2
    CPX #LH
    BCS ims_no
    LDA LMROWLO,X
    STA PTR3
    LDA LMROWHI,X
    STA PTR3+1
    LDY MT0
    LDA (PTR3),Y
    LSR A
    RTS
ims_no:
    CLC
    RTS

; ---- the level's things: the rocks, skulls and jars (moved ones through their slot) ----
im_first:                     ; PTR2 to the first thing, IMN their count, IMI 0: Z set if
    JMP s2_goff               ; none
im_next:                      ; the next: Z set past the last
    LDA PTR2
    CLC
    ADC #6
    STA PTR2
    BCC imx_c
    INC PTR2+1
imx_c:
    INC IMI
    DEC IMN
    RTS
im_load:                      ; (PTR2) a rock, skull or jar still in the list: IMQ, carry
    LDY #0                    ;   set (a moved one is found among the slots)
    LDA (PTR2),Y
    CMP #IGOKN                ; (its kind + 1 by table, 0: not an item)
    BCS iml_no
    TAX
    LDA IGOK,X
    BNE iml_k
iml_no:
    CLC
    RTS
iml_k:
    TAX
    DEX
iml_f:
    STX IMQK
    JSR im_tplace             ; x = 16 cx + dx, y = 16 cy + dy
    SEC
    RTS
im_ptr:                       ; PTR2 to GOFF entry IMI (6 bytes each)
    LDA #<GOFF
    STA PTR2
    LDA #>GOFF
    STA PTR2+1
    LDX IMI
    BEQ imp_r
imp_l:
    LDA PTR2
    CLC
    ADC #6
    STA PTR2
    BCC imp_n
    INC PTR2+1
imp_n:
    DEX
    BNE imp_l
imp_r:
    RTS
im_m16:                       ; A * 16: A low, X high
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
im_addx:                      ; IMQX += A (signed)
    PHA
    CLC
    ADC IMQXL
    STA IMQXL
    PLA
    BPL imax_p
    LDA IMQXH
    ADC #$FF
    STA IMQXH
    RTS
imax_p:
    LDA IMQXH
    ADC #0
    STA IMQXH
    RTS
im_addy:
    PHA
    CLC
    ADC IMQYL
    STA IMQYL
    PLA
    BPL imay_p
    LDA IMQYH
    ADC #$FF
    STA IMQYH
    RTS
imay_p:
    LDA IMQYH
    ADC #0
    STA IMQYH
    RTS

im_sload:                     ; slot X an item (rock, skull, jar, bomb, arrow): IMQ,
    LDA ETYP,X                ;   carry set
    CMP #ET_BOMB
    BCC isl_no
    CMP #ET_BOMB+49
    BCS isl_no
    TAY                       ; (TYK: the type's kind)
    LDA TYK-ET_BOMB,Y
    BMI isl_no
    TAY
    LDA ETYP,X
    BCC ims_f
isl_no:
    CLC
    RTS
ims_f:
    CMP #ET_DAMSEL            ; (a damsel through the exit: canPickUp false)
    BNE ims_f1
    LDA ECFL,X
    AND #16
    BEQ ims_f1
    CLC
    RTS
ims_f1:
    STY IMQK
    LDA EXL,X
    CLC
    ADC IKOX,Y
    STA IMQXL
    LDA EXH,X
    ADC #0
    STA IMQXH
    LDA EYL,X
    CLC
    ADC IKOY,Y
    STA IMQYL
    LDA EYH,X
    ADC #0
    STA IMQYH
    SEC
    RTS

; ---- the thing at (PTR2) (number IMI, IMQ loaded) made a slot (SH_IMCONV): x, y less
; the origin, still, active; its entry kind + $80, the slot in its spare byte; its still
; sprite hidden. X the slot, carry clear; carry set: no slot ----
im_conv:
    JSR en_new
    BCC imcv_go
    RTS                       ; (no slot free: carry set)
imcv_go:
    LDA #1                    ; (the sparkle: its goods looked at again)
    STA SPKQ
    JSR s2_ikx                ; slot X: kind IMQK's type, its x
    STA MT0
    JSR s2_xh                 ; slot X's x's high byte
    STA MT1
    LDA IMQYL
    SEC
    SBC IKOY,Y
    STA EYL,X
    STA MT2
    JSR s2_yh                 ; slot X's y's high byte
    STA MT3
    LDA #$FF
    STA ESTRT,X
    LDA #1
    STA EACT,X
    STA EHP,X
    LDA IMI
    STA ECNT,X
    JSR s2_art                ; slot X's art from kind Y; a thing more
    LDY #1
    LDA ETYP,X                ; a die: its var is its value (1-6: the generator's t_d),
    CMP #ET_DICE              ;   kept in EFACE bits 0-2; its face sDice1's look + 2
    BNE imcv_gd               ;   (value - 1) (area.DICE_KEYS: side by side)
    LDA (PTR2),Y
    STA EFACE,X
    ASL A
    CLC
    ADC EN0GLO,X
    SEC
    SBC #2
    STA EN0GLO,X
    JMP imcv_mv
imcv_gd:
    LDA (PTR2),Y              ; its var: 1 one of a shop's goods (scrShopItemsGen's
    CMP #2                    ;   forSale), kept in EFACE bit 7 (cleared below unless
    BNE imcv_g1               ;   the shop deals); 2 the dice house's prize
    LDA #$40                  ;   (inDiceHouse: cost > 0, not for sale), EFACE bit 6
    BNE imcv_st
imcv_g1:
    LSR A
    LDA #0
    ROR A
imcv_st:
    STA EFACE,X
imcv_mv:
    TXA                       ; the entry: moved, its slot
    STA (PTR2),Y
    LDY #0
    LDA (PTR2),Y
    ORA #$80
    STA (PTR2),Y
    STX IMI
    LSR MT1                   ; its still sprite: x / 2 (the table's), y
    ROR MT0
    LDA #24
    JSR b0_call
    LDX IMI
    LDA EFACE,X               ; a shop's goods: for sale while the shop deals
    BPL imcv_c
    JSR im_shopok
    BCS imcv_c
    LDA #0
    STA EFACE,X
imcv_c:
    CLC
imcv_r:
    RTS

; ---- a level's start: the level's own art (A1): the boulder's columns if it has a tiki
; head, the skeleton's if it has fake bones, into MARIA's block $60 from column LVART: over
; the giant spider's, or over the caveman's in a level with a giant spider (never both:
; src/gen.asm gen_cap). Unpacked to $6FC0 (free from GFLG's end to $7340) one at a time ----
LVABUF     = $6FC0
lv_art:
    LDA #<GOFF
    STA PTR2
    LDA #>GOFF
    STA PTR2+1
    LDA #0
    STA LVT0                    ; bit 0 a giant spider, 1 a tiki head, 2 fake bones
    LDX GNOFF
    BEQ lva_b
lva_l:
    LDY #0
    LDA (PTR2),Y
    LDY #1
    CMP #GO_GIANTSPIDER
    BEQ lva_f
    INY
    CMP #GO_TIKI
    BEQ lva_f
    LDY #4
    CMP #GO_FAKEBONES
    BNE lva_n
lva_f:
    TYA
    ORA LVT0
    STA LVT0
lva_n:
    LDA PTR2
    CLC
    ADC #6
    STA PTR2
    BCC lva_c
    INC PTR2+1
lva_c:
    DEX
    BNE lva_l
lva_b:
    LDA #LVA_GS
    LSR LVT0
    BCC lva_s
    LDA #LVA_CV
lva_s:
    STA LVART
    LSR LVT0
    BCC lva_k
    LDX #0
    JSR lva_put
lva_k:
    LSR LVT0
    BCC lva_r
    LDX #1
lva_put:                        ; the boulder's (X 0), the skeleton's (1)
    LDA LVA_NT,X
    STA LVT1
    LDA LVA_CT,X
    CLC
    ADC LVART
    PHA
    LDA LVA_LT,X
    STA PKSRC
    LDA LVA_HT,X
    STA PKSRC+1
    LDA #<LVABUF
    STA PKDST
    LDA #>LVABUF
    STA PKDST+1
    JSR pk_lz
    PLA
    STA PTR
    LDA #<LVABUF
    STA PTR2
    LDA #>LVABUF
    STA PTR2+1
lva_o:                          ; a column: 16 bytes, page 0 ($E0: MARIA's $60) up
    LDA #$E0
    STA PTR+1
    LDY #0
    LDX #0
lva_w:
    LDA (PTR2),Y
    STA (PTR,X)
    INC PTR+1
    INY
    CPY #16
    BNE lva_w
    LDA PTR2
    CLC
    ADC #16
    STA PTR2
    BCC lva_i
    INC PTR2+1
lva_i:
    INC PTR
    DEC LVT1
    BNE lva_o
lva_r:
    RTS
LVA_LT:
    .byte <LVA_B, <LVA_S
LVA_HT:
    .byte >LVA_B, >LVA_S
LVA_NT:
    .byte LVA_BN, LVA_SN
LVA_CT:
    .byte LVA_BC, LVA_SC

; ---- a level's start (bank 3's kz_art; SKSTY the shop's type): what is for sale found
; (spk_init), then a kissing parlour's frames (6: KZART) to MARIA's RAM block $40, page by
; page from their column (the CPU writes her RAM through $C000-$FFFF). Only what never
; straddles two zones may be there: below the block she reads an open bus ----
shop_art:
    JSR lv_art
    JSR spk_init
    LDA SKSTY
    CMP #6
    BNE sha_r
    LDA #<KZART
    STA PTR2
    LDA #>KZART
    STA PTR2+1
    LDA #KZC0
    STA PTR
    LDA #$C0
    STA PTR+1
    LDX #16
sha_p:
    LDY #0
sha_c:
    LDA (PTR2),Y
    STA (PTR),Y
    INY
    CPY #KZN
    BCC sha_c
    TYA
    CLC
    ADC PTR2
    STA PTR2
    BCC sha_n
    INC PTR2+1
sha_n:
    INC PTR+1
    DEX
    BNE sha_p
sha_r:
    RTS

; ---- the sparkle over what is for sale (oItem's and oDamsel's draw: cost > 0:
; sSmallCollect, frame cimg 0-9, one a step, at (x, y - 12)). A level's start: the goods
; still on the shelf (GOFF: kinds 14-33, var 1 the goods, 2 the dice house's prize). Its
; pictures: window block $80 from column SPC0, three of 7 columns, each its one column
; every second one (goods stand 16 pixels apart) ----
spk_init:
    LDA #0
    STA SPKN
    STA SPKC
    LDA SKCRIME                 ; (a crime: nothing costs anything)
    BEQ spi_g
    RTS
spi_g:
    LDA #<GOFF
    STA PTR2
    LDA #>GOFF
    STA PTR2+1
    LDX GNOFF
    BEQ spi_p
spi_l:
    LDY #0
    LDA (PTR2),Y
    CMP #14
    BCC spi_n
    CMP #34
    BCS spi_n
    INY
    LDA (PTR2),Y
    BEQ spi_n
    CMP #3
    BCS spi_n
    LDY SPKN
    CPY #4
    BCS spi_n
    LDA PTR2
    STA SPKPL,Y
    LDA PTR2+1
    STA SPKPH,Y
    INC SPKN
    CPY #1                      ; (the first: carry clear)
    LDY #2
    LDA (PTR2),Y
    BCC spi_x
    CMP SPKX
    BCS spi_y
spi_x:
    STA SPKX
spi_y:
    INY                         ; y - 16 of 16 row + 10 (theirs: + 8 to + 12)
    LDA (PTR2),Y
    STA MT0
    LDA #0
    STA SPKYH
    LDA MT0
    LDY #4
spi_16:
    ASL A
    ROL SPKYH
    DEY
    BNE spi_16
    SEC
    SBC #6
    STA SPKYL
    BCS spi_n
    DEC SPKYH
spi_n:
    LDA PTR2
    CLC
    ADC #6
    STA PTR2
    BCC spi_c
    INC PTR2+1
spi_c:
    DEX
    BNE spi_l
spi_p:
    LDA #1
    STA SPKQ
    LDA #0
    STA SPKS
    LDA SKSTY                   ; (a kissing parlour: her)
    CMP #6
    BNE spi_r
    LDA SPKN
    ORA #$80
    STA SPKN
spi_r:
    RTS

; ---- (SH_IMFREE) a shopkeeper angered (oShopkeeper line 400: every item's cost 0): the
; level's still bags, rope piles and bomb boxes (a shop's: never picked up while for sale)
; made slots, picked up by touch from now on (im_bags) ----
im_free:
    LDX #0                    ; the goods' slots: no longer for sale
imfs_l:
    CPX NEN
    BCS imfs_d
    LDA EFACE,X
    AND #$7F
    STA EFACE,X
    INX
    BCC imfs_l
imfs_d:
    JSR im_first
    BEQ imfb_r
imfb_l:
    LDY #0
    LDA (PTR2),Y
    LDX #9                    ; (their kinds: 9, 10, 11)
    CMP #GO_BOMBBAG
    BEQ imfb_k
    INX
    CMP #GO_ROPEPILE
    BEQ imfb_k
    INX
    CMP #GO_BOMBBOX
    BNE imfb_n
imfb_k:
    JSR iml_f
    LDA PTR2                  ; (im_conv keeps neither PTR2 nor IMI)
    PHA
    LDA PTR2+1
    PHA
    LDA IMI
    PHA
    JSR im_conv
    PLA
    STA IMI
    PLA
    STA PTR2+1
    PLA
    STA PTR2
imfb_n:
    JSR im_next
    BNE imfb_l
imfb_r:
    RTS

im_cvp:                       ; (SH_IMCVP) the thing at (PTR2) a slot: X, carry clear
    JSR im_load
    BCC imcp_no
    JMP im_conv
imcp_no:
    SEC
    RTS

; ---- the loose ones (after a blast, at a level's start: TRCHK): a rock, skull or jar
; with nothing under it moves (its slot made) ----
im_check:
    JSR im_first
    BNE imck_l
imck_r:
    RTS
imck_n:                       ; (im_next, in place; IMI when one is loaded)
    LDA PTR2
    CLC
    ADC #6
    STA PTR2
    BCC imck_nc
    INC PTR2+1
imck_nc:
    DEC IMN
    BEQ imck_r
imck_l:
    LDY #2                    ; outside the blast's cells: as it was
    LDA (PTR2),Y
    CMP BRX0
    BCC imck_n
    CMP BRX1
    BEQ imck_y
    BCS imck_n
imck_y:
    INY
    LDA (PTR2),Y
    CMP BRY0
    BCC imck_n
    CMP BRY1
    BEQ imck_ld
    BCS imck_n
imck_ld:
    LDY #2                    ; (past the level's right edge, as a jar can be: still for
    LDA (PTR2),Y              ;   good, as the original never activates it)
    CMP #LW
    BCS imck_n
    JSR im_load
    BCC imck_n
    LDA GNOFF                 ; its number (carry set)
    SBC IMN
    STA IMI
    LDY IMQK                  ; (the damsel: always a slot)
    LDA IKFL,Y
    AND #4
    BNE imck_cv
    LDA IMQXL                 ; its bounds at x, y less the origin: isCollisionBottom(1)
    SEC
    SBC IKOX,Y
    STA EXCL
    LDA IMQXH
    SBC #0
    STA EXCH
    LDA IMQYL
    SEC
    SBC IKOY,Y
    STA EYCL
    LDA IMQYH
    SBC #0
    STA EYCH
    LDA EXCL
    EOR #$FF
    STA ECKXL
    LDA #0
    STA EBIG
    LDA IKT,Y
    JSR s2_box                ; kind A's box to EBL .. EBB
    JSR en_near               ; (the push blocks about it: one may hold it up)
    JSR ecol_bot              ; nothing under it: it falls
    BEQ imck_cv
    JSR ecol_left             ; a wall on one side only: pushed off it
    STA MT3
    JSR ecol_right
    CMP MT3
    BNE imck_cv
    LDY IMQK                  ; (the jar's and skull's own step) a pixel sunk into the
    LDA IKFL,Y                ;   floor (isCollisionBottom(0)): up
    AND #1
    BEQ imck_r0
    LDA EBB
    SEC
    SBC #1
    JSR eline_h
    BNE imck_cv
imck_r0:
    LDY IMQK                  ; (oItem's: a rock, a crate ..; the jar's) its place in a
    LDA IKFL,Y                ;   solid
    AND #2
    BEQ imck_nj
    LDX IKOX,Y
    LDA IKOY,Y
    TAY
    TXA
    JSR ept_solid
    BEQ imck_nj
imck_cv:
    LDA PTR2                  ; (im_conv keeps neither PTR2 nor IMI)
    PHA
    LDA PTR2+1
    PHA
    JSR im_conv
    BCS imck_pl
    LDY IMQK                  ; the damsel's slot: a shop's? then her create
    LDA IKFL,Y
    AND #4
    BEQ imck_pl
    LDA IMN
    PHA
    JSR im_dmshop
    PLA
    STA IMN
    LDA #18
    JSR dm_call
imck_pl:
    PLA
    STA PTR2+1
    PLA
    STA PTR2
imck_nj:
    JMP imck_n

; ---- the damsel slot X a shop's (the Kissing shop's: a shopkeeper in her room; shop
; rooms hold nothing else): status SLAVE (5), as the room's maker sets it. X kept ----
im_dmshop:
    STX IMBI
    LDA EXL,X                 ; her room: column (cx - 1) / 10, row (cy - 1) / 8
    CLC
    ADC #8
    STA MT0
    LDA EXH,X
    ADC #0
    STA MT1
    JSR cell_of
    JSR imd_rx
    STA IMBDL
    LDX IMBI
    LDA EYL,X
    CLC
    ADC #8
    STA MT0
    LDA EYH,X
    ADC #0
    STA MT1
    JSR cell_of
    JSR imd_ry
    STA IMBDH
    JSR im_first
    BEQ imd_r
imd_l:
    LDY #0
    LDA (PTR2),Y
    CMP #GO_SHOPKEEPER
    BNE imd_n
    LDY #2
    LDA (PTR2),Y
    JSR imd_rx
    CMP IMBDL
    BNE imd_n
    LDY #3
    LDA (PTR2),Y
    JSR imd_ry
    CMP IMBDH
    BNE imd_n
    LDX IMBI
    LDA #5
    STA ESTAT,X
    RTS
imd_n:
    JSR im_next
    BNE imd_l
imd_r:
    LDX IMBI
    RTS
imd_rx:                       ; A = (A - 1) / 10
    SEC
    SBC #1
    LDY #0
imdx_l:
    CMP #10
    BCC imdx_r
    SBC #10
    INY
    BNE imdx_l
imdx_r:
    TYA
    RTS
imd_ry:                       ; A = (A - 1) / 8
    SEC
    SBC #1
    LSR A
    LSR A
    LSR A
    RTS

; ==========================================================================
; Chests, crates, the locked chest and its key; the bags from crates.
; ==========================================================================
FLX0       = $F9              ; (a flare crate's box from x, y: sFlareCrate)
FLX1       = 6
FLY0       = $FA
FLY1       = 7

; ---- (px, py) in a chest, a crate or a flare crate (collision_point): carry set ----
im_onchest:
    LDA #GO_CHEST
    JSR im_findpt
    BCS imo_r
    LDA #GO_CRATE
    JSR im_findpt
    BCS imo_r
    LDA #GO_FLARECRATE
    BCC im_findpt
imo_r:
    RTS

; ---- the first thing of GOFF code A (still, or moved: its slot) whose box holds the
; player's point: carry set, PTR2 its entry, IMI its number, IMQ its place, X its slot
; ($FF still) ----
im_findpt:
    STA IMQK
    JSR s2_goff               ; PTR2 = the things, IMI 0, IMN their count
    BNE imf_l
    CLC
    RTS
imf_l:
    LDY #0
    LDA (PTR2),Y
    AND #$7F
    CMP IMQK
    BNE imf_n
    LDA (PTR2),Y
    BMI imf_mv
    JSR im_tplace             ; still: its place from the entry
    LDX #$FF
    BNE imf_t
imf_mv:
    LDY #1
    LDA (PTR2),Y
    TAX
    LDA EXL,X                 ; moved: the slot's + the origin
    CLC
    ADC #8
    STA IMQXL
    LDA EXH,X
    ADC #0
    STA IMQXH
    LDA EYL,X
    CLC
    ADC #8
    STA IMQYL
    LDA EYH,X
    ADC #0
    STA IMQYH
imf_t:
    STX IMBI
    JSR im_ptbox
    BCC imf_n
    LDX IMBI
    RTS
imf_n:
    LDA PTR2
    CLC
    ADC #6
    STA PTR2
    BCC imf_c
    INC PTR2+1
imf_c:
    INC IMI
    DEC IMN
    BNE imf_l
    CLC
    RTS

im_tplace:                    ; the entry at PTR2's place: IMQ
    LDY #2
    LDA (PTR2),Y
    JSR im_m16
    STA IMQXL
    STX IMQXH
    LDY #4
    LDA (PTR2),Y
    JSR im_addx
    LDY #3
    LDA (PTR2),Y
    JSR im_m16
    STA IMQYL
    STX IMQYH
    LDY #5
    LDA (PTR2),Y
    JMP im_addy

im_ptbox:                     ; the player's point in the box of the thing (code IMQK) at
    LDA PXL                   ;   IMQ: carry set (x0 <= dx <= x1, y alike)
    SEC
    SBC IMQXL
    STA MT0
    LDA PXH
    SBC IMQXH
    LDY MT0
    JSR im_near64y
    BCS imp_no
    LDA PYL
    SEC
    SBC IMQYL
    STA MT1
    LDA PYH
    SBC IMQYH
    LDY MT1
    JSR im_near64y
    BCS imp_no
    LDA IMQK                  ; its box
    LDX #6
    CMP #GO_CHEST
    BEQ imp_k
    LDX #5
    CMP #GO_CRATE
    BEQ imp_k
    LDA #FLX0
    STA MT2
    LDA #FLX1
    STA MT3
    LDA #FLY0
    LDY #FLY1
    BNE imp_b
imp_k:
    LDA IKX0,X
    STA MT2
    LDA IKX1,X
    STA MT3
    LDY IKY1,X
    LDA IKY0,X
imp_b:
    STY IMBDH                 ; (y1)
    STA IMBDL                 ; (y0)
    LDA MT0                   ; x0 <= dx <= x1 (dx + 128 form)
    EOR #$80
    STA MT0
    LDA MT2
    EOR #$80
    CMP MT0
    BEQ imp_x1
    BCS imp_no
imp_x1:
    LDA MT3
    EOR #$80
    CMP MT0
    BCC imp_no
    LDA MT1
    EOR #$80
    STA MT1
    LDA IMBDL
    EOR #$80
    CMP MT1
    BEQ imp_y1
    BCS imp_no
imp_y1:
    LDA IMBDH
    EOR #$80
    CMP MT1
    BCC imp_no
    RTS
imp_no:
    CLC
    RTS

; ---- up with the attack (lines 834-940): a chest opened, else a crate, else a flare
; crate; each takes the attack away (kAttackPressed = false) ----
im_open:
    LDA #GO_CHEST
    JSR im_findpt
    BCC imo_cr
    LDY #SX_CHEST             ; (open already: counted too, as the original does)
    JSR st_inc
    CPX #$FF                  ; closed?
    BEQ imo_cs
    LDA EFACE,X
    BNE imo_cr
    LDA #1
    STA EFACE,X
    LDA CHOPEN                ; (its look: open)
    STA EN0GLO,X
    LDA CHOPEN+1
    STA EN0PW,X
    LDA CHOPEN+2
    STA EN0PG,X
    JMP imo_ch
imo_cs:
    LDY #1
    LDA (PTR2),Y
    CMP #$80
    BEQ imo_cr
    LDA #$80
    STA (PTR2),Y
    LDA #6
    JSR im_reskin
imo_ch:
    JSR im_chest
    JMP imo_take
imo_cr:
    LDA #GO_CRATE
    JSR im_findpt
    BCC imo_fl
    LDY #SX_CRATE
    JSR st_inc
    JSR im_crate
    JMP imo_take
imo_fl:
    LDA #GO_FLARECRATE
    JSR im_findpt
    BCC imo_rt
    STX IMBI
    LDA #SN_PICKUP            ; (sound)
    JSR sfx_req
    LDA #3                    ; three flares at its place: xVel rand(0,3) - rand(0,3),
imof_l:                       ;   yVel -rand(1,3)
    PHA
    JSR im_rr
    PHA
    LDA #3
    JSR lr_rand
    EOR #$FF
    PHA
    LDA #IK_FLARE
    JSR im_make
    PLA
    BCS imof_n                ; (no slot left)
    STA EVYH,X
    PLA
    STA EVXH,X
    BCC imof_x
imof_n:
    PLA
imof_x:
    PLA
    SEC
    SBC #1
    BNE imof_l
    LDA #0                    ; the crate gone, held or not, its alarm too (W1)
    STA FLAL
    JSR imcr_gone
imo_take:
    LDA KPRS
    AND #$FF-K_I
    STA KPRS
imo_rt:
    RTS

; ---- a chest opened at IMQ: rand(1,12) a lit bomb (alarm[1] 40); else rand(3,4) small
; gems and, rand(1,4), a big one; each xVel rand(0,3) - rand(0,3), yVel -2 ----
im_chest:
    LDA #SN_CHESTOPEN               ; (sound)
    JSR sfx_req
    LDA #12
    JSR lr_rand
    BNE imch_g
    JSR im_rr                 ; (its xVel)
    PHA
    JSR en_new
    PLA
    BCS imch_r
    STA EVXH,X
    LDA #ET_BOMB
    STA ETYP,X
    LDA IMQXL
    SEC
    SBC #4
    STA EXL,X
    JSR s2_xh                 ; slot X's x's high byte
    LDA IMQYL
    SEC
    SBC #4
    STA EYL,X
    JSR s2_yh                 ; slot X's y's high byte
    LDA #$FE
    STA EVYH,X
    LDA #40                   ; alarm[1] 40; image_speed 1 (the fast fuse)
    STA EAL1,X
    LDA #1
    STA ESPR,X
    STA EACT,X
    LDA #$FF
    STA ESTRT,X
    LDA #$80                  ; (made in the player's step: its own from the next)
    STA ESTAT,X
    LDA BMGLO
    STA EN0GLO,X
    LDA BMPW
    STA EN0PW,X
    LDA BMPG
    STA EN0PG,X
    INC NITEM
imch_r:
    RTS
imch_g:
    LDA #2                    ; rand(3,4) small gems: rand(1,3) an emerald (kind 7), a
    JSR lr_rand               ;   sapphire, a ruby
    CLC
    ADC #3
    STA IMN
imch_l:
    LDA #3
    JSR lr_rand
    CLC
    ADC #7
    JSR im_gem
    DEC IMN
    BNE imch_l
    LDA #4                    ; rand(1,4) == 1: a big one (emerald 4, sapphire 3, ruby 2)
    JSR lr_rand
    BNE imch_r
    LDA #3
    JSR lr_rand
    STA MT0
    LDA #4
    SEC
    SBC MT0
im_gem:                       ; a treasure of kind A at IMQ: xVel rand(0,3) - rand(0,3),
    STA TRMK                  ;   yVel -2, new this step
    JSR im_rr
    STA TRMVX
    LDA #$FE
    STA TRMVY
    LDA IMQXL
    STA TRMXL
    LDA IMQXH
    STA TRMXH
    LDA IMQYL
    STA TRMYL
    LDA IMQYH
    STA TRMYH
    JSR tr_make
    BCS img_r
    LDA #$80
    STA ESTAT,X
img_r:
    RTS
im_rr:                        ; rand(0,3) - rand(0,3)
    LDA #4
    JSR lr_rand
    STA MT3
    LDA #4
    JSR lr_rand
    STA MT2
    LDA MT3
    SEC
    SBC MT2
    RTS

; ---- a crate opened at IMQ (its entry PTR2, its slot X or $FF): rand(1,N) == 1 in turn
; (CRT: 18 items, then rand(1,2) a rope pile, else a bomb bag); the bomb box (the 15th),
; the rope pile and the bomb bag made (the rest not yet); the crate gone ----
im_crate:
    LDA #SN_PICKUP               ; (sound)
    JSR sfx_req
    STX IMBI
    LDA #0
    STA IMN
imcr_l:
    LDA #1                    ; the level stream's next: s
    JSR lr_rand
    LDX IMN
    LDA CRTH,X                ; s <= 65535 / N: a hit
    CMP LRNH
    BCC imcr_n
    BNE imcr_hit
    LDA LRNL
    CMP CRTL,X
    BEQ imcr_hit
    BCC imcr_hit
imcr_n:
    INC IMN
    LDA IMN
    CMP #19
    BCC imcr_l
    LDA #9                    ; (the last: a bomb bag)
    BNE imcr_mk
imcr_hit:
    LDX IMN                   ; the roll's kind (CRTK: the jetpack .. the parachute, a
    LDA CRTK,X                ;   rope pile)
imcr_mk:
    JSR im_make
imcr_gone:
    LDX IMBI                  ; the crate gone (held: no longer)
    CPX #$FF
    BEQ imcr_st
    JMP im_gone
imcr_st:
    JMP s2_hide               ; the thing at (PTR2) gone

; ---- (SH_PRIZE: bank 3's dc_result, a seven; oShopkeeper lines 236-256) the dice
; house's prize: the still one (its entry's byte 2) made a slot; the first item slot
; marked (EFACE bit 6; en_new puts a new slot past the rest, so the new prize is never
; the one found): two poofs, a new high-end item at its place (marked), then the won
; one 32 toward the player, two poofs, no longer marked (cost 0) ----
im_prize:
    JSR im_first
    BEQ imz_s
imz_g:
    LDY #0
    LDA (PTR2),Y
    BEQ imz_gn
    BMI imz_gn
    INY
    LDA (PTR2),Y
    CMP #2
    BNE imz_gn
    JSR im_cvp                ; (its slot: EFACE bit 6, im_conv's; not an item, as the
    BCC imz_s                 ;   Kali head, whose byte 2 is its look: the next)
imz_gn:
    JSR im_next
    BNE imz_g
imz_s:
    LDX #0
imz_l:
    CPX NEN
    BCS imz_r
    LDA ETYP,X
    CMP #ET_ROCK              ; (the items' slots: 24 on)
    BCC imz_n
    LDA EFACE,X
    AND #$40
    BNE imz_won
imz_n:
    INX
    BNE imz_l
imz_r:
    RTS
imz_won:
    STX IMBI
    JSR im_sload              ; its place: IMQ
    JSR imz_poof
    LDA #0                    ; scrGenerateItem(x, y, 1): rand(1,N) == 1 in turn (HIL,
    STA IMN                   ;   HIH: s <= 65535 / N), else a bomb box
imzh_l:
    LDA #1
    JSR lr_rand
    LDX IMN
    LDA HIH,X
    CMP LRNH
    BCC imzh_n
    BNE imzh_hit
    LDA LRNL
    CMP HIL,X
    BEQ imzh_hit
    BCC imzh_hit
imzh_n:
    INC IMN
    LDA IMN
    CMP #12
    BCC imzh_l
    LDA #11                   ; (the last: a bomb box)
    BNE imzh_mk
imzh_hit:
    LDX IMN
    LDA HIK,X
imzh_mk:
    JSR im_make               ; (at IMQ: the won one's place)
    BCS imz_mv
    LDA #$40                  ; (inDiceHouse)
    STA EFACE,X
imz_mv:
    LDX IMBI                  ; the won one 32 toward the player (oPlayer1.x < x: left)
    LDA PXL
    CMP IMQXL
    LDA PXH
    SBC IMQXH
    BCS imz_rt
    LDA #$E0                  ; (-32)
    LDY #$FF
    BNE imz_add
imz_rt:
    LDA #32
    LDY #0
imz_add:
    STY MT1
    PHA
    CLC
    ADC EXL,X
    STA EXL,X
    LDA EXH,X
    ADC MT1
    STA EXH,X
    PLA
    CLC
    ADC IMQXL
    STA IMQXL
    LDA IMQXH
    ADC MT1
    STA IMQXH
    JSR imz_poof
    LDX IMBI
    LDA EFACE,X               ; no longer marked (cost 0, not for sale); not at rest
    AND #$BF
    STA EFACE,X
    LDA ESTAT,X
    AND #$BF
    STA ESTAT,X
    RTS
imz_poof:                       ; two poofs at IMQ (x - 4, y + 6; x + 4, y + 6): smoke
    LDA IMQYL                   ;   puffs (oPoof's look and drift aren't in the cart)
    CLC
    ADC #6
    STA DZSYL
    LDA IMQYH
    ADC #0
    STA DZSYH
    LDA IMQXL
    SEC
    SBC #4
    STA DZSXL
    LDA IMQXH
    SBC #0
    STA DZSXH
    JSR imzp_1
    LDA IMQXL
    CLC
    ADC #4
    STA DZSXL
    LDA IMQXH
    ADC #0
    STA DZSXH
imzp_1:
    LDA #DZ_SMOKE
    STA DZSK
    LDA #1
    STA DZSN
    LDA #DZ_SPAWN
    JMP area2

im_mkq:                       ; (SH_IMMAKE: im_make with the kind in IMQK)
    LDA IMQK
im_make:                      ; an item of kind A at IMQ: its slot, still, new this step
    STA IMQK
    JSR en_new
    BCS imk_rr
    JSR s2_ikx                ; slot X: kind IMQK's type, its x
    JSR s2_xh                 ; slot X's x's high byte
    LDA IMQYL
    SEC
    SBC IKOY,Y
    STA EYL,X
    JSR s2_yh                 ; slot X's y's high byte
    LDA #$FF
    STA ESTRT,X
    STA ECNT,X                ; (no level entry)
    LDA #1
    STA EACT,X
    STA EHP,X
    LDA #$80
    STA ESTAT,X
    CPY #IK_FLARE             ; (oFlare's create: alarm 0 1)
    BNE imk_nf
    LDA #1
    STA EAL0,X
imk_nf:
    JSR s2_art                ; slot X's art from kind Y; a thing more
    CLC                       ; (made: carry clear; none free: set, from en_new)
imk_rr:
    RTS

im_gone:                      ; item slot X gone: its level entry (ECNT, unless $FF) too;
    LDA ECNT,X                ;   no longer held
    CMP #$FF
    BEQ img_s
    STX IMBI
    STA IMI
    JSR im_ptr
    LDY #0
    TYA
    STA (PTR2),Y
    LDX IMBI
img_s:
    LDA #ET_NONE
    STA ETYP,X
    DEC NITEM
    INX
    CPX HOLD
    BNE img_rr
    LDA #0
    STA HOLD
img_rr:
    RTS

im_hidexy:                    ; the still sprite at IMQ less (8 - MT2, 8 - MT3)... hidden:
    LDA IMQXL                 ;   its table entry x (x - 8) / 2, y - 8
    CLC
    ADC MT2
    STA MT0
    LDA IMQXH
    ADC #$FF
    STA MT1
    LSR MT1
    ROR MT0
    LDA IMQYL
    CLC
    ADC MT3
    STA MT2
    LDA IMQYH
    ADC #$FF
    STA MT3
    LDA #24
    JMP b0_call

im_reskin:                    ; the still sprite of kind A at IMQ (an origin of 8) takes
    LDA IMQXL                 ;   the open chest's look
    SEC
    SBC #8
    STA MT0
    LDA IMQXH
    SBC #0
    LSR A
    ROR MT0
    STA MT1
    LDA IMQYL
    SEC
    SBC #8
    STA MT2
    LDA IMQYH
    SBC #0
    STA MT3
    LDX #0
imrs_l:
    CPX LVNOBJ
    BEQ imrs_r
    LDA OXL,X
    CMP MT0
    BNE imrs_n
    LDA OXH,X
    CMP MT1
    BNE imrs_n
    LDA OYL,X
    CMP MT2
    BNE imrs_n
    LDA OYH,X
    CMP MT3
    BNE imrs_n
    LDA CHOPEN
    STA OGLO,X
    LDA CHOPEN+1
    STA OPW,X
    LDA CHOPEN+2
    STA OPG,X
    RTS
imrs_n:
    INX
    BNE imrs_l
imrs_r:
    RTS

; ---- the held damsel, the player's x, y on an exit (oPlayer1 line 2338, dead or not):
; through the door (bank 3) ----
im_dmdoor:
    LDX HOLD
    BEQ imdd_r
    DEX
    LDA ETYP,X
    CMP #ET_DAMSEL              ; (or the idol: collect + 5000, line 2344)
    BEQ imdd_go
    CMP #ET_IDOL
    BNE imdd_r
imdd_go:
    LDA #8
    STA CMASK
    LDA PXL
    STA MT0
    LDA PXH
    STA MT1
    JSR cell_of
    STA CCOL
    LDA PYL
    STA MT0
    LDA PYH
    STA MT1
    JSR cell_of
    STA CROW
    JSR cell_at
    BEQ imdd_r
    LDX HOLD
    DEX
    LDA ETYP,X
    CMP #ET_IDOL
    BNE imdd_dm
    JMP im_idcol
imdd_dm:
    LDA #21
    JMP dm_call
imdd_r:
    RTS

; ---- the touch pickups (oPlayer1 lines 2291-2335, not dead or stunned): the first bomb
; bag (+3 bombs), bomb box (+12), rope pile (+3 ropes) whose box meets x - 8 .. x + 8 by
; y - 8 .. y + 8, not held, its place not in a solid ----
im_bags:
    LDA DEAD
    ORA STUNNED
    BEQ imb_go
    RTS
imb_go:
    LDX NEN                   ; (one cheap pass: any bag, box or pile slot at all?)
imb_pf:
    DEX
    BPL imb_pt
    RTS
imb_pt:
    LDA ETYP,X
    SEC
    SBC #ET_BBAG
    CMP #3
    BCS imb_pf
    LDA #ET_BBAG
    LDY #3
    JSR imb_one
    LDA #ET_BBOX
    LDY #12
    JSR imb_one
    LDA #ET_RPILE
    LDY #$83                  ; (bit 7: ropes)
imb_one:
    STA IMBDL                 ; (the type wanted: im_sload sets IMQK)
    STY IMN
    LDX #0
imb_l:
    CPX NEN
    BCS imb_r
    LDA ETYP,X
    CMP IMBDL
    BNE imb_n
    LDA EFACE,X               ; (for sale, or the dice house's prize: cost > 0, not by
    AND #$C0                  ;   touch)
    BNE imb_n
    STX IMBI
    INX
    CPX HOLD
    BEQ imb_n1
    DEX
    JSR im_sload
    JSR im_bagrect
    BCC imb_n1
    LDA IMQXL
    STA MT0
    LDA IMQXH
    STA MT1
    LDA IMQYL
    STA MT2
    LDA IMQYH
    STA MT3
    JSR im_solid
    BCS imb_n1
    LDA IMN                   ; its count (binary: the throws and the HUD's; capped at
    AND #$7F                  ;   99 at the next step's start, im_keys)
    BIT IMN
    BMI imb_rope
    ADC BOMBS
    STA BOMBS
    JMP imb_got
imb_rope:
    ADC ROPES
    STA ROPES
imb_got:
    LDA #SN_PICKUP               ; (sound)
    JSR sfx_req
    JSR imb_sign
    LDX #8                    ; YOU GOT ... (oPlayer1 lines 2301-2335; M_GOTPILE 8,
    BIT IMN                   ;   M_GOTBAG 7, M_GOTBOX 9: tools/stbuild.py MESSAGES)
    BMI imb_msg
    DEX
    LDA IMN
    CMP #3
    BEQ imb_msg
    LDX #9
imb_msg:
    LDA #81                   ; (bank 4: msg_show)
    JSR dm_call
    LDX IMBI
    JMP im_gone
imb_n1:
    LDX IMBI
imb_n:
    INX
    JMP imb_l
imb_r:
    RTS

imb_sign:                     ; what im_bags took (slot IMBI, IMN bit 7 ropes): its sign
    LDX IMBI
    LDY #DZ_GBOMB
    BIT IMN
    BPL imb_sg
    INY
imb_sg:
    LDA #DZ_GET
    JMP area2

im_bagrect:                   ; IMQ's box meets x - 8 .. x + 8, y - 8 .. y + 8: carry set
    LDY IMQK
    JSR im_kind8
    JSR s2_dx                 ; the thing's x less the player's (MT0, A)
    LDY MT0
    JSR im_near64y
    BCS imbr_no
    JSR s2_dy                 ; the thing's y less the player's (Y low, A high)
    JSR im_near64y
    BCS imbr_no
    LDY IMQK
    LDA MT0
    ADC IKX0,Y
    EOR #$80
    CMP #137
    BCS imbr_no
    LDA MT0
    ADC IKX1,Y
    EOR #$80
    CMP #120
    BCC imbr_no
    LDA MT1
    CLC
    ADC IKY0,Y
    EOR #$80
    CMP #137
    BCS imbr_no
    LDA MT1
    ADC IKY1,Y
    EOR #$80
    CMP #120
    BCC imbr_no
    RTS
imbr_no:
    CLC
    RTS
im_kind8:                     ; (im_sload set IMQK to the kind)
    RTS

; ---- the collision phase (SH_IMLOCK): the held key meeting a locked chest (oLockedChest's
; collision with oKey): the key gone, the Udjat eye's numbers (not made yet), the chest
; gone ----
im_lock:
    LDX HOLD
    BEQ iml_r
    DEX
    LDA ETYP,X
    CMP #ET_KEY
    BNE iml_r
    STX IMBI
    JSR im_sload              ; the key's box: KX0 .. KY1 (MT0 .. MT3 as low bytes; within
    LDY IMQK                  ;   reach, 8-bit offsets from the key)
    JSR s2_imt                ; IMT = IMQ
    JSR s2_goff               ; PTR2 = the things, IMI 0, IMN their count
    BEQ iml_r
imlk_l:
    LDY #0
    LDA (PTR2),Y
    AND #$7F
    CMP #GO_LOCKEDCHEST
    BNE imlk_n
    LDA (PTR2),Y
    BMI imlk_mv
    JSR im_tplace
    LDX #$FF
    BNE imlk_t
imlk_mv:
    LDY #1
    LDA (PTR2),Y
    TAX
    JSR im_sload
imlk_t:
    STX IMN+0
    JSR im_keymeet
    BCS imlk_hit
    LDX IMN
imlk_n:
    LDA PTR2
    CLC
    ADC #6
    STA PTR2
    BCC imlk_c
    INC PTR2+1
imlk_c:
    INC IMI
    LDA IMI
    CMP GNOFF
    BCC imlk_l
iml_r:
    RTS
imlk_hit:
    LDA PTR2                  ; the key gone (its entry's clearing moves PTR2: kept)
    PHA
    LDA PTR2+1
    PHA
    LDX IMBI
    JSR im_gone
    PLA
    STA PTR2+1
    PLA
    STA PTR2
    LDA #4                    ; the Udjat eye (oLockedChest's collision with oKey): at the
    JSR lr_rand               ;   chest's place (IMQ), xVel rand(0,3) - rand(0,3), yVel
    PHA                       ;   -2; made before the chest goes
    LDA #4
    JSR lr_rand
    STA MT2
    PLA
    SEC
    SBC MT2
    PHA
    LDA NITEM
    STA IMT0
    LDA #30                   ; (kind 30: the Udjat eye)
    JSR im_make
    PLA
    TAY
    LDA NITEM
    CMP IMT0
    BEQ imlk_ne               ; (no slot)
    TYA
    STA EVXH,X
    LDA #0
    STA EVXL,X
    STA EVYL,X
    LDA #$FE
    JSR s2_vyst               ; slot X's yVel's high byte; its ground looked for again
    LDA #0                    ; (made in the collision phase: it steps from the next step,
    STA ESTAT,X               ;   not a step later as im_make's player-step things)
imlk_ne:
    LDX IMN                   ; the chest gone
    CPX #$FF
    BEQ imlk_st
    JMP im_gone
imlk_st:
    JMP s2_hide               ; the thing at (PTR2) gone

im_keymeet:                   ; the key's box (at IMT) and the locked chest's (at IMQ) meet:
    LDA IMQXL                 ;   carry set. dx = chest - key, |dx| < 64
    SEC
    SBC IMTXL
    STA MT0
    LDA IMQXH
    SBC IMTXH
    LDY MT0
    JSR im_near64y
    BCS imkm_no
    LDA IMQYL
    SEC
    SBC IMTYL
    STA MT1
    LDA IMQYH
    SBC IMTYH
    LDY MT1
    JSR im_near64y
    BCS imkm_no
    LDA MT0                   ; dx + chest.x0 <= key.x1 and dx + chest.x1 >= key.x0
    ADC IKX0+7
    SEC
    SBC IKX1+8
    BMI imkm_x1
    BNE imkm_no
imkm_x1:
    LDA MT0
    CLC
    ADC IKX1+7
    SEC
    SBC IKX0+8
    BMI imkm_no
    LDA MT1
    CLC
    ADC IKY0+7
    SEC
    SBC IKY1+8
    BMI imkm_y1
    BNE imkm_no
imkm_y1:
    LDA MT1
    CLC
    ADC IKY1+7
    SEC
    SBC IKY0+8
    BMI imkm_no
    SEC
    RTS
imkm_no:
    CLC
    RTS

; ---- the shop deals (its goods for sale: oItem line 63): not angered, no murderer or thief,
; a shopkeeper (a slot) about: carry set; X kept ----
im_shopok:
    LDA SKANG
    ORA SKCRIME
    BNE isok_n
    LDY #0
isok_l:
    CPY NEN
    BCS isok_n
    LDA ETYP,Y
    CMP #ET_SHOP
    BEQ isok_y
    INY
    BNE isok_l
isok_y:
    SEC
    RTS
isok_n:
    CLC
    RTS

; ---- R7: runs of instructions that stood in several places (build/harness/patch_r7.py). Each
; leaves A, X, Y and the flags as the run did ----
s2_goff:                      ; PTR2 = the things, IMI 0, IMN their count
    LDA #<GOFF
    STA PTR2
    LDA #>GOFF
    STA PTR2+1
    LDA #0
    STA IMI
    LDA GNOFF
    STA IMN
    RTS
s2_vyst:                      ; slot X's yVel's high byte; its ground looked for again
    STA EVYH,X
    LDA #$FF
    STA ESTRT,X
    RTS
s2_dy:                        ; the thing's y less the player's (Y low, A high)
    LDA IMQYL
    SEC
    SBC PYL
    STA MT1
    LDA IMQYH
    SBC PYH
    LDY MT1
    RTS
s2_box:                       ; kind A's box to EBL .. EBB
    TAY
    LDA ETBL,Y
    STA EBL
    LDA ETBT,Y
    STA EBT
    LDA ETBR,Y
    STA EBR
    LDA ETBB,Y
    STA EBB
    RTS
s2_imt:                       ; IMT = IMQ
    LDA IMQXL
    STA IMTXL
    LDA IMQXH
    STA IMTXH
    LDA IMQYL
    STA IMTYL
    LDA IMQYH
    STA IMTYH
    RTS
s2_vxmt:                      ; slot X's xVel to MT
    LDA EVXL,X
    STA MT0
    LDA EVXH,X
    STA MT1
    RTS
s2_dx:                        ; the thing's x less the player's (MT0, A)
    LDA IMQXL
    SEC
    SBC PXL
    STA MT0
    LDA IMQXH
    SBC PXH
    RTS
s2_art:                       ; slot X's art from kind Y; a thing more
    LDA IKGLO,Y
    STA EN0GLO,X
    LDA IKPW,Y
    STA EN0PW,X
    LDA IKPG,Y
    STA EN0PG,X
    INC NITEM
    RTS
s2_col:                       ; the collected count's carry; CCNT + 20 past 100? (C)
    STA COLL1
    LDA COLL2
    ADC #0
    STA COLL2
    CLD
    LDA CCNT
    CLC
    ADC #20
    CMP #101
    RTS
s2_ikx:                       ; slot X: kind IMQK's type, its x
    LDY IMQK
    LDA IKT,Y
    STA ETYP,X
    LDA IMQXL
    SEC
    SBC IKOX,Y
    STA EXL,X
    RTS
s2_hide:                      ; the thing at (PTR2) gone
    LDY #0
    TYA
    STA (PTR2),Y
    LDA #$F8
    STA MT2
    STA MT3
    JMP im_hidexy
s2_sfx3:                      ; SFXQT = A / 4, A = 3 x it
    LSR A
    LSR A
    STA SFXQT
    ASL A
    CLC
    ADC SFXQT
    RTS
s2_vup:                       ; slot X's xVel A:MP1's, its yVel's low byte 128, A 0
    STA EVXL,X
    LDA MP1
    STA EVXH,X
    LDA #128
    STA EVYL,X
    LDA #0
    RTS
s2_abs:                       ; |A| squared, low (Y |A|)
    JSR tr_abs
    TAY
    LDA SQL,Y
    RTS
s2_v0:                        ; slot X at rest
    LDA #0
    STA EVXL,X
    STA EVXH,X
    STA EVYL,X
    STA EVYH,X
    RTS
s2_rel:                       ; the held thing let go
    LDX HOLD
    DEX
    STX IMI
    JSR im_release
    JMP im_kind
s2_p60:                       ; PTR = $6000
    LDA #0
    STA PTR
    LDA #$60
    STA PTR+1
    RTS
s2_xh:                        ; slot X's x's high byte
    LDA IMQXH
    SBC #0
    STA EXH,X
    RTS
s2_yh:                        ; slot X's y's high byte
    LDA IMQYH
    SBC #0
    STA EYH,X
    RTS
