;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
; Spelunky 7800 -- the game (docs/GAME.md)
;
; One generated Mines level and the player in it (src/player.asm), the camera
; following. A step of the game every two frames (the original's 30 a second): the
; player, the camera, the lists; the bottom zone's DLI counts frames, and the main
; loop shows the new lists at the vertical blank after the second. The level's
; characters and map are in MARIA's RAM ($4000 and $6000), its logic map in the
; CPU's ($4000), copied at reset from bank 0. The HUD shows the spare CPU of the
; last step (idle loops, 14 cycles each), the lowest over 128 steps, the sprite
; headers and background runs built, and drops. Built from the scroll test
; (tools/mkgame.py).
;
; Assembled by tools/stbuild.py, which puts the level's equates at ;@EQUATES and
; its tables at ;@TABLES. The fixed bank (7) of a BankSet $E002 cart.
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

; ---- MARIA ----
BACKGRND   = $20
MSTAT      = $28
DPPH       = $2C
DPPL       = $30
CHBASE     = $34
OFFSET     = $38
CTRL       = $3C
; ---- TIA, RIOT ----
INPTCTRL   = $01
INPT4      = $0C
SWCHA      = $0280
; ---- the cart ----
BANKSEL    = $8000

; ---- console RAM ----
DLLA       = $1800        ; two DLLs, 17 entries at most
DLLB       = $1840
BLANK      = $1880        ; an empty list
HUDMAP     = $1890        ; the HUD's 20 characters
; lists: set A $1900, set B $2200; zone z at +z*112 (0 the HUD, 1-12 Z0-Z11).
; $2040-$20FF is zero page and $2140-$21FF the stack (the same RAM): nothing there.

; ---- zero page ----
CX         = $40          ; camera x, 160A pixels (0-176)
CYL        = $41          ; camera y, lines (0-368)
CYH        = $42
FX         = $43          ; CX & 7
COL        = $44          ; CX >> 3: the first tile column
R          = $45          ; CY >> 4: the first tile row
FINE       = $46          ; CY & 15
BUILD      = $47          ; the set built next: 0 A, 1 B
KMAX       = $48          ; the last playfield zone: 10, or 11 with FINE
DLIV       = $49          ; the next DLI's CHARBASE
DLIS       = $4A          ; the bottom DLI's, for the set shown
DLISA      = $4B
DLISB      = $4C
IDLO       = $4D          ; idle loops this frame
IDHI       = $4E
SHLO       = $4F          ; ... the last frame's
SHHI       = $50
MNLO       = $51          ; ... the lowest in 128 frames
MNHI       = $52
MNCNT      = $53
DROPS      = $54          ; sprite headers dropped (zone full)
PTR        = $55
PTR2       = $57
T0         = $59
YOUT       = $5A
K          = $5B
SPD        = $5C
S          = $5D
E          = $5E
PAL        = $5F
RI         = $60
COLE       = $61          ; COL + 21
COL1       = $62          ; COL + 1
CYTL       = $63          ; R * 16
CYTH       = $64
LBH        = $65          ; the set's page offset: 0 or 9
MAPL       = $66
MAPH       = $67
SXL        = $68
SXH        = $69
SYL        = $6A
SYH        = $6B
SGLO       = $6C
SPW        = $6D
SPG        = $6E
HPOS       = $6F
HI         = $70
Z          = $71
NHDR       = $72
NRUN       = $73
FR         = $74
JX         = $75
TMP        = $76
FRAMES     = $77
DONEF      = $78          ; written at frame_done (the harness's write tap)
MARK       = $7A          ; the build's phase (the harness times its writes): 1 input,
                          ;   2 lists' start, 3 runs, 4 sprites, 5 ends, 6 DLL, 7 HUD
JEND       = $79          ; the end of the object slice in view
ZLIM       = $7B          ; KMAX + 2: the first zone past the playfield
ADJ12      = $7C          ; 16 - FINE: Z11's page offset
ZPH        = $C0          ; 13 bytes: each zone's list page in the set being built
FRN        = $CD          ; a zone's first and last runs (offsets in its row's run list)
LRN        = $CE
N5         = $CF          ; a zone's run headers' bytes (5 a header)
PTR3       = $D0          ; PTR + 5, for moving headers
CC         = $D2          ; the column a step starts from
STEPS      = $D3
SDIR       = $D6          ; the steps' way: 0 right, 1 left
BCOLD      = $D7          ; the column the set's runs were made for
ONEZ       = $1F90        ; build_bg: one zone (K) only
RSD        = $1F91        ; a row step: R - the set's row, signed
RSBK       = $1F92        ;   the set's old KMAX
RSS        = $1F93        ;   the zone a zone's runs come from
RSCOL      = $1F94        ;   COL, COL1, COLE, FX kept while the rows are made at the
RSCOL1     = $1F95        ;   set's old column
RSCOLE     = $1F96
RSFX       = $1F97
BADL       = $1F98        ; the verify build: bytes the incremental runs got wrong
BADH       = $1F99
VNRUN      = $1F9A
VSCR       = $4600        ;   ... a zone's incremental runs, kept to compare
IBASE      = $D4          ; 0 for set A, 16 for B: ZRUNA,X / FRT,X / LRT,X with X = Z + IBASE
ROWZ       = $D5
FRT        = $1EB0        ; per set and zone (X = Z + IBASE): the first header's run
LRT        = $1ED0        ;   ... and the last's (offsets into the row's run list)
ZFILL      = $80          ; 13 bytes: each zone's fill
; ---- the player (src/player.asm) ----
PXL        = $D8          ; x, the original's pixels
PXH        = $D9
PYL        = $DA          ; y
PYH        = $DB
XVL        = $DC          ; xVel, 8.8 signed (XVL/XVH and YVL/YVH 2 apart: X = 0 or 2)
XVH        = $DD
YVL        = $DE
YVH        = $DF
XAL        = $E0          ; xAcc, yAcc, the same
XAH        = $E1
YAL        = $E2
YAH        = $E3
PST        = $E4          ; state (ST_*)
PFACE      = $E5          ; 0 left, 1 right
JTIME      = $E6          ; jumpTime 0..10
JBREL      = $E7          ; jumpButtonReleased
PST1       = $E8          ; statePrev
TIMEL      = $E9          ; oGame.time: the steps so far
TIMEH      = $EA
KEYS       = $EB          ; K_* held
KPREV      = $EC
KLPS       = $ED          ; kLeftPushedSteps
KRPS       = $EE
XFRIC      = $EF          ; xFric x 256
XVLIM      = $F0          ; xVelLimit (whole pixels)
TBOFF      = $F1          ; the top bound's offset: 8, or 6 falling
CL         = $F2          ; colLeft, colRight, colTop, colBot
CR         = $F3
CT         = $F4
CB         = $F5
GINL       = $F6          ; gravityIntensity, 8.8
GINH       = $F7
PST2       = $F8          ; statePrevPrev
VXL        = $F9          ; the view's x, the original's pixels (CX = VX / 2)
VXH        = $FA
ANIML      = $FB          ; the run animation, 8.8 frames
ANIMH      = $FC
FRAMEC     = $FD          ; frames, counted by the bottom zone's DLI
FLIPC      = $FE          ; FRAMEC at the last flip
MVN        = $7D          ; moveTo's pixels
CCOL       = $7E          ; a collision test's cell
CROW       = $7F
PDONE      = $8D          ; written when a step's player is done (the harness's tap)
MSGN       = $8E
PFR        = $8F          ; the player's frame (PFGLO/PFPW/PFPG)
MT0        = $9C          ; maths
MT1        = $9D
MT2        = $9E
MT3        = $9F
MP0        = $AD
MP1        = $AE
MP2        = $AF
KPRS       = $BD          ; keys pressed this step, released this step
KREL       = $BE
LMAP       = $4000        ; the logic map in the CPU's RAM: 42 x 34, bit 0 solid,
                          ;   1 ladder, 2 ledge (a ladder's top)
BC         = $90          ; per set (A, B): the column, row, FX, zone count and run
BRR        = $92          ;   count its background runs were built for
BFX        = $94
BK         = $96
BNR        = $98
BFI        = $9A          ; per set: the FINE its DLL was built for ($FF: none yet)
ZRUNA      = $A0          ; per zone (1-12): where set A's runs end
ZRUNB      = $B0          ;   ... set B's

;@EQUATES

    .org $C000

; ==========================================================================
reset:
    SEI
    CLD
    LDX #$FF
    TXS
    LDA #$17
    STA INPTCTRL
    LDA #$60
    STA CTRL
    LDA #$00
    STA OFFSET
    STA BANKSEL
    LDX #$40
clz:
    STA $00,X
    INX
    BNE clz
    LDA #$18                  ; $1800-$1FFF and $2200-$27FF ($2000-$21FF holds
    STA PTR+1                 ;   the zero page and stack mirrors)
    LDY #0
    STY PTR
clr:
    LDA #0
clr1:
    STA (PTR),Y
    INY
    BNE clr1
    INC PTR+1
    LDA PTR+1
    CMP #$20
    BNE clr_n
    LDA #$22
    STA PTR+1
clr_n:
    CMP #$28
    BNE clr
; MARIA's RAM, all zero (the CPU writes it through $C000-$FFFF)
    LDA #$C0
    STA PTR+1
    LDA #0
    STA PTR
    TAY
clm:
    STA (PTR),Y
    INY
    BNE clm
    INC PTR+1
    BNE clm
; the characters: 16 pages of NCHB bytes to MARIA's $4000-$4F00
    LDA #<CHRSRC
    STA PTR2
    LDA #>CHRSRC
    STA PTR2+1
    LDA #$C0
    STA PTR+1
cpc:
    LDY #0
cpc1:
    LDA (PTR2),Y
    STA (PTR),Y
    INY
    CPY #NCHB
    BNE cpc1
    LDA PTR2
    CLC
    ADC #NCHB
    STA PTR2
    LDA PTR2+1
    ADC #0
    STA PTR2+1
    INC PTR+1
    LDA PTR+1
    CMP #$D0
    BNE cpc
; the map: six pages to MARIA's $6000
    LDA #<MAPSRC
    STA PTR2
    LDA #>MAPSRC
    STA PTR2+1
    LDA #$E0
    STA PTR+1
    LDY #0
    LDX #6
cpm:
    LDA (PTR2),Y
    STA (PTR),Y
    INY
    BNE cpm
    INC PTR2+1
    INC PTR+1
    DEX
    BNE cpm
; the logic map: six pages to the CPU's RAM at $4000
    LDA #<LMSRC
    STA PTR2
    LDA #>LMSRC
    STA PTR2+1
    LDA #$40
    STA PTR+1
    LDA #0
    STA PTR
    LDY #0
    LDX #6
cpl:
    LDA (PTR2),Y
    STA (PTR),Y
    INY
    BNE cpl
    INC PTR2+1
    INC PTR+1
    DEX
    BNE cpl
; the build's tables into the CPU's bank RAM (from bank 0, as the maps)
    LDA #<TABSRC
    STA PTR2
    LDA #>TABSRC
    STA PTR2+1
    LDA #<TABRAM
    STA PTR
    LDA #>TABRAM
    STA PTR+1
    LDY #0
    LDX #TABPG
ctb:
    LDA (PTR2),Y
    STA (PTR),Y
    INY
    BNE ctb
    INC PTR2+1
    INC PTR+1
    DEX
    BNE ctb
; colours
    LDX #0
pal:
    LDA PALS,X
    STA $21,X
    LDA PALS+1,X
    STA $22,X
    LDA PALS+2,X
    STA $23,X
    INX
    INX
    INX
    INX
    CPX #32
    BNE pal
    LDA #BGCOL
    STA BACKGRND
; the start: the player at the entrance, falling (characterCreateEvent)
    LDA #<PX0
    STA PXL
    LDA #>PX0
    STA PXH
    LDA #<PY0
    STA PYL
    LDA #>PY0
    STA PYH
    LDA #ST_FALL
    STA PST
    STA PST1
    STA PST2
    LDA #4                    ; global.plife: 4 at the start; no hurt yet
    STA PLIFE
    LDA #0
    STA INVINC
    STA BLINK
    STA STUNNED
    STA DEAD
    STA STUNT
    STA FALLT
    STA BOUNCED
    STA BLTOG
    STA KRAW
    LDA #$FF                  ; (vgrav: no run yet)
    STA PSTRT
    LDA #$80
    STA PVGH
    LDA #1
    STA PFACE
    LDA #16
    STA XVLIM
    LDA #10
    STA JTIME
    LDA #8
    STA TBOFF
    LDA #1                    ; gravityIntensity = grav = 1
    STA GINH
    STA TIMEL                 ; oGame.time starts at 1 (oGame's create event)
    STA GRAVF                 ; grav = 1 (src/player.asm)
    LDA #$FF                  ; the push blocks (src/blocks.asm)
    STA BSKIP
    JSR blk_init
    LDA #AREA_BANK            ; the area's bank, in all through play (bank 0's copies
    STA CURBANK               ;   are done)
    STA BANKSEL
    JSR en_init               ; the enemies (src/enemies.asm)
    JSR camera_snap
    LDA #$FF
    STA MNLO
    STA MNHI
    LDA #$40
    STA DLIV
    STA DLIS
    LDA #$FF
    STA BFI
    STA BFI+1
    LDA #0
    STA BUILD
    JSR derive
    JSR frame_build
on1:
    BIT MSTAT
    BMI on1
on2:
    BIT MSTAT
    BPL on2
    JSR flip
    LDA FRAMEC
    STA FLIPC
    LDA #CTRLON               ; DMA on, two-byte characters, 160A ($60, DMA off: --nodma)
    STA CTRL

; ==========================================================================
; The frame: input, the other set built, the HUD; then idle until the next
; vertical blank, counting, and show the set just built.
; ==========================================================================
main:
    LDA #1                    ; (phases for the harness: 1 blocks, 8 player, 30 enemies,
    STA MARK                  ;   9 camera)
    LDA #38                    ;@PROF
    STA MARK                  ;@PROF
    JSR AREA_ALARMS           ; the alarm phase comes before every step
    LDA #1                    ;@PROF
    STA MARK                  ;@PROF
    JSR blk_gravity           ; gameStepEvent first: the push blocks fall
    LDA #8
    STA MARK
    JSR pl_step
    LDA #30                   ; (phase 30: the enemies)
    STA MARK
    JSR en_step               ; the enemies, with the view the step began with
    LDA #47                    ;@PROF
    STA MARK                  ;@PROF
    JSR en_collide            ; the collision events: an enemy and the player
    LDA #37                    ;@PROF
    STA MARK                  ;@PROF
    JSR AREA_ANIM             ; the animations (a spider's flip)
    LDA PFACE                 ; the draw: the player's image_xscale from its facing (its
    STA FDRAW                 ;   box mirrored for the next step's tests)
    STA PDONE
    LDA #9
    STA MARK
    JSR camera
    JSR pl_frame
    JSR derive
    LDA #2
    STA MARK
    JSR frame_build
    LDA #7
    STA MARK
    LDA FRAMES                ; the HUD every 4th step
    AND #3
    BNE fd_nohud
    JSR hud
fd_nohud:
frame_done:
    LDA #0
    STA DONEF
    STA IDLO
    STA IDHI
    LDA #CTRLON               ; DMA off (--nodma, for profiling): no DLIs count the
    CMP #$60                  ;   frames, so wait out one vertical blank by MSTAT and
    BNE idl1                  ;   go on to the next (the step began at the last)
idn1:
    BIT MSTAT
    BMI idn1
idn2:
    BIT MSTAT
    BPL idn2
idn3:
    BIT MSTAT
    BMI idn3
    JMP idl2
idl1:                         ; two frames since the last flip (the HUD's DLIs)
    INC IDLO
    BNE idl1b
    INC IDHI
idl1b:
    LDA FRAMEC
    SEC
    SBC FLIPC
    CMP #2
    BCC idl1
idl2:
    INC IDLO
    BNE idl2b
    INC IDHI
idl2b:
    BIT MSTAT
    BPL idl2
    JSR flip
    LDA FRAMEC
    STA FLIPC
    LDA IDLO
    STA SHLO
    LDA IDHI
    STA SHHI
    INC FRAMES
    INC MNCNT
    BPL mn_keep
    LDA #0
    STA MNCNT
    LDA #$FF
    STA MNLO
    STA MNHI
mn_keep:
    LDA SHHI
    CMP MNHI
    BCC mn_new
    BNE flipped
    LDA SHLO
    CMP MNLO
    BCS flipped
mn_new:
    LDA SHLO
    STA MNLO
    LDA SHHI
    STA MNHI
flipped:
    JMP main

; show the set just built (at a vertical blank's start)
flip:
    LDA #$40
    STA DLIV
    LDA BUILD
    BNE flipb
    LDA #>DLLA
    STA DPPH
    LDA #<DLLA
    STA DPPL
    LDA DLISA
    STA DLIS
    LDA #1
    STA BUILD
    RTS
flipb:
    LDA #>DLLB
    STA DPPH
    LDA #<DLLB
    STA DPPL
    LDA DLISB
    STA DLIS
    LDA #0
    STA BUILD
    RTS

; ==========================================================================
; The stick moves the camera: 2 a frame, 6 with the button
; ==========================================================================
input:
    LDA SWCHA
    STA T0
    LDA #2
    STA SPD
    LDA INPT4
    BMI in_nob
    LDA #6
    STA SPD
in_nob:
    LDA T0
    AND #$80
    BNE in_nor
    LDA CX
    CLC
    ADC SPD
    CMP #177
    BCC in_r1
    LDA #176
in_r1:
    STA CX
in_nor:
    LDA T0
    AND #$40
    BNE in_nol
    LDA CX
    SEC
    SBC SPD
    BCS in_l1
    LDA #0
in_l1:
    STA CX
in_nol:
    LDA T0
    AND #$20
    BNE in_nod
    LDA CYL
    CLC
    ADC SPD
    STA CYL
    LDA CYH
    ADC #0
    STA CYH
    BEQ in_nod
    LDA CYL
    CMP #$71
    BCC in_nod
    LDA #$70
    STA CYL
in_nod:
    LDA T0
    AND #$10
    BNE in_nou
    LDA CYL
    SEC
    SBC SPD
    STA CYL
    LDA CYH
    SBC #0
    STA CYH
    BCS in_nou
    LDA #0
    STA CYL
    STA CYH
in_nou:
    RTS

derive:
    LDA CX
    AND #7
    STA FX
    LDA CX
    LSR A
    LSR A
    LSR A
    STA COL
    CLC
    ADC #1
    STA COL1
    CLC
    ADC #20
    CMP #42                   ; the map's width: past it there are no runs
    BCC dv_c
    LDA #42
dv_c:
    STA COLE
    LDA CYL
    AND #$0F
    STA FINE
    LDA CYL
    AND #$F0
    STA CYTL
    LDA CYH
    STA CYTH
    LDA CYL
    LSR A
    LSR A
    LSR A
    LSR A
    STA R
    LDA CYH
    ASL A
    ASL A
    ASL A
    ASL A
    ORA R
    STA R
    LDA #10
    LDX FINE
    BEQ dv1
    LDA #11
dv1:
    STA KMAX
    CLC
    ADC #2
    STA ZLIM
    LDA #16
    SEC
    SBC FINE
    STA ADJ12
    RTS

; ==========================================================================
; Build set BUILD: the HUD's header, the background runs, the sprites, the
; lists' ends, and the DLL
; ==========================================================================
frame_build:
    LDA BUILD
    BEQ fb_a
    LDA #9
fb_a:
    STA LBH
    LDX #12                   ; each zone's list page in this set, once a frame
fb_zp:
    LDA ZHI,X
    CLC
    ADC LBH
    STA ZPH,X
    LDA #0
    STA ZFILL,X
    DEX
    BPL fb_zp
    LDA #0
    STA DROPS
    STA NHDR
    STA NRUN
    LDX #0
    JSR zptr
    LDY #0
    LDA #<HUDMAP
    STA (PTR),Y
    INY
    LDA #$60
    STA (PTR),Y
    INY
    LDA #>HUDMAP
    STA (PTR),Y
    INY
    LDA #$2C                  ; palette 1, 20 characters
    STA (PTR),Y
    INY
    LDA #0
    STA (PTR),Y
    LDA #5
    STA ZFILL
    LDA #3
    STA MARK
; the background runs: kept from this set's last build while the camera stays in the
; same column and row (and zone count); then only their x moves, by the change in FX
    LDA BUILD
    ASL A
    ASL A
    ASL A
    ASL A
    STA IBASE
    LDX BUILD
    LDA R
    CMP BRR,X
    BNE fb_rows
    LDA KMAX
    CMP BK,X
    BNE fb_rows
fb_cols:
    LDX BUILD
    LDA BNR,X
    STA NRUN
    LDA COL                   ; the columns moved since this set's runs were made
    SEC
    SBC BC,X
    BEQ fb_same
    CMP #3
    BCC fb_right              ; 1 or 2 to the right
    CMP #$FE
    BCS fb_left               ; 1 or 2 to the left
    JMP fb_full
fb_same:
    JSR bg_patch
    JMP fb_spr
fb_right:
    STA STEPS
    LDA #0
    STA SDIR
    BEQ fb_step
fb_left:
    EOR #$FF
    CLC
    ADC #1
    STA STEPS
    LDA #1
    STA SDIR
fb_step:
    LDA BC,X
    STA BCOLD
    JSR bg_step
    LDX BUILD
    LDA COL
    STA BC,X
    LDA FX
    STA BFX,X
    LDA NRUN
    STA BNR,X
    JMP fb_spr
; a row step: within 2 rows and 2 columns of this set's last build, the zones take
; the runs this set already has for their rows, and new rows are built (at the set's
; old column); then the column logic above brings them to COL
fb_rows:
    LDA BK,X                  ; never built: all of it
    BEQ fb_full
    LDA R
    SEC
    SBC BRR,X
    CLC
    ADC #2
    CMP #5
    BCS fb_full
    LDA COL
    SEC
    SBC BC,X
    CLC
    ADC #2
    CMP #5
    BCS fb_full
    JSR bg_rowshift
    LDX BUILD
    LDA R
    STA BRR,X
    LDA KMAX
    STA BK,X
    LDA NRUN
    STA BNR,X
    JMP fb_cols
fb_full:
    JSR build_bg
    LDX BUILD
    LDA COL
    STA BC,X
    LDA R
    STA BRR,X
    LDA KMAX
    STA BK,X
    LDA FX
    STA BFX,X
    LDA NRUN
    STA BNR,X
    LDX #12
    LDA BUILD
    BNE fb_recb
fb_reca:
    LDA ZFILL,X
    STA ZRUNA,X
    DEX
    BNE fb_reca
    BEQ fb_spr
fb_recb:
    LDA ZFILL,X
    STA ZRUNB,X
    DEX
    BNE fb_recb
fb_spr:
    LDA #VERIFY               ; the verify build: every zone rebuilt and compared
    BEQ fb_nover
    JSR bg_verify
fb_nover:
    LDA #4
    STA MARK
    JSR build_spr
    LDA #5
    STA MARK
    JSR terminate
    LDA #6
    STA MARK
    LDX BUILD                 ; the DLL depends on FINE alone: kept while it stays
    LDA FINE
    CMP BFI,X
    BEQ fb_dll
    STA BFI,X
    JSR build_dll
fb_dll:
    RTS

; the kept runs: each zone's fill from ZRUNA/B, every header's x (its fifth byte) moved
bg_patch:
    LDX BUILD
    LDA BFX,X
    SEC
    SBC FX
    STA T0
    LDA FX
    STA BFX,X
    LDA #1
    STA Z
bp_z:
    LDX Z
    LDA BUILD
    BNE bp_b
    LDA ZRUNA,X
    JMP bp_f
bp_b:
    LDA ZRUNB,X
bp_f:
    STA ZFILL,X
    STA E
    LDA T0
    BEQ bp_next
    JSR zptr
    LDY #4
bp_h:
    CPY E
    BCS bp_next
    LDA (PTR),Y
    CLC
    ADC T0
    STA (PTR),Y
    TYA
    CLC
    ADC #5
    TAY
    JMP bp_h
bp_next:
    INC Z
    LDA Z
    SEC
    SBC #1
    CMP KMAX
    BCC bp_z
    BEQ bp_z
    RTS

; ---- the kept runs stepped a column or two: every zone of the set, in one pass ----
; A zone's run headers stay in order, left to right, its first (FRT) and last (LRT)
; known as runs of its row. Stepping right, column CC leaves at the left (the first
; header one narrower, or gone if one wide) and CC+21 joins at the right (the last one
; wider, or a new run's header appended). Stepping left, the mirror. Then every
; header's x from its map address, and the zone's fill.
bg_step:
    LDA #1
    STA Z
bs_z:
    LDX Z
    LDA ZLO,X
    STA PTR
    LDA ZPH,X
    STA PTR+1
    LDA R
    CLC
    ADC Z
    SEC
    SBC #1
    STA ROWZ
    TAX
    LDA RUNLO,X
    STA PTR2
    LDA RUNHI,X
    STA PTR2+1
    LDA Z
    CLC
    ADC IBASE
    TAX
    LDA FRT,X
    STA FRN
    LDA LRT,X
    STA LRN
    LDA ZRUNA,X
    STA N5
    LDA BCOLD
    STA CC
    LDA STEPS
    STA K
bs_one:
    LDA SDIR
    BNE bs_l
    JSR edge_r
    INC CC
    JMP bs_st
bs_l:
    JSR edge_l
    DEC CC
bs_st:
    DEC K
    BNE bs_one
; the x of every header: (start - COL) * 8 - FX, start = address - the row's
    LDX ROWZ
    LDA ROWLO,X
    CLC
    ADC COL
    STA T0
    LDY #0
bs_h:
    CPY N5
    BCS bs_hd
    LDA (PTR),Y
    SEC
    SBC T0
    ASL A
    ASL A
    ASL A
    SEC
    SBC FX
    INY
    INY
    INY
    INY
    STA (PTR),Y
    INY
    JMP bs_h
bs_hd:
    LDX Z
    LDA N5
    STA ZFILL,X
    TXA
    CLC
    ADC IBASE
    TAX
    LDA FRN
    STA FRT,X
    LDA LRN
    STA LRT,X
    LDA N5
    STA ZRUNA,X
    INC Z
    LDA Z
    SEC
    SBC #1
    CMP KMAX
    BEQ bs_more
    BCS bs_end
bs_more:
    JMP bs_z
bs_end:
    RTS

ptr3:                         ; PTR3 = PTR + 5, for moving headers
    LDA PTR
    CLC
    ADC #5
    STA PTR3
    LDA PTR+1
    ADC #0
    STA PTR3+1
    RTS

; one step right for the loaded zone: column CC leaves, CC+21 joins
edge_r:
    LDY FRN
    INY
    INY
    LDA (PTR2),Y              ; the first run's end
    SEC
    SBC #1
    CMP CC
    BNE er_clip
    JSR ptr3                  ; one column wide: gone, the rest down a header
    LDA N5
    SEC
    SBC #5
    STA N5
    LDY #0
er_dn:
    LDA (PTR3),Y
    STA (PTR),Y
    INY
    CPY N5
    BNE er_dn
    DEC NRUN
    LDA FRN
    CLC
    ADC #2
    STA FRN
    JMP er_right
er_clip:
    LDY #0                    ; one narrower: its map address on a byte, width - 1
    LDA (PTR),Y
    CLC
    ADC #1
    STA (PTR),Y
    LDY #2
    LDA (PTR),Y
    ADC #0
    STA (PTR),Y
    INY
    LDA (PTR),Y
    CLC
    ADC #1
    STA (PTR),Y
er_right:
    LDA CC
    CLC
    ADC #21
    CMP #42
    BCS er_done
    STA E
    LDY LRN
    INY
    INY
    LDA (PTR2),Y              ; the last run's end
    CMP E
    BNE er_widen
    STY LRN                   ; a new run starts there: its header appended
    INY
    LDA (PTR2),Y
    ORA #$1F
    STA PAL
    LDX ROWZ
    LDY N5
    LDA ROWLO,X
    CLC
    ADC E
    STA (PTR),Y
    INY
    LDA #$60
    STA (PTR),Y
    INY
    LDA ROWHI,X
    ADC #0
    STA (PTR),Y
    INY
    LDA PAL
    STA (PTR),Y
    INY
    INY
    STY N5
    INC NRUN
    RTS
er_widen:
    LDA N5                    ; the last header one wider
    SEC
    SBC #2
    TAY
    LDA (PTR),Y
    SEC
    SBC #1
    STA (PTR),Y
er_done:
    RTS

; one step left for the loaded zone: column CC-1 joins, CC+20 leaves
edge_l:
    LDY FRN
    LDA (PTR2),Y              ; the first run's start
    CMP CC
    BNE el_widen
    JSR ptr3                  ; it starts at CC: the run before it, a new first
    LDY N5                    ;   header; the rest up a header
el_up:
    DEY
    LDA (PTR),Y
    STA (PTR3),Y
    CPY #0
    BNE el_up
    LDA FRN
    SEC
    SBC #2
    STA FRN
    TAY
    INY
    LDA (PTR2),Y
    ORA #$1F
    STA PAL
    LDX ROWZ                  ; its map address: the row's + CC - 1, 16 bits
    LDA ROWLO,X
    CLC
    ADC CC
    STA T0
    LDA ROWHI,X
    ADC #0
    STA TMP
    LDA T0
    SEC
    SBC #1
    LDY #0
    STA (PTR),Y
    LDA TMP
    SBC #0
    STA TMP
    INY
    LDA #$60
    STA (PTR),Y
    INY
    LDA TMP
    STA (PTR),Y
    INY
    LDA PAL
    STA (PTR),Y
    LDA N5
    CLC
    ADC #5
    STA N5
    INC NRUN
    JMP el_right
el_widen:
    LDY #0                    ; one wider to the left: address back a byte, width + 1
    LDA (PTR),Y
    SEC
    SBC #1
    STA (PTR),Y
    LDY #2
    LDA (PTR),Y
    SBC #0
    STA (PTR),Y
    INY
    LDA (PTR),Y
    SEC
    SBC #1
    STA (PTR),Y
el_right:
    LDA CC
    CLC
    ADC #20
    CMP #42
    BCS el_done
    STA E
    LDX ROWZ
    LDA N5                    ; the last header's start
    SEC
    SBC #5
    TAY
    LDA (PTR),Y
    SEC
    SBC ROWLO,X
    CMP E
    BNE el_narrow
    LDA N5                    ; it covered E alone: gone
    SEC
    SBC #5
    STA N5
    DEC NRUN
    LDA LRN
    SEC
    SBC #2
    STA LRN
    RTS
el_narrow:
    LDA N5
    SEC
    SBC #2
    TAY
    LDA (PTR),Y
    CLC
    ADC #1
    STA (PTR),Y
el_done:
    RTS

; ---- the verify build: each zone's incremental runs kept, the zone built from
; scratch (the reference), the two compared; the scratch build stays ----
bg_verify:
    LDA NRUN
    STA VNRUN
    LDA #1
    STA Z
bv_z:
    LDX Z
    JSR zptr
    LDA Z
    CLC
    ADC IBASE
    TAX
    LDA ZRUNA,X
    STA N5
    LDY #0
bv_c:
    CPY N5
    BCS bv_b
    LDA (PTR),Y
    STA VSCR,Y
    INY
    JMP bv_c
bv_b:
    LDX Z
    DEX
    STX K
    JSR bg_build1
    LDX Z
    JSR zptr
    LDA Z
    CLC
    ADC IBASE
    TAX
    LDA ZRUNA,X               ; a different length counts as one
    CMP N5
    BEQ bv_same
    JSR bv_bad
bv_same:
    LDY #0
bv_k:
    CPY N5
    BCS bv_next
    LDA (PTR),Y
    CMP VSCR,Y
    BEQ bv_ok
    JSR bv_bad
bv_ok:
    INY
    JMP bv_k
bv_next:
    INC Z
    LDA Z
    SEC
    SBC #1
    CMP KMAX
    BCC bv_z
    BEQ bv_z
    LDA VNRUN
    STA NRUN
    RTS
bv_bad:
    INC BADL
    BNE bv_r
    INC BADH
bv_r:
    RTS

; ---- the row step: each zone (1..KMAX+1) takes zone Z+RSD's runs if this set had
; that row (zones 1..RSBK+1), else its row is built at the set's old column. Going
; down the zones read from below (ascending), going up from above (descending). ----
bg_rowshift:
    LDA COL                   ; the set's old column while rows are made
    STA RSCOL
    LDA COL1
    STA RSCOL1
    LDA COLE
    STA RSCOLE
    LDA FX
    STA RSFX
    LDX BUILD
    LDA BC,X
    STA COL
    CLC
    ADC #1
    STA COL1
    CLC
    ADC #20
    CMP #42
    BCC rs_ce
    LDA #42
rs_ce:
    STA COLE
    LDA BFX,X
    STA FX
    LDA BK,X
    STA RSBK
    LDA R
    SEC
    SBC BRR,X
    STA RSD
    BMI rs_up
    LDA #1
    STA Z
rs_dl:
    JSR rs_zone
    INC Z
    LDA Z
    SEC
    SBC #1
    CMP KMAX
    BCC rs_dl
    BEQ rs_dl
    JMP rs_end
rs_up:
    LDA KMAX
    CLC
    ADC #1
    STA Z
rs_ul:
    JSR rs_zone
    DEC Z
    BNE rs_ul
rs_end:
    LDA RSCOL
    STA COL
    LDA RSCOL1
    STA COL1
    LDA RSCOLE
    STA COLE
    LDA RSFX
    STA FX
    LDA #0                    ; the runs, counted again
    STA NRUN
    LDA #1
    STA Z
rs_n:
    LDA Z
    CLC
    ADC IBASE
    TAX
    LDA ZRUNA,X
    LDY #0
rs_n5:
    CMP #5
    BCC rs_nz
    SBC #5
    INY
    JMP rs_n5
rs_nz:
    TYA
    CLC
    ADC NRUN
    STA NRUN
    INC Z
    LDA Z
    SEC
    SBC #1
    CMP KMAX
    BCC rs_n
    BEQ rs_n
    RTS

rs_zone:
    LDA Z
    CLC
    ADC RSD
    STA RSS
    BEQ rs_build              ; above the old zones
    BMI rs_build
    SEC
    SBC #1
    CMP RSBK
    BEQ rs_have
    BCS rs_build              ; below the old zones
rs_have:
    LDA RSD                   ; the same row in the same zone: nothing to do
    BNE rs_copy
    RTS
rs_copy:
    LDX RSS                   ; from zone RSS's list to zone Z's
    LDA ZLO,X
    STA PTR2
    LDA ZPH,X
    STA PTR2+1
    LDX Z
    JSR zptr
    LDA RSS
    CLC
    ADC IBASE
    TAX
    LDA ZRUNA,X
    STA N5
    LDA FRT,X
    STA FRN
    LDA LRT,X
    STA LRN
    LDY #0
rs_c:
    CPY N5
    BCS rs_cd
    LDA (PTR2),Y
    STA (PTR),Y
    INY
    JMP rs_c
rs_cd:
    LDA Z
    CLC
    ADC IBASE
    TAX
    LDA N5
    STA ZRUNA,X
    LDA FRN
    STA FRT,X
    LDA LRN
    STA LRT,X
    RTS
rs_build:
    LDX Z
    DEX
    STX K
    JMP bg_build1

zptr:                         ; X = zone -> PTR, the set's list for it
    LDA ZLO,X
    STA PTR
    LDA ZPH,X
    STA PTR+1
    RTS

; ---- the background: for k = 0..KMAX, row R+k's runs in columns COL..COL+20 ----
bg_build1:                    ; zone K+1 alone (row R+K)
    LDA #1
    STA ONEZ
    JMP bg_zone
build_bg:
    LDA #0
    STA ONEZ
    STA K
bg_zone:
    LDX K
    INX
    STX Z
    JSR zptr
    LDA R
    CLC
    ADC K
    TAX
    LDA RUNLO,X
    STA PTR2
    LDA RUNHI,X
    STA PTR2+1
    LDA ROWLO,X
    STA MAPL
    LDA ROWHI,X
    STA MAPH
    LDA #0
    STA YOUT
    LDY #2
bg_find:                      ; the first run whose next start is past COL
    LDA (PTR2),Y
    CMP COL1
    BCS bg_got
    INY
    INY
    BNE bg_find
bg_got:
    DEY
    DEY
    STY FRN
bg_run:
    LDA (PTR2),Y              ; S = max(start, COL)
    CMP COL
    BCS bg_s
    LDA COL
bg_s:
    STA S
    INY
    LDA (PTR2),Y
    STA PAL
    INY
    LDA (PTR2),Y              ; E = min(next start, COL+21)
    CMP COLE
    BCC bg_e
    LDA COLE
bg_e:
    STA E
    STY RI
    LDY YOUT
    LDA MAPL
    CLC
    ADC S
    STA (PTR),Y
    INY
    LDA #$60                  ; indirect, 160A
    STA (PTR),Y
    INY
    LDA MAPH
    ADC #0
    STA (PTR),Y
    INY
    LDA S
    SEC
    SBC E
    AND #$1F
    ORA PAL
    STA (PTR),Y
    INY
    LDA S
    SEC
    SBC COL
    ASL A
    ASL A
    ASL A
    SEC
    SBC FX
    STA (PTR),Y
    INY
    STY YOUT
    INC NRUN
    LDY RI
    LDA YOUT
    CMP #100                  ; a full zone: no more runs (the sprites still need room)
    BCS bg_full
    LDA E
    CMP COLE
    BCC bg_run
bg_full:
    LDX Z
    LDA YOUT
    STA ZFILL,X
    TXA
    CLC
    ADC IBASE
    TAX
    LDA FRN
    STA FRT,X
    LDA RI
    SEC
    SBC #2
    STA LRT,X
    LDA YOUT
    STA ZRUNA,X
    LDA ONEZ
    BEQ bg_all
    RTS
bg_all:
    INC K
    LDA K
    CMP KMAX
    BEQ bg_more
    BCS bg_end
bg_more:
    JMP bg_zone
bg_end:
    RTS

; ---- the sprites: the player, then the level's objects ----
build_spr:
    LDA PXL                   ; the player: (x - 8) / 2, y - 8 (origin 8, 8)
    SEC
    SBC #8
    STA SXL
    LDA PXH
    SBC #0
    LSR A
    STA SXH
    LDA SXL
    ROR A
    STA SXL
    LDA PYL
    SEC
    SBC #8
    STA SYL
    LDA PYH
    SBC #0
    STA SYH
    LDX PFR
    LDA PFGLO,X
    STA SGLO
    LDA PFPW,X
    STA SPW
    LDA PFPG,X
    STA SPG
    JSR spr_emit
    JSR blk_draw              ; the push blocks
    JSR en_draw               ; the enemies
; the level's objects, sorted by y: only the slice that can be in view from this
; row (YSTART/YEND by R, stbuild.py), tested straight from the tables
    LDX R
    LDA YEND,X
    STA JEND
    LDA YSTART,X
    STA JX
bs_loop:
    LDX JX
    CPX JEND
    BCS bs_done
    LDA OXL,X                 ; x on screen: -32..159
    SEC
    SBC CX
    STA HPOS
    LDA OXH,X
    SBC #0
    BEQ bs_x0
    CMP #$FF
    BNE bs_next
    LDA HPOS
    CMP #$E0
    BCC bs_next
    BCS bs_xok
bs_x0:
    LDA HPOS
    CMP #160
    BCS bs_next
bs_xok:
    LDA OYL,X                 ; D = y - R*16 + 16: 1..255 can be in view
    SEC
    SBC CYTL
    STA T0
    LDA OYH,X
    SBC CYTH
    BMI bs_neg
    BNE bs_next
    LDA T0
    CMP #$F0
    BCS bs_next
    ADC #16
    STA T0
    JMP bs_in
bs_neg:
    CMP #$FF
    BNE bs_next
    LDA T0
    CLC
    ADC #16
    BCC bs_next               ; y - R*16 below -16: above the view
    STA T0
bs_in:
    LDA OGLO,X
    STA SGLO
    LDA OPW,X
    STA SPW
    LDA OPG,X
    STA SPG
    JSR se_place
bs_next:
    INC JX
    JMP bs_loop
bs_done:
    RTS

se_out:
    RTS

; one 16-line part at (SX, SY): a header in each zone it touches
spr_emit:
    LDA SXL
    SEC
    SBC CX
    STA HPOS
    LDA SXH
    SBC #0
    BEQ se_x0
    CMP #$FF
    BNE se_out
    LDA HPOS
    CMP #$E0
    BCC se_out
    BCS se_xok
se_x0:
    LDA HPOS
    CMP #160
    BCS se_out
se_xok:
    LDA SYL                   ; D = SY - R*16 + 16
    SEC
    SBC CYTL
    STA T0
    LDA SYH
    SBC CYTH
    STA TMP
    LDA T0
    CLC
    ADC #16
    STA T0
    LDA TMP
    ADC #0
    BNE se_out
; from D in T0, HPOS, SGLO/SPW/SPG: a header in zone D>>4 (pages from SPG + D&15) and,
; if the part straddles, one in the next zone (16 pages lower). Zone 0 is the HUD's;
; Z11 (zone 12) reads its pages 16 - FINE higher.
se_place:
    LDA T0
    LSR A
    LSR A
    LSR A
    LSR A
    CMP ZLIM
    BCC sp_in
    RTS
sp_in:
    TAX
    LDA T0
    AND #$0F
    STA FR
    CLC
    ADC SPG
    STA HI
    CPX #0
    BEQ sp_two
    CPX #12
    BNE sp_h1
    CLC
    ADC ADJ12
sp_h1:
    STA TMP
    LDA ZLO,X
    STA PTR
    LDA ZPH,X
    STA PTR+1
    LDY ZFILL,X
    CPY #106                  ; 112 a zone: room for 4 and the end's 2
    BCS sp_drop1
    LDA SGLO
    STA (PTR),Y
    INY
    LDA SPW
    STA (PTR),Y
    INY
    LDA TMP
    STA (PTR),Y
    INY
    LDA HPOS
    STA (PTR),Y
    INY
    STY ZFILL,X
    INC NHDR
    JMP sp_two
sp_drop1:
    INC DROPS
sp_two:
    LDA FR
    BEQ sp_out
    INX
    CPX ZLIM
    BCS sp_out
    LDA HI
    SEC
    SBC #16
    CPX #12
    BNE sp_h2
    CLC
    ADC ADJ12
sp_h2:
    STA TMP
    LDA ZLO,X
    STA PTR
    LDA ZPH,X
    STA PTR+1
    LDY ZFILL,X
    CPY #106
    BCS sp_drop2
    LDA SGLO
    STA (PTR),Y
    INY
    LDA SPW
    STA (PTR),Y
    INY
    LDA TMP
    STA (PTR),Y
    INY
    LDA HPOS
    STA (PTR),Y
    INY
    STY ZFILL,X
    INC NHDR
sp_out:
    RTS
sp_drop2:
    INC DROPS
    RTS

terminate:
    LDX #12
tm:
    LDA ZLO,X
    STA PTR
    LDA ZPH,X
    STA PTR+1
    LDY ZFILL,X
    LDA #0
    STA (PTR),Y
    INY
    STA (PTR),Y
    DEX
    BPL tm
    RTS

; ---- the DLL: 25 blank lines, the HUD, Z0 (16-FINE), Z1-Z10, Z11 (FINE), 26 blank ----
build_dll:
    LDA #<DLLA
    LDX BUILD
    BEQ bd1
    LDA #<DLLB
bd1:
    STA PTR
    LDA #>DLLA
    STA PTR+1
    LDY #0
    LDA #$0F
    JSR bd_blank
    LDA #$08
    JSR bd_blank
    LDA #$CF                  ; the HUD: DLI (CHARBASE $40), holey 16
    LDX #0
    JSR bd_zone
    LDA #$4F
    SEC
    SBC FINE
    LDX #1
    JSR bd_zone
    LDX #2
bd_mid:
    LDA #$4F
    JSR bd_zone
    INX
    CPX #12
    BNE bd_mid
    LDA FINE
    BEQ bd_nofine
    CLC
    ADC #$BF                  ; DLI, holey 16, FINE lines
    LDX #12
    JSR bd_zone
    LDA #$0F
    JSR bd_blank
    JMP bd_tail
bd_nofine:
    LDA #$0F                  ; no Z11: no DLI (the HUD's counts the frames)
    JSR bd_blank
bd_tail:
    LDA #$09
    JSR bd_blank
    LDA #$40
    LDX FINE
    BEQ bd_cb
    LDA #$50
    SEC
    SBC FINE
bd_cb:
    LDX BUILD
    BNE bd_cbb
    STA DLISA
    RTS
bd_cbb:
    STA DLISB
    RTS

bd_blank:
    STA (PTR),Y
    INY
    LDA #>BLANK
    STA (PTR),Y
    INY
    LDA #<BLANK
    STA (PTR),Y
    INY
    RTS

bd_zone:
    STA (PTR),Y
    INY
    LDA ZHI,X
    CLC
    ADC LBH
    STA (PTR),Y
    INY
    LDA ZLO,X
    STA (PTR),Y
    INY
    RTS

; ---- the HUD: spare, lowest, headers, runs, drops ----
hud:
    LDA SHHI
    LDX #0
    JSR hex2
    LDA SHLO
    LDX #2
    JSR hex2
    LDA MNHI
    LDX #5
    JSR hex2
    LDA MNLO
    LDX #7
    JSR hex2
    LDA NHDR
    LDX #10
    JSR hex2
    LDA NRUN
    LDX #13
    JSR hex2
    LDA DROPS
    LDX #16
    JSR hex2
    RTS

hex2:
    PHA
    LSR A
    LSR A
    LSR A
    LSR A
    ASL A
    CLC
    ADC #DIGBASE
    STA HUDMAP,X
    PLA
    AND #$0F
    ASL A
    CLC
    ADC #DIGBASE
    STA HUDMAP+1,X
    RTS

; ==========================================================================
; The DLIs: CHARBASE first. The HUD's sets $40 and arms the bottom one with
; DLIS; the bottom one (Z11, or the blank below it) sets DLIS and re-arms $40.
; ==========================================================================
nmi:
    PHA
    LDA DLIV
    STA CHBASE
    CMP #$40
    BNE nmi_bot
    LDA DLIS
    STA DLIV
    INC FRAMEC                ; once a frame: the HUD's DLI (the bottom one is there
    PLA                       ;   only with a short last zone)
    RTI
nmi_bot:
    LDA #$40
    STA DLIV
    PLA
    RTI
irq:
    RTI

; the view at the player at once (reset): then camera keeps it within its borders
camera_snap:
    LDA PXL
    SEC
    SBC #160
    STA VXL
    LDA PXH
    SBC #0
    STA VXH
    LDA PYL
    SEC
    SBC #88
    STA CYL
    LDA PYH
    SBC #0
    STA CYH
    JMP camera

;@INCLUDE player.asm
;@INCLUDE blocks.asm
;@INCLUDE enemies.asm

ZLO:
    .byte $00,$70,$E0,$50,$C0,$30,$A0,$10,$80,$F0,$60,$D0,$40
ZHI:
    .byte $19,$19,$19,$1A,$1A,$1B,$1B,$1C,$1C,$1C,$1D,$1D,$1E

;@TABLES

code_end:
    .res $FF80-code_end,$FF
    .res 120,$FF              ; $FF80-$FFF7: the signature (stbuild.py signs a copy)
    .byte $FF,$C7             ; $FFF8; $FFF9: hash from $C000, with the rainbow
    .word nmi,reset,irq
