"""Make src/game.asm from src/scrolltest.asm (one-off, 2026-11-29): the scroll test's
engine with the player (src/player.asm), the camera following, and a 30 Hz step.
Kept as a script so the change from the scroll test is on record; game.asm is edited
directly from here on."""
from pathlib import Path

root = Path(__file__).resolve().parent.parent
s = (root / "src" / "scrolltest.asm").read_text()


def rep(old, new):
    global s
    assert s.count(old) == 1, old[:70]
    s = s.replace(old, new)


rep("""; Spelunky 7800 -- the scroll test (docs/SCROLLTEST.md)
;
; One generated Mines level, scrolled by the stick (button: faster). The level's
; characters and map are in MARIA's RAM ($4000 and $6000), copied at reset from
; bank 0; sprites are in MARIA's fixed half ($C000/$E000 blocks). The HUD shows
; the spare CPU of the last frame (idle loops, 14 cycles each), the lowest over
; 128 frames, the sprite headers and background runs built, and drops.""",
"""; Spelunky 7800 -- the game (docs/GAME.md)
;
; One generated Mines level and the player in it (src/player.asm), the camera
; following. A step of the game every two frames (the original's 30 a second): the
; player, the camera, the lists; the bottom zone's DLI counts frames, and the main
; loop shows the new lists at the vertical blank after the second. The level's
; characters and map are in MARIA's RAM ($4000 and $6000), its logic map in the
; CPU's ($4000), copied at reset from bank 0. The HUD shows the spare CPU of the
; last step (idle loops, 14 cycles each), the lowest over 128 steps, the sprite
; headers and background runs built, and drops. Built from the scroll test
; (tools/mkgame.py).""")

rep("""ZFILL      = $80          ; 13 bytes: each zone's fill""",
    """ZFILL      = $80          ; 13 bytes: each zone's fill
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
                          ;   1 ladder, 2 ledge (a ladder's top)""")

# reset: the logic map to the CPU's RAM, the player, the camera
rep("""; colours
    LDX #0
pal:""", """; the logic map: six pages to the CPU's RAM at $4000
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
; colours
    LDX #0
pal:""")
rep("""; the start
    LDA #CX0
    STA CX
    LDA #CY0L
    STA CYL
    LDA #CY0H
    STA CYH
""", """; the start: the player at the entrance, falling (characterCreateEvent)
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
    JSR camera_snap
""")
rep("""    JSR flip
    LDA #CTRLON """, """    JSR flip
    LDA FRAMEC
    STA FLIPC
    LDA #CTRLON """)

# the step
rep("""main:
    LDA #1
    STA MARK
    JSR input
    JSR derive
    LDA #2
    STA MARK
    JSR frame_build""", """main:
    LDA #1
    STA MARK
    JSR pl_step
    STA PDONE
    JSR camera
    JSR pl_frame
    JSR derive
    LDA #2
    STA MARK
    JSR frame_build""")
rep("""    LDA FRAMES                ; the HUD every 8th frame
    AND #7""", """    LDA FRAMES                ; the HUD every 4th step
    AND #3""")
rep("""idl1:
    INC IDLO
    BNE idl1b
    INC IDHI
idl1b:
    BIT MSTAT
    BMI idl1
idl2:""", """idl1:                         ; two frames since the last flip (the bottom DLIs)
    INC IDLO
    BNE idl1b
    INC IDHI
idl1b:
    LDA FRAMEC
    SEC
    SBC FLIPC
    CMP #2
    BCC idl1
idl2:""")
rep("""    BIT MSTAT
    BPL idl2
    JSR flip
    LDA IDLO""", """    BIT MSTAT
    BPL idl2
    JSR flip
    LDA FRAMEC
    STA FLIPC
    LDA IDLO""")

# the player's sprite
rep("""build_spr:
    LDA CX
    CLC
    ADC #76
    STA SXL
    LDA #0
    ADC #0
    STA SXH
    LDA CYL
    CLC
    ADC #80
    STA SYL
    LDA CYH
    ADC #0
    STA SYH
    LDA #PL_GLO
    STA SGLO
    LDA #PL_PW
    STA SPW
    LDA #PL_PG
    STA SPG
    JSR spr_emit""", """build_spr:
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
    JSR spr_emit""")

# the bottom DLI counts frames
rep("""nmi_bot:
    LDA #$40
    STA DLIV
    PLA
    RTI""", """nmi_bot:
    LDA #$40
    STA DLIV
    INC FRAMEC                ; once a frame: the bottom zone's DLI
    PLA
    RTI""")

# the player's code
rep("""irq:
    RTI
""", """irq:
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
""")

(root / "src" / "game.asm").write_text(s)
print("src/game.asm written")
