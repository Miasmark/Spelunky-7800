;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
; The level generator (bank 5 of the CPU's half): the original's generator
; (scrInitLevel, scrLevelGen, scrRoomGen*, scrEntityGen, scrSetupWalls) on a
; cell grid, in the original's order of random calls. docs/LEVELGEN.md.
;
; Checked stage by stage against tools/gentwin.py (the original's generator on the
; same random numbers) with tools/gencmp.py.
;
; The work, in the CPU's bank RAM ($6000-$7FFF, free while a level loads):
;   GGRID  a byte a cell, 43 x the rows (column 42 holds the two border bricks the
;          original makes at x = 672): bits 0-4 the kind (GK_*), 5-7 the sprite
;   GFLG   a byte a cell: bit 0 invincible, 1 a shop's wall, 2-4 the things' classes
;          marked, 5-6 an overhang (bgCaveTop's first or second tile), 7 the dice
;          sign's top-left (bgDiceSign, 48 x 32: a craps shop's "Q"); 5-7 all: a wanted
;          poster's (bgWanted, 32 x 32: a shop's "W", for a murderer or a thief)
;   GSOL   the solids in creation order (GM's instance order, for `with oSolid`
;          and `with oBrick`): their cells, x and y ($FF x: destroyed)
;   GOFF   the objects off the grid (treasure, items...): kind, x, y (4 bytes)
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

GW         = 43               ; the grid's width
GGRID      = $6000
GFLG       = $6A00
GCRIME     = $213F            ; (src/game.asm's SKCRIME: a murderer, a thief)
GSOL       = $7400            ; up to 800 solids ($7400-$7A3F)
SOLMAX     = 800
GOFF       = $7A40            ; the things (not terrain): kind, sprite, cell x, y,
                              ;   offset x, y (signed): 6 bytes each, in creation order
GPATH      = $7E00            ; roomPath[x, y], x + 4 y (4 x 5)
GPOSS      = $7E14            ; roomPoss[x, y]
XS0        = $7E40            ; the random numbers: xorshift32's state
XS1        = $7E41
XS2        = $7E42
XS3        = $7E43
GCALLS     = $7E44            ; calls so far (24 bits)
GU0        = $7E48            ; rng_step's work
GU1        = $7E49
GU2        = $7E4A
GU3        = $7E4B
RNL        = $7E4C            ; rnd_n: n, the product
RNH        = $7E4D
GP0        = $7E4E
GP1        = $7E4F
GP2        = $7E50
GP3        = $7E51
GLEVEL     = $7E52            ; global.currLevel
GNSOL      = $7E53            ; solids made (16 bits)
GNSOLH     = $7E54
GNOFF      = $7E55            ; objects off the grid
GCX        = $7E56            ; a cell: column, row
GCY        = $7E57
GVAR       = $7E58            ; brick_new's sprite
GPTR       = $55              ; (2, zero page) a cell's address: the game's PTR and
GPT2       = $57              ;   PTR2, scratch while a level loads
GI         = $7E5B            ; loops
GJ         = $7E5C
GK         = $7E5D
GN         = $7E5E            ; scrLevelGen's n
GRX        = $7E5F            ; roomX, roomY, prevX, prevY
GRY        = $7E60
GPX        = $7E61
GPY        = $7E62
GD         = $7E63            ; d
GPKIL      = $7E69            ; gsol_pack: the entry read, the entries kept (16 bits each)
GPKIH      = $7E6A
GPKWL      = $7E6B
GPKWH      = $7E6C
GSP        = $7E59            ; the stack at the level's start, and the random numbers' state
GSX0       = $7E5A            ;   then: gen_over
GSX1       = $7E6D            ; (3)
GSTART     = $7E64            ; startRoomX (startRoomY is 0)
GENDX      = $7E65            ; endRoomX, endRoomY
GENDY      = $7E66
GSNAKE     = $7E67            ; snakePit
GSHOP      = $7E68            ; shop
GALTAR     = $7EA8            ; oGame.altar, idol, damsel
GIDOL      = $7EA9
GDAMSEL    = $7EAA
RCX        = $7EAB            ; a room: its first cell, roomPath, the one above, shopType
RCY        = $7EAC
RPATH      = $7EAD
RABOVE     = $7EAE
RSHOP      = $7EAF            ; 0 General, 1 Bomb, 2 Weapon, 3 Rare, 4 Clothing, 5 Craps,
RTPL       = $7EB0            ;   6 Kissing; the template
RI         = $7EB1            ; the room's loops and temporaries
RJ         = $7EB2
RT0        = $7EB3
RT1        = $7EB4
RT2        = $7EB5
RN         = $7EB6
RM         = $7EB7
GJV        = $7EB8            ; (2) a handler's address (JMP indirect)
OKIND      = $7EBA            ; a thing being made: kind, sprite, offset from its cell
OVAR       = $7EBB
ODX        = $7EBC
ODY        = $7EBD
GOFFP      = $7EBE            ; (2) the next thing's place in GOFF
GDARK      = $7EC0            ; darkLevel, hadDarkLevel, genUdjatEye
GHADDARK   = $7EC1
GUDJAT     = $7EC2
GNODARK    = $7EC3            ; noDarkLevel (an input: set by the last level's time)
ELOCK      = $7EC4            ; scrEntityGen: LockedChest, Key, giantSpider, genGiantSpider,
GEQF2      = $5FF9            ; the game's EQF2 (src/game.asm): bit 4 madeUdjatEye, kept
                              ;   across levels (above the RAM tables)
EKEY       = $7EC5            ;   lockedChestChance
EGIANT     = $7EC6
EGENG      = $7EC7
ELCC       = $7EC8
ESIL       = $7EC9            ; the solid being worked on (16 bits), its cell, its position
ESIH       = $7ECA
ECX        = $7ECB
ECY        = $7ECC
SXL        = $7ECD
SXH        = $7ECE
SYL        = $7ECF
SYH        = $7ED0
GQXL       = $7ED1            ; a point (pixels)
GQXH       = $7ED2
GQYL       = $7ED3
GQYH       = $7ED4
TPXL       = $7ED5            ; a thing's position, its box
TPXH       = $7ED6
TPYL       = $7ED7
TPYH       = $7ED8
TX0L       = $7ED9
TX0H       = $7EDA
TX1L       = $7EDB
TX1H       = $7EDC
TY0L       = $7EDD
TY0H       = $7EDE
TY1L       = $7EDF
TY1H       = $7EE0
ECOL       = $7EE1            ; colStuff
ENTCX      = $7EE2            ; the entrance's cell, the exit's ($FF: none yet)
ENTCY      = $7EE3
EXCX       = $7EE4
EXCY       = $7EE5
EIDOL      = $7EE6            ; an idol made, and its box
EIDX0L     = $7EE7
EIDX0H     = $7EE8
EIDX1L     = $7EE9
EIDX1H     = $7EEA
EIDY0L     = $7EEB
EIDY0H     = $7EEC
EIDY1L     = $7EED
EIDY1H     = $7EEE
NIDX       = $7EEF
EN         = $7EF0            ; the key's passes, rolls, place in GOFF, things left
EKROLL     = $7EF1
EKP        = $7EF2
EKN        = $7EF4
ENSL       = $7EF5            ; the solids before the traps
ENSH       = $7EF6
TMCX       = $7EF7            ; t_mark's kept cell
TMCY       = $7EF8
RUBK       = $7EF9            ; a rubble piece: kind, rolls, x
RUBA       = $7EFA
RUBB       = $7EFB
RUBX       = $7EFC
WUP        = $7EFD            ; a brick's up, down
WDN        = $7EFE
GEXT       = $7F50            ; the 20 extras: half, column, row
CC0        = $7F90            ; a box's cells
CC1        = $7F91
CR0        = $7F92
CR1        = $7F93
SPL        = $7F94            ; the solid's neighbourhood pointer
SPH        = $7F95
RTL        = $7F96            ; rtest's threshold
RTH        = $7F97
GROWS      = 34               ; the grid's rows (the Mines' rLevel)
GTRACE     = $7FF0            ; (a debugging trace: gencmp.py's Lua logs every write)
GMARK      = $7FF1            ; (the stages' times: the Lua logs each write's time)
TC_TREASURE = 1               ; the things' classes (TCLS)
TC_CHEST   = 2
TC_ENEMY   = 4
GTMP       = $7F00            ; a room's template, as it's worked on (80)
OFFMAX     = 160              ; things at most (6 bytes each: $7A40-$7DFF)
GSTGN      = 7                ; the stages marked (gencmp.py)
GSTG       = $7E70            ; the stages' random-number marks: 7 bytes each (calls 3,
                              ;   state 4), for gencmp.py
GDONE      = $7EFF            ; $A5: the generator has finished ($EE: a BRK)

GK_NONE    = 0                ; the kinds on the grid
GK_BRICK   = 1
GK_BLOCK   = 2
GK_PUSH    = 3
GK_LADDER  = 4
GK_LTOP    = 5
GK_SPIKES  = 6
GK_ENTR    = 7
GK_EXIT    = 8
GK_ALTARL  = 9                ; (solid: SOLIDK)
GK_ALTARR  = 10
GK_SACL    = 11
GK_SACR    = 12
GK_ICE     = 13               ; oSolid with sIceBlock (a shop's wall)
GK_SMOOTH  = 14               ; oBrickSmooth
GK_SIGN    = 15               ; oSign, its sprite the shop's type
GK_ARROWL  = 16               ; oArrowTrapLeft (sprite 1: lit)
GK_ARROWR  = 17

GO_SNAKE   = 1                ; the things (tools/gencmp.py has the names)
GO_CHEST   = 2
GO_IDOL    = 3
GO_TIKI    = 4
GO_KALI    = 5
GO_LAMP    = 6
GO_LAMPRED = 7
GO_SHOPKEEPER = 8
GO_DICE    = 9
GO_DAMSEL  = 10
GO_RUBY    = 11
GO_SAPPHIRE = 12
GO_EMERALD = 13
GO_MATTOCK = 14
GO_JETPACK = 15
GO_CAPE    = 16
GO_SHOTGUN = 17
GO_TELEPORTER = 18
GO_GLOVES  = 19
GO_SPECTACLES = 20
GO_WEBCANNON = 21
GO_PISTOL  = 22
GO_MITT    = 23
GO_PASTE   = 24
GO_SPRINGSHOES = 25
GO_SPIKESHOES = 26
GO_MACHETE = 27
GO_BOMBBOX = 28
GO_BOW     = 29
GO_COMPASS = 30
GO_PARAPICKUP = 31
GO_ROPEPILE = 32
GO_BOMBBAG = 33
GO_ROCK    = 34
GO_JAR     = 35
GO_WEB     = 36
GO_CRATE   = 37
GO_LOCKEDCHEST = 38
GO_FAKEBONES = 39
GO_BONES   = 40
GO_SKULL   = 41
GO_GOLDBAR = 42
GO_GOLDBARS = 43
GO_GIANTSPIDER = 44
GO_BAT     = 45
GO_SPIDERHANG = 46
GO_SCARAB  = 47
GO_CAVEMAN = 48
GO_KEY     = 49
GO_FLARECRATE = 50
GO_RUBBLE  = 51               ; (a destroyed block's: kept for the random numbers)
GO_RUBBLESMALL = 52

GV_BRICK   = $00              ; oBrick's sprites, bits 5-7
GV_BRICK2  = $20
GV_GOLD    = $40
GV_GOLDBIG = $60
GV_CAVEUP  = $80              ; (scrSetupWalls)
GV_CAVEUP2 = $A0
GV_BRICKDOWN = $C0

PROB_SNAKE = 8                ; scrClearGlobals' probabilities

    .org $8000
    JMP gen_level             ; $8000: a level (the seed in XS0..XS3, GLEVEL)
    .byte 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0 ; $8003: src/ball.asm's nine jumps (tools/stbuild.py)

; ==========================================================================
; A level: scrInitLevel's order
; ==========================================================================
gen_level:
    LDA GEQF2                 ; (madeUdjatEye before it: gen_cap)
    PHA
    TSX
    STX GSP
gen_again:
    LDA XS0
    STA GSX0
    LDX #2
gag_x:
    LDA XS1,X
    STA GSX1,X
    DEX
    BPL gag_x
    LDA #0
    STA GCALLS
    STA GCALLS+1
    STA GCALLS+2
    STA GNSOL
    STA GNSOLH
    STA GNOFF
    STA GSNAKE
    STA GSHOP
    STA GDARK
    STA GHADDARK
    STA GUDJAT
    STA EIDOL
    LDA #$FF
    STA ENTCX
    STA EXCX
    LDA #<GOFF
    STA GOFFP
    LDA #>GOFF
    STA GOFFP+1
    JSR gclear
    LDX #0                    ; stage 0: scrInitLevel begins
    JSR gstage
    JSR gen_borders           ; the side walls
    LDX #7                    ; stage 1: the borders made
    JSR gstage
    JSR gen_path              ; scrLevelGen
    LDX #14                   ; stage 2: the path
    JSR gstage
    JSR gen_rooms             ; scrRoomGen for each room
    JSR gen_flags             ; the dark level's and the Udjat eye's rolls
    LDX #21                   ; stage 3: the rooms (scrEntityGen begins)
    JSR gstage
    JSR gen_entities          ; scrEntityGen
    LDX #28                   ; stage 4: the entities (scrSetupWalls begins)
    JSR gstage
    JSR gen_walls             ; scrSetupWalls
    JSR gen_blocks            ;   its blocks
    LDX #35                   ; stage 5: the walls
    JSR gstage
    JSR gen_extras            ; the background's details
    JSR gen_clean             ; the treasure in invincible solids
    LDX #42                   ; stage 6: the end
    JSR gstage
    JSR gen_cap               ; more than fits: the level made again, from the numbers as
    PLA                       ;   they are now (the user's decision, 2026-12-04 and -23)
    BCC gl_ok
gl_new:
    PHA
    STA GEQF2
    JMP gen_again
gl_ok:
    LDA #$A5                  ; (done: $A5; a BRK: $EE)
    STA GDONE
    RTS

; ---- a list full before the level is done (more than SOLMAX solids stand: about 1 level in
; 1,300; OFFMAX things: never seen): made again from the start, from the number after the one it
; began with (tools/levelgen.py Full) ----
gen_over:
    LDX GSP
    TXS
    LDA GSX0
    STA XS0
    LDX #2
gov_x:
    LDA GSX1,X
    STA XS1,X
    DEX
    BPL gov_x
    JSR rng_step
    PLA
    JMP gl_new

; ---- carry set: more than the port holds (tools/levelgen.py over_cap does the same):
; - a giant spider and a caveman with a tiki head or fake bones: MARIA's block $60 can't hold
;   the boulder's or the skeleton's art beside both (A1; about 1 level in 75);
; - more than 16 push blocks (PBMAX; about 1 in 500) or 48 treasures (TRMAX; 45 the most seen) ----
CAPPB      = 16
CAPTR      = 48
gen_cap:
    LDA #<GGRID               ; the push blocks: the grid's six pages (past its end: zeros)
    STA GPTR
    LDA #>GGRID
    STA GPTR+1
    LDX #0
    LDY #0
    STY GJ                    ; (the treasures)
gcp_p:
    LDA (GPTR),Y
    AND #31
    CMP #GK_PUSH
    BNE gcp_pn
    INX
gcp_pn:
    INY
    BNE gcp_p
    INC GPTR+1
    LDA GPTR+1
    CMP #>GGRID+$600
    BNE gcp_p
    CPX #CAPPB+1
    BCS gcp_r
    LDA #<GOFF
    STA GPTR
    LDA #>GOFF
    STA GPTR+1
    LDA #0
    STA GI                    ; bit 0 a giant spider, 1 a caveman, 2 either of the others
    LDX GNOFF
    BEQ gcp_no
gcp_l:
    LDY #0
    LDA (GPTR),Y
    CMP #GO_RUBY              ; a treasure: a big gem, gold
    BCC gcp_nt
    CMP #GO_EMERALD+1
    BCC gcp_t
    CMP #GO_GOLDBAR
    BCC gcp_nt
    CMP #GO_GOLDBARS+1
    BCS gcp_nt
gcp_t:
    INC GJ
gcp_nt:
    INY
    CMP #GO_GIANTSPIDER
    BEQ gcp_f
    INY
    CMP #GO_CAVEMAN
    BEQ gcp_f
    LDY #4
    CMP #GO_TIKI
    BEQ gcp_f
    CMP #GO_FAKEBONES
    BNE gcp_n
gcp_f:
    TYA
    ORA GI
    STA GI
gcp_n:
    LDA GPTR
    CLC
    ADC #6
    STA GPTR
    BCC gcp_c
    INC GPTR+1
gcp_c:
    DEX
    BNE gcp_l
    LDA GI
    CMP #7                    ; (carry set: all three)
    BCS gcp_r
    LDA GJ
    CMP #CAPTR+1
gcp_r:
    RTS
gcp_no:
    CLC
    RTS

gstage:                       ; the random numbers so far, at GSTG + X
    STX GMARK                 ; (the harness times the stages by these writes)
    LDA GCALLS
    STA GSTG,X
    LDA GCALLS+1
    STA GSTG+1,X
    LDA GCALLS+2
    STA GSTG+2,X
    LDA XS0
    STA GSTG+3,X
    LDA XS1
    STA GSTG+4,X
    LDA XS2
    STA GSTG+5,X
    LDA XS3
    STA GSTG+6,X
    RTS

gclear:                       ; the grids and the path clear
    LDA #<GGRID
    STA GPTR
    LDA #>GGRID
    STA GPTR+1
    LDX #20                   ; $6000-$73FF: the grid and the flags
    LDY #0
    TYA
gcl_l:
    STA (GPTR),Y
    INY
    BNE gcl_l
    INC GPTR+1
    DEX
    BNE gcl_l
    LDX #39
gcl_p:
    STA GPATH,X
    DEX
    BPL gcl_p
    RTS

; ==========================================================================
; The random numbers: xorshift32 (8, 9, 23); a call's s is the top 16 bits
; ==========================================================================
rng_step:
    INC GCALLS
    BNE rs_c
    INC GCALLS+1
    BNE rs_c
    INC GCALLS+2
rs_c:
    LDA XS3                   ; x ^= x << 8: each byte with the one below (top first)
    EOR XS2
    STA XS3
    LDA XS2
    EOR XS1
    STA XS2
    LDA XS1
    EOR XS0
    STA XS1
    LDA XS3                   ; x ^= x >> 9: (x >> 8) >> 1
    LSR A
    STA GU2
    LDA XS2
    ROR A
    STA GU1
    LDA XS1
    ROR A
    EOR XS0
    STA XS0
    LDA XS1
    EOR GU1
    STA XS1
    LDA XS2
    EOR GU2
    STA XS2
    LDA XS1                   ; x ^= x << 23: x1's low bit and x0 into the top byte,
    LSR A                     ;   x0's low bit into the next
    LDA XS0
    ROR A
    EOR XS3
    STA XS3
    LDA #0
    ROR A
    EOR XS2
    STA XS2
    RTS

; rand(a, b) = a + floor(random(n)), n = b - a + 1: A = n's low byte, X = its high byte
; -> A = (s * n) >> 16's low byte, GP3 its high byte (add a yourself)
rnd_n:
    STA GTRACE                ; (the trace: each call's range, low byte)
    STA RNL
    STX RNH
    JSR rng_step
    LDA #0
    STA GP2
    STA GP3
    STA GP1
    STA GP0
    LDA RNH
    BNE rn_16
    LDX #8                    ; n < 256: 8 steps, the result is the top byte
rn_8:
    LSR RNL
    BCC rn_8n
    CLC
    LDA GP2
    ADC XS2
    STA GP2
    LDA GP3
    ADC XS3
    STA GP3
rn_8n:
    ROR GP3
    ROR GP2
    ROR GP1
    DEX
    BNE rn_8
    LDA GP3
    LDX #0
    STX GP3
    RTS
rn_16:
    LDX #16
rn_16l:
    LSR RNH
    ROR RNL
    BCC rn_16n
    CLC
    LDA GP2
    ADC XS2
    STA GP2
    LDA GP3
    ADC XS3
    STA GP3
rn_16n:
    ROR GP3
    ROR GP2
    ROR GP1
    ROR GP0
    DEX
    BNE rn_16l
    LDA GP2
    RTS

; ==========================================================================
; The grid
; ==========================================================================
gcell:                        ; GPTR = the address of cell (GCX, GCY) in GGRID; Y = 0
    LDX GCY
    LDA GROWL,X
    CLC
    ADC GCX
    STA GPTR
    LDA GROWH,X
    ADC #0
    STA GPTR+1
    LDY #0
    RTS

gsol_add:                     ; the cell at GPTR (in GGRID) joins the solids' list
    JSR gsol_full             ; (full: the destroyed ones out; still full: the level again)
    BCC gsa_ok
    JSR gsol_pack
    JSR gsol_full
    BCC gsa_ok
    JMP gen_over
gsa_ok:
    LDA GNSOL                 ; GSOL + 2 n
    ASL A
    STA GPT2
    LDA GNSOLH
    JSR sg_gsol               ; GPT2 = GSOL + 2 x (A:GPT2)'s
    LDY #0                    ; the cell: x, y ($FF x: destroyed)
    LDA GCX
    STA (GPT2),Y
    INY
    LDA GCY
    STA (GPT2),Y
    INC GNSOL
    BNE gsa_d
    INC GNSOLH
gsa_d:
    RTS
gsol_full:                    ; carry set: SOLMAX entries made
    LDA GNSOLH
    CMP #>SOLMAX
    BNE gsf_r
    LDA GNSOL
    CMP #<SOLMAX
gsf_r:
    RTS
gsol_pack:                    ; the destroyed entries ($FF x) out of GSOL, the order kept;
    LDA GPTR                  ;   the loops' places follow: ESI (the one being worked
    PHA                       ;   on: the kept ones up to it, less 1) and ENS (a bound:
    LDA GPTR+1                ;   the kept ones before it)
    PHA
    LDA #<GSOL                ; GPT2 reads, GPTR writes
    STA GPT2
    STA GPTR
    LDA #>GSOL
    STA GPT2+1
    STA GPTR+1
    LDA #0
    STA GPKIL
    STA GPKIH
    STA GPKWL
    STA GPKWH
gpk_l:
    LDA GPKIL                 ; ENS at this entry: the kept ones before it
    CMP ENSL
    BNE gpk_1
    LDA GPKIH
    CMP ENSH
    BNE gpk_1
    LDA GPKWL
    STA ENSL
    LDA GPKWH
    STA ENSH
gpk_1:
    LDA GPKIL                 ; all read?
    CMP GNSOL
    BNE gpk_2
    LDA GPKIH
    CMP GNSOLH
    BEQ gpk_d
gpk_2:
    LDY #0
    LDA (GPT2),Y
    CMP #$FF
    BEQ gpk_3
    STA (GPTR),Y              ; kept
    INY
    LDA (GPT2),Y
    STA (GPTR),Y
    LDA GPTR
    CLC
    ADC #2
    STA GPTR
    BCC gpk_w
    INC GPTR+1
gpk_w:
    INC GPKWL
    BNE gpk_3
    INC GPKWH
gpk_3:
    LDA GPKIL                 ; ESI this entry: the kept ones so far, less 1
    CMP ESIL
    BNE gpk_4
    LDA GPKIH
    CMP ESIH
    BNE gpk_4
    LDA GPKWL
    SEC
    SBC #1
    STA ESIL
    LDA GPKWH
    SBC #0
    STA ESIH
gpk_4:
    LDA GPT2
    CLC
    ADC #2
    STA GPT2
    BCC gpk_i
    INC GPT2+1
gpk_i:
    INC GPKIL
    BNE gpk_l
    INC GPKIH
    JMP gpk_l
gpk_d:
    LDA GPKWL
    STA GNSOL
    LDA GPKWH
    STA GNSOLH
    PLA
    STA GPTR+1
    PLA
    STA GPTR
    RTS

; ---- oBrick at (GCX, GCY): its create event's rolls; GVAR = its sprite ----
brick_new:
    LDA #<6554                ; rand(1,10) == 1 (s < ceil(65536 / 10)): sBrick2
    STA RTL
    LDA #>6554
    STA RTH
    LDA #10
    JSR rtest
    LDY #GV_BRICK
    BCS bn_1
    LDY #GV_BRICK2
bn_1:
    STY GVAR
    LDA #100                  ; rand(1,100) under 20 (s < 12452) gold, under 30 (s < 19006)
    STA GTRACE                ;   big gold
    JSR rng_step
    LDA XS2
    CMP #<12452
    LDA XS3
    SBC #>12452
    BCS bn_2
    LDA #GV_GOLD
    STA GVAR
    BCC bn_put
bn_2:
    LDA XS2
    CMP #<19006
    LDA XS3
    SBC #>19006
    BCS bn_3
    LDA #GV_GOLDBIG
    STA GVAR
    BCC bn_put
bn_3:
    LDA GCX                   ; inside (x > 1, x < 656, y > 1, y < 528): the jewels'
    BEQ bn_put                ;   rolls (not yet: no border brick gets them)
    CMP #41
    BCS bn_put
    LDA GCY
    BEQ bn_put
    CMP #33
    BCS bn_put
    JSR bn_put                ; the brick, then its jewel rolls
    LDA #100                  ; rand(1,100) == 1: a sapphire in it
    JSR rnd1
    BNE bn_j2
    LDA #GO_SAPPHIRE
    JMP bn_jw
bn_j2:
    LDA #120                  ; rand(1,120) == 1: an emerald
    JSR rnd1
    BNE bn_j3
    LDA #GO_EMERALD
    JMP bn_jw
bn_j3:
    LDA #140                  ; rand(1,140) == 1: a ruby
    JSR rnd1
    BNE bn_j4
    LDA #GO_RUBY
bn_jw:
    JMP sg_off88              ; a thing at x + 8, y + 8
bn_j4:
    LDA #<55                  ; rand(1,1200) == 1 (s < 55): an underground item
    STA RTL
    LDA #0
    STA RTH
    LDA #<1200
    JSR rtest
    BCS bn_jn
    JMP item_under
bn_jn:
    RTS
bn_put:
    JSR gcell
    LDA GVAR
    ORA #GK_BRICK
    STA (GPTR),Y
    JMP gsol_add

; ==========================================================================
; scrInitLevel's side walls (the Mines): columns 0, 41 and rows 0, 33 (and 42
; on rows 0 and 33), bricks with their sprite set back to sBrick, invincible
; ==========================================================================
gen_borders:
    LDA #0
    STA GCX
gbd_i:
    LDA #0
    STA GCY
gbd_j:
    LDA GCX
    BEQ gbd_y
    CMP #41
    BEQ gbd_y
    LDA GCY
    BEQ gbd_y
    CMP #33
    BCC gbd_n
gbd_y:
    JSR brick_new
    JSR gcell
    LDA #GK_BRICK             ; sprite_index = sBrick; invincible
    STA (GPTR),Y
    LDA GPTR+1
    CLC
    ADC #$0A                  ; (GFLG - GGRID: $0A00)
    STA GPTR+1
    LDA #1
    STA (GPTR),Y
gbd_n:
    INC GCY
    LDA GCY
    CMP #34
    BCC gbd_j
    INC GCX
    LDA GCX
    CMP #43
    BCC gbd_i
    RTS

; ==========================================================================
; scrLevelGen (the Mines): the path, the snake pit, the shop
; ==========================================================================
gen_path:
    LDA #4                    ; startRoomX = rand(0,3)
    LDX #0
    JSR rnd_n
    STA GSTART
    STA GRX
    STA GPX
    LDA #0
    STA GRY
    STA GPY
    LDX GRX                   ; roomPath[roomX, 0] = 1
    LDA #1
    STA GPATH,X
    LDA #4                    ; n = rand(0,3)
    LDX #0
    JSR rnd_n
    STA GN
gp_loop:
    LDA GRY                   ; while (roomY < 4)
    CMP #4
    BCC gp_step
    JMP gp_snake
gp_step:
    LDA #0
    STA GD
    LDA GRX                   ; 0: rand(3,5); 3: rand(5,7); else rand(1,5)
    BNE gp_r1
    LDA #3
    LDX #0
    JSR rnd_n
    CLC
    ADC #3
    JMP gp_n
gp_r1:
    CMP #3
    BNE gp_r2
    LDA #3
    LDX #0
    JSR rnd_n
    CLC
    ADC #5
    JMP gp_n
gp_r2:
    LDA #5
    LDX #0
    JSR rnd_n
    CLC
    ADC #1
gp_n:
    STA GN
    CMP #3                    ; n < 3 or n > 5: left
    BCC gp_left
    CMP #6
    BCS gp_left
    CMP #5
    BEQ gp_down
    BNE gp_right                ; 3 or 4: right
gp_left:
    LDA GRX                   ; if roomX > 0: if path[x-1] == 0: x -= 1
    BEQ gp_l2                 ;   else if roomX < 3: if path[x+1] == 0: x += 1
    JSR gp_at                 ;     else n = 5 (else binds to the nearest if)
    DEX
    LDA GPATH,X
    BNE gp_lelse
    DEC GRX
    JMP gp_md
gp_lelse:
    LDA GRX
    CMP #3
    BCS gp_md
    JSR gp_at
    INX
    LDA GPATH,X
    BNE gp_l5
    INC GRX
    JMP gp_md
gp_l5:
    LDA #5
    STA GN
    BNE gp_md
gp_l2:
    JMP gp_md
gp_right:
    LDA GRX                   ; if roomX < 3: if path[x+1] == 0: x += 1
    CMP #3                    ;   else if roomX > 0: if path[x-1] == 0: x -= 1
    BCS gp_md                 ;     else n = 5
    JSR gp_at
    INX
    LDA GPATH,X
    BNE gp_relse
    INC GRX
    JMP gp_md
gp_relse:
    LDA GRX
    BEQ gp_md
    JSR gp_at
    DEX
    LDA GPATH,X
    BNE gp_r5
    DEC GRX
    JMP gp_md
gp_r5:
    LDA #5
    STA GN
gp_md:
    LDA GN                    ; n == 5: down
    CMP #5
    BNE gp_nd
gp_down:
    INC GRY
    LDA #1
    STA GD
    LDA GRY
    CMP #4
    BCS gp_end
    LDA GPY                   ; path[prev] = 2, path[room] = 3
    ASL A
    ASL A
    CLC
    ADC GPX
    TAX
    LDA #2
    STA GPATH,X
    JSR gp_at
    LDA #3
    STA GPATH,X
    BNE gp_nd
gp_end:
    LDA GRX
    STA GENDX
    LDA GRY
    SEC
    SBC #1
    STA GENDY
gp_nd:
    LDA GD                    ; not d: path[room] = 1
    BNE gp_prev
    JSR gp_at
    LDA #1
    STA GPATH,X
gp_prev:
    LDA GRX
    STA GPX
    LDA GRY
    STA GPY
    JMP gp_loop

gp_at:                        ; X = roomX + 4 roomY
    LDA GRY
    ASL A
    ASL A
    CLC
    ADC GRX
    TAX
    RTS

; ---- the snake pit (the Mines): rooms off the path three high ----
gp_snake:
    LDA #0
    STA GJ
gps_j:
    LDA #0
    STA GI
gps_i:
    LDA GJ                    ; path[i,j], path[i,j+1], path[i,j+2] all 0 (and only then
    ASL A                     ;   the roll)
    ASL A
    CLC
    ADC GI
    TAX
    LDA GPATH,X
    ORA GPATH+4,X
    ORA GPATH+8,X
    BNE gps_n
    STX GK
    LDA #PROB_SNAKE           ; rand(1, probSnakePit) == 1
    LDX #0
    JSR rnd_n
    CMP #0
    BNE gps_n
    LDX GK
    LDA #7                    ; the top
    STA GPATH,X
    LDA GPATH+8,X             ; (path[i,j+2] is 0 here)
    BNE gps_9
    LDA #8
    STA GPATH+4,X
    LDA GJ
    BNE gps_j1
    LDA GPATH+12,X            ; j == 0: three deep if path[i,3] is free
    BNE gps_j0
    LDA #8
    STA GPATH+8,X
    LDA #9
    STA GPATH+12,X
    BNE gps_set
gps_j0:
    LDA #9
    STA GPATH+8,X
    BNE gps_set
gps_j1:
    LDA #9
    STA GPATH+8,X
    BNE gps_set
gps_9:
    LDA #9
    STA GPATH+4,X
gps_set:
    LDA #1
    STA GSNAKE
    BNE gp_row4
gps_n:
    INC GI
    LDA GI
    CMP #4
    BCS gps_nj
    BCC gps_i
gps_nj:
    INC GJ
    LDA GJ
    CMP #2
    BCS gp_row4
    JMP gps_j
gp_row4:
    LDA #0                    ; roomPath[*, 4] = 0
    STA GPATH+16
    STA GPATH+17
    STA GPATH+18
    STA GPATH+19

; ---- the shop: rand(1, level) <= 2 and level > 1 (the roll always made) ----
    LDA GLEVEL
    LDX #0
    JSR rnd_n
    CMP #2                    ; rand <= 2: A (rand - 1) < 2
    BCS gpo_x
    LDA GLEVEL
    CMP #2
    BCS gpo_go
gpo_x:
    RTS
gpo_go:
    LDA #0                    ; the candidates: an empty room beside the path
    STA GI                    ;   (i counts them)
    STA GK
gpo_k:
    LDA #0
    STA GJ
gpo_j:
    LDA GK
    ASL A
    ASL A
    CLC
    ADC GJ
    TAX
    LDA #0
    STA GPOSS,X
    LDA GPATH,X
    BNE gpo_jn
    LDA GJ
    CMP #3
    BCS gpo_left
    LDA GPATH+1,X             ; j < 3: the room to the right on the path (1 or 2)
    CMP #1
    BEQ gpo_r
    CMP #2
    BNE gpo_jn
gpo_r:
    LDA #4
    STA GPOSS,X
    INC GI
    JMP gpo_jn
gpo_left:
    LDA GPATH-1,X             ; j == 3 (> 0): the room to the left
    CMP #1
    BEQ gpo_l
    CMP #2
    BNE gpo_jn
gpo_l:
    LDA #5
    STA GPOSS,X
    INC GI
gpo_jn:
    INC GJ
    LDA GJ
    CMP #4
    BCC gpo_j
    INC GK
    LDA GK
    CMP #4
    BCC gpo_k
    LDA GI                    ; one of them, rand(0, i-1)
    BEQ gpo_no
    LDX #0
    JSR rnd_n
    STA GN
    LDX #0
gpo_pick:
    LDA GPOSS,X
    BEQ gpo_pn
    LDA GN
    BNE gpo_dec
    LDA GPOSS,X
    STA GPATH,X
    LDA #1
    STA GSHOP
    RTS
gpo_dec:
    DEC GN
gpo_pn:
    INX
    CPX #16
    BCC gpo_pick
gpo_no:
    RTS

; ==========================================================================
; The rooms (scrRoomGen, the Mines): each oRoom in creation order (rows from the
; top, left to right). Room (rx, ry) starts at cell (1 + 10 rx, 1 + 8 ry).
; ==========================================================================
gen_rooms:
    LDA #0
    STA GALTAR
    STA GIDOL
    STA GDAMSEL
    STA GRY
grm_y:
    LDA #0
    STA GRX
grm_x:
    JSR room_one
    INC GRX
    LDA GRX
    CMP #4
    BCC grm_x
    INC GRY
    LDA GRY
    CMP #4
    BCC grm_y
    RTS

rnd_a:                        ; A = n (< 256) -> A = floor(random(n))
    LDX #0
    JMP rnd_n
rnd1:                         ; rand(1, A) == 1: Z set. (s * N) >> 16 == 0 is s < ceil(65536
    STA GTRACE                ;   / N): a compare with RTHL/RTHH, no multiply (N = 1: always)
    TAX
    JSR rng_step
    CPX #1
    BEQ r1_y
    LDA XS2
    CMP RTHL,X
    LDA XS3
    SBC RTHH,X
    BCC r1_y
    LDA #1
    RTS
r1_y:
    LDA #0
    RTS

room_one:
    LDA GRX                   ; the room's first cell
    ASL A
    ASL A
    CLC
    ADC GRX
    ASL A
    CLC
    ADC #1
    STA RCX
    LDA GRY
    ASL A
    ASL A
    ASL A
    CLC
    ADC #1
    STA RCY
    JSR gp_at                 ; roomPath, and the one above (-1 on the top row)
    LDA GPATH,X
    STA RPATH
    LDA #$FF
    STA RABOVE
    LDA GRY
    BEQ ro_a
    LDA GPATH-4,X
    STA RABOVE
ro_a:
    LDA #0
    STA RSHOP                 ; shopType "General"
    LDA GRX                   ; the start room
    CMP GSTART
    BNE ro_end
    LDA GRY
    BNE ro_end
    LDA RPATH                 ; a drop below: rand(5,8), else rand(1,4)
    CMP #2
    BNE ro_s1
    LDA #4
    JSR rnd_a
    CLC
    ADC #5
    JMP ro_st
ro_s1:
    LDA #4
    JSR sg_rnd1               ; 1 .. A at random
ro_st:
    STA GN
    LDA #<RT_START
    LDX #>RT_START
    JMP ro_case
ro_end:
    LDA GRX                   ; the end room
    CMP GENDX
    BNE ro_side
    LDA GRY
    CMP GENDY
    BNE ro_side
    LDA RABOVE                ; a drop above: rand(2,4), else rand(3,6)
    CMP #2
    BNE ro_e1
    LDA #3
    JSR rnd_a
    CLC
    ADC #2
    JMP ro_et
ro_e1:
    LDA #4
    JSR rnd_a
    CLC
    ADC #3
ro_et:
    STA GN
    LDA #<RT_END
    LDX #>RT_END
    JMP ro_case
ro_side:
    LDA RPATH                 ; a side room (0)
    BEQ ro_sd
    BNE ro_m1
ro_sd:
    LDA GLEVEL                ; level > 1, no altar yet, rand(1,16) == 1: the altar
    CMP #2
    BCC ro_sd2
    LDA GALTAR
    BNE ro_sd2
    LDA #16
    JSR rnd1
    BNE ro_sd2
    LDA #11
    STA GN
    LDA #1
    STA GALTAR
    BNE ro_sdt
ro_sd2:
    LDA GIDOL                 ; an idol made, or the bottom row: rand(1,9)
    BNE ro_sd3
    LDA GRY
    CMP #3
    BEQ ro_sd3
    LDA #10                   ; else rand(1,10); 10 is the idol
    JSR sg_rnd1               ; 1 .. A at random
    STA GN
    CMP #10
    BNE ro_sdt
    LDA #1
    STA GIDOL
    BNE ro_sdt
ro_sd3:
    LDA #9
    JSR sg_rnd1               ; 1 .. A at random
    STA GN
ro_sdt:
    LDA #<RT_SIDE
    LDX #>RT_SIDE
    JMP ro_case
ro_m1:
    CMP #1                    ; a main room (1): rand(1,12)
    BNE ro_m3
    LDA #12
    JSR sg_rnd1               ; 1 .. A at random
    STA GN
    LDA #<RT_MAIN1
    LDX #>RT_MAIN1
    JMP ro_case
ro_m3:
    CMP #3                    ; a main room (3): rand(1,8)
    BNE ro_shop
    LDA #8
    JSR sg_rnd1               ; 1 .. A at random
    STA GN
    LDA #<RT_MAIN3
    LDX #>RT_MAIN3
    JMP ro_case
ro_shop:
    CMP #4                    ; a shop (4, 5): its template, then rand(1,7) the type;
    BEQ ro_sh4                ;   Craps and Kissing their own templates
    CMP #5
    BNE ro_sn
    LDA #<RT_SHOP5
    LDX #>RT_SHOP5
    JMP ro_sh
ro_sh4:
    LDA #<RT_SHOP4
    LDX #>RT_SHOP4
ro_sh:
    STA GPT2
    STX GPT2+1
    LDY #0
    LDA (GPT2),Y
    STA RTPL
    LDA #7
    JSR rnd_a
    STA RSHOP                 ; 0 General .. 6 Kissing
    CMP #5
    BNE ro_sh7
    LDY #1
    LDA (GPT2),Y
    STA RTPL
    JMP ro_tpl
ro_sh7:
    CMP #6
    BNE ro_shd
    LDY #2
    LDA (GPT2),Y
    STA RTPL
    LDA #1
    STA GDAMSEL
ro_shd:
    JMP ro_tpl
ro_sn:
    CMP #8                    ; the snake pit: rand(1,1), one template each
    BNE ro_sn9
    LDA #1
    JSR rnd_a
    LDA RT_SNAKE8
    STA RTPL
    JMP ro_tpl
ro_sn9:
    CMP #9
    BNE ro_drop
    LDA #1
    JSR rnd_a
    LDA RT_SNAKE9
    STA RTPL
    JMP ro_tpl
ro_drop:
    CMP #7                    ; a drop: 7 rand(4,12); not under a drop rand(1,12);
    BNE ro_d1                 ;   else rand(1,8)
    LDA #9
    JSR rnd_a
    CLC
    ADC #4
    JMP ro_dt
ro_d1:
    LDA RABOVE
    CMP #2
    BEQ ro_d2
    LDA #12
    JSR sg_rnd1               ; 1 .. A at random
    JMP ro_dt
ro_d2:
    LDA #8
    JSR sg_rnd1               ; 1 .. A at random
ro_dt:
    STA GN
    LDA #<RT_DROP
    LDX #>RT_DROP
ro_case:                      ; table (A, X), case GN: a template, or a pair by rand(1,2)
    STA GPT2
    STX GPT2+1
    LDY GN
    DEY
    LDA (GPT2),Y
    BPL ro_one
    AND #$7F
    STA RTPL
    LDA #2
    JSR rnd1
    BEQ ro_tpl
    INC RTPL
    JMP ro_tpl
ro_one:
    STA RTPL
ro_tpl:
    LDX RTPL                  ; the template into GTMP
    LDA TPLLO,X
    STA GPT2
    LDA TPLHI,X
    STA GPT2+1
    LDY #0                    ; (packed by runs, tools/roomdata.py: bits 3-7 the
    LDX #0                    ;   symbol's number in TPSYM, 0-2 how many more)
ro_cp:
    LDA (GPT2),Y
    INY
    STY RT0
    PHA
    LSR A
    LSR A
    LSR A
    TAY
    LDA TPSYM,Y
    STA RT1
    PLA
    AND #7
    TAY
    LDA RT1
ro_cr:
    STA GTMP,X
    INX
    DEY
    BPL ro_cr
    LDY RT0
    CPX #80
    BCC ro_cp
    JSR room_obstacles
    JMP room_tiles

; ---- the obstacles: each "8", "5", "6" (left to right, top to bottom) becomes a
; 5 x 3 chunk at its place, chosen by rand ----
room_obstacles:
    LDX #0
rob_l:
    STX RI
    LDA GTMP,X
    CMP #$38                  ; "8": rand(1,8)
    BNE rob_5
    LDA #8
    LDX #<OBS8
    LDY #>OBS8
    JMP rob_put
rob_5:
    CMP #$35                  ; "5" ground: rand(1,16)
    BNE rob_6
    LDA #16
    LDX #<OBS5
    LDY #>OBS5
    JMP rob_put
rob_6:
    CMP #$36                  ; "6" air: rand(1,10)
    BNE rob_n
    LDA #10
    LDX #<OBS6
    LDY #>OBS6
rob_put:
    STX GPT2
    STY GPT2+1
    JSR rnd_a                 ; the chunk: table + 15 (n - 1)
    STA RJ
    ASL A                     ; 15 n = 16 n - n
    ASL A
    ASL A
    ASL A
    SEC
    SBC RJ
    CLC
    ADC GPT2
    STA GPT2
    LDA GPT2+1
    ADC #0
    STA GPT2+1
    LDY #0                    ; three rows of five, 10 apart
    LDX RI
rob_r:
    LDA (GPT2),Y
    STA GTMP,X
    INY
    INX
    CPY #5
    BEQ rob_nr
    CPY #10
    BEQ rob_nr
    CPY #15
    BEQ rob_n0
    BNE rob_r
rob_nr:
    TXA
    CLC
    ADC #5
    TAX
    JMP rob_r
rob_n0:
rob_n:
    LDX RI
    INX
    CPX #80
    BCC rob_l
    RTS

; ---- the tiles: each symbol of the room, rows from the top ----
room_tiles:
    LDA #0
    STA RJ
rtl_j:
    LDA #0
    STA RI
rtl_i:
    LDA RI                    ; the cell
    CLC
    ADC RCX
    STA GCX
    LDA RJ
    CLC
    ADC RCY
    STA GCY
    LDA RJ                    ; the symbol: GTMP[j * 10 + i]
    ASL A
    STA RT0
    ASL A
    ASL A
    CLC
    ADC RT0
    CLC
    ADC RI
    TAX
    LDA GTMP,X                ; its handler: SYMIX[symbol] - 1 (0: nothing)
    AND #$7F
    TAX
    LDA SYMIX,X
    BEQ rtl_n
    TAX
    DEX
rtl_h:
    LDA TJLO,X
    STA GJV
    LDA TJHI,X
    STA GJV+1
    JSR rtl_go
rtl_n:
    INC RI
    LDA RI
    CMP #10
    BCC rtl_i
    INC RJ
    LDA RJ
    CMP #8
    BCC rtl_j
    RTS
rtl_go:
    JMP (GJV)

                              ; (the symbols in order: tools/gencmp.py's tsym, SYMIX)
TJLO:
    .byte <t_1,<t_2,<t_L,<t_P,<t_7,<t_4,<t_9,<t_A,<t_x,<t_a,<t_I,<t_B,<t_q,<t_plus,<t_dot,<t_b
    .byte <t_l,<t_K,<t_k,<t_i,<t_d,<t_D,<t_s,<t_S,<t_T,<t_M,<t_Q,<t_W
TJHI:
    .byte >t_1,>t_2,>t_L,>t_P,>t_7,>t_4,>t_9,>t_A,>t_x,>t_a,>t_I,>t_B,>t_q,>t_plus,>t_dot,>t_b
    .byte >t_l,>t_K,>t_k,>t_i,>t_d,>t_D,>t_s,>t_S,>t_T,>t_M,>t_Q,>t_W

; ---- helpers at (GCX, GCY) ----
is_solid:                     ; a solid on the cell: Z clear
    JSR sg_kind               ; the cell's kind
    TAX
    LDA SOLIDK,X
    RTS
gput:                         ; the cell's kind and sprite = A
    PHA
    JSR gcell
    PLA
    STA (GPTR),Y
    RTS
gput_sol:                     ; ... and a solid: into the creation order
    JSR gput
    JMP gsol_add
gput_new:                     ; a new solid replacing one: its flags (invincible, shop wall)
    PHA                       ;   start clear
    JSR sg_cell2              ; the cell's second plane
    LDA (GPTR),Y
    AND #$FC
    STA (GPTR),Y
    PLA
    JMP gput_sol
gflag:                        ; the cell's flags |= A
    PHA
    JSR sg_cell2              ; the cell's second plane
    PLA
    ORA (GPTR),Y
    STA (GPTR),Y
    RTS
off_add:                      ; a thing: OKIND, OVAR at (GCX, GCY) + (ODX, ODY)
    LDA GNOFF
    CMP #OFFMAX
    BCC oa_ok
    JMP gen_over
oa_ok:
    LDA GOFFP
    STA GPT2
    LDA GOFFP+1
    STA GPT2+1
    LDY #0
    LDA OKIND
    STA (GPT2),Y
    INY
    LDA OVAR
    STA (GPT2),Y
    INY
    LDA GCX
    STA (GPT2),Y
    INY
    LDA GCY
    STA (GPT2),Y
    INY
    LDA ODX
    STA (GPT2),Y
    INY
    LDA ODY
    STA (GPT2),Y
    LDA GOFFP
    CLC
    ADC #6
    STA GOFFP
    BCC oa_d
    INC GOFFP+1
oa_d:
    INC GNOFF
    JMP t_mark
off_at:                       ; a thing of kind A at the cell + (X, Y)
    STA OKIND
    STX ODX
    STY ODY
    LDA #0
    STA OVAR
    BEQ off_add
exists:                       ; a thing of kind A anywhere: Z clear
    STA RT0
    JSR sg_goff               ; GPT2, X: the things
    BEQ ex_no
ex_l:
    LDY #0
    LDA (GPT2),Y
    CMP RT0
    BEQ ex_yes
    LDA GPT2
    CLC
    ADC #6
    STA GPT2
    BCC ex_n
    INC GPT2+1
ex_n:
    DEX
    BNE ex_l
ex_no:
    LDA #0
    RTS
ex_yes:
    LDA #1
    RTS

t1_new:                       ; "1": rand(1,10) == 1 a block, else a brick
    LDA #10
    JSR rnd1
    BNE t1_br
    LDA #GK_BLOCK
    JMP gput_sol
t1_br:
    JMP brick_new

; ---- the symbols ----
t_1:
    JSR is_solid
    BNE t_ret
    BEQ t1_new
t_2:
    LDA #2                    ; rand(1,2) == 1 first, then the cell
    JSR rnd1
    BNE t_ret
    JSR is_solid
    BNE t_ret
    BEQ t1_new
t_ret:
    RTS
t_L:
    LDA #GK_LADDER
    JMP gput
t_P:
    LDA #GK_LTOP
    JMP gput
t_7:
    LDA #3                    ; spikes one time in 3
    JSR rnd1
    BNE t_ret
    LDA #GK_SPIKES
    JMP gput
t_4:
    LDA #4                    ; a push block one time in 4
    JSR rnd1
    BNE t_ret
    LDA #GK_PUSH
    JMP gput_sol
t_9:
    INC GCY                   ; a brick below (its own rolls), then the entrance or exit
    JSR brick_new
    DEC GCY
    LDA GRX
    CMP GSTART
    BNE t9_x
    LDA GRY
    BNE t9_x
    LDA GCX
    STA ENTCX
    LDA GCY
    STA ENTCY
    LDA #GK_ENTR
    JMP gput
t9_x:
    LDA GCX
    STA EXCX
    LDA GCY
    STA EXCY
    LDA #GK_EXIT
    JSR gput
    INC GCY                   ; the brick below the exit: invincible
    LDA #1
    JSR gflag
    DEC GCY
    RTS
t_A:
    LDA #GK_ALTARL
    JSR gput_sol
    INC GCX
    LDA #GK_ALTARR
    JSR gput_sol
    DEC GCX
    RTS
t_x:
    LDA #GK_SACL              ; the sacrificial altar, and Kali's head 64 above
    JSR gput_sol
    INC GCX
    LDA #GK_SACR
    JSR gput_sol
    DEC GCX
    LDA #GO_KALI
    STA OKIND
    LDA #16
    STA ODX
    LDA #$C0                  ; -64
    STA ODY
    LDA #3                    ; its create event: rand(1,3) the sprite
    JSR rnd_a
    STA OVAR
    JMP off_add
t_a:
    LDA #GO_CHEST
    JMP sg_off00              ; a thing at x, y
t_I:
    LDA #GO_IDOL
    LDX #16
    LDY #12
    JSR off_at
    JSR sg_gp2b               ; its box, for the treasure's distance
    LDA #GO_IDOL
    STA RT1
    JSR t_box
    LDA #1
    STA EIDOL
    LDA TX0L
    STA EIDX0L
    LDA TX0H
    STA EIDX0H
    LDA TX1L
    STA EIDX1L
    LDA TX1H
    STA EIDX1H
    LDA TY0L
    STA EIDY0L
    LDA TY0H
    STA EIDY0H
    LDA TY1L
    STA EIDY1L
    LDA TY1H
    STA EIDY1H
    RTS
t_B:
    LDA #GO_TIKI              ; the tiki head, then its arms' two rand(0,2), kept in its
    LDX #16                   ;   var (right | left << 4: the level's tiles)
    LDY #12
    JSR off_at
    LDA #3
    JSR rnd_a
    PHA
    LDA #3
    JSR rnd_a
    ASL A
    ASL A
    ASL A
    ASL A
    STA RT0
    PLA
    ORA RT0
    TAX
    JSR sg_gp2b               ; the entry just made: its var
    TXA
    LDY #1
    STA (GPT2),Y
    RTS
t_Q:
    LDA RSHOP                 ; a craps shop's dice sign (no roll): GFLG bit 7
    CMP #5
    BNE tq_r
    LDA #$80
    JMP gflag
t_W:
    LDA GCRIME                ; a murderer or a thief: the wanted poster (no roll)
    BEQ tq_r
    LDA #$E0
    JMP gflag
tq_r:
    RTS
t_q:
    LDA #6                    ; rand(1,6), then a high-end item
    JSR rnd_a
    JSR item_high
    LDA GOFFP                 ; its byte 2: the dice house's prize (inDiceHouse; the
    SEC                       ;   last entry's, GOFFP - 6 + 1)
    SBC #5
    STA GPT2
    LDA GOFFP+1
    SBC #0
    STA GPT2+1
    LDY #0
    LDA #2
    STA (GPT2),Y
    RTS
t_plus:
    LDA #GK_ICE               ; an ice block (oSolid), a shop's wall
    JSR gput_sol
    LDA #2
    JMP gflag
t_dot:
    JSR is_solid              ; a shop's wall: a block or a brick
    BNE t_ret2
    JSR t1_new
    LDA #2
    JMP gflag
t_ret2:
    RTS
t_b:
    LDA #GK_SMOOTH
    JSR gput_sol
    LDA #2
    JMP gflag
t_l:
    LDA #GO_LAMP              ; red when the damsel's there
    LDX GDAMSEL
    BEQ tl_1
    LDA #GO_LAMPRED
tl_1:
    JMP sg_off00              ; a thing at x, y
t_K:
    LDA #GO_SHOPKEEPER
    STA OKIND
    LDA RSHOP
    STA OVAR
    LDA #0
    STA ODX
    STA ODY
    JMP off_add
t_k:
    LDA RSHOP                 ; the sign (a solid), its sprite the shop's type
    ASL A
    ASL A
    ASL A
    ASL A
    ASL A
    ORA #GK_SIGN
    JMP gput_sol
t_i:
    JMP shop_items
t_d:
    LDA #GO_DICE              ; the dice: rand(1,6) its value
    STA OKIND
    LDA #8
    STA ODX
    STA ODY
    LDA #6
    JSR rnd_a
    STA OVAR
    JMP off_add
t_D:
    LDA #GO_DAMSEL
    JMP sg_off88              ; a thing at x + 8, y + 8
t_s:
    LDA #10                   ; one in 10 a snake, else one in 2 a brick
    JSR rnd1
    BNE ts_1
    BEQ t_S
ts_1:
    LDA #2
    JSR rnd1
    BNE t_ret2
    JMP brick_new
t_S:
    LDA #GO_SNAKE
    JMP sg_off00              ; a thing at x, y
t_T:
    LDA #GO_RUBY
    JMP sg_off88              ; a thing at x + 8, y + 8
t_M:
    JSR brick_new             ; a brick, and a mattock in it
    LDA #GO_MATTOCK
    JMP sg_off88              ; a thing at x + 8, y + 8

; ==========================================================================
; Items: scrGenerateItem's sets, scrShopItemsGen
; ==========================================================================
item_chain:                   ; at (GCX, GCY) + (8, 8): table at (GPT2): N, kind ...,
    LDY #0                    ;   0, the last kind. Each rand(1,N) == 1 in turn
ic_l:
    STY RT1
    LDA (GPT2),Y
    BEQ ic_last
    JSR rnd1
    PHP
    LDY RT1
    INY
    PLP
    BEQ ic_hit
    INY
    JMP ic_l
ic_hit:
    LDA (GPT2),Y
    JMP ic_put
ic_last:
    INY
    LDA (GPT2),Y
ic_put:
    JMP sg_off88              ; a thing at x + 8, y + 8
item_high:                    ; scrGenerateItem(x + 8, y + 8, 1)
    LDA #<IT_HIGH
    STA GPT2
    LDA #>IT_HIGH
    STA GPT2+1
    JMP item_chain
item_under:                   ; scrGenerateItem(x + 8, y + 8, 2): rand(0,18), its place
    LDA #19
    JSR rnd_a
    TAX
    LDA IT_UNDK,X
    PHA
    LDA IT_UNDY,X
    TAY
    LDA IT_UNDX,X
    TAX
    PLA
    JMP off_at

IT_HIGH:                      ; the high-end set
    .byte 40,GO_JETPACK,25,GO_CAPE,20,GO_SHOTGUN,10,GO_GLOVES,10,GO_TELEPORTER
    .byte 8,GO_MATTOCK,8,GO_PASTE,8,GO_SPRINGSHOES,8,GO_SPIKESHOES,8,GO_COMPASS
    .byte 8,GO_PISTOL,8,GO_MACHETE,0,GO_BOMBBOX
IT_UNDK:                      ; the underground set: 19 kinds, each at (8 + x, 8 + y)
    .byte GO_JETPACK,GO_CAPE,GO_SHOTGUN,GO_MATTOCK,GO_TELEPORTER,GO_GLOVES
    .byte GO_SPECTACLES,GO_WEBCANNON,GO_PISTOL,GO_MITT,GO_PASTE,GO_SPRINGSHOES
    .byte GO_SPIKESHOES,GO_MACHETE,GO_BOMBBOX,GO_BOW,GO_COMPASS,GO_PARAPICKUP,GO_ROPEPILE
IT_UNDX:
    .byte 8,8,8,8,8,8,8,6,8,8,8,8,8,8,8,8,8,8,8
IT_UNDY:
    .byte 6,8,8,8,11,7,8,8,8,7,8,8,8,8,6,8,8,8,8

; ---- scrShopItemsGen: by the shop's type ----
shop_items:
    LDA RSHOP
    CMP #1
    BNE si_2
    JMP si_bomb
si_2:
    CMP #2
    BNE si_3
    JMP si_weapon
si_3:
    CMP #3
    BNE si_4
    JMP si_rare
si_4:
    CMP #4
    BNE si_gen
    JMP si_cloth
si_gen:                       ; General (and the rest)
    LDA #3                    ; n = rand(1,3)
    JSR rnd_a
    STA RN
    LDA #20
    JSR rnd1
    BNE sg_2
    LDA #GO_MATTOCK
    JSR exists
    BNE si_gen
    LDA #GO_MATTOCK
    LDY #10
    BNE si_put
sg_2:
    LDA #10
    JSR rnd1
    BNE sg_3
    LDA #GO_GLOVES
    JSR exists
    BNE si_gen
    LDA #GO_GLOVES
    LDY #8
    BNE si_put
sg_3:
    LDA #10
    JSR rnd1
    BNE sg_n
    LDA #GO_COMPASS
    JSR exists
    BNE si_gen
    LDA #GO_COMPASS
    LDY #10
    BNE si_put
sg_n:
    LDX RN
    LDA SG_K,X
    LDY SG_Y,X
si_put:                       ; an item at (8, Y), for sale: OVAR 1 (obj.forSale = true;
    STA OKIND                 ;   the cart's EFACE bit 7, src/items.asm im_conv)
    LDX #8
    STX ODX
    STY ODY
    LDA #1
    STA OVAR
    JMP off_add
SG_K:
    .byte GO_BOMBBAG,GO_ROPEPILE,GO_PARAPICKUP
SG_Y:
    .byte 10,11,10

si_bomb:
    LDA #5                    ; one in 5: paste, if there is none yet
    JSR rnd1
    BNE sb_2
    LDA #GO_PASTE
    JSR exists
    BNE si_bomb
    LDA #GO_PASTE
    LDY #10
    BNE si_put
sb_2:
    LDA #4
    JSR rnd1
    BNE sb_3
    LDA #GO_BOMBBOX
    LDY #8
    BNE si_put
sb_3:
    LDA #GO_BOMBBAG
    LDY #10
    BNE si_put

si_weapon:
    LDA #20                   ; m = 20
    STA RM
sw_l:
    LDA #4                    ; n = rand(1,4)
    JSR sg_rnrm               ; m <= 0: a bomb bag
    BEQ sw_bag
    BMI sw_bag
    LDA #12
    JSR rnd1
    BNE sw_2
    LDA #GO_WEBCANNON
    LDY #12
    BNE sw_try
sw_2:
    LDA #10
    JSR rnd1
    BNE sw_3
    LDA #GO_SHOTGUN
    LDY #12
    BNE sw_try
sw_3:
    LDA #6
    JSR rnd1
    BNE sw_4
    LDA #GO_BOMBBOX
    LDY #10
    JMP si_put
sw_4:
    LDX RN
    CPX #2                    ; n == 3: a bomb bag
    BEQ sw_bag
    LDA SW_K,X
    LDY #12
sw_try:                       ; if there is none yet: it; else m -= 1, again
    JSR sg_ex                 ; kept in RT1, RT2; made already?
    BNE sw_m
    JMP sg_siput              ; the shop's thing put
sw_m:
    DEC RM
    JMP sw_l
sw_bag:
    LDA #GO_BOMBBAG
    LDY #10
    JMP si_put
SW_K:
    .byte GO_PISTOL,GO_MACHETE,0,GO_BOW

si_cloth:
    LDA #20
    STA RM
sc_l:
    LDA #6                    ; n = rand(1,6)
    JSR sg_rnrm               ; rand(1,m) == 1: a rope pile
    JSR rnd1
    BNE sc_n
    LDA #GO_ROPEPILE
    LDY #11
    JMP si_put
sc_n:
    LDX RN
    LDA SC_K,X
    LDY SC_Y,X
    JSR sg_ex                 ; kept in RT1, RT2; made already?
    BNE sc_m
    JMP sg_siput              ; the shop's thing put
sc_m:
    DEC RM
    JMP sc_l
SC_K:
    .byte GO_SPRINGSHOES,GO_SPECTACLES,GO_GLOVES,GO_MITT,GO_CAPE,GO_SPIKESHOES
SC_Y:
    .byte 10,10,8,8,10,10

si_rare:
    LDA #20
    STA RM
sr_l:
    LDA #11                   ; n = rand(1,11)
    JSR sg_rnrm               ; rand(1,m) == 1: a bomb box
    JSR rnd1
    BNE sr_n
    LDA #GO_BOMBBOX
    LDY #8
    JMP si_put
sr_n:
    LDX RN
    LDA SR_K,X
    LDY SR_Y,X
    JSR sg_ex                 ; kept in RT1, RT2; made already?
    BNE sr_m
    JMP sg_siput              ; the shop's thing put
sr_m:
    DEC RM
    JMP sr_l
SR_K:
    .byte GO_SPRINGSHOES,GO_COMPASS,GO_MATTOCK,GO_SPECTACLES,GO_JETPACK,GO_GLOVES
    .byte GO_MITT,GO_WEBCANNON,GO_CAPE,GO_TELEPORTER,GO_SPIKESHOES
SR_Y:
    .byte 10,10,10,10,8,8,8,12,10,12,10

; the solid kinds (collision_point(..., oSolid))
SOLIDK:
    .byte 0,1,1,1,0,0,0,0,0,1,1,1,1,1,1,1
    .byte 1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0

; ---- after the rooms (scrInitLevel): the dark level, the Udjat eye ----
gen_flags:
    LDA GLEVEL                ; levels 2 on (the Mines): rand(1,12) == 1, once an area
    CMP #2
    BCC gf_u
    LDA GHADDARK
    BNE gf_u
    LDA GNODARK
    BNE gf_u
    LDA #12
    JSR rnd1
    BNE gf_u
    LDA #1
    STA GDARK
    STA GHADDARK
gf_u:
    LDA GEQF2                 ; (madeUdjatEye: no roll at all; scrInitLevel 178)
    AND #$10
    BNE gf_d
    LDA GLEVEL                ; level 2 one in 3, 3 one in 2, 4 always
    CMP #2
    BNE gf_u3
    LDA #3
    JSR rnd1
    BNE gf_d
    BEQ gf_set
gf_u3:
    CMP #3
    BNE gf_u4
    LDA #2
    JSR rnd1
    BNE gf_d
    BEQ gf_set
gf_u4:
    CMP #4
    BNE gf_d
gf_set:
    LDA #1
    STA GUDJAT
gf_d:
    RTS

; ==========================================================================
; The entities (scrEntityGen, the Mines): every solid in creation order gets its
; treasure (scrTreasureGen) and its enemies below and above; the Udjat eye's
; locked chest and its key; the arrow traps; the dark level's flare crate.
; Points are pixels (GQX, GQY: 16 bits); a thing's box comes from its kind's
; sprite (TBX0/TBX1/TBY0/TBY1, from the build), its classes from TCLS.
; ==========================================================================

; ---- points ----
q_cell:                       ; (GQX, GQY) -> GCX, GCY; carry set if off the grid
    LDA GQXH
    BMI qc_off
    LDA GQYH
    BMI qc_off
    LDA GQXL                  ; x >> 4 (x < 1024)
    STA RT0
    LDA GQXH
    JSR sg_div8               ; A:RT0 / 8
    LSR A
    ROR RT0
    LDA RT0
    CMP #GW
    BCS qc_off
    STA GCX
    LDA GQYL
    STA RT0
    LDA GQYH
    JSR sg_div8               ; A:RT0 / 8
    LSR A
    ROR RT0
    LDA RT0
    CMP #GROWS
    BCS qc_off
    STA GCY
    RTS
qc_off:
    SEC
    RTS

q_solid:                      ; a solid at (GQX, GQY): Z clear
    JSR q_cell
    BCS q_none
    JMP is_solid
q_none:
    LDA #0
    RTS
q_kind:                       ; the grid's kind A at (GQX, GQY): Z clear
    STA RT1
    JSR q_cell
    BCS q_none
    JSR sg_kind               ; the cell's kind
    CMP RT1
    BEQ q_yes
    LDA #0
    RTS
q_yes:
    LDA #1
    RTS

q_set:                        ; (GQX, GQY) = (SX + A, SY + Y), both signed
    STA RT0
    CLC
    ADC SXL
    STA GQXL
    LDA RT0
    AND #$80
    BEQ qs_1
    LDA #$FF
qs_1:
    ADC SXH
    STA GQXH
    STY RT0
    TYA
    CLC
    ADC SYL
    STA GQYL
    LDA RT0
    AND #$80
    BEQ qs_2
    LDA #$FF
qs_2:
    ADC SYH
    STA GQYH
    RTS

; a thing of class A (TCLS bits) whose box holds (GQX, GQY): Z clear
q_thing:
    STA RT2
    JSR q_cell                ; the cell's marks first (GFLG bits 2-4: the classes of the
    BCS q_none                ;   things whose boxes reach it)
    JSR sg_cell2              ; the cell's second plane
    LDA (GPTR),Y
    LSR A
    LSR A
    AND RT2
    BEQ q_none
    JSR sg_goff               ; then the things, one by one
    BEQ q_none
qt_l:
    LDY #0
    LDA (GPT2),Y
    BEQ qt_n                  ; (gone)
    STA RT1
    TAY
    LDA TCLS,Y
    AND RT2
    BEQ qt_n
    JSR t_box                 ; its box: TX0..TX1, TY0..TY1 (pixels, 16 bits)
    LDA GQXL                  ; TX0 <= x <= TX1, TY0 <= y <= TY1
    CMP TX0L
    LDA GQXH
    SBC TX0H
    BMI qt_n
    LDA TX1L
    CMP GQXL
    LDA TX1H
    SBC GQXH
    BMI qt_n
    LDA GQYL
    CMP TY0L
    LDA GQYH
    SBC TY0H
    BMI qt_n
    LDA TY1L
    CMP GQYL
    LDA TY1H
    SBC GQYH
    BMI qt_n
    LDA #1
    RTS
qt_n:
    LDA GPT2
    CLC
    ADC #6
    STA GPT2
    BCC qt_c
    INC GPT2+1
qt_c:
    DEX
    BNE qt_l
    LDA #0
    RTS

t_pos:                        ; the thing at (GPT2): its position -> TPX, TPY (16 bits)
    LDY #2
    LDA (GPT2),Y              ; cell x * 16 + offset x
    STA TPXL
    LDA #0
    ASL TPXL
    ROL A
    ASL TPXL
    ROL A
    ASL TPXL
    ROL A
    ASL TPXL
    ROL A
    STA TPXH
    LDY #4
    LDA (GPT2),Y
    JSR t_addx
    LDY #3
    LDA (GPT2),Y
    STA TPYL
    LDA #0
    ASL TPYL
    ROL A
    ASL TPYL
    ROL A
    ASL TPYL
    ROL A
    ASL TPYL
    ROL A
    STA TPYH
    LDY #5
    LDA (GPT2),Y
    JMP t_addy
t_addx:                       ; TPX += A (signed)
    STA RT0
    CLC
    ADC TPXL
    STA TPXL
    LDA RT0
    AND #$80
    BEQ ta_x
    LDA #$FF
ta_x:
    ADC TPXH
    STA TPXH
    RTS
t_addy:
    STA RT0
    CLC
    ADC TPYL
    STA TPYL
    LDA RT0
    AND #$80
    BEQ ta_y
    LDA #$FF
ta_y:
    ADC TPYH
    STA TPYH
    RTS
t_box:                        ; the thing at (GPT2), kind RT1: its box (X kept)
    TXA
    PHA
    JSR t_pos
    LDX RT1
    LDA TBX0,X
    JSR tb_x
    STA TX0L
    STY TX0H
    LDA TBX1,X
    JSR tb_x
    STA TX1L
    STY TX1H
    LDA TBY0,X
    JSR tb_y
    STA TY0L
    STY TY0H
    LDA TBY1,X
    JSR tb_y
    STA TY1L
    STY TY1H
    PLA
    TAX
    RTS
tb_x:                         ; A:Y = TPX + A (signed)
    STA RT0
    CLC
    ADC TPXL
    PHA
    LDA RT0
    AND #$80
    BEQ tbx_1
    LDA #$FF
tbx_1:
    ADC TPXH
    TAY
    PLA
    RTS
tb_y:
    STA RT0
    CLC
    ADC TPYL
    PHA
    LDA RT0
    AND #$80
    BEQ tby_1
    LDA #$FF
tby_1:
    ADC TPYH
    TAY
    PLA
    RTS

; ---- a thing made at a pixel: OKIND (OVAR 0) at (GQX, GQY); its box marks the cells ----
mk_at:                        ; A = kind; (SX + X, SY + Y)
    STA OKIND
    TXA
    JSR q_set
mk_q:
    LDA #0
    STA OVAR
    LDA GQXL                  ; the cell, and the offset within it (0-15)
    AND #15
    STA ODX
    LDA GQYL
    AND #15
    STA ODY
    JSR q_cell
    JMP off_add
t_mark:                       ; the last thing's box: its classes into the cells it reaches
    LDA GCX                   ;   (the cell kept)
    STA TMCX
    LDA GCY
    STA TMCY
    JSR tm_go
    LDA TMCX
    STA GCX
    LDA TMCY
    STA GCY
    RTS
tm_go:
    LDX OKIND
    LDA TCLS,X
    BEQ tm_d
    ASL A
    ASL A
    STA RT2
    JSR sg_gp2b               ; (the thing just added: GOFFP - 6)
    LDA OKIND
    STA RT1
    LDX #0
    JSR t_box
    JSR sg_gqx                ; the cells TX0 >> 4 .. TX1 >> 4, TY0 >> 4 .. TY1 >> 4
    LDA TY0L
    STA GQYL
    LDA TY0H
    STA GQYH
    JSR tm_c
    LDA TX1L
    STA GQXL
    LDA TX1H
    STA GQXH
    JSR tm_c
    LDA TY1L
    STA GQYL
    LDA TY1H
    STA GQYH
    JSR tm_c
    JSR sg_gqx                ; GQX = TX0
tm_c:                         ; the cell at (GQX, GQY) |= RT2 (a box spans 2 x 2 cells at most)
    JSR q_cell
    BCS tm_d
    LDA RT2
    JMP gflag
tm_d:
    RTS

; ---- scrEntityGen ----
gen_entities:
    LDA #0
    STA ELOCK
    STA EKEY
    STA EGIANT
    STA EGENG
    LDA #8
    STA ELCC                  ; lockedChestChance
    LDA #6                    ; genGiantSpider: rand(1,6) == 1
    JSR rnd1
    BNE ge_0
    LDA #1
    STA EGENG
ge_0:
    JSR sg_es0                ; every solid, in creation order
ge_l:
    JSR sg_esn                ; past the last solid? (C)
    BCC ge_one
    JMP ge_chest
ge_one:
    JSR sol_get               ; its cell (GCX, GCY; carry set if gone)
    BCS ge_next
    JSR s_xy                  ; SX, SY: its position
    JSR s_base                ; its neighbourhood's pointer
    JSR s_cell
    JSR in_shop               ; not in a shop, and y > 16
    BNE ge_next
    LDA GCY
    CMP #2
    BCC ge_next
    JSR sg_kind               ; the sacrificial altar's type is "Altar": no treasure
    CMP #GK_SACL
    BEQ ge_en
    CMP #GK_SACR
    BEQ ge_en
    JSR treasure_gen
ge_en:
    JSR s_cell                ; (the cell again)
    LDX GCX                   ; not in the start room (by y - 16)
    LDA ROOMX,X
    CMP GSTART
    BNE ge_en1
    LDX GCY
    LDA ROOMY-1,X
    BEQ ge_next
ge_en1:
    JSR enemies_at
ge_next:
    INC ESIL
    BNE ge_l
    INC ESIH
    JMP ge_l

sol_get:                      ; solid ESI -> GCX, GCY; carry set if destroyed
    JSR sol_ptr
    JMP sg_rd
sol_ptr:                      ; GPT2 = GSOL + 2 ESI
    LDA ESIL
    ASL A
    STA GPT2
    LDA ESIH
    JMP sg_gsol               ; GPT2 = GSOL + 2 x (A:GPT2)'s
sg_rd:
    LDY #0
    LDA (GPT2),Y
    CMP #$FF
    BEQ sg_gone
    STA GCX
    INY
    LDA (GPT2),Y
    STA GCY
    CLC
    RTS
sg_gone:
    SEC
    RTS
s_xy:                         ; SX, SY = GCX * 16, GCY * 16; ECX, ECY keep the cell
    LDA GCX
    STA ECX
    STA SXL
    LDA #0
    ASL SXL
    ROL A
    ASL SXL
    ROL A
    ASL SXL
    ROL A
    ASL SXL
    ROL A
    STA SXH
    LDA GCY
    STA ECY
    STA SYL
    LDA #0
    ASL SYL
    ROL A
    ASL SYL
    ROL A
    ASL SYL
    ROL A
    ASL SYL
    ROL A
    STA SYH
    RTS
s_cell:
    LDA ECX
    STA GCX
    LDA ECY
    STA GCY
    RTS
in_shop:                      ; the cell's room is a shop (path 4 or 5): Z clear
    LDX GCY
    LDA ROOMY,X
    ASL A
    ASL A
    LDX GCX
    CLC
    ADC ROOMX,X
    TAX
    LDA GPATH,X
    CMP #4
    BEQ is_y
    CMP #5
    BEQ is_y
    LDA #0
    RTS
is_y:
    LDA #1
    RTS

; ---- the enemies by a solid: below (bat, spider, the giant spider, the dark level's
; lamp and scarab) and above (snake, caveman) ----
enemies_at:
    LDA ECY                   ; below: y < room_height - 64 (row < 30 in the Mines)
    CMP #30
    BCC ea_b0
    JMP ea_up
ea_b0:
    JSR s_ptr                 ; no solid 16 and 32 below
    LDY #129
    JSR nbs
    BEQ ea_b1
    JMP ea_up
ea_b1:
    LDY #172
    JSR nbs
    BEQ ea_e0
    JMP ea_up
ea_e0:
    LDY #129                  ; no enemy 16 below (the cell's marks first)
    JSR nbf
    AND #$10                 ;   (TC_ENEMY << 2)
    BEQ ea_g0
    LDA #0
    LDY #16
    JSR q_set
    LDA #TC_ENEMY
    JSR q_thing
    BEQ ea_g0
    JMP ea_up
ea_g0:
    LDA EGENG                 ; the giant spider: once, room beside it
    BEQ ea_b2
    LDA EGIANT
    BNE ea_b2
    LDA ECX                   ; (column 42: off the grid to the right, no solid)
    CMP #GW-1
    BCS ea_g1
    JSR s_ptr
    LDY #130
    JSR nbs
    BNE ea_b2
    LDY #173
    JSR nbs
    BNE ea_b2
ea_g1:
    LDA #40
    JSR rnd1
    BNE ea_b2
    LDA #1
    STA EGIANT
    LDA #GO_GIANTSPIDER       ; the giant spider; its create event's two webs below it
    LDX #0
    LDY #16
    JSR mk_at
    LDA #GO_WEB
    LDX #0
    LDY #32
    JSR mk_at
    LDA #GO_WEB
    LDX #16
    LDY #32
    JSR mk_at
    JMP ea_up
ea_b2:
    LDA GDARK                 ; the dark level: a lamp one in 60, a scarab one in 40
    BEQ ea_b4
    LDA #60
    JSR rnd1
    BNE ea_b3
    LDA #GO_LAMP
    JMP ea_mkb
ea_b3:
    LDA #40
    JSR rnd1
    BNE ea_b4
    LDA #GO_SCARAB            ; the scarab; its create event's rand(10,30)
    LDX #0
    LDY #16
    JSR mk_at
    LDA #21
    JSR rnd_a
    JMP ea_up
ea_b4:
    LDA #60                   ; a bat one in 60, a hanging spider one in 80
    JSR rnd1
    BNE ea_b5
    LDA #GO_BAT
    JMP ea_mkb
ea_b5:
    LDA #80
    JSR rnd1
    BNE ea_up
    LDA #GO_SPIDERHANG
ea_mkb:
    LDX #0
    LDY #16
    JSR mk_at
ea_up:
    JSR s_ptr                 ; above: no solid there
    LDY #43
    JSR nbs
    BEQ ea_u1
    RTS
ea_u1:
    LDA #60                   ; a snake one in 60, a caveman one in 800
    JSR rnd1
    BNE ea_u2
    LDA #GO_SNAKE
    JMP ea_mku
ea_u2:
    LDA #<800
    LDX #>800
    JSR rnd_n
    ORA GP3
    BNE ea_d
    LDA #GO_CAVEMAN
ea_mku:
    LDX #0
    LDY #$F0
    JSR mk_at
ea_d:
    RTS


; ---- the solid's neighbourhood: GPTR at its cell two rows above (SPL/SPH), so Y = 0 two
; above, 43 above, 42/44 above left/right, 129 below, 172 two below, 130/173 right ----
s_ptr:
    LDA SPL
    STA GPTR
    LDA SPH
    STA GPTR+1
    RTS
nbs:                          ; a solid at Y: Z clear
    JMP sg_solk               ; the cell's kind solid?
nbf:                          ; the flags at Y (GFLG: $0A00 on)
    LDA SPL
    STA GPT2
    LDA SPH
    CLC
    ADC #$0A
    STA GPT2+1
    LDA (GPT2),Y
    RTS
up_left:                      ; a solid above left (column 0: none): Z clear
    LDA ECX
    BEQ ul_no
    JSR s_ptr
    LDY #42
    BNE nbs
ul_no:
    LDA #0
    RTS
up_right:                     ; above right (column 42: off the grid, none)
    LDA ECX
    CMP #GW-1
    BCS ul_no
    JSR s_ptr
    LDY #44
    BNE nbs
s_base:                       ; SPL/SPH = the cell (GCX, GCY) - 2 rows
    JSR gcell
    LDA GPTR
    SEC
    SBC #86
    STA SPL
    LDA GPTR+1
    SBC #0
    STA SPH
    RTS
rtest:                        ; one call (its range A for the trace): carry clear if
    STA GTRACE                ;   s < RTL/RTH
    JSR rng_step
    LDA XS2
    CMP RTL
    LDA XS3
    SBC RTH
    RTS

; ---- scrTreasureGen (on the solid at SX, SY) ----
treasure_gen:
    LDA ENTCX                 ; near the entrance or the exit (the boxes' gap under 32),
    LDY ENTCY                 ;   or the idol (under 64): nothing
    JSR near_cell
    BCC tg_r
    LDA EXCX
    LDY EXCY
    JSR near_cell
    BCC tg_r
    LDA EIDOL
    BEQ tg_0
    JSR near_idol
    BCC tg_r
tg_0:
    LDA #0                    ; colStuff: anything above it. The cell above: a solid,
    STA ECOL                  ;   spikes, the entrance or exit
    JSR s_ptr
    LDY #43
    JSR sg_solk               ; the cell's kind solid?
    BNE tg_c
    CPX #GK_SPIKES
    BEQ tg_c
    CPX #GK_ENTR
    BEQ tg_c
    CPX #GK_EXIT
    BEQ tg_c
    LDY #43                   ; treasure at (x, y - 1), a chest at (x, y - 8): the cell's
    JSR nbf                   ;   marks first
    AND #$0C
    BEQ tg_free
    LDA #0
    LDY #$FF
    JSR sg_qtre               ; treasure there?
    BNE tg_c
    LDA #0
    LDY #$F8
    JSR sg_qchest             ; a chest there?
    BNE tg_c
    BEQ tg_free
tg_c:
    LDA #1
    STA ECOL
    BNE tg_alc
tg_r:
    RTS
tg_free:
    LDA #100                  ; a rock one in 100, a jar one in 40
    JSR rnd1
    BNE tg_f2
    LDA #GO_ROCK
    JMP sg_mk8fc              ; made at x + 8, y - 4
tg_f2:
    LDA #40
    JSR rnd1
    BNE tg_alc
    LDA #GO_JAR
    LDX #8
    LDY #$FA
    JMP mk_at
tg_alc:
    LDA ECOL                  ; an alcove: solid 32 above, and beside the space above
    BNE tg_tun
    JSR s_ptr
    LDY #0
    JSR nbs
    BEQ tg_tun
    JSR up_left
    BNE tg_alcj
    JSR up_right
    BEQ tg_tun
tg_alcj:
    JMP tg_alcove
tg_tun:
    LDA ECOL                  ; a tunnel: solid on both sides above
    BNE tg_nor
    JSR up_left
    BEQ tg_nor
    JSR up_right
    BEQ tg_nor
    JMP tg_tunnel
tg_nor:
    JSR s_ptr                 ; normal: no solid above, no chest at (x, y - 8), no
    LDY #43                   ;   spikes, entrance or exit above
    JSR sg_solk               ; the cell's kind solid?
    BNE tg_r
    CPX #GK_SPIKES
    BEQ tg_r
    CPX #GK_ENTR
    BEQ tg_r
    CPX #GK_EXIT
    BEQ tg_r
    LDY #43
    JSR nbf
    AND #$08
    BEQ tn_1
    LDA #0
    LDY #$F8
    JSR sg_qchest             ; a chest there?
    BEQ fb_001
    RTS
fb_001:
tn_1:
    LDA #40                   ; gold one in 40, gold bars one in 50, bones
    JSR rnd1
    BNE tn_2
    JMP mk_goldbar
tn_2:
    LDA #50
    JSR rnd1
    BNE tn_3
    JMP mk_goldbars
tn_3:
    LDA GLEVEL                ; rand(1, 140 - 2 level) == 1
    ASL A
    STA RT0
    LDA #140
    SEC
    SBC RT0
    JSR rnd1
    BNE tn_r
    JMP mk_bones
tn_r:
    RTS

tg_alcove:
    LDA #5                    ; a web one in 5: `if (distance_to_object(oGiantSpider < 100))`
    JSR rnd1                  ;   tests the distance itself (object 0: none, 1000000, true),
                              ;   so n is always 5 here
    BNE ta_2
    LDA #GO_WEB
    JMP sg_mk0f0              ; made at x, y - 16
ta_2:
    LDA GUDJAT                ; the Udjat eye's locked chest: one in lockedChestChance
    BEQ ta_3
    LDA ELOCK
    BNE ta_3
    LDA ELCC
    JSR rnd1
    BNE ta_2n
    LDA #1
    STA ELOCK
    LDA #GO_LOCKEDCHEST
    JMP sg_mk8f8              ; made at x + 8, y - 8
ta_2n:
    DEC ELCC
    RTS
ta_3:
    LDA #10                   ; a crate one in 10, a chest one in 15
    JSR rnd1
    BNE ta_4
    LDA #GO_CRATE
    JMP sg_mk8f8              ; made at x + 8, y - 8
ta_4:
    LDA #15
    JSR rnd1
    BNE ta_5
    LDA #GO_CHEST
    JMP sg_mk8f8              ; made at x + 8, y - 8
ta_5:
    LDA GDAMSEL               ; the damsel, once, one in 8
    BNE ta_6
    LDA #8
    JSR rnd1
    BNE ta_6
    LDA #1
    STA GDAMSEL
    LDA #GO_DAMSEL
    JMP sg_mk8f8              ; made at x + 8, y - 8
ta_6:
    LDA GLEVEL                ; bones: rand(1, 40 - 2 level) == 1
    ASL A
    STA RT0
    LDA #40
    SEC
    SBC RT0
    JSR rnd1
    BNE ta_7
    JMP mk_bones
ta_7:
    LDA #3                    ; gold one in 3, gold bars one in 6, the gems
    JSR rnd1
    BNE ta_8
    JMP mk_goldbar
ta_8:
    LDA #6
    JSR rnd1
    BNE ta_9
    JMP mk_goldbars
ta_9:
    LDA #6
    JSR rnd1
    BNE ta_10
    LDA #GO_EMERALD
    JMP mk_gem
ta_10:
    LDA #8
    JSR rnd1
    BNE ta_11
    LDA #GO_SAPPHIRE
    JMP mk_gem
ta_11:
    LDA #10
    JSR rnd1
    BNE ta_r
    LDA #GO_RUBY
    JMP mk_gem
ta_r:
    RTS

tg_tunnel:
    LDA #10                   ; a web one in 10 (n always 10: as the alcove's), gold one in
    JSR rnd1                  ;   4, gold bars one in 8
    BNE tt_2
    LDA #GO_WEB
    JMP sg_mk0f0              ; made at x, y - 16
tt_2:
    LDA #4
    JSR rnd1
    BNE tt_3
    BEQ mk_goldbar
tt_3:
    LDA #8
    JSR rnd1
    BNE tt_4
    BEQ mk_goldbars
tt_4:
    LDA #80                   ; bones: rand(1, 80 - level) == 1
    SEC
    SBC GLEVEL
    JSR rnd1
    BNE tt_5
    BEQ mk_bones
tt_5:
    LDA #8
    JSR rnd1
    BNE tt_6
    LDA #GO_EMERALD
    JMP mk_gem
tt_6:
    LDA #9
    JSR rnd1
    BNE tt_7
    LDA #GO_SAPPHIRE
    JMP mk_gem
tt_7:
    LDA #10
    JSR rnd1
    BNE tt_r
    LDA #GO_RUBY
    JMP mk_gem
tt_r:
    RTS

mk_gem:
    JMP sg_mk8fc              ; made at x + 8, y - 4
mk_goldbar:
    LDA #GO_GOLDBAR
    JMP sg_mk8fc              ; made at x + 8, y - 4
mk_goldbars:
    LDA #GO_GOLDBARS
    JMP sg_mk8f8              ; made at x + 8, y - 8
mk_bones:                     ; fake bones one in 8, else bones and a skull
    LDA #8
    JSR rnd1
    BNE mb_2
    LDA #GO_FAKEBONES
    JMP sg_mk0f0              ; made at x, y - 16
mb_2:
    LDA #GO_BONES
    LDX #0
    LDY #$F0
    JSR mk_at
    LDA #GO_SKULL
    LDX #12
    LDY #$FC
    JMP mk_at

; the solid's box against a cell's (the entrance, the exit), both full 16 x 16: the
; gap a side is 16 |d| - 15 (0 if d = 0), so under 32 together exactly when |dx| <= 2
; and |dy| <= 2 -> carry clear. A, Y = the cell (A = $FF: none).
near_cell:
    CMP #$FF
    BEQ nc_far
    SEC
    SBC ECX
    JSR nc_gap
    CMP #3
    BCS nc_far
    TYA
    SEC
    SBC ECY
    JSR nc_gap
    CMP #3
    RTS
nc_far:
    SEC
    RTS
nc_gap:                       ; A = |A| (signed)
    BPL ng_p
    EOR #$FF
    CLC
    ADC #1
ng_p:
    RTS

; the solid's box against the idol's: the gap under 64 -> carry clear
near_idol:
    LDA EIDX0L                ; dx = max(idol x0 - (SX + 15), SX - idol x1, 0)
    SEC
    SBC SXL
    STA RT0
    LDA EIDX0H
    SBC SXH
    JSR sg_rt15               ; RT = A:RT0 - 15
    BPL ni_dx
    LDA SXL
    SEC
    SBC EIDX1L
    STA RT0
    LDA SXH
    SBC EIDX1H
    STA RT1
    BPL ni_dx
    LDA #0
    STA RT0
    STA RT1
ni_dx:
    LDA RT1                   ; 64 or more on one axis: far
    BNE ni_far
    LDA RT0
    CMP #64
    BCS ni_far
    STA NIDX
    LDA EIDY0L                ; dy the same way
    SEC
    SBC SYL
    STA RT0
    LDA EIDY0H
    SBC SYH
    JSR sg_rt15               ; RT = A:RT0 - 15
    BPL ni_dy
    LDA SYL
    SEC
    SBC EIDY1L
    STA RT0
    LDA SYH
    SBC EIDY1H
    STA RT1
    BPL ni_dy
    LDA #0
    STA RT0
    STA RT1
ni_dy:
    LDA RT1
    BNE ni_far
    LDA RT0
    CMP #64
    BCS ni_far
    TAY                       ; dx^2 + dy^2 < 4096
    LDA SQGL,Y
    STA RT0
    LDA SQGH,Y
    STA RT2
    LDY NIDX
    LDA SQGL,Y
    ADC RT0
    LDA SQGH,Y
    ADC RT2
    CMP #$10
    RTS
ni_far:
    SEC
    RTS

; ---- the Udjat eye's locked chest by the exit, then its key in a treasure ----
ge_chest:
    LDA GUDJAT
    BNE fb_009
    BEQ ge_key
fb_009:
    LDA ELOCK
    BEQ fb_010
    BNE ge_key
fb_010:
    LDA EXCX                  ; the exit's cell
    STA GCX
    LDA EXCY
    STA GCY
    JSR s_xy
    LDA #$F8                  ; left: no solid at x - 8, no treasure at (x - 8, y + 15),
    JSR sg_q0                 ; no chest or spikes at (x - 8, y + 8)
    BNE gc_r
    LDA #$F8
    LDY #15
    JSR sg_qtre               ; treasure there?
    BNE gc_r
    LDA #$F8
    LDY #8
    JSR sg_qchest             ; a chest there?
    BNE gc_r
    LDA #GK_SPIKES
    JSR q_kind
    BNE gc_r
    LDX #$F8
    BNE gc_mk
gc_r:
    LDA #8                    ; right: the same at x + 8
    JSR sg_q0                 ; a solid there? (Y 0)
    BNE gc_m
    LDA #8
    LDY #15
    JSR sg_qtre               ; treasure there?
    BNE gc_m
    LDA #8
    LDY #8
    JSR sg_qchest             ; a chest there?
    BNE gc_m
    LDA #GK_SPIKES
    JSR q_kind
    BNE gc_m
    LDX #24
    BNE gc_mk
gc_m:
    LDX #8
gc_mk:
    LDA #1
    STA ELOCK
    LDA #GO_LOCKEDCHEST
    LDY #8
    JSR mk_at
ge_key:
    LDA #GO_LOCKEDCHEST       ; a locked chest anywhere: its key
    JSR exists
    BNE gk_go
    JMP ge_traps
gk_go:
    LDA #1                    ; up to 7 passes over the treasure: each rand(1,8) == 1 and
    STA EN                    ;   not inside a solid becomes the key
gk_pass:
    LDA EN
    CMP #8
    BCS gk_last
    LDA EKEY
    BNE gk_done
    JSR key_pass
    INC EN
    JMP gk_pass
gk_last:
    LDA EKEY                  ; none yet: the first treasure not inside a solid
    BNE gk_done
    LDA #0
    STA EKROLL
    JSR key_scan
gk_done:
    JMP ge_traps
key_pass:
    LDA #1
    STA EKROLL
key_scan:                     ; the treasure in creation order (EKROLL: with the rolls)
    JSR sg_gofft              ; EKP, EKN: the things from the first
    BNE ks_l
    RTS
ks_l:
    JSR sg_ekp                ; GPT2 = EKP
    LDY #0
    LDA (GPT2),Y
    BEQ ks_n
    TAX
    LDA TCLS,X
    AND #TC_TREASURE
    BEQ ks_n
    STX RT1
    LDA EKROLL                ; rand(1,8) <= 1 (always drawn, first)
    BEQ ks_nr
    LDA #8
    JSR rnd1
    BNE ks_n
ks_nr:
    JSR sg_ekp                ; GPT2 = EKP
    JSR sg_tpq                ; not inside a solid
    BNE ks_n
    LDY #0                    ; the key there (gold bars: 4 lower); the treasure gone
    LDA (GPT2),Y
    CMP #GO_GOLDBARS
    BNE ks_k
    LDA GQYL
    CLC
    ADC #4
    STA GQYL
    BCC ks_k
    INC GQYH
ks_k:
    LDA #0
    STA (GPT2),Y
    LDA #1
    STA EKEY
    LDA GEQF2                 ; madeUdjatEye (scrEntityGen 143: a key made)
    ORA #$10
    STA GEQF2
    LDA #GO_KEY
    STA OKIND
    JMP mk_q
ks_n:
    LDA EKP
    CLC
    ADC #6
    STA EKP
    BCC ks_c
    INC EKP+1
ks_c:
    DEC EKN
    BEQ fb_011
    BNE ks_l
fb_011:
    RTS

; ---- the arrow traps: every block in creation order (not in a shop), one in 4, not
; level with the entrance within 144, farther than 48: a solid beside it and room on
; the other side -> an arrow trap there (the block destroyed, the trap a new solid) ----
ge_traps:
    JSR sg_es0                ; from the first solid
    JSR sg_ens                ; (the traps made here come after: not blocks)
gt_l:
    LDA ESIL
    CMP ENSL
    LDA ESIH
    SBC ENSH
    BCC gt_one
    JMP ge_flare
gt_one:
    JSR sol_get
    BCC fb_012
    JMP gt_n
fb_012:
    JSR sg_kind               ; the cell's kind
    CMP #GK_BLOCK
    BEQ fb_013
    JMP gt_n
fb_013:
    JSR s_xy
    JSR in_shop
    BEQ fb_014
    JMP gt_n
fb_014:
    LDA #4
    JSR rnd1
    BEQ fb_015
    JMP gt_n
fb_015:
    LDA ECX                   ; the entrance's distance in cells: a^2 + b^2
    SEC
    SBC ENTCX
    JSR nc_gap
    TAX
    LDA SQCL,X
    STA RT0
    LDA SQCH,X
    STA RT1
    LDA ECY
    SEC
    SBC ENTCY
    JSR nc_gap
    TAX
    LDA SQCL,X
    CLC
    ADC RT0
    STA RT0
    LDA SQCH,X
    ADC RT1
    STA RT1
    LDA ECY                   ; level with the entrance and within 144 (81): no
    CMP ENTCY
    BNE gt_d
    LDA RT1
    BNE gt_d
    LDA RT0
    CMP #81
    BCS fb_016
    BCC gt_n
fb_016:
gt_d:
    LDA RT1                   ; farther than 48 (9)
    BNE gt_go
    LDA RT0
    CMP #10
    BCC gt_n
gt_go:
    LDA #16                   ; a solid to the right, none in the two to the left
    JSR sg_q0                 ; a solid there? (Y 0)
    BEQ gt_r
    JSR s_cell
    DEC GCX
    JSR rect1
    BNE gt_r
    DEC GCX
    JSR rect1
    BNE gt_r
    LDA #GK_ARROWL
    JMP gt_mk
gt_r:
    LDA #$F0                  ; a solid to the left, none in the three to the right
    JSR sg_q0                 ; a solid there? (Y 0)
    BEQ gt_n
    JSR s_cell
    INC GCX
    JSR rect1
    BNE gt_n
    INC GCX
    JSR rect1
    BNE gt_n
    INC GCX
    JSR rect1
    BNE gt_n
    LDA #GK_ARROWR
gt_mk:
    LDX GDARK                 ; (lit on a dark level)
    BEQ gt_m1
    ORA #$20
gt_m1:
    STA RT2
    JSR sol_ptr               ; the block gone from the creation order
    LDY #0
    LDA #$FF
    STA (GPT2),Y
    JSR s_cell
    LDA RT2
    JSR sg_rubble
                              ; the block's destroy event: three pieces of rubble, each at (x + 8
                              ;   + rand(0,8) - rand(0,8), the same for y)
gt_n:
    INC ESIL
    BNE gt_c
    INC ESIH
gt_c:
    JMP gt_l
rubble1:
    STA RUBK
    JSR sg_rub                ; 8 + rand(0,8) - rand(0,8)
    STA RUBX
    JMP sg_rub                ; 8 + rand(0,8) - rand(0,8)
rect1:                        ; a solid in cell (GCX, GCY) (off the grid: none): Z clear
    LDA GCX
    CMP #GW
    BCS r1_no
    JMP is_solid
r1_no:
    LDA #0
    RTS

; ---- the dark level: a crate of flares by the entrance ----
ge_flare:
    LDA GDARK
    BEQ gf_r
    LDA ENTCX
    STA GCX
    LDA ENTCY
    STA GCY
    JSR s_xy
    LDA #$F0
    JSR sg_q0                 ; a solid there? (Y 0)
    BNE gfl_2
    LDX #$F8
    BNE gfl_mk
gfl_2:
    LDA #16
    JSR sg_q0                 ; a solid there? (Y 0)
    BNE gfl_3
    LDX #24
    BNE gfl_mk
gfl_3:
    LDX #8
gfl_mk:
    LDA #GO_FLARECRATE
    LDY #8
    JMP mk_at
gf_r:
    RTS


; ==========================================================================
; scrSetupWalls (the Mines): every brick in creation order takes its sprite from the
; bricks above and below; one with none above gets an overhang tile on the cell above
; (rand(1,3) < 3 the first, else the second: GFLG bits 5-6 = 1, 2)
; ==========================================================================
gen_walls:
    JSR sg_es0                ; from the first solid
gw_l:
    JSR sg_esn                ; past the last solid? (C)
    BCC gw_one
    RTS
gw_one:
    JSR sol_get
    BCC fb_002
    JMP gw_n
fb_002:
    JSR gcell                 ; GPT2: the cell above (Y = 0 above, 43 the brick, 86 below)
    LDA GPTR
    SEC
    SBC #GW
    STA GPT2
    LDA GPTR+1
    SBC #0
    STA GPT2+1
    LDY #43
    LDA (GPT2),Y
    AND #$1F
    CMP #GK_BRICK
    BEQ fb_003
    JMP gw_n
fb_003:
    LDX #1                    ; up: row 0, or a brick above
    LDA GCY
    BEQ gw_u
    LDY #0
    LDA (GPT2),Y
    AND #$1F
    CMP #GK_BRICK
    BEQ gw_u
    LDX #0
gw_u:
    STX WUP
    LDX #1                    ; down: row 33 on, or a brick below
    LDA GCY
    CMP #33
    BCS gw_dd
    LDY #86
    LDA (GPT2),Y
    AND #$1F
    CMP #GK_BRICK
    BEQ gw_dd
    LDX #0
gw_dd:
    STX WDN
    LDA WUP
    BNE gw_dn
    LDY #43                   ; none above: sCaveUp, and the overhang's roll
    LDA (GPT2),Y
    AND #$1F
    ORA #GV_CAVEUP
    STA (GPT2),Y
    LDA #<43691               ; rand(1,3) < 3 (s < 43691): the first tile
    STA RTL
    LDA #>43691
    STA RTH
    LDA #3
    JSR rtest
    LDX #$20
    BCC gw_t
    LDX #$40
gw_t:
    STX RT0
    LDA GPT2+1                ; on the cell above's flags
    CLC
    ADC #$0A
    STA GPT2+1
    LDY #0
    LDA (GPT2),Y
    ORA RT0
    STA (GPT2),Y
    LDA GPT2+1
    SEC
    SBC #$0A
    STA GPT2+1
gw_dn:
    LDA WDN
    BNE gw_n
    LDA #GV_CAVEUP2           ; none below: sCaveUp2 (none above either), else sBrickDown
    LDX WUP
    BEQ gw_d2
    LDA #GV_BRICKDOWN
gw_d2:
    STA RT0
    LDY #43
    LDA (GPT2),Y
    AND #$1F
    ORA RT0
    STA (GPT2),Y
gw_n:
    INC ESIL
    BNE gw_c
    INC ESIH
gw_c:
    JMP gw_l

; ---- scrSetupWalls' blocks: each block (creation order) on a brick, one in 4, becomes
; a push block (made, then the block destroyed: its rubble) ----
gen_blocks:
    JSR sg_es0                ; from the first solid
    JSR sg_ens                ; (the push blocks made here come after: not blocks)
gbk_l:
    LDA ESIL
    CMP ENSL
    LDA ESIH
    SBC ENSH
    BCC gbk_one
    RTS
gbk_one:
    JSR sol_get
    BCS gbk_n
    JSR sg_kind               ; the cell's kind
    CMP #GK_BLOCK
    BNE gbk_n
    JSR s_xy
    INC GCY                   ; a brick below
    JSR sg_kind               ; the cell's kind
    CMP #GK_BRICK
    BNE gbk_n
    LDA #4
    JSR rnd1
    BNE gbk_n
    JSR sol_ptr               ; the block gone; the push block a new solid; the rubble
    LDY #0
    LDA #$FF
    STA (GPT2),Y
    JSR s_cell
    LDA #GK_PUSH
    JSR sg_rubble             ; a cell gone, its three bits of rubble
gbk_n:
    INC ESIL
    BNE gbk_c
    INC ESIH
gbk_c:
    JMP gbk_l

; ---- the background's details: 20 tiles (bgExtras), each rand(0,1), rand(1,42),
; rand(1,33): its half, its column, its row ----
gen_extras:
    LDX #0
gx_l:
    STX RT1
    LDA #2
    JSR rnd_a
    LDX RT1
    STA GEXT,X
    LDA #42
    JSR sg_rnd1               ; 1 .. A at random
    LDX RT1
    STA GEXT+1,X
    LDA #33
    JSR sg_rnd1               ; 1 .. A at random
    LDX RT1
    STA GEXT+2,X
    INX
    INX
    INX
    CPX #60
    BCC gx_l
    RTS

; ---- the treasure inside an invincible solid goes: for each treasure in creation
; order, a solid at its point -> the first solid (in creation order) its box meets ----
gen_clean:
    JSR sg_gofft              ; EKP, EKN: the things from the first
    BNE gcn_l
    RTS
gcn_l:
    JSR sg_ekp                ; GPT2 = EKP
    LDY #0
    LDA (GPT2),Y
    BNE fb_021
    JMP gcn_n
fb_021:
    STA RT1
    TAX
    LDA TCLS,X
    AND #TC_TREASURE
    BNE fb_022
    JMP gcn_n
fb_022:
    JSR sg_tpq                ; a solid at its point?
    BNE fb_023
    JMP gcn_n
fb_023:
    LDX #0                    ; its box's cells: columns CC0..CC1, rows CR0..CR1
    JSR t_box
    LDA TX0L
    LDX TX0H
    JSR px_cell
    STA CC0
    LDA TX1L
    LDX TX1H
    JSR px_cell
    STA CC1
    LDA TY0L
    LDX TY0H
    JSR px_cell
    STA CR0
    LDA TY1L
    LDX TY1H
    JSR px_cell
    STA CR1
    LDA CC0                   ; within one cell: that cell's solid (one a cell)
    CMP CC1
    BNE gcn_scan
    LDA CR0
    CMP CR1
    BNE gcn_scan
    STA GCY
    LDA CC0
    STA GCX
    JSR is_solid
    BEQ gcn_n
    BNE gcn_inv
gcn_scan:
    JSR sg_es0                ; else the first solid within them, in creation order
gcn_s:
    JSR sg_esn                ; past the last solid? (C)
    BCS gcn_n
    JSR sol_get
    BCS gcn_sn
    LDA GCX
    CMP CC0
    BCC gcn_sn
    LDA CC1
    CMP GCX
    BCC gcn_sn
    LDA GCY
    CMP CR0
    BCC gcn_sn
    LDA CR1
    CMP GCY
    BCC gcn_sn
gcn_inv:
    JSR sg_cell2              ; invincible: the treasure goes
    LDA (GPTR),Y
    AND #1
    BEQ gcn_n
    JSR sg_ekp                ; GPT2 = EKP
    LDY #0
    TYA
    STA (GPT2),Y
    JMP gcn_n
gcn_sn:
    INC ESIL
    BNE gcn_s
    INC ESIH
    JMP gcn_s
gcn_n:
    LDA EKP
    CLC
    ADC #6
    STA EKP
    BCC gcn_c
    INC EKP+1
gcn_c:
    DEC EKN
    BEQ fb_024
    JMP gcn_l
fb_024:
    RTS
px_cell:                      ; A (low), X (high) pixels -> A = the cell (>= 0)
    STA RT0
    TXA
    BMI pc_0
    JSR sg_div8               ; A:RT0 / 8
    LSR A
    ROR RT0
    LDA RT0
    RTS
pc_0:
    LDA #0
    RTS

; ---- R7: runs of instructions that stood in several places (build/harness/patch_r7.py). Each
; leaves A, X, Y and the flags as the run did ----
sg_gp2b:                      ; GPT2 = GOFFP - 6 (the thing before)
    LDA GOFFP
    SEC
    SBC #6
    STA GPT2
    LDA GOFFP+1
    SBC #0
    STA GPT2+1
    RTS
sg_tpq:                       ; the thing's place asked for a solid
    JSR t_pos
    LDA TPXL
    STA GQXL
    LDA TPXH
    STA GQXH
    LDA TPYL
    STA GQYL
    LDA TPYH
    STA GQYH
    JMP q_solid
sg_cell2:                     ; the cell's second plane
    JSR gcell
    LDA GPTR+1
    CLC
    ADC #$0A
    STA GPTR+1
    RTS
sg_ekp:                       ; GPT2 = EKP
    LDA EKP
    STA GPT2
    LDA EKP+1
    STA GPT2+1
    RTS
sg_q0:                        ; a solid there? (Y 0)
    LDY #0
    JSR q_set
    JMP q_solid
sg_rnd1:                      ; 1 .. A at random
    JSR rnd_a
    CLC
    ADC #1
    RTS
sg_rub:                       ; 8 + rand(0,8) - rand(0,8)
    LDA #9
    JSR rnd_a
    STA RUBA
    LDA #9
    JSR rnd_a
    STA RUBB
    LDA #8
    CLC
    ADC RUBA
    SEC
    SBC RUBB
    RTS
sg_off88:                     ; a thing at x + 8, y + 8
    LDX #8
    LDY #8
    JMP off_at
sg_kind:                      ; the cell's kind
    JSR gcell
    LDA (GPTR),Y
    AND #$1F
    RTS
sg_es0:                       ; from the first solid
    LDA #0
    STA ESIL
    STA ESIH
    RTS
sg_mk8f8:                     ; made at x + 8, y - 8
    LDX #8
    LDY #$F8
    JMP mk_at
sg_div8:                      ; A:RT0 / 8
    LSR A
    ROR RT0
    LSR A
    ROR RT0
    LSR A
    ROR RT0
    RTS
sg_gsol:                      ; GPT2 = GSOL + 2 x (A:GPT2)'s
    ROL A
    STA GPT2+1
    LDA GPT2
    CLC
    ADC #<GSOL
    STA GPT2
    LDA GPT2+1
    ADC #>GSOL
    STA GPT2+1
    RTS
sg_esn:                       ; past the last solid? (C)
    LDA ESIL
    CMP GNSOL
    LDA ESIH
    SBC GNSOLH
    RTS
sg_rt15:                      ; RT = A:RT0 - 15
    STA RT1
    LDA RT0
    SEC
    SBC #15
    STA RT0
    LDA RT1
    SBC #0
    STA RT1
    RTS
sg_siput:                     ; the shop's thing put
    LDA RT1
    LDY RT2
    JMP si_put
sg_rubble:                    ; a cell gone, its three bits of rubble
    JSR gput_new
    LDA #GO_RUBBLE
    JSR rubble1
    LDA #GO_RUBBLESMALL
    JSR rubble1
    LDA #GO_RUBBLESMALL
    JMP rubble1
sg_qchest:                    ; a chest there?
    JSR q_set
    LDA #TC_CHEST
    JMP q_thing
sg_gofft:                     ; EKP, EKN: the things from the first
    LDA #<GOFF
    STA EKP
    LDA #>GOFF
    STA EKP+1
    LDA GNOFF
    STA EKN
    RTS
sg_off00:                     ; a thing at x, y
    LDX #0
    LDY #0
    JMP off_at
sg_rnrm:                      ; RN = a random one of A; A = RM
    JSR rnd_a
    STA RN
    LDA RM
    RTS
sg_ex:                        ; kept in RT1, RT2; made already?
    STA RT1
    STY RT2
    JMP exists
sg_mk8fc:                     ; made at x + 8, y - 4
    LDX #8
    LDY #$FC
    JMP mk_at
sg_mk0f0:                     ; made at x, y - 16
    LDX #0
    LDY #$F0
    JMP mk_at
sg_solk:                      ; the cell's kind solid?
    LDA (GPTR),Y
    AND #$1F
    TAX
    LDA SOLIDK,X
    RTS
sg_goff:                      ; GPT2, X: the things
    LDA #<GOFF
    STA GPT2
    LDA #>GOFF
    STA GPT2+1
    LDX GNOFF
    RTS
sg_qtre:                      ; treasure there?
    JSR q_set
    LDA #TC_TREASURE
    JMP q_thing
sg_gqx:                       ; GQX = TX0
    LDA TX0L
    STA GQXL
    LDA TX0H
    STA GQXH
    RTS
sg_ens:                       ; ENS = the solids' count
    LDA GNSOL
    STA ENSL
    LDA GNSOLH
    STA ENSH
    RTS

;@GENTABLES
