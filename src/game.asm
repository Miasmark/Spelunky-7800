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
INPT0      = $08              ; two-button mode: button 2 (bit 7 set while held)
INPT1      = $09              ;   button 1
SWCHB      = $0282
CTLSWB     = $0283
SWCHA      = $0280
; ---- the cart ----
BANKSEL    = $8000

; ---- console RAM ----
DLLA       = $1800        ; two DLLs, 17 entries at most
DLLB       = $1840
; the dark levels (W2: src/dark.asm, bank 6). $4594-$45FF, past the logic map, and
; $5FE8-$5FF7, past the RAM tables, are written only by a level's load
DKN        = $4594            ; per zone row (12): its lit spans, 0-3
DKLO       = $45A0            ;   their first and last columns from COL (12 each, three
DKHI       = $45C4            ;   spans)
DKLMAX     = 10
DKLC       = $45E8            ; the lamps' cells
DKLR       = $45F2
DKCP       = $45FC            ; the flare crate's thing (GOFF; high byte 0: none)
DKLN       = $5FE8            ; the lamps' count
DKLV       = $5FE9            ; 1: a dark level
DKSET      = $5FEA            ; each set: drawn dark (1-5, its dimming), or 0
NDK        = $5FEC            ; the set shown: the same (the DLIs', the flip's)
DKCUR      = $5FED            ; the palettes' now
DKP5       = $5FEE            ; palettes 5 and 6 dimmed, 7's second colour: the DLI's under
DKP6       = $5FF1            ;   the HUD (whose own are full)
DKP72      = $5FF4
DKSA       = $1EB0            ; per set and zone (X = Z + IBASE), its spans packed: FRT's and LRT's
DKSB       = $1ED0            ;   room (the lit builder's; it starts from nothing after the dark)
DKSC       = $2180            ;   (the stack comes down to $21D4)
DKSN       = $4900            ; the still lights' spans (DKN, DKLO, DKHI: 84), kept in the
                              ;   builder's row space, which only cell_fix uses in play
DKTG       = $4954            ;   the arrow traps (12): 0 still there; their count
DKTN       = $4960
DKSC0      = $4961            ;   the column and row they were made for
DKSR0      = $4962
DKSD       = $5FF6            ; se_place: a dark set being built (KMAX + 2), or 0
DKSTN      = $5FF7            ; the dimming's step now
DKPX       = $45FE            ; the player's place at the last light (low bytes)
DKPY       = $45FF
DKMV       = $218D            ; ... something moving gave light then
DKVER      = $218E            ; the spans' number, and each set's rows'
DKVB       = $218F            ; (2)
DKLC0      = $219D            ;   the column and row they were made for
DKLR0      = $219E
DKFH       = $219F            ;   the resting flares' places then, hashed
DKSV       = $5FF5            ;   ... the crate's state; $FF: to make again (cell_fix)
BLANK      = $1880        ; an empty list
HUDMAP     = $1890        ; the HUD's 20 characters
MSGB1      = $18A8        ; a message's lines: their glyph codes (40 each; src/mines2.asm)
MSGB2      = $18D4
MSGL1      = $1948        ; ... their lists (12 each: zone 0's room in set A, past the
MSGL2      = $1954        ;   HUD's headers and terminator: 65 + 2)
MSGT       = $1F9B        ; global.messageTimer: shown while > 0, down after each build
MSGC       = $1F9C        ; (msg_show: a line's count)
DLMA       = $1F9D        ; each set built with a message (the flip: NMSG)
DLMB       = $1F9E
NMSG       = $1F9F        ; the set shown has one (the HUD's DLI: 320A text)
FEELT      = $1FFA        ; the level's feelings: oPlayer1's alarm 0, alarm 1 (src/mines2.asm)
FEELT1     = $1FFB
MSGS       = $1FFC        ; a message drawn this step (MSGT before its step's countdown)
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
CYML       = $47DA        ; (R - 1) * 16: a sprite's D = y - that (spr_emit, blk_draw)
CYMH       = $47DB
EXPF       = $47DC        ; an explosion may have a slot (0: none has)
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

GLV        = $4E00            ; the level (1 on; the generator takes 1-4)
NDARK      = $4E01            ; noDarkLevel for the next level
LSTEPL     = $4E02            ; the level's living steps, mod 2000 (its time)
LSTEPH     = $4E03
DTIME      = $4E04            ; steps since death (to 50)
PEXIT      = $4E05            ; steps of the exit's animation left (0: not leaving)
SHV        = $4E20            ; sh_go's jump (2)
BCB        = $4E49            ; bank_copy's bank
A2V        = $4FB9            ; the banked calls' jump (2; the high byte $80: sh_boot sets it)
A2W        = $4E72            ; dk_call's (2; the high byte $9D)
AREA2_BANK = 4                ; the area's second code bank (src/mines2.asm)
SHELL      = 2                ; the shell's bank (src/shell.asm): its entries
SH_BOOT    = $00
SH_TITLE   = $03
SH_CLEAR   = $06
SH_COPY    = $09
SH_START   = $0C
SH_TRSTEP  = $0F               ; (play time, through th_call: src/things.asm)
SH_TRBODY  = $12               ;   a moving treasure's step (slot EK)
SH_TRMAKE  = $15               ;   a treasure made (TRM*)
SH_IMKEYS  = $18               ;   the items' presses (src/items.asm)
SH_IMUSE   = $1B               ;   picked up, thrown, put down
SH_IMHOLD  = $1E               ;   a held item's place (slot EK)
SH_IMCVP   = $21               ;   the thing at (PTR2) made a slot (X)
SH_IMLOCK  = $24               ;   the held key meets a locked chest (the collision phase)
SH_ENHELD  = $27               ;   a held enemy's place (slot EK)
SH_IMEXIT  = $2A               ;   the exit: the held item carried (or dropped)
SH_IMCARRY = $2D               ;   a level's start: the carried item made, held
SH_SNDFILL = $30               ;   sound: the rings filled to seven frames (src/sound.asm)
SH_SNDSTART = $33              ;   sound: a level's start, the song from the top
SH_IMGONE  = $36               ;   an item's slot gone (slot X; the damsel's bank)
SH_ICONS   = $4B               ; the level-complete room's icons unpacked (bank 0's tn_run)
SH_IMHURT  = $4E               ;   the player hurt with a thing held: it flies off (line 1987)
SH_SPARK   = $48               ;   a level's start: the goods' sparkle (bank 3's kz_art)
SH_IMFREE  = $39               ;   the shop's bags free (a shopkeeper angered; bank 3)
SH_SNDFRAME = $42              ;   sound: a frame played, no DLI (the title, the transition)
SH_MUSTOP  = $45               ;   sound: the music off
TNDS       = $2175             ; the transition room's next DLI (0-4)
SH_PRIZE   = $3F               ;   the dice house's prize won (a seven; bank 3's dc_result)
SH_IMMAKE  = $3C               ;   an item of kind IMQK at IMQXL..IMQYH (its slot: X, carry
                              ;   set if none free; bank 3's shotgun)
SNBUF      = $2000            ; sound: the ring, eight frames of POKEY's AUDF1, AUDC1 ..
SNWR       = $213B            ;   AUDC4 (src/sound.asm fills it, the HUD's DLI plays it;
SNRD       = $213C            ;   $2000-$203F is real RAM a load's clear skips; the
SNCNT      = $213D            ;   player's state $2100-$2131, its shadow $2132-$2139)
SFXRQ      = $27E0            ; each effect voice's request this step (the highest id; 3)
SFXID      = $27E3            ; ... the effect playing (0: none)
TBUF       = $27B0            ; the TIA's ring: eight frames of AUDC0, AUDC1, AUDF0, AUDF1,
TSH        = $27F0            ;   AUDV0, AUDV1 (after list set B's last zone; a load clears
NMIT       = $27FB            ;   it); its shadow; the NMI's own byte
SFXSX      = $27FA            ; (sfx_req's X)
TIAAUD     = $15              ; the TIA's AUDC0 .. AUDV1 ($15-$1A)
AUDF1      = $0800            ; POKEY
AUDCTL     = $0808
CARRY      = $213A            ; global.pickupItem: 0 none, else the item's kind + 1 (RAM a
                              ;   load's clear skips: $2100-$213F isn't a mirror)
DMSAVED    = $213E            ; damsels through the exit this level (xdamsels): a life
                              ;   at the next level's start (oDamselKiss); RAM a load's
                              ;   clear skips
DAMSEL_BANK = 3               ; the damsel's code (src/damsel.asm, from $A400)
SKCRIME    = $213F            ; global.murderer (bit 7), global.thiefLevel (bits 0-6):
                              ;   kept from level to level (src/shopkeeper.asm)
SHTOG      = $5FFF            ; global.shakeToggle (a game's start: 0; kept from level to
                              ;   level: above the RAM tables, which end below $5FF8)
; the play-time bytes in GEXT ($7F50-$7F8F: the generator's extras, free once the level
; is built; set at a level's start by xm_build, bank 4): the explosion's near list
; (XNLL/XNLH/XNLI $7F50-$7F7F: tools/stbuild.py), then these
SKANG      = $7F80            ; the shopkeeper angered this level (every item's cost 0)
FLAL       = $7E48            ; the flare crate's alarm[0] (0: no crate; W1, bank 1's
FLACT      = $7E49            ;   en_alarms), active (the last step's lv_step: fl_act),
FLXL       = $7E4A            ;   its box's left and top (x - 7, y - 6: sFlareCrate's
FLXH       = $7E4B            ;   bounding box, 14 by 14 from there); set by fl_init
FLYL       = $7E4C            ;   (bank 4, a level's start). In the generator's GU0-GP1
                              ;   (src/gen.asm's rng_step and rnd_n work bytes: free in play)
FLYH       = $7E4D
FLT0       = $7E4E            ; (fl_init's)
PX0L       = $7ED9            ; oLevel's player region (lv_step, bank 4): x - 16 .. 2x by
PX0H       = $7EDA            ;   y - 16 .. 2y (2x, 2y exclusive); its cells PCLO .. PCHI by
PX1L       = $7EDB            ;   PRLO .. PRHI (inclusive); LVPF: it reaches past the
PX1H       = $7EDC            ;   view's region (else inside it: no second test); LVPC: its
PY0L       = $7EDD            ;   cells changed this step. In the generator's TX0L .. EXCY
PY0H       = $7EDE            ;   (src/gen.asm's only: free in play)
PY1L       = $7EDF
PY1H       = $7EE0
PCLO       = $7EE1
PCHI       = $7EE2
PRLO       = $7EE3
PRHI       = $7EE4
LVPF       = $7EE5
LVPC       = $7EE6
EQF        = $5FF8            ; the equipment had (G1-7; kept across levels: above the RAM
NWB        = $5FDA            ; the web balls and the webs they left (src/webball.asm): how
NWBW       = $5FDB            ;   many, how many webs already, the one the player is in + 1,
PINW       = $5FDC            ;   their slots, oldest first (8)
WBLS       = $5FDD
HUEQ       = $5FE5            ; the equipment the HUD shows (EQF, EQF2; hud_init: none yet)
EQF2       = $5FF9            ;   tables): tools/g1kinds.py's EQUIP bits
LVF1       = $7E50            ; the level's first lv_step to come (fl_init; LSTEP wraps at 2000)
NBOFF      = $7E56            ; push blocks off the grid (lv_bkact counts them; lv_bkoff)
LENVG      = $7E57            ; ENVG when NBOFF was counted
LVPM       = $7E58
RGV        = $7E5B            ; the activity's version: up when lv_bkact, lv_bkoff's pass or lv_all
                              ;   run (bank 1's jar_step: at rest while ENVG + RGV holds)
JRS        = $7E5C            ; (jar_step: the step began moving, 0 still)            ; the player moved this step (lv_preg)
LPCO       = $7EEE            ; the player's region's right cell before it grew (lv_pfoot)
LVPE       = $7EEF            ;   its foot to re-check: bit 0 the row, bit 1 LPCO+1 .. PCHI
LAC0       = $7EEA            ; the view's region's cells as lv_bkact last saw them (ACLO ..
LAC1       = $7EEB            ;   ARHI)
LAC2       = $7EEC
LAC3       = $7EED
SGNONE     = $7EE8            ; no still shotgun left this level (bank 3's sk_sgs; fl_init)
SGK        = $7EE9            ; (sk_sgs: the shopkeeper's slot)
JPFUEL     = $7EF0            ; the jetpack's fuel (oPlayer1.jetpackFuel), kJumped, the cape's
KJUMPED    = $7EF1            ;   open, a parachute open (G5; the generator's EN .. ENSH bytes,
CAPEO      = $7EF2            ;   free in play); 0 at a level's start
PARAO      = $7EF3            ;   (its frame, 1-5; 6 as it opens, $FF hit by an item)
PARAU      = $7EF7            ; the used parachute (oParaUsed; one, the last): 0 none, 2 made
PUXL       = $7EF8            ;   this step, 1; its x, y (whole; y's fifths in PUFR), its
PUXH       = $7EF9            ;   yVel in fifths. In the step it opens, the open one's x, y
PUYL       = $7EFA
PUYH       = $7EFB
PUFR       = $7EFC
PUV        = $7EFD
RISEV      = $7EF5            ; the player's rise: bit 7, begun faster than -4 (move_y)
CAPEF      = $7EF6            ; the cape's frame, 0-9 (its looks' of 5 and of 2)
JPALM      = $7EF4            ; the jetpack's sparks: oPlayer1's alarm 10 (0: none)
XITC       = $7EFE            ; the exit's cell (the compass, G5-6; the thief's shopkeeper): its
XITR       = $7EC7            ;   column, its row ($FF: none); cp_find, a level's start
LVPP       = $7EE7            ; its foot waits for the loose re-check (a blast's cells first)
FLT1       = $7E4F
BHQ        = $7E70            ; the player's bullets' hits this step: slot, xVel low, high
                              ;   (16 at most; bank 3's skc_en, bank 1's bul_hits); in play
                              ;   only (the generator's stage marks, GSTG, at a level's start)
BHQN       = $7EA2            ; ... their bytes (3 a hit)
BHQI       = $7EA3            ; (bul_hits' place)
BOWN       = $4E74            ; (64 + bombArrowCounter with a bomb arrow in it, fully drawn;)
                              ; the bow drawn (oPlayer1: bowArmed, bowStrength): 0 not, else
                              ;   the steps it has been + 1 (0.2 a step, 61 at most)
ARROWS     = $5FC8            ; global.arrows (kept across levels)
HUKEY      = $4E76            ; what else it shows: bits 5-7 the Kapala's blood, 0-4 the arrows (31: no bow)
MUFD       = $4E77            ; the music's fade (src/sound.asm): 0 none, 2 .. 100 its steps
FDC        = $7E69            ; (6) ... each voice's last divider and what it became, by twos
                              ;   (the generator's GPKIL .. GSX1, its own alone)
FD_SCALE   = 93               ; ... area2's entry: the dividers scaled
BLOODL     = $4E75            ; global.bloodLevel (the Kapala's; kept across levels)
PFIRE      = $7EA1            ; the player's firing (oPlayer1: firing; 0 at a level's start)
PBET       = $7EA4            ; (2) the dice house's bet (oPlayer1.bet): four BCD digits, low
                              ;   byte first, as the money; 0 at a level's start (G2-7)
SKSTY      = $7EA6            ; the level's shop type (its sign: 5 a dice house, 6 a kissing
                              ;   parlour; levelbuild.SIGN_SPR), set at a level's start (kz_art)
WALLH      = $7EA8            ; wallHurt (G4): the shopkeeper's throw, till a wall or floor (the
                              ;   generator's GALTAR byte, free in play); 0 at a level's start
SPKN       = $7EC4            ; the sparkle (G4-6): the goods still on the shelf (0-4), bit 7 a
                              ;   parlour's damsel; 0: none, nothing drawn; set at a level's
                              ;   start (spk_init). The generator's ELOCK .. SYH, free in play
SPKC       = $7EC5            ; its step, 0-9 (the original's cimg)
SPKX       = $7EC6            ; the goods' first cell
SPKPL      = $7EC8            ; (4, 4) their things' places in GOFF
SPKPH      = $7ECC
SPKM       = $7ED0            ; the goods still on the shelf, a bit a cell (made again when
SPKQ       = $7ED1            ;   SPKQ is set: im_conv), and
SPKS       = $7ED2            ;   slots to look at (0: none for sale); a parlour: her slot
SPKYL      = $7ED3            ; the goods' sparkle's y
SPKYH      = $7ED4
LVART      = $7ED5            ; the level's own art's first column in block $60 (A1: bank 2's
LVT0       = $7ED6            ;   lv_art, at a level's start); its two temporaries
LVT1       = $7ED7
DCI        = $7EA7            ; (the bet's loop over the things: an entry's number)
TIKIT      = $7FE8            ; the tiki head's alarm 0 (the idol picked up: 100; 0 none;
                              ;   a level's start 0); (past WRP, $7FD3 + 17 row pairs, and rp_flags' reads past it)
TIKIE      = $7FE9            ; ... its thing entry (GOFF's number; one a level)
BLS        = $7FEA            ; the boulder's slot + 1 (0: none; G3-3)
TIKIH      = $7FEB            ; the tiki head's hole drawn (its alarm went off)
KALIT      = $7F90            ; the Kali head's alarm 0 (the altar defiled: 1; 0 none; G3-6;
KALIE      = $7F91            ;   the generator's CC0 .. CR1 bytes, free in play), its thing
KALIH      = $7F92            ;   entry, its hole drawn; the defile under way (ex_altar's
KBUSY      = $7F93            ;   guard: the other half's destroy has defile off)
BALLS      = $47D2            ; the ball's slot + 1 (src/ball.asm; 0: none)
KALTC      = $47D8            ; the level's sacrificial altar: its left half's column (0:
KALTR      = $47D9            ;   none, or gone), its row (src/ball.asm's ka_find)
TNBC       = $1D15            ; palette 1's colour 2 on the level-complete room's lines 136-199:
                              ;   the tunnel man's blue, or
                              ;   light grey (the ball's: src/ball.asm kb_rs)
KPUN       = $5FFD            ; global.kaliPunish (kept from level to level, beside FAVOR)
CNT        = $2140            ; the loot and kill counters (G3-9: 21, $2140-$2154; kept from
                              ;   level to level, at the stack page's bottom: the stack never
                              ;   went below $01D4; sh_clear leaves the page; KC_* their
                              ;   numbers)
GTL        = $2155            ; the game's time: living steps mod 2000 (60 s), minutes
GTH        = $2156
GTM        = $2157
LTM        = $2158            ; the level's minutes (beside LSTEPL, LSTEPH)
XMON0      = $2159            ; global.xmoney: six BCD digits, low byte first (the level's)
XMON1      = $215A
XMON2      = $215B
TKILL      = $215D            ; global.kills, global.damsels up to the last level's end (BCD;
TKILH      = $215E            ;   src/scores.asm; gn_init clears CNT .. TSAV)
TSAV       = $215F
MCN0       = $2160            ; the final score counted so far (oGame.moneyCount: BCD)
MCN1       = $2161
MCN2       = $2162
RMON0      = $5FC9            ; the records (W6: src/scores.asm; BCD, low byte first; saved:
RMON1      = $5FCA            ;   src/save.asm): the best money,
RMON2      = $5FCB
RKIL0      = $5FCC            ;   kills,
RKIL1      = $5FCD
RSAV       = $5FCE            ;   damsels saved (its high byte 0);
RPLY0      = $5FD0            ;   plays,
RDTH0      = $5FD2            ;   deaths,
RWIN0      = $5FD4            ;   wins (2 bytes each);
RTUN0      = $5FD6            ;   the tunnel man's (3 bytes): his visits and what he was
RTUN1      = $5FD7            ;   given, all games together (src/tunnelman.asm)
RTUN2      = $5FD8
SKSP       = $47CE            ; the death's save: 0 none, 1 to start, else its stack pointer
                              ;   while it waits for the next blank (src/save.asm)
RNEW       = $5FD9            ;   the new ones (bit 0 money, 1 kills, 2 saves)
STB        = $46A0            ; the extended stats (the original's stats.txt): 48 counters, BCD,
                              ;   low byte first (41 used), at the overlays' first page's end
                              ;   (at most 160 of those: src/levelbuild.asm). SX_*: a number * 2
SX_CRATE   = 0
SX_CHEST   = 2
SX_IDGRAB  = 4
SX_IDCONV  = 6
SX_DMGRAB  = 8
SX_KISS    = 10
SX_DMBUY   = 12
SX_DMSAVE  = 14
SX_DMKILL  = 16
SX_BOUGHT  = 18
SX_STOLEN  = 20
SX_DICE    = 22
SX_DWON    = 24
SX_DLOST   = 26
SX_LEVEL   = 28               ; deaths on level 1-4, 5 on
SX_EDEATH  = 38               ; deaths by a bat (never counted: the original's has no type), a
SX_ESNAKE  = 40               ;   snake, a spider, a giant spider, a caveman, a skeleton, a
SX_ESPID   = 42               ;   shopkeeper, the ghost
SX_EGS     = 44
SX_ECAVE   = 46
SX_ESKEL   = 48
SX_ESHOP   = 50
SX_EGHOST  = 52
SX_ROCK    = 54               ; other deaths (the boulder's never counted: crushed)
SX_EXPL    = 56
SX_CRUSH   = 58
SX_FALL    = 60
SX_SPIKES  = 62
SX_BOULDER = 64
SX_ARROW   = 66
SX_KILLS   = 68               ; kills by enemy, as the deaths from the bat's (7: to 80)
KC_DAMSELSKILLED = 20
KC_XDAMSELS = 10
KC_SCARABS = 11
KC_IDOLS   = 12
KC_BATS    = 13
KC_SNAKES  = 14
KC_SPIDERS = 15
KC_SKELETONS = 16
KC_CAVEMEN = 17
KC_GIANTSPIDERS = 18
KC_SHOPKEEPERS = 19
FBF        = $7F94            ; the fake bones (G3-7: src/skeleton.asm): 0 not looked for,
FBE        = $7F95            ;   1 none, 2 some; the rising one's GOFF entry + 1 (0 none);
FBC        = $7F96            ;   its rise's image_index (the generator's bytes: free in play)
GXTL       = $7EAB            ; the level's living steps (G3-8: global.xtime / 30; the
GXTH       = $7EAC            ;   generator's RCX .. RM bytes, free in play: src/ghost.asm)
GHS        = $7EAD            ; the ghost: 0 none, 1 attacking, 2 disappearing
GHE        = $7EAE            ; bit 0 ghostExists, bit 1 the chill's message shown
BLMX       = $7FEC            ; the boulder's pixels this step (bl_ms works them, its
BLMY       = $7FED            ;   step's moveTo reuses them)
BLCOL      = $7FEE            ; ex_gsol for the boulder: its per-solid rule, not a blast's
SKBUL      = $7F81            ; his bullets: any (bank 1's AREA_EXPL calls their collisions)
BB0L       = $7F82            ; a bullet's box (inclusive): left, right, top, bottom
BB0H       = $7F83
BB1L       = $7F84
BB1H       = $7F85
BC0L       = $7F86
BC0H       = $7F87
BC1L       = $7F88
BC1H       = $7F89
SKWEL      = $7F8A            ; welcomed: his name's number (rand(1,32): the message's), 0 not yet
SHAKE      = $7F8B            ; global.shake: steps left (a level's start: 0)
SHVB       = $7F8C            ; the view's border is 0 (the shake's: lv_shake, bank 4)
OVB        = $7F8D            ; the original view's follow: its border (96, or 0 in a
OVD        = $7F8E            ;   shake near the room's top or foot), 240 - it + 1,
OVS        = $7F8F            ;   240 - it (camera)
ACLO       = $7FFB            ; the activation region's cells (oLevel's: lv_step, bank 4):
ACHI       = $7FFC            ;   columns, rows, inclusive; a cell meets the region
ARLO       = $7FFD
ARHI       = $7FFE
NBT0       = $7FFF            ; (nb_edge's row)
LVX        = $7FF1            ; VX's low byte at the last lv_step (GMARK's byte: the
                              ;   generator's, only while a level is made)
LVOY       = $7FF0            ; OVY's low byte at the last lv_step (GTRACE's byte: the
                              ;   generator's, only while a level is made)
CVHELD     = $7FF4            ; (cave_step: the caveman is held this step)
HOLD       = $4DFD            ; the held item's slot + 1 (0: none)
WHOAT      = $4DFE            ; whoaTimer
JBST       = $4DFF            ; (the jar's step: destroy)
BOMBS      = $4E06            ; global.bombs
ROPES      = $4E07            ; global.rope
MONEY0     = $4E08            ; global.money: six BCD digits, low byte first
MONEY1     = $4E09
MONEY2     = $4E0A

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
    LDA #SH_BOOT              ; the shell (bank 2): the clears, the buttons, the tables,
    JSR sh_go                 ;   POKEY; A = 1: the title
    BEQ game_new
; ---- the title (the shell's), then a new game ----
title:
    LDA #18
    JSR b0_call             ; (the title has no DLIs: no sound yet)
    LDX #$FF
    TXS
    LDA #SH_TITLE
    JSR sh_go
; ==========================================================================
; A new game: level 1, four lives, no dark level (scrClearGlobals). Then each
; level's start: MARIA idle (DMA off) while the level is made (LVGEN: the
; generator, bank 5, and the builder, bank 6) or the preloaded one copied again;
; the zero page and the lists' RAM cleared; the level's state set; DMA on.
; ==========================================================================
game_new:
    LDA #12                    ; a new game's globals (bank 0's gn_init)
    JSR b0_call
level_new:
    LDX #$FF
    TXS
    LDA #$60                  ; DMA off: no lists, no DLIs while the level loads
    STA CTRL
    LDA #18
    JSR b0_call             ; (no DLI plays the ring now: POKEY quiet)
    LDA #SH_CLEAR             ; the zero page and the lists' RAM
    JSR sh_go
    LDA #LVGEN
    BEQ lvn_pre
    LDA XS0                   ; (xorshift's state can't be zero)
    ORA XS1
    ORA XS2
    ORA XS3
    BNE lvn_nz
    INC XS0
lvn_nz:
    LDA GLV                   ; the generator: the Mines' levels 1-4 (later ones as 4
    CMP #5                    ;   until there is a Jungle)
    BCC lvn_l
    LDA #4
lvn_l:
    STA GLEVEL
    LDA NDARK
    STA GNODARK
    LDA #5
    STA CURBANK
    STA BANKSEL
    JSR $8000
    LDA #6
    STA CURBANK
    STA BANKSEL
    JSR $8000
    JMP lvn_go
lvn_pre:
    LDA #SH_COPY              ; the preloaded level, again
    JSR sh_go
lvn_go:
    LDA DMSAVED               ; a damsel saved: a life (oDamselKiss's room end)
    BEQ lvn_nd
    INC PLIFE
    LDA #0
    STA DMSAVED
lvn_nd:
    LDA #SH_START             ; the level's state (the shell)
    JSR sh_go
    LDA #AREA_BANK            ; the area's bank, in all through play (bank 0's copies
    STA CURBANK               ;   are done)
    STA BANKSEL
    LDA #69                   ; the enemies (bank 4's en_init), then the area's own
    JSR area2
    JSR AREA_EINIT
    LDA #3                    ; oLevel's create: the item carried in, held; Kali's ball
    JSR b5_call               ;   (src/ball.asm)
    LDA #SH_SNDSTART          ; the Mines' song from the top
    JSR th_call
    LDA #15
    JSR b0_call
    LDA #$F3                  ; a dark level: its lamps (src/dark.asm's dk_start)
    JSR dk_call
    LDA #$FF ;@MEASURE
    STA MNLO ;@MEASURE
    STA MNHI ;@MEASURE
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
    JSR blk_gravity           ; gameStepEvent first: the push blocks fall, the
    LDA BLS                   ;   boulder moves (bank 0)
    BEQ mn_nobl
    LDA #33
    JSR b0_call
mn_nobl:
    LDA #69                   ; oGame's step: the level's time, the chill, the ghost (bank 0)
    JSR b0_call
    LDA #8
    STA MARK
    LDA PEXIT                 ; leaving by the exit: the player still
    BNE mn_nopl
    JSR pl_step
    LDA #72                    ;@PROF
    STA MARK                  ;@PROF
    LDA #SH_TRSTEP            ; the money counting, the treasure (src/things.asm)
    JSR th_call
mn_nopl:
    LDA FBF                   ; the fake bones' step (bank 0; a level with none: once)
    CMP #1
    BEQ mn_nofb
    LDA #63
    JSR b0_call
mn_nofb:
    LDA #30                   ; (phase 30: the enemies)
    STA MARK
    JSR en_step               ; the enemies, with the view the step began with
    LDA GHS                   ; the ghost's step (the newest instance; bank 0)
    BEQ mn_nogh
    LDA #72
    JSR b0_call
mn_nogh:
    LDA #47                    ;@PROF
    STA MARK                  ;@PROF
    LDA PEXIT
    BNE mn_nocol
    JSR en_collide            ; the collision events: an enemy and the player
mn_nocol:
    LDA BLS                   ; the boulder's collision with solids (bank 4)
    BEQ mn_nobc
    LDA #87
    JSR area2
mn_nobc:
    LDA #70                    ;@PROF
    STA MARK                  ;@PROF
    JSR AREA_TRAPS            ; the arrow traps' trigger boxes (made at the level's start)
    LDA #71                    ;@PROF
    STA MARK                  ;@PROF
    JSR AREA_EXPL             ; the explosions' collision events (the newest instances)
    LDA GHS                   ; the ghost's collision with the player (bank 0)
    CMP #1
    BNE mn_nogc
    LDA #75
    JSR b0_call
mn_nogc:
    LDA #37                    ;@PROF
    STA MARK                  ;@PROF
    JSR AREA_ANIM             ; the animations (a spider's flip)
    LDA WFRONT                ; the mattock's hit at its Animation End: it digs (bank 0)
    AND #$F8
    CMP #$18
    BNE mn_nomt
    LDA #117
    JSR b0_call
mn_nomt:
    JSR lv_after              ; the exit, the level's time, a new game after death
    LDA MSGT                  ; a message: drawn this step (MSGS), then one less
    STA MSGS
    BEQ fd_nm
    DEC MSGT
fd_nm:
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
    LDA #9                  ; the HUD (bank 0)
    JSR b0_call
fd_nohud:
    LDA #SH_SNDFILL           ; sound: the next frames into the ring (src/sound.asm)
    JSR th_call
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
    BPL idl2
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
    LDA IDLO
    STA SHLO
    LDA IDHI
    STA SHHI
    LDA SKSP                  ; a save under way (the death's): its next bytes, while
    BEQ mn_nosv               ;   MARIA is idle (bank 0)
    LDA #168
    JSR b0_call
mn_nosv:
    INC FRAMES
    INC MNCNT ;@MEASURE
    BPL mn_keep ;@MEASURE
    LDA #0 ;@MEASURE
    STA MNCNT ;@MEASURE
    LDA #$FF ;@MEASURE
    STA MNLO ;@MEASURE
    STA MNHI ;@MEASURE
mn_keep: ;@MEASURE
    LDA SHHI ;@MEASURE
    CMP MNHI ;@MEASURE
    BCC mn_new ;@MEASURE
    BNE flipped ;@MEASURE
    LDA SHLO ;@MEASURE
    CMP MNLO ;@MEASURE
    BCS flipped ;@MEASURE
mn_new: ;@MEASURE
    LDA SHLO ;@MEASURE
    STA MNLO ;@MEASURE
    LDA SHHI ;@MEASURE
    STA MNHI ;@MEASURE
flipped:
    JMP main

; show the set just built (at a vertical blank's start)
flip:
    LDA FRAMEC
    STA FLIPC
    LDX BUILD                 ; (its message: the HUD's DLI)
    LDA DLMA,X
    STA NMSG
    LDA DKSET,X               ; (dark, or its dimming changed: the palettes)
    STA NDK
    CMP DKCUR
    BEQ fl_nodk
    LDA #$F6
    JSR dk_call
fl_nodk:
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
    SEC
    SBC #16
    STA CYML
    LDA CYH
    STA CYTH
    SBC #0
    STA CYMH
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
    LDY #0
    CLC
fb_zp:
    LDA ZHI,X
    ADC LBH
    STA ZPH,X
    STY ZFILL,X
    DEX
    BPL fb_zp
    LDA #0
    STA DROPS
    STA NHDR
    STA NRUN
    LDA #HUDLEN               ; the HUD's headers (hud_init, once a level)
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
    LDA DKLV                  ; a dark level, the player alive: the lit tiles only (bank
    BEQ fb_lit                ;   6's dk_build)
    LDA #$F0
    JSR dk_call
    LDX BUILD
    LDA DKSET,X
    BEQ fb_lit
    JMP fb_spr
fb_lit:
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
    BCC fb_full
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
    LDA #VERIFY               ; the verify build: every zone rebuilt and compared ;@VERIFY
    BEQ fb_nover ;@VERIFY
    JSR bg_verify ;@VERIFY
fb_nover:
    LDA #4
    STA MARK
    JSR build_spr
    LDA #5
    STA MARK
    JSR terminate
    LDA #6
    STA MARK
    LDX BUILD                 ; the DLL depends on FINE, a message (bit 7) and the dark
    LDA MSGS                  ;   (bit 6): kept while they stay
    BEQ fb_dk
    LDA #$80
fb_dk:
    ORA FINE
    LDY DKSET,X
    BEQ fb_dk1
    ORA #$40
fb_dk1:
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
    LDX KMAX                  ; zones KMAX + 1 .. 1: their runs' lengths
    INX
    LDA BUILD
    BNE bp_b
bp_a:
    LDA ZRUNA,X
    STA ZFILL,X
    DEX
    BNE bp_a
    BEQ bp_f
bp_b:
    LDA ZRUNB,X
    STA ZFILL,X
    DEX
    BNE bp_b
bp_f:
    LDA T0
    BEQ bp_r
    LDX KMAX
    INX
bp_z:
    LDY ZFILL,X
    BEQ bp_next
    LDA ZLO,X
    STA PTR
    LDA ZPH,X
    STA PTR+1
    DEY                       ; each header's last byte (5 a header), from the last one
bp_h:
    LDA (PTR),Y
    CLC
    ADC T0
    STA (PTR),Y
    TYA
    SEC
    SBC #5
    TAY
    BCS bp_h
bp_next:
    DEX
    BNE bp_z
bp_r:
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

; a run's code A: PAL (palette << 5), HMODE ($60: characters; $40 for a gap, code 1: a
; direct header into the DMA hole at $90xx, nothing drawn), GAPF (bit 7: a gap); C kept
HMODE      = $7FF2
GAPF       = $7FF3
run_pal:
    PHP
    LSR A
    BCS rpl_g
    ASL A
    STA PAL
    LDA #$60
    STA HMODE
    LDA #0
    STA GAPF
    PLP
    RTS
rpl_g:
    ASL A
    STA PAL
    LDA #$40
    STA HMODE
    LDA #$80
    STA GAPF
    PLP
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
    JSR run_pal
    LDA PAL
    ORA #$1F
    STA PAL
    LDX ROWZ
    LDY N5
    LDA ROWLO,X
    CLC
    ADC E
    STA (PTR),Y
    INY
    LDA HMODE
    STA (PTR),Y
    INY
    LDA ROWHI,X
    ADC #0
    BIT GAPF
    BPL er_pg
    LDA #$90
er_pg:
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
    JSR run_pal
    LDA PAL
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
    LDA HMODE
    STA (PTR),Y
    INY
    LDA TMP
    BIT GAPF
    BPL el_pg
    LDA #$90
el_pg:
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

; ---- the verify build: each zone's incremental runs kept, the zone built from ;@VERIFY
; scratch (the reference), the two compared; the scratch build stays ---- ;@VERIFY
bg_verify: ;@VERIFY
    LDA NRUN ;@VERIFY
    STA VNRUN ;@VERIFY
    LDA #1 ;@VERIFY
    STA Z ;@VERIFY
bv_z: ;@VERIFY
    LDX Z ;@VERIFY
    JSR zptr ;@VERIFY
    LDA Z ;@VERIFY
    CLC ;@VERIFY
    ADC IBASE ;@VERIFY
    TAX ;@VERIFY
    LDA ZRUNA,X ;@VERIFY
    STA N5 ;@VERIFY
    LDY #0 ;@VERIFY
bv_c: ;@VERIFY
    CPY N5 ;@VERIFY
    BCS bv_b ;@VERIFY
    LDA (PTR),Y ;@VERIFY
    STA VSCR,Y ;@VERIFY
    INY ;@VERIFY
    JMP bv_c ;@VERIFY
bv_b: ;@VERIFY
    LDX Z ;@VERIFY
    DEX ;@VERIFY
    STX K ;@VERIFY
    JSR bg_build1 ;@VERIFY
    LDX Z ;@VERIFY
    JSR zptr ;@VERIFY
    LDA Z ;@VERIFY
    CLC ;@VERIFY
    ADC IBASE ;@VERIFY
    TAX ;@VERIFY
    LDA ZRUNA,X               ; a different length counts as one ;@VERIFY
    CMP N5 ;@VERIFY
    BEQ bv_same ;@VERIFY
    JSR bv_bad ;@VERIFY
bv_same: ;@VERIFY
    LDY #0 ;@VERIFY
bv_k: ;@VERIFY
    CPY N5 ;@VERIFY
    BCS bv_next ;@VERIFY
    LDA (PTR),Y ;@VERIFY
    CMP VSCR,Y ;@VERIFY
    BEQ bv_ok ;@VERIFY
    JSR bv_bad ;@VERIFY
bv_ok: ;@VERIFY
    INY ;@VERIFY
    JMP bv_k ;@VERIFY
bv_next: ;@VERIFY
    INC Z ;@VERIFY
    LDA Z ;@VERIFY
    SEC ;@VERIFY
    SBC #1 ;@VERIFY
    CMP KMAX ;@VERIFY
    BCC bv_z ;@VERIFY
    BEQ bv_z ;@VERIFY
    LDA VNRUN ;@VERIFY
    STA NRUN ;@VERIFY
    RTS ;@VERIFY
bv_bad: ;@VERIFY
    INC BADL ;@VERIFY
    BNE bv_r ;@VERIFY
    INC BADH ;@VERIFY
bv_r: ;@VERIFY
    RTS ;@VERIFY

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
    BNE rs_end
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
    LDY N5
    DEY
    BMI rs_cd
rs_c:
    LDA (PTR2),Y
    STA (PTR),Y
    DEY
    BPL rs_c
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
    BNE bg_zone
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
    JSR run_pal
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
    LDA HMODE                 ; indirect, 160A (a gap: direct)
    STA (PTR),Y
    INY
    LDA MAPH
    ADC #0
    BIT GAPF
    BPL bg_pg
    LDA #$90                  ; (a gap: the DMA hole)
bg_pg:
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
    LDA PARAO                 ; the parachute, open or used: behind all (depth 900; bank 0),
    ORA PARAU                 ;   the bloodied spikes, the free webs
    ORA SBN
    ORA NWBW
    BEQ bs_nopa
    LDA #105
    JSR b0_call
bs_nopa:
    LDA RCNT                  ; the ropes first: behind everything (depth 200)
    BEQ bs_norope
    JSR AREA_RDRAW
bs_norope:
    LDA PHIDE                 ; the player hidden (life under -99): not drawn; leaving by
    ORA PEXIT                 ;   the exit: over the enemies (below)
    BNE bs_nopl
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
    LDA EQF                   ; with the jetpack or the cape: both (bank 0's eq_draw)
    AND #$60
    BEQ bs_plem
    LDA #93
    JSR b0_call
    JMP bs_nopl
bs_plem:
    JSR spr_emit
bs_nopl:
    JSR blk_draw              ; the push blocks
    JSR en_draw               ; the enemies
    LDA WFRONT                ; the whips, the slash, over them all (depth 1; bank 0's
    ORA WPRE                  ;   wh_draw), and the player leaving
    ORA PEXIT
    ORA NWB                   ;   (the web balls)
    BEQ bw_done
    LDA #114
    JSR b0_call
bw_done:
    LDA DZN                   ; the particles (bank 4), if any
    BEQ dzn_none
    LDA #DZ_DRAW
    JSR area2
dzn_none:
; the level's objects, sorted by y: only the slice that can be in view from this
; row (YSTART/YEND by R, stbuild.py), tested straight from the tables
    LDX R
    LDA YEND,X
    STA JEND
    LDA YSTART,X
    TAX
    CPX JEND
    BCC bs_loop
    BCS bs_done
bs_next:
    INX
    CPX JEND
    BCS bs_done
bs_loop:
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
    LDA OYL,X                 ; D = y - R*16 + 16: 0..255 can be in view
    SEC
    SBC CYML
    STA T0
    LDA OYH,X
    SBC CYMH
    BNE bs_next
    LDA OGLO,X
    STA SGLO
    LDA OPW,X
    STA SPW
    LDA OPG,X
    STA SPG
    STX JX
    JSR se_place
    LDX JX
    BPL bs_next               ; (always: under 128 objects)
bs_done:
    BIT EQF                   ; the compass's arrow, over them all (bank 3's cp_draw)
    BPL se_out
    LDA #126
    JMP dm_call

se_out:
    RTS

; one 16-line part at (SX, SY): a header in each zone it touches
spr_emit:
    LDA SYL                   ; D = SY - R*16 + 16: 0..255 can be in view
    SEC
    SBC CYML
    STA T0
    LDA SYH
    SBC CYMH
    BNE se_out
spr_x:                        ; (D in T0 already: blk_draw)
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
    BCS se_place
se_x0:
    LDA HPOS
    CMP #160
    BCS se_out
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
    LDY DKSD                  ; (a dark level: ZLIM 0)
    BEQ se_out1
    JMP dp_go
se_out1:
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
    INC NHDR ;@MEASURE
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
    INC NHDR ;@MEASURE
sp_out:
    RTS
sp_drop2:
    INC DROPS
    RTS

; ---- a sprite on a dark level: a header in each of its zones where its middle column is
; lit (src/dark.asm's spans); A = D>>4, DKSD the first zone past the playfield ----
dp_go:
    TAX
    LDA T0
    AND #$0F
    STA FR
    CLC
    ADC SPG
    STA HI
    LDA SPW                   ; its middle: x + half its width (4 pixels a byte, 32 less
    AND #$1F                  ;   bits 0-4 of them); its column from there
    ASL A
    EOR #$FF
    SEC
    ADC #64
    CLC
    ADC HPOS
    CLC
    ADC FX
    LSR A
    LSR A
    LSR A
    STA T0
    CPX #0
    BEQ dp_two
    CPX DKSD
    BCS dp_r
    JSR dp_put
dp_two:
    LDA FR
    BEQ dp_r
    INX
    CPX DKSD
    BCS dp_r
    LDA HI
    SEC
    SBC #16
    STA HI
dp_put:                       ; zone X, page HI, if T0 is in one of the zone's spans
    LDY DKN-1,X
    BEQ dp_r
    LDA T0
    CMP DKLO-1,X
    BCC dp_2
    CMP DKHI-1,X
    BCC dp_in
    BEQ dp_in
dp_2:
    DEY
    BEQ dp_r
    CMP DKLO+11,X
    BCC dp_3
    CMP DKHI+11,X
    BCC dp_in
    BEQ dp_in
dp_3:
    DEY
    BEQ dp_r
    CMP DKLO+23,X
    BCC dp_r
    CMP DKHI+23,X
    BCC dp_in
    BEQ dp_in
dp_r:
    RTS
dp_in:
    LDA ZLO,X
    STA PTR
    LDA ZPH,X
    STA PTR+1
    LDY ZFILL,X
    CPY #106
    BCS dp_dr
    LDA SGLO
    STA (PTR),Y
    INY
    LDA SPW
    STA (PTR),Y
    INY
    LDA HI
    CPX #12
    BNE dp_h
    CLC
    ADC ADJ12
dp_h:
    STA (PTR),Y
    INY
    LDA HPOS
    STA (PTR),Y
    INY
    STY ZFILL,X
    INC NHDR ;@MEASURE
    RTS
dp_dr:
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
    LDX BUILD                 ; (this set's message)
    LDA MSGS
    STA DLMA,X
    BEQ bd_hud
    LDA #$87                  ; a message: line 1 (DLI: 320A, CHARBASE $D0), line 2
    STA (PTR),Y
    INY
    LDA #>MSGL1
    STA (PTR),Y
    INY
    LDA #<MSGL1
    STA (PTR),Y
    INY
    LDA #$07
    STA (PTR),Y
    INY
    LDA #>MSGL2
    STA (PTR),Y
    INY
    LDA #<MSGL2
    STA (PTR),Y
    INY
    LDA #$80                  ; (the zone below: the DLI back to 160A)
    BNE bd_z1
bd_hud:
    LDA #$8F                  ; the HUD: DLI (CHARBASE $40), 16 lines, not holey (its small
                              ;   icons are in page $90, a hole to every zone of play)
    LDX #0
    JSR bd_zone
    LDX BUILD                 ; (dark: a DLI on the zone below, its palettes dimmed)
    LDA DKSET,X
    BEQ bd_z1
    LDA #$80
bd_z1:
    STA MT0
    LDA #$4F
    SEC
    SBC FINE
    ORA MT0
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

; ---- the HUD (scrDrawHUD): life, bombs, ropes, money, each left-aligned after its icon
; as the original's string(); --measure: the spare cycles (below) ----

; ---- --measure: spare, lowest, headers, runs, drops ---- ;@MEASURE
hud_dbg: ;@MEASURE
    LDA SHHI ;@MEASURE
    LDX #0 ;@MEASURE
    JSR hex2 ;@MEASURE
    LDA SHLO ;@MEASURE
    LDX #2 ;@MEASURE
    JSR hex2 ;@MEASURE
    LDA MNHI ;@MEASURE
    LDX #5 ;@MEASURE
    JSR hex2 ;@MEASURE
    LDA MNLO ;@MEASURE
    LDX #7 ;@MEASURE
    JSR hex2 ;@MEASURE
    LDA NHDR ;@MEASURE
    LDX #10 ;@MEASURE
    JSR hex2 ;@MEASURE
    LDA NRUN ;@MEASURE
    LDX #13 ;@MEASURE
    JSR hex2 ;@MEASURE
    LDA DROPS ;@MEASURE
    LDX #16 ;@MEASURE
    JSR hex2 ;@MEASURE
    RTS ;@MEASURE

hex2: ;@MEASURE
    PHA ;@MEASURE
    LSR A ;@MEASURE
    LSR A ;@MEASURE
    LSR A ;@MEASURE
    LSR A ;@MEASURE
    ASL A ;@MEASURE
    CLC ;@MEASURE
    ADC #DIGBASE ;@MEASURE
    STA HUDMAP,X ;@MEASURE
    PLA ;@MEASURE
    AND #$0F ;@MEASURE
    ASL A ;@MEASURE
    CLC ;@MEASURE
    ADC #DIGBASE ;@MEASURE
    STA HUDMAP+1,X ;@MEASURE
    RTS ;@MEASURE

; ==========================================================================
; The DLIs: CHARBASE first. The HUD's sets $40 and arms the bottom one with
; DLIS; the bottom one (Z11, or the blank below it) sets DLIS and re-arms $40.
; ==========================================================================
nmi:
    CLD                       ; (D isn't cleared by an interrupt: SED blocks run with DLIs on)
    PHA
    LDA DLIV
    BPL nmi_n41               ; $A0: the message's way back (not a CHARBASE: the bottom
    ASL A                     ;   zone's $50-FINE reaches $41, which hung the game); A $40
    BMI nmi_tnj               ; $C0: the transition room's
nmi_rs:                         ; the playfield's first zone: CHARBASE now (its first line's
    STA CHBASE                  ;   fetch; A is $40); CTRL and the palettes after two WSYNCs
    STA $24                     ;   (its first line's start), the first before the saves:
    LDA DLIS                    ;   there are few cycles left on this line
    STA DLIV
    TXA
    PHA
    TYA
    PHA
    LDX #SPP6C2
    LDY #SPP7C2
    LDA #CTRLON
nmi_rl:
    STA $24
    STA CTRL
    STX $3A
    STY $3E
    PLA
    TAY
    PLA
    TAX
    PLA
    RTI
nmi_rd:                         ; a dark level ($20: by nmi_bot): palettes 5 and 6 dimmed, on
    ASL A                       ;   the HUD's last line (nothing of it there); palette 6's
    STA CHBASE                  ;   second colour (and a message's CTRL and 7's) at the
    STA $24                     ;   zone's first line
    LDA DLIS
    STA DLIV
    LDA NMSG
    BNE nmi_rm
    LDA DKP5
    STA $35
    LDA DKP5+1
    STA $36
    LDA DKP5+2
    STA $37
    LDA DKP6
    STA $39
    LDA DKP6+2
    STA $3B
    LDA DKP6+1
    STA $24
    STA $3A
    PLA
    RTI
nmi_rm:                         ; (a message: the icons' palettes weren't made full)
    TXA
    PHA
    TYA
    PHA
    LDX DKP6+1
    LDY DKP72
    LDA #CTRLON
    BNE nmi_rl
nmi_tnj:
    JMP nmi_tn
nmi_n41:
    STA CHBASE
    CMP #$40
    BEQ nmi_hud
    JMP nmi_bot
nmi_hud:
    LDA NMSG                  ; a message: 320A, its font, white and yellow
    BEQ nmi_h0
    LDA #$D0
    STA CHBASE
    LDA #$43
    STA CTRL
    LDA #MSGWH
    STA $3A
    LDA #MSGYE
    STA $3E
    LDA NDK
    BNE nmi_hk
    LDA #$A0
    BNE nmi_h1
nmi_h0:
    LDA NDK                   ; (a dark level: the HUD's icons' palettes full, dimmed again
    BEQ nmi_h2                ;   below it)
    LDA #SPP5C1
    STA $35
    LDA #SPP5C2
    STA $36
    LDA #SPP5C3
    STA $37
    LDA #SPP6C1
    STA $39
    LDA #SPP6C2
    STA $3A
    LDA #SPP6C3
    STA $3B
nmi_hk:
    LDA #$20                  ; (nmi_rd)
    BNE nmi_h1
nmi_h2:
    LDA DLIS
nmi_h1:
    STA DLIV
    INC FRAMEC                ; once a frame: the HUD's DLI (the bottom one is there
    LDA SNCNT                 ;   only with a short last zone); the sound ring's next
    BEQ nmi_hr                ;   frame to POKEY (none: it holds the last)
    TXA
    PHA
    LDX SNRD
    LDA SNBUF,X
    STA AUDF1
    LDA SNBUF+1,X
    STA AUDF1+1
    LDA SNBUF+2,X
    STA AUDF1+2
    LDA SNBUF+3,X
    STA AUDF1+3
    LDA SNBUF+4,X
    STA AUDF1+4
    LDA SNBUF+5,X
    STA AUDF1+5
    LDA SNBUF+6,X
    STA AUDF1+6
    LDA SNBUF+7,X
    STA AUDF1+7
    TXA                       ; the TIA's frame: its place SNRD * 3 / 4
    LSR A
    LSR A
    STA NMIT
    ASL A
    CLC
    ADC NMIT
    TAX
    LDA TBUF,X
    STA TIAAUD
    LDA TBUF+1,X
    STA TIAAUD+1
    LDA TBUF+2,X
    STA TIAAUD+2
    LDA TBUF+3,X
    STA TIAAUD+3
    LDA TBUF+4,X
    STA TIAAUD+4
    LDA TBUF+5,X
    STA TIAAUD+5
    LDA SNRD
    CLC
    ADC #8
    AND #63
    STA SNRD
    DEC SNCNT
    PLA
    TAX
nmi_hr:
    PLA
    RTI
nmi_bot:
    CMP #$20
    BNE nmi_bt
    JMP nmi_rd
nmi_bt:
    LDA #$40
    STA DLIV
    PLA
    RTI
nmi_tn:                         ; the transition room's (src/transition.asm; G3-9d): its five
    TXA                         ;   DLIs down the screen, each changing palettes' colour 2
    PHA
    LDX TNDS
    INC TNDS
    DEX
    BMI ntn_0
    BEQ ntn_1
    DEX
    BEQ ntn_2
    DEX
    BEQ ntn_3
    LDA #0                      ; 4, below the picture: the loot's colours again
    STA TNDS
    STA $24                     ;   (line 224: 223's bricks are still going out)
    LDA #TNC_G
    STA $32
    LDA #TNC_E
    STA $36
    LDA #TNC_S
    STA $3A
    LDA #TNC_R
    STA $3E
    BNE ntn_x
ntn_0:                          ; 0, y 75 (it comes on line 73): the kills' colours for the
    LDX #14                     ;   browns by line 90, white and the browns for the loot's
ntn_w:                          ;   from line 91 (the bricks there are drawn with those; none
    STA $24                     ;   on lines 90 and 91). Each store in a line's blank, two a
    DEX                         ;   line before its DMA: one in the picture repeats a pixel
    BNE ntn_w                   ;   there. The bricks of lines 84-97 have only the second
    LDA #TNC_T                  ;   brown, so the others change early (88) and late (92)
    LDX #TNC_P
    STA $24
    STA $26                     ; line 88
    STX $2E
    LDA #TNC_L
    STA $24
    STA $24
    STA $2A                     ; line 90
    LDA #TNC_W
    LDX #TNC_B2
    STA $24
    STA $32                     ; line 91
    STX $3A
    LDA #TNC_B1
    LDX #TNC_B3
    STA $24
    STA $36                     ; line 92
    STX $3E
    BNE ntn_x
ntn_1:                          ; 1, y 112: the browns again (line 111 has no icon), then,
    LDA #TNC_B1                 ;   the bricks there done with them, the people's
    STA $26
    LDA #TNC_B2
    STA $2A
    LDA #TNC_B3
    STA $2E
    LDA #TNC_FT                 ;   (in the blanks of 113 and 114: MONEY's row is there)
    LDX #TNC_FK
    STA $24
    STA $24
    STA $32
    STX $36
    LDA #TNC_FR
    LDX #TNC_FY
    STA $24
    STA $3A
    STX $3E
    BNE ntn_x
ntn_2:                          ; 2, y 136: the back wall's grey (from y 144); the tunnel
    LDA #TNC_GR                 ;   man's blue for the darkest brown (none on these lines)
    LDX TNBC                    ;   (light grey with Kali's ball and no tunnel man)
    BNE ntn_p
ntn_3:                          ; 3, y 200: white (MY HERO!, his talk), the brown again
    LDA #TNC_W
    LDX #TNC_B1
ntn_p:
    STA $24                     ; (in the next line's blank)
    STA $22
    STX $26
ntn_x:
    PLA
    TAX
    PLA
    RTI
irq:
    RTI

; ---- an effect asked for (A = its id, src/sfxids.asm): its voice's highest this step is
; kept (the voice: the id / 16; X and Y kept) ----
sfx_req:
    STX SFXSX
    PHA
    LSR A
    LSR A
    LSR A
    LSR A
    TAX
    PLA
    CMP SFXRQ,X
    BCC sfq_r
    STA SFXRQ,X
sfq_r:
    LDX SFXSX
    RTS

; ---- the ring empty and POKEY quiet (no DLI running: a load, the title) ----

; the view at the player at once (reset): then camera keeps it within its borders

;@INCLUDE player.asm
;@INCLUDE blocks.asm
;@INCLUDE enemies.asm
;@INCLUDE treasure.asm
;@INCLUDE sfxids.asm

; ---- after a step: the level's time, the exit, a new game ----
; The level's time: oGame adds room_speed (30) to xtime each step the player lives,
; and the next level may be dark only if xtime's seconds (floor(xtime / 1000) mod 60,
; oTransition) are over 20: the living steps mod 2000 at 700 or more.
lv_after:
    LDA DEAD
    BNE la_dead
    INC LSTEPL
    BNE la_t1
    INC LSTEPH
la_t1:
    LDA LSTEPL
    CMP #<2000
    LDA LSTEPH
    SBC #>2000
    BCC la_t2
    LDA #0
    STA LSTEPL
    STA LSTEPH
    INC LTM                   ; (its minutes, at most 255)
    BNE la_t2
    DEC LTM
la_t2:
    INC GTL                   ; the game's time (global.time) likewise
    BNE la_g1
    INC GTH
la_g1:
    LDA GTL
    CMP #<2000
    LDA GTH
    SBC #>2000
    BCC la_g2
    LDA #0
    STA GTL
    STA GTH
    INC GTM
    BNE la_g2
    DEC GTM
la_g2:
    LDA PEXIT                 ; leaving: the exit's animation (sPExit, 16 frames at 0.5)
    BNE la_t3
    BEQ pl_exit
la_t3:
    DEC PEXIT
    BNE la_r
    LDA GLV                   ; its end: the next level
    CMP #255
    BEQ la_n
    INC GLV
la_n:
    LDA LSTEPL                ; noDarkLevel: the seconds at 20 or under
    CMP #<700
    LDA LSTEPH
    SBC #>700
    LDA #0
    ROL A
    EOR #1
    STA NDARK
    LDA #84                   ; the transition room (bank 0: src/transition.asm)
    JSR b0_call
    JMP level_new
la_dead:
    LDA #156                  ; dead: GAME OVER, the final score, the button (go_step)
    JSR b0_call
    BCS la_d1
la_r:
    RTS
la_d1:
    LDA #LVGEN                ; the high scores, the title, then a new game (a test cart: a
    BEQ la_d2                 ;   new game now, the generator's numbers stirred by POKEY)
    LDA #GSFIX
    BNE la_d2
    LDA #165                  ; (the records saved first)
    JSR b0_call
    JMP title
la_d2:
    LDA RANDOM
    EOR XS0
    STA XS0
    JMP game_new

; up at the exit, on the ground (standing, running, ducking or looking up), neither
; stunned nor dead: the player at the door's middle, still, for the exit's animation
pl_exit:
    LDA STUNNED
    BNE pe_r
    LDA KEYS
    AND #K_U
    BEQ pe_r
    LDA PST
    CMP #ST_STAND
    BCC pe_r
    CMP #ST_LOOK+1
    BCS pe_r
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
    TAX
    LDY CCOL
    JSR ctest
    AND #8
    BEQ pe_r
    LDA CCOL                  ; x = the door's x + 8, y = its y + 8
    JSR pe_m16
    STA PXL
    STX PXH
    LDA CROW
    JSR pe_m16
    STA PYL
    STX PYH
    JSR sf_v0                 ; xVel 0 (A 0)
    JSR pe_len                ; PEXIT: the exit's animation's steps
    LDA SKCRIME               ; (a thief: thiefLevel - 1)
    AND #$7F
    BEQ pex_t
    DEC SKCRIME
pex_t:
    LDA #SN_STEPS               ; (sound)
    JSR sfx_req
    LDA #SH_IMEXIT            ; the held item: carried on, or dropped
    JSR th_call
    LDA #27
    JMP b0_call               ; the collected into the money

pe_r:
    RTS
pe_m16:                       ; A * 16 + 8: A low, X high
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
    ORA #8
    RTS

; ---- the exit's length: sPExit (16 frames at 0.5) starts from the frame the player had
; (GM8 keeps image_index when the sprite changes). i = image_index before this step's
; advance (ANIM - image_speed, and back the wrap's frames); the step's advance makes it
; i + 0.5, and its Animation End comes 31 - floor(2i) steps on. ANIM, IMS: i + 0.5, 0.5
; (for the log) ----
pe_len:
    LDA ANIML
    SEC
    SBC IMSL
    STA MT0
    LDA ANIMH
    SBC IMSH
    CLC
    ADC AWRAP
    STA MT1
    LDA MT0                   ; floor(2i)
    ASL A
    LDA MT1
    ROL A
    STA MT2
    LDA #31
    SEC
    SBC MT2
    STA PEXIT
    LDA MT0
    CLC
    ADC #128
    STA ANIML
    LDA MT1
    ADC #0
    STA ANIMH
    LDA #128
    JMP sf_ims                ; the picture's speed = A

; ---- the shell (bank 2): its entry A ($8000 + A), the bank in; it returns to the
; caller ----
sh_go:
    STA SHV
    LDA #$80
    STA SHV+1
    LDA #SHELL
    STA CURBANK
    STA BANKSEL
    JMP (SHV)

; ---- the area's second bank (4): A = an entry's offset in its header at $8000; that
; bank in (CURBANK too, so what it calls restores it), the caller's back after ----
area2:
    STA A2V                   ; (its high byte: $80 from the boot on)
    LDA CURBANK
    PHA
    LDA #AREA2_BANK
a2_in:
    STA CURBANK
    STA BANKSEL
    JSR a2_go
a2_out:
    PLA
    STA CURBANK
    STA BANKSEL
    RTS
a2_go:
    JMP (A2V)

; ---- the area's first bank (1) from another: A = an entry's offset in its header at
; $8000 (AREA_RUB on); that bank in, the caller's back after (area2's tail) ----
b1_call:
    STA A2V
    LDA CURBANK
    PHA
    LDA #AREA_BANK
    BNE a2_in

; ---- bank 2's play-time things (src/things.asm): A = an entry's offset in the shell's
; header at $8000; that bank in, the caller's back after (area2's tail) ----
th_call:
    STA A2V                   ; (its high byte: $80 from the boot on)
    LDA CURBANK
    PHA
    LDA #SHELL
    JMP a2_in

; ---- bank 5's play-time code (src/ball.asm): A = an entry's offset in its header at
; $8000; that bank in, the caller's back after (area2's tail) ----
b5_call:
    STA A2V                   ; (its high byte: $80 from the boot on)
    LDA CURBANK
    PHA
    LDA #5
    BNE a2_in

; ---- the damsel's bank (3, src/damsel.asm): A = an entry's offset in its header at
; $A400; X kept; that bank in, the caller's back after ----
dm_call:
    STA A2V                   ; (its high byte: $80 from the boot on)
    LDA CURBANK
    PHA
    LDA #DAMSEL_BANK
    JMP a2_in

; ---- the dark levels' (src/dark.asm, bank 6 from $9DF0): A = an entry's low
; byte; the caller's bank back after ----
dk_call:
    STA A2W                   ; (its high byte: $9D from the boot on)
    LDA CURBANK
    PHA
    LDA #6
    STA CURBANK
    STA BANKSEL
    JSR dk_go
    JMP a2_out
dk_go:
    JMP (A2W)

; ---- bank 0's code (src/bank0.asm, the common bank): A = an entry's offset in its
; header at $8000; X, Y and carry kept; CURBANK set (nested wrappers come back to bank 0);
; the caller's bank back after ----
b0_call:
    STA A2V                   ; (its high byte: $80 from the boot on)
    LDA CURBANK
    PHA
    LDA #0
    BEQ a2_in

; ---- X pages from (PTR2) in bank BCB to (PTR), then the caller's bank (CURBANK) back ----
bank_copy:
    LDA BCB
    STA BANKSEL
    LDY #0
bcp_l:
    LDA (PTR2),Y
    STA (PTR),Y
    INY
    BNE bcp_l
    INC PTR2+1
    INC PTR+1
    DEX
    BNE bcp_l
    LDA CURBANK
    STA BANKSEL
    RTS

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
