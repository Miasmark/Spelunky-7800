;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
; Enemies (docs/GAME.md, "Enemies"): a table of slots in the CPU's RAM, one per oEnemy
; the generator made, in creation order. Each step, as oLevel does, the slots whose
; box meets the original's view +-96 are active; the active ones then run their
; type's step in slot order (after the player's, as the original's instances are
; newer). Each slot has its own random stream (a 16-bit LFSR), as the test harness
; gives each enemy its own.
;
; The step code works on one enemy at a time through EX/EY and its bounds (EBL, EBT,
; EBR, EBB: setCollisionBounds): its own collision helpers, apart from the player's.
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

ET_NONE    = 0                ; slot types: none (gone, or not ported)
ET_SNAKE   = 1
ET_BAT     = 2
ET_SPHANG  = 3
ET_SPIDER  = 4
ET_CAVE    = 5                ; a caveman (src/mines.asm)
ET_GSPH    = 6                ; a giant spider hanging (src/mines.asm, src/mines2.asm)
ET_GSP     = 7                ; a giant spider loose (src/mines2.asm)
ET_SCAR    = 8                ; a scarab (src/mines2.asm)
ET_SHOP    = 9                ; the shopkeeper (the caveman's body, src/mines.asm; his own: src/shopkeeper.asm)
ET_SKEL    = 10               ; a skeleton (G3-7: src/mines.asm's skel_step; made by fake bones)
ET_BOMB    = 16               ; things, not enemies (from here on): a bomb (src/mines.asm)
ET_EXPL    = 17               ; an explosion (src/mines.asm)
ET_ROPE    = 18               ; a thrown rope (17 is the explosion, src/mines.asm)
ET_ARROW   = 19               ; an arrow (an arrow trap's)
ET_TRS     = 20               ; moving treasure (src/things.asm): small (origin 2),
ET_TRB     = 21               ;   big (4), the gold bars (8), a gold bar (4)
ET_TRG     = 22
ET_TRBAR   = 23
ET_ROCK    = 24               ; items (src/items.asm; their steps in the area's bank): a
ET_SKULL   = 25               ;   rock, a skull, a jar
ET_JAR     = 26
ET_CRATE   = 27               ; (heavy: origin 8) a crate, a chest, a locked chest; a key;
ET_CHEST   = 28               ;   from crates: a bomb bag, a rope pile, a bomb box
ET_LOCKED  = 29
ET_KEY     = 30
ET_BBAG    = 31
ET_RPILE   = 32
ET_BBOX    = 33
ET_DAMSEL  = 34               ; the damsel (src/damsel.asm, bank 3; heavy: origin 8)
ET_HELP    = 35               ; her "HELP!" (oYellHelp)
EBURN      = $4D60            ; (EAL1) burning: steps left (oExplosion's 50): a caveman's or the
                              ;   shopkeeper's body only (alarm 1 unused by them then)
ET_GUN     = 37               ; a shotgun lying or flying (oShotgun: an item, kind 13)
ET_BULLET  = 36               ; the shopkeeper's bullet (oBullet; src/shopkeeper.asm, bank 3;
                              ;   the slot keeps x - 4, as a thing's origin)
ET_MATTOCK = 38               ; oMattock (kind 14: G1, tools/g1kinds.py)
ET_JETPACK = 39               ; oJetpack (kind 15: G1, tools/g1kinds.py)
ET_CAPE    = 40               ; oCapePickup (kind 16: G1, tools/g1kinds.py)
ET_TELE    = 41               ; oTeleporter (kind 17: G1, tools/g1kinds.py)
ET_GLOVES  = 42               ; oGloves (kind 18: G1, tools/g1kinds.py)
ET_SPECS   = 43               ; oSpectacles (kind 19: G1, tools/g1kinds.py)
ET_WEB     = 44               ; oWebCannon (kind 20: G1, tools/g1kinds.py)
ET_PISTOL  = 45               ; oPistol (kind 21: G1, tools/g1kinds.py)
ET_MITT    = 46               ; oMitt (kind 22: G1, tools/g1kinds.py)
ET_PASTE   = 47               ; oPaste (kind 23: G1, tools/g1kinds.py)
ET_SPRING  = 48               ; oSpringShoes (kind 24: G1, tools/g1kinds.py)
ET_SPIKE   = 49               ; oSpikeShoes (kind 25: G1, tools/g1kinds.py)
ET_MACHETE = 50               ; oMachete (kind 26: G1, tools/g1kinds.py)
ET_BOW     = 51               ; oBow (kind 27: G1, tools/g1kinds.py)
ET_COMPASS = 52               ; oCompass (kind 28: G1, tools/g1kinds.py)
ET_PARA    = 53               ; oParaPickup (kind 29: G1, tools/g1kinds.py)
ET_UDJAT   = 54               ; oUdjatEye (kind 30: G1, tools/g1kinds.py)
ET_KAPALA  = 55               ; oKapala (kind 31: G1, tools/g1kinds.py)
ET_DICE    = 56               ; oDice (kind 32: G2, tools/g1kinds.py; EFACE bits 0-2 its value)
ET_IDOL    = 57               ; oGoldIdol (kind 33: G3; EFACE bit 5 its trigger spent)
ET_BOULDER = 58               ; oBoulder (G3: src/mines2.asm's bl_*; its x, y less 16)
ET_FLCR    = 59               ; oFlareCrate, moved (kind 34: W2)
ET_FLARE   = 60               ; oFlare (kind 35: W2; EAL0 its alarm 0)
ET_LAMP    = 61               ; oLampItem (kind 36: W2)
ET_LAMPR   = 62               ; oLampRedItem (kind 37): no light
ET_MTHEAD  = 63               ; oMattockHead (kind 38: G5)
ET_BALL    = 64               ; oBall (kind 39: src/ball.asm)
ET_FWEB    = $FE              ; a web ball, the web it left (src/webball.asm: EACT always 0)
ET_OTHER   = $FF              ; an enemy not ported yet: in the static table, skipped here

; the area's bank (src/mines.asm for the Mines): in during play, selected at reset (a
; level's load later). Its header: the type step (A = the type), the alarm and animation
; passes.
AREA_BANK  = 1
AREA_STEP  = $8000
AREA_ALARMS = $8003
AREA_ANIM  = $8006
CURBANK    = $4DDB            ; the bank in (the bank register can't be read back)
NITEM      = $4E24            ; things (bombs, explosions) in the slots
LRNL       = $4E47            ; the level stream (lr_rand): from LEVEL_SEED at a level's start
LRNH       = $4E48
CFX        = $7E35            ; cell_fix's cell (the builder's variables)
CFY        = $7E36
AREA_EXPL  = $8009            ; the area bank's explosions (the collision phase)
AREA_XDRAW = $800C            ;   ... one drawn (slot EK)
AREA_BLAST = $800F            ;   ... the player in one (the player's step)
AREA_RDRAW = $8012            ; the ropes drawn
AREA_SPIKE = $8015            ; the player on spikes (the hazards)
AREA_SPKD  = $8018            ; the dead player on spikes (its blood's number)
AREA_TRAPS = $801B            ; the arrow traps' trigger boxes (the collision phase)
AREA_ARROW = $801E            ; the player hit by an arrow (the hazards)
AREA_CVCOL = $8021            ; a caveman meets the player
AREA_CVWHIP = $8024           ; a whip meets a caveman (EWK: the whip's kind)
AREA_EINIT = $8027            ; the area's enemies' own state at a level's start
AREA_WEBJ  = $802A            ; the jump in a web (carry set: done)
AREA_JWHIP = $802D            ; the whip's box (CPL .. CPB) breaks the jars it meets
AREA_DMWHIP = $8030           ; the whip's box (CPL .. CPB) meets the damsel
AREA_PBNC  = $8033            ; the player's first landing dead or stunned: bounced, blood
AREA_PGIB  = $8036            ; ... life under -99: hidden, blood (Z clear after)
AREA_PBLIF = $8039            ; ... blood if life is under 1 (the long drop)
AREA_PBURN = $803C            ; ... burning's flame (its two numbers from the level stream)
AREA_WALLH = $803F            ; ... thrown by the shopkeeper: a wall or floor hurts him (WALLH)
AREA_RUB   = $42              ; (through b1_call) a broken solid's rubble
AREA_RUBB  = $45              ; ... the boulder's: a big piece, a small one
AREA_RUBS  = $48
AREA_BADRAW = $804B           ; (called straight) a bomb arrow's bomb: slot EK

; the particles (src/mines2.asm, bank 4 through area2): blood, flames, smoke puffs and
; burning's flames, a pool of 8 outside the slots, cosmetic only (their own random
; numbers, never the level stream's). In the CPU's bank RAM the generator uses only while
; it makes a level (GTMP, $7F00-$7F4F) and the gap after things.asm's TBS ($7F9C-), both
; free in play; a level's start empties the pool (xm_build).
DZ_STEP    = 45               ; area2's entries: the step, the draw, a spawn
DZ_DRAW    = 48
DZ_SPAWN   = 51               ;   (DZSN of kind DZSK at DZSX, DZSY: the original's pixels)
DZ_BLOOD   = 1                ; the kinds: oBlood, oFlame, oBone (the three that fly: below
DZ_FLAME   = 2                ;   DZ_SMOKE), oSmokePuff, oBurn
DZ_BONE    = 3
DZ_SMOKE   = 4
DZ_BURN    = 5
DZ_BLASTL  = 6                ;   the shotgun's flash, left and right (oShotgunBlastLeft, -Right)
DZ_BLASTR  = 7
DZ_HEART   = 8                ;   the kissing parlour's heart (oHeart)
DZ_SPARK   = 9                ;   the jetpack's spark (oFlareSpark)
DZ_RUBBLE  = 10               ;   a piece of rubble (oRubble, oRubbleSmall)
DZ_GITEM   = 11               ;   a pick-up's sign (oItemsGet): ITEM, BOMB, ROPE
DZ_GBOMB   = 12
DZ_GROPE   = 13
DZ_COIN    = 14               ;   the idol's coin (oBigCollect): the last
DZ_GOT     = 96               ; area2's: bank 3's sk_got's sign (SKGA, HOLD)
DZ_GET     = 99               ;   kind Y's sign or coin at slot X
DZK        = $7F00            ; each: its kind (0: none)
DZXL       = $7F08            ;   x, its fraction
DZXH       = $7F10
DZXF       = $7F18
DZYL       = $7F20            ;   y, its fraction
DZYH       = $7F28
DZYF       = $7F30
DZVXL      = $7F38            ;   xVel, yVel (8.8)
DZVXH      = $7F40
DZVYL      = $7F48
DZVYH      = $7F9C
DZGR       = $7FA4            ;   grav (1/256)
DZLF       = $7FAC            ;   life
DZAN       = $7FB4            ;   image_index in 1/16
DZNX       = $7FBC            ; the next in turn (the oldest made, when none is free)
DZR0       = $7FBD            ; the random numbers (a 16-bit LFSR, taps $B400)
DZR1       = $7FBE
DZSXL      = $7FBF            ; a spawn's place, kind, count
DZSXH      = $7FC0
DZSYL      = $7FC1
DZSYH      = $7FC2
DZSK       = $7FC3
DZSN       = $7FC4
DZI        = $7FC5            ; the one being run
DZTXL      = $7FC6            ; a point tested
DZTXH      = $7FC7
DZTYL      = $7FC8
DZTYH      = $7FC9
DZT0       = $7FCA            ; (temporaries)
DZT1       = $7FCB
DZU0       = $7FCC
DZU1       = $7FCD
DZU2       = $7FCE
DZN        = $7FCF            ; the pool in use (0: none left; the step, the draw skipped)
EWK        = $4E9B            ; the whip being tested (its kind)
EBIG       = $4FBC            ; the slot loaded is a big one (32 pixels): the slow tests
ELT        = $4FBD            ; (a line's last cell)

ETYP       = $4B00            ; 32 slots each
EXL        = $4B20
EXH        = $4B40
EYL        = $4B60
EYH        = $4B80
EVXL       = $4BA0            ; xVel, yVel: 8.8
EVXH       = $4BC0
EVYL       = $4BE0
EVYH       = $4C00
ESTAT      = $4C20            ; status
ECNT       = $4C40            ; counter
EFACE      = $4C60            ; facing: 0 left, 1 right
EHP        = $4C80            ; hp
ERNL       = $4CA0            ; the random stream
ERNH       = $4CC0
EANL       = $4CE0            ; animation, 8.8 frames
EANH       = $4D00
EACT       = $4D20            ; active (oLevel's region)
EAL0       = $4D40            ; alarms 0 and 1
EAL1       = $4D60

NEN        = $1FC0            ; slots in use
EK         = $1FC1            ; the slot being run
EXCL       = $1FC2            ; its x, y (copied in and out)
EXCH       = $1FC3
EYCL       = $1FC4
EYCH       = $1FC5
EBL        = $1FC6            ; its bounds from x, y: left, top, right, bottom
EBT        = $1FC7
EBR        = $1FC8
EBB        = $1FC9
ET0        = $1FCA
ET1        = $1FCB
ERX0       = $1FCC            ; a region's corners (activation)
ERX1       = $1FCD
ERY0       = $1FCE
ERY1       = $1FCF

; ---- the enemies at a level's start (stbuild: EN0* tables) ----

; ---- a step: oLevel's activation, then each active slot's own step ----
en_step:
    LDA #54                     ; oLevel's step (bank 4: the shake, the activation)
    JSR area2
    LDA #31                    ;@PROF
    STA MARK                  ;@PROF
    LDX #$FF
ens_nx:
    INX
    CPX NEN
    BCC ens_one
    LDY BLS                     ; the boulder's step, if still held back
    BEQ ens_rt
    LDA EAL1-1,Y
    BEQ ens_rt
    JMP ens_blgo
ens_rt:
    RTS
ens_one:
    LDA EACT,X
    BEQ ens_nx
    STX EK
    LDY BLS
    BEQ ens_nbl
    JSR ens_blp
ens_nbl:
    LDA ESTAT,X                 ; an item at rest (hv_step's test, before the load and the
    AND #$40                    ;   dispatch; not a jar or a skull, the damsel, a die, the
    BEQ ens_run                  ;   idol): nothing to do
    LDA ETYP,X
    CMP #ET_CRATE
    BCC ens_run
    CMP #ET_DAMSEL
    BCC ens_rst
    CMP #ET_GUN
    BCC ens_run
    CMP #ET_DICE
    BCC ens_rst
    CMP #ET_FLCR
    BCC ens_run
ens_rst:
    LDA EANL,X
    CMP ENVG
    BNE ens_run
    LDA EVXL,X
    ORA EVXH,X
    ORA EVYL,X
    ORA EVYH,X
    BNE ens_run
    LDA EFACE,X
    BMI ens_run
    INX
    CPX HOLD
    BNE ens_next
ens_run:
    JSR en_load
    LDX EK                      ; burning (oEnemy's, before its own: bank 4): a
    LDA ETYP,X                  ;   caveman's or the shopkeeper's body
    CMP #ET_CAVE
    BEQ ens_bc
    CMP #ET_SHOP
    BNE ens_nb
    LDA EHP,X                   ; (his: hp <= 0 only; alive, EAL1 is his firing)
    BEQ ens_bc
    BPL ens_nb
ens_bc:
    LDA EBURN,X
    BEQ ens_nb
    LDA #63
    JSR area2
ens_nb:
    LDX EK
    LDA ETYP,X                  ;@PROF  (100 + type: 101 snake, 102 bat, 103, 104 spiders,
    CLC                         ;@PROF   105 caveman, 124-133 items)
    ADC #100                    ;@PROF
    STA MARK                    ;@PROF
    LDA ETYP,X
    JSR AREA_STEP               ; the area bank's step for this type
ens_st:
    JSR en_store
    LDA #31                    ;@PROF
    STA MARK                  ;@PROF
ens_next:
    LDX EK
    JMP ens_nx

ens_blp:                        ; the boulder's own step held back (EAL1 of its slot:
    LDY BLS                     ;   its moveTo after the level's treasure, made before
    BEQ ebp_r                   ;   it): run now unless slot X is a level treasure (rank
    LDA EAL1-1,Y                ;   ECNT under 48)
    BEQ ebp_r
    LDA ETYP,X
    CMP #ET_TRS
    BCC ens_blgo
    CMP #ET_TRBAR+1
    BCS ens_blgo
    LDA ECNT,X
    CMP #48
    BCS ens_blgo
ebp_r:
    RTS
ens_blgo:                       ; (Y = BLS) its step now, then slot EK's again in X
    LDA #0
    STA EAL1-1,Y
    LDA EK
    PHA
    DEY
    STY EK
    JSR en_load
    LDA #36
    JSR b0_call
    JSR en_store
    PLA
    STA EK
    TAX
    RTS

en_load:                        ; slot EK's x, y to EXC/EYC; its type's bounds
    LDA #41                    ;@PROF
    STA MARK                  ;@PROF
    LDX EK
    LDA EXL,X
    STA EXCL
    LDA EXH,X
    STA EXCH
    LDA EYL,X
    STA EYCL
    LDA EYH,X
    STA EYCH
    LDA EXCL                    ; (a new slot: ebase works its base out again)
    EOR #$FF
    STA ECKXL
    LDY ETYP,X
    LDA #0                      ; (a giant spider or the boulder: big)
    CPY #ET_GSPH
    BCC enl_b
    CPY #ET_GSP+1
    BCC enl_bg
    CPY #ET_BOULDER
    BNE enl_b
enl_bg:
    LDA #1
enl_b:
    STA EBIG
    LDA ETBL,Y
    STA EBL
    LDA ETBT,Y
    STA EBT
    LDA ETBR,Y
    STA EBR
    LDA ETBB,Y
    STA EBB
    RTS

en_store:
    LDX EK
    LDA EXCL
    STA EXL,X
    LDA EXCH
    STA EXH,X
    LDA EYCL
    STA EYL,X
    LDA EYCH
    STA EYH,X
    RTS

; the types' bounds (setCollisionBounds): snake (2,0,14,16), bat (2,2,14,14),
; hanging spider (4,0,12,12), spider (1,5,15,16)
ETBL:
    .byte 0,2,2,4,1,2,0,2,4,2,2,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,4,2,2,2,4,2,2,2,4,0,2,4,4,3,2,4,2,2,4,4,2,2,2,2,4,4,2,2,2,2,2,4,2,2,0,4,4,2,3
ETBT:
    .byte 0,0,2,0,5,0,0,16,4,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2,8,8,6,4,4,0,6,4,0,2,0,0,3,2,8,2,0,0,0,2,4,0,0,2,4,0,0,0,2,8,8,0,8,0,8,8,0,5
ETBR:
    .byte 0,14,14,12,15,14,32,30,12,14,14,0,0,0,0,0,8,0,8,8,4,8,15,8,8,8,12,14,14,14,12,14,14,14,12,0,6,12,12,13,14,12,14,14,12,12,14,14,14,14,12,12,14,14,14,14,14,12,30,14,8,12,12,14,13
ETBB:
    .byte 0,16,14,12,16,16,16,32,12,16,16,0,0,0,0,0,8,0,8,8,4,8,16,8,8,8,14,16,16,16,12,12,10,16,16,0,6,8,12,16,14,16,16,12,8,8,16,12,12,12,10,12,12,12,12,16,16,16,32,16,8,16,16,8,15
; (the types' activation boxes and oLevel's activation: src/mines2.asm, lv_step)

; ---- the push blocks an in-view enemy could have near (blk_near's 40 about its middle):
; an in-view x is VX-19 .. VX+323, so a near block's x is VX-58 .. VX+362; y OVY-58 ..
; OVY+301. In index order, as blk_near's. ----
en_vblocks:
    LDA VXL
    SEC
    SBC #58
    STA ERX0
    LDA VXH
    SBC #0
    STA ERX1
    LDA OVYL
    SEC
    SBC #58
    STA ERY0
    LDA OVYH
    SBC #0
    STA ERY1
    LDY #0
    LDX #0
evb_l:
    CPX NBK
    BCS evb_done
    LDA BKXL,X                  ; x - (VX - 58) < 421 = $1A5
    SEC
    SBC ERX0
    STA MT2
    LDA BKXH,X
    SBC ERX1
    BMI evb_n
    BEQ evb_y
    CMP #1
    BNE evb_n
    LDA MT2
    CMP #$A5
    BCS evb_n
evb_y:
    LDA BKYL,X                  ; y - (OVY - 58) < 360 = $168
    SEC
    SBC ERY0
    STA MT2
    LDA BKYH,X
    SBC ERY1
    BMI evb_n
    BEQ evb_in
    CMP #1
    BNE evb_n
    LDA MT2
    CMP #$68
    BCS evb_n
evb_in:
    TXA
    STA VBL,Y
    INY
evb_n:
    INX
    JMP evb_l
evb_done:
    STY NVB
    RTS


; ---- the slot's random stream: rand(a, b) = a + (s * (b - a + 1)) >> 16 ----
lr_rand:                        ; the level stream (the player, bombs, explosions,
    STA ET0                     ;   solids; the reference's too): A = b - a + 1 -> 0 .. b-a
    LSR LRNH
    ROR LRNL
    BCC lrr_m
    LDA LRNH
    EOR #$B4
    STA LRNH
lrr_m:
    LDA LRNL
    STA MT0
    LDA LRNH
    STA MT1
    JMP enr_mul

; the builder's lb_cellfix (bank 6) for cell (CFX, CFY), then the caller's bank (the
; area's): MARIA's half of banks 0-6 is the same (zeros), so the switch mid-frame shows
; nothing
cell_fix:
    LDA #$FF                    ; (a dark level's still lights: made again)
    STA DKSV
    LDA #58                    ;@PROF
    STA MARK                  ;@PROF
    LDA #6
    STA BANKSEL
    JSR $8003
    LDA CURBANK
    STA BANKSEL
    LDA #59                    ;@PROF
    STA MARK                  ;@PROF
    RTS

en_rand:                        ; A = b - a + 1 -> A = 0 .. b-a (add a yourself)
    STA ET0
    LDX EK
    LSR ERNH,X                  ; the LFSR: a right shift, taps $B400 on a 1 out
    ROR ERNL,X
    BCC enr_m
    LDA ERNH,X
    EOR #$B4
    STA ERNH,X
enr_m:
    LDA ERNL,X                  ; (s * range) >> 16: the top byte of a 24-bit product;
    STA MT0                     ;   the range's leading zeros skipped, the first 1 is s
    LDA ERNH,X
    STA MT1
enr_mul:
    LDY #8
enr_z:
    ASL ET0
    BCS enr_first
    DEY
    BNE enr_z
    LDA #0
    RTS
enr_first:
    LDA MT0
    STA MP0
    LDA MT1
    STA MP1
    LDA #0
    STA MP2
    DEY
    BEQ enr_out
enr_l:
    ASL MP0
    ROL MP1
    ROL MP2
    ASL ET0
    BCC enr_n
    LDA MP0
    CLC
    ADC MT0
    STA MP0
    LDA MP1
    ADC MT1
    STA MP1
    BCC enr_n
    INC MP2
enr_n:
    DEY
    BNE enr_l
enr_out:
    LDA MP2
    RTS

; ---- an in-view slot's push block list: blk_near's test (|block - middle| < 40,
; block - EXC + 39 in 0 .. 78) over the step's candidates (VBL) ----
en_nearv:
    LDA ENVG                    ; (VBV: ENVG + 1 when VBL was built; kept while the view
    CLC                         ;   and the blocks are unchanged: lv_step's lvs_nb; X kept
    ADC #1                      ;   as before)
    CMP VBV
    BEQ env_go
    JSR en_vblocks
    LDA ENVG
    CLC
    ADC #1
    STA VBV
env_go:
    LDA #0
    STA NNEAR
    LDA EXCL
    SEC                         ; (1 more off: the carry is clear in the loop)
    SBC #40
    STA ERX0
    LDA EXCH
    SBC #0
    STA ERX1
    LDA EYCL
    SEC
    SBC #40
    STA ERY0
    LDA EYCH
    SBC #0
    STA ERY1
    LDY #$FF
env_n:
    INY
    CPY NVB
    BCS env_done
    LDX VBL,Y
    LDA BKXL,X
    SBC ERX0
    STA MT2
    LDA BKXH,X
    SBC ERX1
    BNE env_n
    LDA MT2
    CMP #79
    BCS env_n
    LDA BKYL,X
    SBC ERY0
    STA MT2
    LDA BKYH,X
    SBC ERY1
    BNE env_n
    LDA MT2
    CMP #79
    BCS env_n
    LDA NNEAR
    CMP #4
    BCS env_done
    TXA
    LDX NNEAR
    STA NEARI,X
    INC NNEAR
    BNE env_n
env_done:
    RTS

; ---- the slot's own push block list (blocks within 40 of its middle), from all ----
en_near:
    LDA PXL                     ; blk_near works about PX/PY: the enemy's middle there
    PHA
    LDA PXH
    PHA
    LDA PYL
    PHA
    LDA PYH
    PHA
    LDA EXCL
    CLC
    ADC #8
    STA PXL
    LDA EXCH
    ADC #0
    STA PXH
    LDA EYCL
    CLC
    ADC #8
    STA PYL
    LDA EYCH
    ADC #0
    STA PYH
    JSR blk_near
    PLA
    STA PYH
    PLA
    STA PYL
    PLA
    STA PXH
    PLA
    STA PXL
    RTS

; ---- the enemy's collision helpers ----
ex_plus:                        ; MT0/MT1 = EX + A (A signed)
    STA MT2
    CLC
    ADC EXCL
    STA MT0
    LDA MT2
    BMI exp_n
    LDA EXCH
    ADC #0
    STA MT1
    RTS
exp_n:
    LDA EXCH
    JMP sf_mt1n               ; MT1 = A less the borrow
ey_plus:                        ; MT0/MT1 = EY + A (A signed)
    STA MT2
    CLC
    ADC EYCL
    STA MT0
    LDA MT2
    BMI eyp_n
    LDA EYCH
    ADC #0
    STA MT1
    RTS
eyp_n:
    LDA EYCH
    JMP sf_mt1n               ; MT1 = A less the borrow

; the slow paths (a push block near): the pixel box, the map and the blocks
ept_slow:
    STY ET1
    JSR ex_plus
    LDA MT0
    STA QX1L
    STA QX2L
    LDA MT1
    STA QX1H
    STA QX2H
    JSR cell_of
    STA CCOL
    LDA ET1
    JSR ey_plus
    LDA MT0
    STA QY1L
    STA QY2L
    LDA MT1
    STA QY1H
    STA QY2H
    JSR cell_of
    STA CROW
    LDA #1
    STA CMASK
    JSR cell_at
    BNE eps_ret
    JSR blk_query
    LDA #0
    ROL A
eps_ret:
    RTS

elv_slow:
    JSR ex_plus
    LDA MT0
    STA QX1L
    STA QX2L
    LDA MT1
    STA QX1H
    STA QX2H
    JSR cell_of
    STA CCOL
    LDA ET0
    JSR ey_plus
    LDA MT0
    STA QY1L
    LDA MT1
    STA QY1H
    JSR cell_of
    STA CROW
    LDA #1
    STA CMASK
    JSR cell_at
    BNE elv_ret
    LDA EBB
    SEC
    SBC #1
    JSR ey_plus
    LDA MT0
    STA QY2L
    LDA MT1
    STA QY2H
    JSR cell_of
    CMP CROW
    BEQ elv_blk
    STA ELT
    SEC
    SBC CROW
    CMP #2
    BCC elv_last
    INC CROW                    ; (three cells: the middle one)
    JSR cell_at
    BNE elv_ret
elv_last:
    LDA ELT
    STA CROW
    JSR cell_at
    BNE elv_ret
elv_blk:
    JSR blk_query
    LDA #0
    ROL A
elv_ret:
    RTS

elh_slow:
    JSR ey_plus
    LDA MT0
    STA QY1L
    STA QY2L
    LDA MT1
    STA QY1H
    STA QY2H
    JSR cell_of
    STA CROW
    LDA EBL
    JSR ex_plus
    LDA MT0
    STA QX1L
    LDA MT1
    STA QX1H
    JSR cell_of
    STA CCOL
    LDA #1
    STA CMASK
    JSR cell_at
    BNE elh_ret
    LDA EBR
    SEC
    SBC #1
    JSR ex_plus
    LDA MT0
    STA QX2L
    LDA MT1
    STA QX2H
    JSR cell_of
    CMP CCOL
    BEQ elh_blk
    STA ELT
    SEC
    SBC CCOL
    CMP #2
    BCC elh_last
    INC CCOL                    ; (three cells: the middle one)
    JSR cell_at
    BNE elh_ret
elh_last:
    LDA ELT
    STA CCOL
    JSR cell_at
    BNE elh_ret
elh_blk:
    JSR blk_query
    LDA #0
    ROL A
elh_ret:
    RTS

ecol_left:                      ; isCollisionLeft(1): column lb-1, rows tb .. bb-1
    LDA EBT
    STA ET0
    LDA EBL
    SEC
    SBC #1
    JMP eline_v
ecol_right:                     ; isCollisionRight(1): column rb
    LDA EBT
    STA ET0
    LDA EBR
    JMP eline_v
ecol_top:                       ; isCollisionTop(1): row tb-1
    LDA EBT
    SEC
    SBC #1
    JMP eline_h
ecol_bot:                       ; isCollisionBottom(1): row bb
    LDA EBB
    JMP eline_h

ecs_slow:
    LDA EBL
    JSR ex_plus
    LDA MT0
    STA QX1L
    LDA MT1
    STA QX1H
    LDA EBR
    SEC
    SBC #1
    JSR ex_plus
    LDA MT0
    STA QX2L
    LDA MT1
    STA QX2H
    LDA EBT
    JSR ey_plus
    LDA MT0
    STA QY1L
    LDA MT1
    STA QY1H
    LDA EBB
    SEC
    SBC #1
    JSR ey_plus
    LDA MT0
    STA QY2L
    LDA MT1
    STA QY2H
    JSR box_map
    BNE ecs_ret
    JSR blk_query
    LDA #0
    ROL A
ecs_ret:
    RTS

; ---- the fast tests: the map's cells around the enemy (NB, 3 x 3, copied when its cell
; changes); the pixel box and the push blocks only when a block is near (then the
; *_slow routine does the whole test) ----
ECKXL      = $1FE5            ; the base's x, y (EXC, EYC when it was worked out)
ECKXH      = $1FE6
ECKYL      = $1FE7
ECKYH      = $1FE8
EXF32      = $1FE9            ; (EXC & 15) + 32, (EYC & 15) + 32
EYF32      = $1FEA
ECX0       = $1FEB            ; EXC >> 4, EYC >> 4
ECY0       = $1FEC
ELA        = $1FED            ; the test's offsets
ELY        = $1FEE
NB         = $1FEF            ; 9: rows ECY0-1 .. +1, columns ECX0-1 .. +1
NBCX       = $1FF8            ; the cell NB was copied about ($FF: none)
NBCY       = $1FF9

ebase:
    LDA EXCL
    CMP ECKXL
    BNE eb_x
    LDA EXCH
    CMP ECKXH
    BEQ eb_y
eb_x:
    LDA EXCH
    STA ECKXH
    ASL A
    ASL A
    ASL A
    ASL A
    STA MT2
    LDA EXCL
    STA ECKXL
    LSR A
    LSR A
    LSR A
    LSR A
    ORA MT2
    STA ECX0
    LDA EXCL
    AND #15
    CLC
    ADC #32
    STA EXF32
eb_y:
    LDA EYCL
    CMP ECKYL
    BNE eb_y1
    LDA EYCH
    CMP ECKYH
    BEQ eb_nb
eb_y1:
    LDA EYCH
    STA ECKYH
    ASL A
    ASL A
    ASL A
    ASL A
    STA MT2
    LDA EYCL
    STA ECKYL
    LSR A
    LSR A
    LSR A
    LSR A
    ORA MT2
    STA ECY0
    LDA EYCL
    AND #15
    CLC
    ADC #32
    STA EYF32
eb_nb:
    LDA ECX0                    ; the neighbourhood, if the cell changed
    CMP NBCX
    BNE nb_fill
    LDA ECY0
    CMP NBCY
    BNE nb_fill
    RTS
nbf_t:                          ; the row above is over the level (ECY0 0 or $FF; nb_edge
    LDA NBTL-254,X              ;   empties it): its base as if the map went on, 42 a row
    STA PTR3
    LDA #$3F
    BNE nbf_2
NBTL:
    .byte $AC,$D6               ; rows -2, -1
nb_fill:                        ; (the map's rows are 42 apart: LMROWLO)
    LDA ECX0
    STA NBCX
    LDX ECY0
    STX NBCY
    DEX
    BMI nbf_t
    LDA LMROWLO,X
    STA PTR3
    LDA LMROWHI,X
nbf_2:
    STA PTR3+1
    LDY ECX0
    DEY
    LDA (PTR3),Y
    STA NB
    INY
    LDA (PTR3),Y
    STA NB+1
    INY
    LDA (PTR3),Y
    STA NB+2
    TYA
    CLC
    ADC #40
    TAY
    LDA (PTR3),Y
    STA NB+3
    INY
    LDA (PTR3),Y
    STA NB+4
    INY
    LDA (PTR3),Y
    STA NB+5
    TYA
    ADC #40
    TAY
    LDA (PTR3),Y
    STA NB+6
    INY
    LDA (PTR3),Y
    STA NB+7
    INY
    LDA (PTR3),Y
    STA NB+8
    LDA ACLO                    ; on the activation region's edge: the cells outside it
    CMP ECX0                    ;   empty (bank 4: oLevel deactivated them)
    BCS nbf_e
    LDA ECX0
    CMP ACHI
    BCS nbf_e
    LDA ARLO
    CMP ECY0
    BCS nbf_e
    LDA ECY0
    CMP ARHI
    BCS nbf_e
    RTS
nbf_e:
    LDA #57
    JMP area2

; a point (EX + A, EY + Y) against the solids: Z clear (A non-zero) if solid
ept_solid:
    STA ELA
    STY ELY
    LDX EBIG
    BEQ ept_fast
    JMP ept_slow
ept_fast:
    LDA EXCL                    ; (the base unchanged: same low bytes, same slot)
    CMP ECKXL
    BNE eb1_c
    LDA EYCL
    CMP ECKYL
    BEQ eb1_ok
eb1_c:
    JSR ebase
eb1_ok:
    LDA ELA
    CLC
    ADC EXF32
    TAX
    LDA DN,X
    STA MT2
    LDA ELY
    CLC
    ADC EYF32
    TAX
    LDA DN3,X
    CLC
    ADC MT2
    TAX
    LDA NB,X
    AND #1
    BNE fps_ret
    LDA NNEAR
    ORA BLS                     ; (or a boulder: G3)
    BEQ fps_ret
    LDA ELA
    LDY ELY
    JMP ept_slow
fps_ret:
    RTS

; a vertical line: column EX + A, rows EY + ET0 .. EY + EBB - 1
eline_v:
    STA ELA
    LDX EBIG
    BEQ elv_fast
    JMP elv_slow
elv_fast:
    LDA EXCL                    ; (the base unchanged: same low bytes, same slot)
    CMP ECKXL
    BNE eb2_c
    LDA EYCL
    CMP ECKYL
    BEQ eb2_ok
eb2_c:
    JSR ebase
eb2_ok:
    LDA ELA
    CLC
    ADC EXF32
    TAX
    LDA DN,X
    STA MT2
    LDA ET0
    CLC
    ADC EYF32
    TAX
    LDA DN3,X
    CLC
    ADC MT2
    TAX
    LDA NB,X
    AND #1
    BNE fv_ret
    LDA EBB
    CLC
    ADC EYF32
    TAX
    DEX
    LDA DN3,X
    CLC
    ADC MT2
    TAX
    LDA NB,X
    AND #1
    BNE fv_ret
    LDA NNEAR
    ORA BLS                     ; (or a boulder: G3)
    BEQ fv_ret
    LDA ELA
    JMP elv_slow
fv_ret:
    RTS

; a horizontal line: row EY + A, columns EX + EBL .. EX + EBR - 1
eline_h:
    STA ELA
    LDX EBIG
    BEQ elh_fast
    JMP elh_slow
elh_fast:
    LDA EXCL                    ; (the base unchanged: same low bytes, same slot)
    CMP ECKXL
    BNE eb3_c
    LDA EYCL
    CMP ECKYL
    BEQ eb3_ok
eb3_c:
    JSR ebase
eb3_ok:
    LDA ELA
    CLC
    ADC EYF32
    TAX
    LDA DN3,X
    STA MT2
    LDA EBL
    CLC
    ADC EXF32
    TAX
    LDA DN,X
    CLC
    ADC MT2
    TAX
    LDA NB,X
    AND #1
    BNE fh_ret
    LDA EBR
    CLC
    ADC EXF32
    TAX
    DEX
    LDA DN,X
    CLC
    ADC MT2
    TAX
    LDA NB,X
    AND #1
    BNE fh_ret
    LDA NNEAR
    ORA BLS                     ; (or a boulder: G3)
    BEQ fh_ret
    LDA ELA
    JMP elh_slow
fh_ret:
    RTS

; isCollisionSolid: the bounds' box meets a solid (2 x 2 cells at most)
ecol_solid:
    LDA EXCL                    ; (the base unchanged: same low bytes, same slot)
    CMP ECKXL
    BNE eb4_c
    LDA EYCL
    CMP ECKYL
    BEQ eb4_ok
eb4_c:
    JSR ebase
eb4_ok:
    LDA EBL
    CLC
    ADC EXF32
    TAX
    LDA DN,X
    STA ELA                     ; the columns
    LDA EBR
    CLC
    ADC EXF32
    TAX
    DEX
    LDA DN,X
    STA ELY
    LDA EBT
    CLC
    ADC EYF32
    TAX
    LDA DN3,X
    STA MT2
    JSR fs_row
    BNE fs_ret
    LDA EBB
    CLC
    ADC EYF32
    TAX
    DEX
    LDA DN3,X
    STA MT2
    JSR fs_row
    BNE fs_ret
    LDA NNEAR
    ORA BLS                     ; (or a boulder: G3)
    BEQ fs_ret
    JMP ecs_slow
fs_ret:
    RTS
fs_row:                         ; row MT2's cells in columns ELA and ELY
    LDA MT2
    CLC
    ADC ELA
    TAX
    LDA NB,X
    AND #1
    BNE fsr_ret
    LDA MT2
    CLC
    ADC ELY
    TAX
    LDA NB,X
    AND #1
fsr_ret:
    RTS

; ---- moveTo for an enemy (no ledges, no pushing): the side lines from tb+5 ----
en_steps:                       ; MVN for moveTo; a bat's speed is a time-mod divisor
    LDX EK                      ;   in MT0 (0: no move)
    LDA ETYP,X
    CMP #ET_BAT
    BEQ ens_bat
    JMP steps_of
ens_bat:
    LDA #0
    STA MVN
    LDA MT0
    BEQ ens_bd
    JMP so_mod
ens_bd:
    RTS

en_moveto:
    LDX EK
    LDA EVXL,X
    STA MT0
    LDA EVXH,X
    STA MT1
    JSR en_steps
    LDA MVN
    BEQ emt_y
    LDX EK
    LDA EVXH,X
    BMI emt_left
emt_r:
    LDA EBT
    CLC
    ADC #5
    STA ET0
    LDA EBR
    JSR eline_v
    BNE emt_y
    INC EXCL
    BNE emt_r1
    INC EXCH
emt_r1:
    DEC MVN
    BNE emt_r
    BEQ emt_y
emt_left:
    LDA EBT
    CLC
    ADC #5
    STA ET0
    LDA EBL
    SEC
    SBC #1
    JSR eline_v
    BNE emt_y
    LDA EXCL
    BNE emt_l1
    DEC EXCH
emt_l1:
    DEC EXCL
    DEC MVN
    BNE emt_left
emt_y:
    LDX EK
    LDA EVYL,X
    STA MT0
    LDA EVYH,X
    STA MT1
    JSR en_steps
    LDA MVN
    BEQ emt_done
    LDX EK
    LDA EVYH,X
    BMI emt_up
emt_d:
    JSR ecol_bot
    BNE emt_done
    INC EYCL
    BNE emt_d1
    INC EYCH
emt_d1:
    DEC MVN
    BNE emt_d
    RTS
emt_up:
    JSR ecol_top
    BNE emt_done
    LDA EYCL
    BNE emt_u1
    DEC EYCH
emt_u1:
    DEC EYCL
    DEC MVN
    BNE emt_up
emt_done:
    RTS

; carry set: the enemy is where it acts (x > VX-20, x < VX+324, y > OVY-20,
; y < OVY+244): the enemies' own test at their steps' start
en_inview:                      ; x - (VX - 19) in 0 .. 342, y - (OVY - 19) in 0 .. 262
    LDA EXCL
    SEC
    SBC IVXL
    STA ET0
    LDA EXCH
    SBC IVXH
    BMI eiv_no
    BEQ eiv_yy
    CMP #1
    BNE eiv_no
    LDA ET0
    CMP #$57
    BCS eiv_no
eiv_yy:
    LDA EYCL
    SEC
    SBC IVYL
    STA ET0
    LDA EYCH
    SBC IVYH
    BMI eiv_no
    BEQ eiv_yes
    CMP #1
    BNE eiv_no
    LDA ET0
    CMP #$07
    BCS eiv_no
    BCC eiv_yes
eiv_yes:
    JSR en_nearv                ; in view: its push block list
    SEC
    RTS
eiv_no:
    CLC
    RTS

ESPR       = $4D80            ; a spider's sprite: 0 flipping, 1 walking
ESTRT      = $4DA0            ; yVel's run (en_grav): $FF just assigned, S + 6, $FE other
VBL        = $4DC0            ; the step's push blocks near the view (16), and their count
NVB        = $4DD0
AXBL       = $4DD1            ; the step's bounds: activation (VX - 112, OVY - 112)
AXBH       = $4DD2
AYBL       = $4DD3
AYBH       = $4DD4
IVXL       = $4DD5            ; the view test (VX - 19, OVY - 19)
IVXH       = $4DD6
IVYL       = $4DD7
IVYH       = $4DD8
VGL        = $4DF8            ; vgrav's value (8.8), its run's start, its cap (tenths + 1)
VGH        = $4DF9
VGS        = $4DFA
VGCAP      = $4DFB
CPV        = $4DFC            ; en_collide: the player's box worked out this step
CPLL       = $4DF0            ; en_collide: the player's box
CPLH       = $4DF1
CPRL       = $4DF2
CPRH       = $4DF3
CPTL       = $4DF4
CPTH       = $4DF5
CPBL       = $4DF6
CPBH       = $4DF7
VBV        = $4DD9            ; VBL built this step
NSPID      = $4DDA            ; non-zero once a spider exists (the alarm and animation passes)

; ---- yVel += A tenths, at most 10. The speed is read back from its 8.8 form as
; tenths (|hi| * 10 + round(lo * 10 / 256)) and written again with the fraction byte
; TENFR[tenths mod 10] (round(k * 25.6)), which RINV reads as the exact decimal. So it
; stays the original's sum of decimals, not a sum of rounded 8.8 steps. ----
en_grav:                        ; the slot's (EK) yVel: vgrav on a copy, at most 10
    PHA
    LDX EK
    LDA EVYL,X
    STA VGL
    LDA EVYH,X
    STA VGH
    LDA ESTRT,X
    STA VGS
    LDA #101
    STA VGCAP
    PLA
    JSR vgrav
    LDX EK
    LDA VGL
    STA EVYL,X
    LDA VGH
    STA EVYH,X
    LDA VGS
    STA ESTRT,X
    RTS

vgrav:
    STA ET0
    LDX EK
    LDA VGL                  ; from 0 (a step under 1): the step's tenths at once
    ORA VGH
    BNE eg_gen
    LDA ET0                     ; (a step of 1 or more: the general way)
    CMP #10
    BCS eg_gen
    LDY ET0
    LDA TENFR,Y
    STA VGL
    LDA VGS                 ; a new run from 0 (S + 6 = 6)
    CMP #$FF
    BNE eg_z1
    LDA #6
    STA VGS
eg_z1:
    RTS
eg_gen:
    LDA VGS                 ; a new run (yVel just assigned): its start
    CMP #$FF
    BNE eg_run
    LDA #$FE
    LDY VGL
    BNE eg_s
    LDA VGH
    CLC
    ADC #6
    CMP #17
    BCC eg_s
    LDA #$FE
eg_s:
    STA VGS
eg_run:
    LDA VGH
    STA ET1                     ; the sign
    BPL eg_pos
    LDA #0                      ; |v|
    SEC
    SBC VGL
    STA MT0
    LDA #0
    SBC VGH
    STA MT1
    JMP eg_t
eg_pos:
    LDA VGL
    STA MT0
    LDA VGH
    STA MT1
eg_t:
    LDA MT1                     ; |v| 12 or more: past the tenths' signed byte
    CMP #12
    BCC eg_tn
    BIT ET1
    BMI eg_big
    LDA VGCAP                   ; falling: at the cap (12.6 + the step is past every
                              ; cap: 10, 8 after for items, the player's after)
    SBC #1
    JMP eg_back
eg_big:                         ; rising: + the step in 8.8 (no noise: rare)
    LDA ET0
    LDY #0
egb_d:
    CMP #10
    BCC egb_q
    SBC #10
    INY
    BNE egb_d
egb_q:
    TAX
    LDA TENFR,X
    CLC
    ADC VGL
    STA VGL
    TYA
    ADC VGH
    STA VGH
    LDX EK
    RTS
eg_tn:
    LDA #0                      ; lo * 10 = lo * 8 + lo * 2
    STA QX1H
    LDA MT0
    ASL A
    ROL QX1H
    STA QX1L                    ; lo * 2
    LDA QX1H
    STA QY1L
    LDA QX1L
    ASL A
    ROL QX1H
    ASL A
    ROL QX1H                    ; lo * 8
    CLC
    ADC QX1L
    STA QX1L
    LDA QX1H
    ADC QY1L
    STA QX1H
    LDA QX1L                    ; + 128, the high byte: the tenths of the fraction
    CLC
    ADC #128
    LDA QX1H
    ADC #0
    STA QY1L
    LDA MT1                     ; + hi * 10
    ASL A
    STA QX1L
    ASL A
    ASL A
    CLC
    ADC QX1L
    CLC
    ADC QY1L
    BIT ET1
    BPL eg_add
    EOR #$FF                    ; negative again
    CLC
    ADC #1
eg_add:
    CLC
    ADC ET0                     ; + the step
    BMI eg_back
    CMP VGCAP                   ; at most the cap (+1)
    BCC eg_back
    LDA VGCAP
    SBC #1
eg_back:
    STA ET1                     ; tenths back to 8.8
    ORA #0                      ; (the sign: STA sets no flags)
    BPL eg_p2
    EOR #$FF
    CLC
    ADC #1
eg_p2:
    LDY #0
eg_div:
    CMP #10
    BCC eg_q
    SBC #10
    INY
    JMP eg_div
eg_q:
    TAX
    LDA TENFR,X
    CPX #4                      ; x.4: the original's sum decides 1 in 2 or 1 in 3
    BNE eg_st
    JSR eg_noise
eg_st:
    LDX EK
    STA VGL
    TYA
    STA VGH
    LDA ET1
    BPL eg_done
    LDA #0
    SEC
    SBC VGL
    STA VGL
    LDA #0
    SBC VGH
    STA VGH
eg_done:
    RTS

eg_noise:                       ; A = 102, or 101 where the original's sum gives 3
    STY QX1H                    ;   (Y = the whole part; ET1 = the sign; ET0 = the step)
    LDX EK
    LDA VGS
    CMP #18                     ; (17: an arrow's run, 0.2 then 0.6s from 0)
    BCS egn_no
    ASL A                       ; NOISE[S * 8 + (step 0.6) * 4 + neg * 2 + (Y >= 8)]
    ASL A
    ASL A
    STA QX1L
    LDA ET0                     ; (the tables: steps 0.2 and 0.6; 0.3 in NOISE3)
    CMP #3
    BEQ egn_t3
    CMP #2
    BEQ egn_1
    CMP #6
    BNE egn_no
    LDA QX1L
    ORA #4
    STA QX1L
egn_1:
    BIT ET1
    BPL egn_2
    LDA QX1L
    ORA #2
    STA QX1L
egn_2:
    TYA
    CMP #8
    BCC egn_3
    SBC #8
    TAY
    LDA QX1L
    ORA #1
    STA QX1L
egn_3:
    LDX QX1L
    LDA NOISE,X
    AND BIT8,Y
    BEQ egn_no
    LDY QX1H
    LDA #101
    RTS
egn_no:
    LDY QX1H
    LDA #102
    RTS
egn_t3:
    LDA QX1L                    ; NOISE3[S * 4 + neg * 2 + (Y >= 8)]
    LSR A
    STA QX1L
    BIT ET1
    BPL egn_t31
    ORA #2
    STA QX1L
egn_t31:
    TYA
    CMP #8
    BCC egn_t32
    SBC #8
    TAY
    INC QX1L
egn_t32:
    LDX QX1L
    LDA NOISE3,X
    AND BIT8,Y
    BEQ egn_no
    LDY QX1H
    LDA #101
    RTS

; ---- distance_to_object(oCharacter) < 90: the boxes' gaps (inclusive edges) ----
; the enemy's box from its sprite: hanging x..x+15, y..y+9; flipping x..x+15,
; y..y+15; walking x..x+15, y+5..y+15. The player's: its sprite's (PSPR), mirrored
; when it was drawn facing right (FDRAW).

; ---- oEnemy's collision with oCharacter, after every step (GM8's collision events),
; slot by slot: the boxes from each one's sprite (EBOXB by type, + ESPR: the bat
; hanging or flying, the spider flipping or not; EBX0/EBX1/EBY0/EBY1 from the build)
; against the player's sprite's (mirrored by its last draw). Within 12 of the
; middle: a stomp (jumping or falling, above y + 8), or the hurt. ----
EBOXB:
    .byte 0,0,1,3,4,7,17,18,23,24,35 ; (the caveman's: 7 on; the giant spider's 17, 18
                                 ;   on; the scarab's 23; the shopkeeper's 24 on; the
                                 ;   skeleton's 35 (stand), 36 (walk))

en_collide:
    LDA #0                      ; (the player's box: when an enemy is near)
    STA CPV
    LDX #$FF
ecl_nx:
    INX
    CPX NEN
    BCC ecl_one
    JMP en_whip
ecl_one:
    LDA EACT,X
    BEQ ecl_nx
    LDY ETYP,X
    BEQ ecl_nx
    CPY #ET_BOMB                ; (enemies only)
    BCS ecl_nx
    LDA EXL,X                   ; far off (x or y not -40 .. 39 from the player's): no
    SEC                         ;   meeting (the boxes are 16 across at most)
    SBC PXL
    TAY
    LDA EXH,X
    SBC PXH
    BEQ ecl_xp
    CMP #$FF
    BNE ecl_nx
    CPY #$D8
    BCC ecl_nx
    BCS ecl_x
ecl_xp:
    CPY #40
    BCS ecl_nx
ecl_x:
    LDA EYL,X
    SEC
    SBC PYL
    TAY
    LDA EYH,X
    SBC PYH
    BEQ ecl_yp
    CMP #$FF
    BNE ecl_nx
    CPY #$D8
    BCC ecl_nx
    BCS ecl_y
ecl_yp:
    CPY #40
    BCS ecl_nx
ecl_y:
    STX EK
    LDA CPV
    BNE ecl_pv
    JSR ecl_pbox
    INC CPV
    LDX EK
ecl_pv:
    LDY ETYP,X
    LDA EBOXB,Y
    CLC
    ADC ESPR,X
    TAY
    JSR ecl_box                 ; the boxes meet: carry set
    BCC ecl_next
    LDX EK
    LDA ETYP,X
    CMP #ET_GSP
    BNE ecl_nsc
    LDA #6                      ; (the giant spider's own: bank 4)
    BNE ecl_a2
ecl_nsc:
    CMP #ET_SCAR
    BNE ecl_ncv
    LDA #21                     ; (the scarab's: collected; bank 4)
ecl_a2:
    JSR area2
    JMP ecl_next
ecl_ncv:
    CMP #ET_CAVE
    BEQ ecl_cv
    CMP #ET_SHOP                ; (the shopkeeper: through the caveman's)
    BNE ecl_gen
ecl_cv:
    JSR AREA_CVCOL              ; (the caveman's own)
    JMP ecl_next
ecl_gen:
    JSR ecl_event
ecl_next:
    LDX EK
    JMP ecl_nx

; ---- the whips (oEnemy's collision events with oWhip, oWhipPre): each enemy whose box
; meets one loses 1 hp. The whip's box (WBX0..WBY1 from the player) in CPL..CPB, as
; ecl_box takes the player's ----
en_whip:
    LDA WFRONT
    BEQ ew_pre
    SEC
    SBC #1
    AND #15                     ; (the slash's: 4, 5)
    JSR ew_box
    JSR ew_all
    JSR AREA_JWHIP
    JSR AREA_DMWHIP
ew_pre:
    LDA WPRE                    ; (each back swing there is: the mattock's up to 3)
    BEQ ew_r
ewp_l:
    LSR A
    PHA
    BCC ewp_n
    LDA WPK
    JSR ew_box
    JSR ew_all
    JSR AREA_DMWHIP
ewp_n:
    PLA
    BNE ewp_l
ew_r:
    RTS
                                ; (WOFF, WBX0 .. WBY1: ;@TABLES, tools/stbuild.py)
ew_box:                         ; whip kind A: CPL, CPR from x, CPT, CPB from y
    STA EWK
    TAY
    LDA WBX0,Y
    JSR ew_x
    STA CPLL
    STX CPLH
    LDA WBX1,Y
    JSR ew_x
    STA CPRL
    STX CPRH
    LDA WBY0,Y
    JSR ew_y
    STA CPTL
    STX CPTH
    LDA WBY1,Y
    JSR ew_y
    STA CPBL
    STX CPBH
    RTS
ew_x:                           ; PX + A (signed): A low, X high
    LDX PXH
    CMP #$80
    BCC ewx_p
    DEX
ewx_p:
    CLC
    ADC PXL
    BCC ewx_r
    INX
ewx_r:
    RTS
ew_y:
    LDX PYH
    CMP #$80
    BCC ewy_p
    DEX
ewy_p:
    CLC
    ADC PYL
    BCC ewy_r
    INX
ewy_r:
    RTS
ew_all:
    LDX #0
ewa_l:
    CPX NEN
    BCS ewa_r
    STX EK
    LDA EACT,X
    BEQ ewa_n
    LDY ETYP,X
    BEQ ewa_n
    CPY #ET_BOMB                ; (enemies only)
    BCS ewa_n
    LDA EBOXB,Y
    ADC ESPR,X
    TAY
    JSR ecl_box
    BCC ewa_n
    LDX EK
    LDA #0                      ; (oEnemy's whip events: countsAsKill true)
    STA EN0T,X
    LDA ETYP,X
    CMP #ET_GSP
    BNE ewa_ncv
    LDA #9                      ; (the giant spider's own: bank 4)
    JSR area2
    JMP ewa_n
ewa_ncv:
    CMP #ET_CAVE
    BEQ ewa_cv
    CMP #ET_SHOP                ; (the shopkeeper: through the caveman's)
    BNE ewa_dec
ewa_cv:
    JSR AREA_CVWHIP             ; (the caveman's own)
    JMP ewa_n
ewa_dec:
    DEC EHP,X
    LDA EWK                     ; (the machete, the mattock: 2)
    CMP #4
    BCC ewa_snd
    DEC EHP,X
ewa_snd:
    LDA #SN_HIT               ; (sound)
    JSR sfx_req
ewa_n:
    LDX EK
    INX
    JMP ewa_l
ewa_r:
    RTS

; ---- a new slot (a thrown thing), after every slot in use (the original's newest
; instance): X, carry clear; carry set if all 32 are taken. Empty slots at the end are
; given back first ----
en_new:
    LDX NEN
enn_t:
    CPX #0
    BEQ enn_go
    LDA ETYP-1,X
    BNE enn_go
    DEX
    JMP enn_t
enn_go:
    CPX #32
    BCS enn_r
    STX NEN
    INC NEN
    LDA #0
    STA ETYP,X
    STA EVXL,X
    STA EVXH,X
    STA EVYL,X
    STA EVYH,X
    STA ESTAT,X
    STA ECNT,X
    STA EFACE,X
    STA EHP,X
    STA EANL,X
    STA EANH,X
    STA EACT,X
    STA EAL0,X
    STA EAL1,X
    STA ESPR,X
    STA EN0VXL,X                ; (src/kali.asm's sacCount, KSAC)
    STA EN0T,X                  ; (counts as a kill: G3-9)
enn_r:
    RTS

; ---- the loot and kill counters (G3-9): kc_kill counts counter A for slot X's death
; unless it doesn't count (EN0T: countsAsKill false); kc_inc counts it always (at most
; 255). X kept, Y lost ----
kc_kill:
    LDY EN0T,X
    BNE kck_r
kc_inc:
    TAY
    LDA CNT,Y
    CMP #$FF
    BEQ kck_r
    ADC #1
    STA CNT,Y
kck_r:
    RTS

; ---- BXL/BXR: the player's sprite box (PBL/PBR by PSPR), mirrored when facing right
; at the draw (x-R-1 .. x-L-1); X = PSPR on return ----
pl_bx:
    LDX PSPR
    LDA PBL,X
    STA BXL
    LDA PBR,X
    STA BXR
    LDA FDRAW
    BEQ plbx_r
    LDA #$FF
    SEC
    SBC PBR,X
    STA BXL
    LDA #$FF
    SEC
    SBC PBL,X
    STA BXR
plbx_r:
    RTS

ecl_pbox:
    JSR pl_bx                   ; BXL/BXR: the player's box (X = PSPR)
ecl_pb:
    LDA BXL
    JSR x_plus
    LDA MT0
    STA CPLL
    LDA MT1
    STA CPLH
    LDA BXR
    JSR x_plus
    LDA MT0
    STA CPRL
    LDA MT1
    STA CPRH
    LDX PSPR
    LDA PBT,X
    JSR y_plus
    LDA MT0
    STA CPTL
    LDA MT1
    STA CPTH
    LDX PSPR
    LDA PBB,X
    JSR y_plus
    LDA MT0
    STA CPBL
    LDA MT1
    STA CPBH
    RTS

ecl_box:                        ; slot EK's box (Y) against the player's
    LDA EXL,X                   ; x + EBX0 <= the player's right
    CLC
    ADC EBX0,Y
    STA MT0
    LDA EXH,X
    ADC #0
    STA MT1
    LDA CPRL
    SEC
    SBC MT0
    LDA CPRH
    SBC MT1
    BMI ecb_no
    LDA EXL,X                   ; the player's left <= x + EBX1
    CLC
    ADC EBX1,Y
    STA MT0
    LDA EXH,X
    ADC #0
    STA MT1
    LDA MT0
    SEC
    SBC CPLL
    LDA MT1
    SBC CPLH
    BMI ecb_no
    LDA EYL,X                   ; y + EBY0 <= the player's bottom
    CLC
    ADC EBY0,Y
    JSR sf_mty                ; MT = A and slot X's y's high byte
    LDA CPBL
    SEC
    SBC MT0
    LDA CPBH
    SBC MT1
    BMI ecb_no
    LDA EYL,X                   ; the player's top <= y + EBY1
    CLC
    ADC EBY1,Y
    JSR sf_mty                ; MT = A and slot X's y's high byte
    LDA MT0
    SEC
    SBC CPTL
    LDA MT1
    SBC CPTH
    BMI ecb_no
    SEC
    RTS
ecb_no:
    CLC
    RTS

ecl_event:
    LDX EK                      ; |px - (x + 8)| > 12: nothing
    LDA EXL,X
    CLC
    ADC #8
    STA MT0
    LDA EXH,X
    JSR sf_dpx                ; |the player's x - A:MT0|
    BNE ece_r0
    LDA MT0
    CMP #13
    BCC ece_in
ece_r0:
    RTS
ece_in:
    LDA DEAD                    ; jumped on: not dead, jumping or falling, py < y + 8
    BNE ece_hurt
    LDA PST
    CMP #ST_JUMP
    BEQ ece_s1
    CMP #ST_FALL
    BNE ece_hurt
ece_s1:
    LDX EK
    LDA EYL,X
    CLC
    ADC #8
    JSR sf_mty                ; MT = A and slot X's y's high byte
    LDA PYL
    CMP MT0
    LDA PYH
    SBC MT1
    BCS ece_hurt
    LDX #2                      ; yVel = -6 - 0.2 yVel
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
    STA T1
    LDX EK
    LDA EHP,X
    SEC
    SBC T1
    STA EHP,X
    LDA #SN_HIT               ; (sound)
    JSR sfx_req
    LDA #0
    STA FALLT
    RTS
ece_hurt:
    LDA INVINC                  ; hurt: blink, invincible for 30, knocked away by 6
    BNE ece_no
    LDA #30
    STA BLINK
    STA INVINC
    LDX EK
    LDA PXL                     ; the player's x < x: -6
    CMP EXL,X
    LDA PXH
    SBC EXH,X
    LDA #0
    STA XVL
    LDA #6
    BCS ece_xr
    LDA #$FA
ece_xr:
    STA XVH
    LDA #SN_HURT               ; (sound)
    JSR sfx_req
    LDX EK                      ; a life off, if any left; none left: counted by its type
    LDY ETYP,X
    LDA ECST,Y
    TAY
    LDA #1
; ---- A lives off, if any left; none left then: the stat Y (SX_*; $FF none) + 1. X kept ----
pl_off:
    STA T1
    LDA PLIFE
    BEQ ece_no
    BMI ece_no
    SEC
    SBC T1
    STA PLIFE
    BEQ plo_c
    BPL ece_no
plo_c:
    TYA
    BMI ece_no
st_inc:                         ; the stat Y + 1 (BCD). X kept
    SED
    LDA STB,Y
    CLC
    ADC #1
    STA STB,Y
    LDA STB+1,Y
    ADC #0
    STA STB+1,Y
    CLD
ece_no:
    RTS
ECST:                           ; by slot type (0-10): the original's hanging spiders and bats
    .byte $FF,SX_ESNAKE,$FF,$FF,SX_ESPID,SX_ECAVE,$FF,SX_EGS,$FF,SX_ESHOP,SX_ESKEL ;   have no type

; ---- the enemies drawn: each slot active and of a ported type, at x / 2 ----
en_draw:
    LDX #$FF
end_nx:
    INX
    CPX NEN
    BCC end_go
    LDA TIKIH                   ; (the tiki head's hole, over its cells: bank 0)
    BEQ end_k
    LDA #42
    JSR b0_call
end_k:
    LDA KALIH                   ; (the Kali head's, the same: bank 0)
    BEQ end_g
    LDA #54
    JSR b0_call
end_g:
    LDA BALLS                   ; (Kali's chain: bank 5)
    BEQ end_gb
    LDA #15
    JSR b5_call
end_gb:
    LDA SPKN                    ; (the goods' sparkle: bank 3)
    BEQ end_gh
    LDA #123
    JSR dm_call
end_gh:
    LDA GHS                     ; (the ghost: bank 0)
    BEQ end_rt
    LDA #78
    JMP b0_call
end_rt:
    RTS
end_go:
    LDA EACT,X
    BEQ end_nx
    LDA ETYP,X
    BEQ end_nx
    CMP #ET_BOMB
    BCS end_it
    STX EK
    CMP #ET_GSP                 ; a giant spider: two parts (bank 4)
    BNE end_sk
    LDA #15
    JSR area2
    JMP end_next
end_sk:
    CMP #ET_SHOP                ; the shopkeeper: his throw's frames from x - 4 (bank 3)
    BNE end_one
    LDA #57
    JSR dm_call
    JMP end_next
end_one:
    LDA EYL,X                   ; spr_emit's y test first (D in T0): not in view, no more
    SEC
    SBC CYML
    STA T0
    LDA EYH,X
    SBC CYMH
    BNE end_nx
    LDA ETYP,X
    CMP #ET_SPHANG              ; a snake, a bat or a dropped spider: its frame first
    BEQ end_o4                  ;   (bank 4; X, T0 kept)
    CMP #ET_SPIDER+1
    BCS end_o4
    LDA #42
    JSR area2
end_o4:
    LDA EXH,X
    LSR A
    STA SXH
    LDA EXL,X
    ROR A
    STA SXL
    LDA ETYP,X                  ; (a flare: its two frames in turn, a column apart)
    CMP #ET_FLARE
    BNE end_nfl
    LDA LSTEPL
    AND #4
    CMP #4                      ; (carry: the second)
    LDA EN0GLO,X
    ADC #0
    JMP end_glo
end_nfl:
    LDA EN0GLO,X
end_glo:
    STA SGLO
    LDA EN0PW,X
    STA SPW
    LDA EN0PG,X
    STA SPG
    JSR spr_x
    JMP end_next
end_it:
    CMP #ET_OTHER
    BNE end_ex
    JMP end_nx
end_ex:
    STX EK
    CMP #ET_EXPL                ; an explosion: its three parts (the area's bank)
    BNE end_dc
    JSR AREA_XDRAW
    JMP end_next
end_dc:
    CMP #ET_BOULDER             ; the boulder: two parts (bank 0)
    BNE end_dc1
    LDA #39
    JSR b0_call
    JMP end_next
end_dc1:
    CMP #ET_DICE                ; a die: its red arrow while a bet is on (bank 3), then
    BNE end_o2                  ;   itself
    LDA #117
    JSR dm_call
end_o2:
    LDX EK
    LDA WHIP                    ; (the machete swung: not seen in the hand)
    CMP #2
    BNE end_o3
    INX
    CPX HOLD
    BEQ end_next
    DEX
end_o3:
    LDA ETYP,X                  ; a bomb arrow, the drawn bow with one: with its bomb
    CMP #ET_ARROW
    BNE end_th1
    LDA ESPR,X
    BNE end_ba
end_y:
    LDA EYL,X                   ; spr_emit's y test first (D in T0): not in view, no more
    SEC
    SBC CYML
    STA T0
    LDA EYH,X
    SBC CYMH
    BNE end_nj
    JMP end_o4
end_nj:
    JMP end_nx
end_th1:
    CMP #ET_BOW
    BNE end_y
    LDA BOWN
    CMP #64
    BCC end_y
end_ba:
    LDA EXH,X
    LSR A
    STA SXH
    LDA EXL,X
    ROR A
    STA SXL
    LDA EYL,X
    STA SYL
    LDA EYH,X
    STA SYH
    JSR AREA_BADRAW
end_next:
    LDX EK
    JMP end_nx
