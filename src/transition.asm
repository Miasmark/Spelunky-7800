; ==========================================================================
; The transition room (G3-9b; bank 0, after src/ghost.asm): oTransition, between levels.
; Entered from the level's end (lv_after: the exit's animation over, the next level's
; number in GLV); the next level starts when it returns. Its own screen, like the title's:
; 320A text in the font at $D000 (24 rows of 8 lines in the safe area; the
; original's y = 32 + 8 * row). The original's room (320 x 240): its y 32-224 is the 192
; lines shown.
;
; The room (G3-9d): 320C columns in MARIA's pages $B0 and $F0 (tools/roomart.py, which also
; makes the lists TNLSI and the DLL TNDLLI). Five DLIs (nmi_tn, src/game.asm) change the
; palettes down the screen. oPDummy walks from x 40, 2 a step; met by the damsel
; (oDamselKiss, if one was saved) it stands 30 steps at x 170: her kiss, a frame every two
; steps, the heart and sndKiss at its 14th step, "MY HERO!" after its 18th; at x 280 its
; exit, sPExit's frames 1-15 and sndSteps. The heart rises a line a step for 30 steps: drawn
; into MARIA's $5000 (zero otherwise), 16 lines by 4 bytes, a column block a zone.
;
; The icons (G3-9c): drawn once each into a bitmap, 320C, 48 bytes by 40 lines (x 88-279,
; y 72-111), kept in the CPU's RAM (TNBM: free between levels) to be read and in MARIA's
; (TNBMM: the characters' place, the next level's load fills it) to be shown. Line y is page
; TNBM + 7 - (y & 7), its byte b at 48 * ((y - 72) >> 3) + b: five zones of 8 lines in one
; set of 8 pages. The loot's lines (to y 90) take palettes 4-7, the kills' (from 91) 0-3.
;
; oTransition: alarm[1] at 30 steps drawLoot -2 -> -1 -> 0 (then 1 if hurried); alarm[0]
; from 10, every 3 steps (1 hurried), an icon: the loot first (each counter taken down
; by one: gold, emeralds, sapphires, rubies, nuggets, goldbar, goldbars, bigemeralds,
; bigsapphires, bigrubies, xdamsels, scarabs, idols), drawPosX from 100 + 4 an icon (past
; 272: 100, drawPosY + 2: 83, 85, 87, 83); then drawLoot 1 and the kills (bats, snakes,
; spiders, skeletons, cavemen, giantspiders, damselsKilled, shopkeepers) from 96, 91, + 8
; (past 232: 96, + 2: 91, 93, 95, 91); none left: drawLoot 2, alarm[0] stops. At drawLoot
; 2 moneyCount climbs to xmoney by 100 a step (at once hurried). Either button (attack,
; start): with drawLoot 2 and moneyCount at xmoney the next level, else it hurries.
; ==========================================================================
TNDLL      = $1800            ; the room's DLL, an empty list, the rows' lists (the game's
TNBLANK    = $1880            ;   list RAM: free between levels; sh_clear clears it after;
TNLS       = $1A00            ;   the lists, three pages)
TNTX       = $1900            ; the rows' glyph codes: 6 rows of 32 (31 shown)
TNROWS     = 6
TNBM       = $6000            ; the icons' bitmap, the CPU's copy (the level grid's place)
IKART      = $6800            ; the icons' planes, unpacked there from bank 6 (R4); the
                              ;   tables (IKW .. TNHB) after them, from bank 5 (R5)
TNBMM      = $C000            ; ... MARIA's $4000, as the CPU writes it
TNKP       = PTR3             ; (an icon's planes: the bits kept, the bits put)
TNDP       = MT0
TNDL       = $2160            ; drawLoot (signed: -2 .. 2)
TNA0       = $2161            ; alarm[0], alarm[1] (0: off)
TNA1       = $2162
TNPXL      = $2163            ; drawPosX
TNPXH      = $2164
TNPY       = $2165            ; drawPosY
TNIL       = $2166            ; isLoot, isKills
TNIK       = $2167
TNHU       = $2168            ; hurryup
TNM0       = $2169            ; moneyCount: six BCD digits, low byte first
TNM1       = $216A
TNM2       = $216B
TNPRV      = $216C            ; the buttons at the step before (bit 7 the first, 6 the second)
TNGO       = $216D            ; the next level now
TNSTP      = $216E            ; the room's steps (the harness's tap: written at each end)
TNPX       = $2176            ; oPDummy's left edge / 2 ((x - 8) / 2)
TNPF       = $2177            ; ... its frame: 0-5 running, 6 standing, 7 + sPExit's
TNPT       = $2178            ; ... its steps still to stand (0: walking)
TNPG       = $2179            ; ... leaving: sPExit's frame (0 not yet; 16: gone)
TNDM       = $217A            ; the damsel is there
TNKT       = $217B            ; her kiss's step (1-18; 0: none)
TNKD       = $217C            ; kissed ("MY HERO!")
TNHT       = $217D            ; the heart's step (1-30; 0: none)
TNSPR      = $216F            ; the newest icon's kind (a counter's number + 1; 0 none)
TNIX       = $2170            ; ... its x (low; x - 96 fits a byte), y
TNIY       = $2171
TNT0       = $2172            ; (temporaries)
TNT1       = $2173
TNT2       = $2174

tn_run:
    JSR snd_quiet             ; stopAllMusic
    JSR kl_add                ; the level's kills and saves (the icons use the counters up)
    LDA #$60                  ; DMA off while the lists are made
    STA CTRL
    LDA #SH_ICONS             ; the icons and the tables unpacked (bank 2), through $6000:
    JSR th_call               ;   so before the bitmap is cleared
    LDX #TNDLLN-1             ; the DLL and the rows' lists, from their images
tnr_d:
    LDA TNDLLI,X
    STA TNDLL,X
    DEX
    BPL tnr_d
    LDX #0
tnr_l:
    LDA TNLSI,X
    STA TNLS,X
    LDA TNLSI+256,X
    STA TNLS+256,X
    LDA TNLSI+512,X
    STA TNLS+512,X
    INX
    BNE tnr_l
    LDA #0
    STA TNBLANK
    STA TNBLANK+1
    LDX #191                  ; the rows blank (6 * 32 - 1)
tnr_t:
    STA TNTX,X
    DEX
    CPX #$FF
    BNE tnr_t
    STA BACKGRND              ; black; white and the bricks' browns in palettes 0-3,
    LDY #7                    ;   the loot's in 4-7 (4 gold: the title's); every
tnr_p:                        ;   colour of a palette alike
    TYA
    ASL A
    ASL A
    TAX
    LDA TNPAL,Y
    STA $21,X
    STA $22,X
    STA $23,X
    DEY
    BPL tnr_p
    JSR tn_bmclr
    LDA #$D0
    STA CHBASE
    LDA #>TNDLL
    STA DPPH
    LDA #<TNDLL
    STA DPPL
    LDA #$FE                  ; oTransition's create
    STA TNDL
    LDA #10
    STA TNA0
    LDA #30
    STA TNA1
    LDA #100
    STA TNPXL
    LDA #0
    STA TNPXH
    STA TNIL
    STA TNIK
    STA TNHU
    STA TNM0
    STA TNM1
    STA TNM2
    STA TNGO
    STA TNSTP
    STA TNSPR
    STA TNPF
    STA TNPT
    STA TNPG
    STA TNKT
    STA TNKD
    STA TNHT
    STA TNDS
    LDA #16
    STA TNPX
    LDA CNT+KC_XDAMSELS       ; (oTransition's create: she is there if one was saved)
    STA TNDM
    LDA #$C0                  ; (the DLIs' own way: nmi)
    STA DLIV
    LDA #SH_MUSTOP
    JSR th_call
    LDA #83
    STA TNPY
    JSR tm_new                ; (oTunnelMan)
    JSR tn_btn                ; (a button held from the level: not pressed)
    JSR tn_draw
    JSR tn_vb                 ; DMA on at a vertical blank
    LDA #$43                  ; DMA on, one-byte characters, 320A
    STA CTRL
tnr_s:                        ; a step every two frames
    JSR tn_frame
    JSR tn_frame
    JSR tn_step
    LDA TNGO
    BEQ tnr_s
    JSR tn_frame              ; DMA off, in the blank (the last list was text: the write
    LDA #$60                  ;   mode is 160A's again): the next level's load
    STA CTRL                  ; (the bitmap cleared: she has zeros above the characters)

; ---- the icons' bitmap, zero in both RAMs (8 pages) ----
tn_bmclr:
    LDA #0
    STA PTR
    STA PTR2
    LDA #>TNBM
    STA PTR+1
    LDA #>TNBMM
    STA PTR2+1
    LDX #8
    LDY #0
    TYA
tnbc_l:
    STA (PTR),Y
    STA (PTR2),Y
    INY
    BNE tnbc_l
    INC PTR+1
    INC PTR2+1
    DEX
    BNE tnbc_l
    RTS

; ---- the icon TNSPR (1 on) at TNIX, TNIY into the bitmap, over what is there: a pixel it
; doesn't cover stays, a pixel pair it lights takes its colour ----
tn_icon:
    LDX TNSPR
    DEX
    LDA IKOL,X                ; its planes: the kept bits', then the put bits'
    CLC
    ADC #<IKART
    STA TNKP
    LDA IKOH,X
    ADC #>IKART
    STA TNKP+1
    LDA IKW,X                 ; (width * height between them: 128 at most)
    STA TNT0
    LDA IKH,X
    STA TNT1
    TAY
    LDA #0
    CLC
tnic_m:
    ADC TNT0
    DEY
    BNE tnic_m
    ADC TNKP                  ; (no carry: the sum's 128 at most)
    STA TNDP
    LDA TNKP+1
    ADC #0
    STA TNDP+1
    LDA TNIX                  ; its byte: (x - 88) >> 2, and the kind's own
    SEC
    SBC #88
    LSR A
    LSR A
    CLC
    ADC IKX,X
    STA PTR
    LDA TNIY                  ; its line from y 72: the row of 8's 48 bytes, the page
    CLC
    ADC IKY,X
    SEC
    SBC #72
    PHA
    LSR A
    LSR A
    LSR A
    TAY
    LDA PTR
    CPY #0
    BEQ tnic_p
    CLC
tnic_z:
    ADC #48
    DEY
    BNE tnic_z
tnic_p:
    STA PTR
    STA PTR2
    PLA
    AND #7
    EOR #7
    ORA #>TNBM
    STA PTR+1
    EOR #$A0                  ; ($60 to $C0)
    STA PTR2+1
    LDX TNT1
tnic_r:                       ; a line
    LDY TNT0
    DEY
tnic_b:
    LDA (PTR),Y
    AND (TNKP),Y
    ORA (TNDP),Y
    STA (PTR),Y
    STA (PTR2),Y
    DEY
    BPL tnic_b
    DEX
    BEQ tnic_e
    LDA TNKP
    CLC
    ADC TNT0
    STA TNKP
    BCC tnic_d
    INC TNKP+1
    CLC
tnic_d:
    LDA TNDP
    ADC TNT0
    STA TNDP
    BCC tnic_n
    INC TNDP+1
tnic_n:
    DEC PTR2+1                ; the line below: a page down
    DEC PTR+1
    LDA PTR+1
    CMP #>TNBM
    BCS tnic_r
    LDA #$67                  ; (past the row of 8: the next one's top line)
    STA PTR+1
    LDA #$C7
    STA PTR2+1
    LDA PTR
    ADC #48
    STA PTR
    STA PTR2
    BCC tnic_r                ; (always: 240 bytes a page)
tnic_e:
    RTS

tn_vb:                        ; the next vertical blank's start
    BIT MSTAT
    BMI tn_vb
tnf_v:
    BIT MSTAT
    BPL tnf_v
    RTS
tn_frame:
    JSR tn_vb
    LDA #SH_SNDFRAME          ; the sound's frame
    JMP th_call

; ---- a step: the alarms (0, then 1), the step event, the draw ----
tn_step:
    INC TIMEL                 ; (oGame.time: the harness's clock, its script's keys)
    BNE tns_t
    INC TIMEH
tns_t:
    LDA TNA0
    BEQ tns_a1
    DEC TNA0
    BNE tns_a1
    JSR tn_al0
    LDA TNSPR                 ; (its icon, if it made one)
    BEQ tns_a1
    JSR tn_icon
tns_a1:
    LDA TNA1
    BEQ tns_b
    DEC TNA1
    BNE tns_b
    JSR tn_al1
tns_b:
    JSR tm_key                ; (the stick: his gift)
    JSR tn_btn                ; either button pressed
    BEQ tns_m
    LDA TMH                   ; (the tunnel man still to be answered: only hurry)
    BEQ tns_g
    LDA TMTK
    CMP #3
    BCC tns_hu
tns_g:
    LDA TNDL                  ; drawLoot 2, the money counted: the next level
    CMP #2
    BNE tns_hu
    JSR tn_mceq
    BNE tns_hu
    LDA #1
    STA TNGO
    BNE tns_m
tns_hu:
    LDA #1                    ; else hurry
    STA TNHU
tns_m:
    LDA TNDL                  ; drawLoot 2: moneyCount toward xmoney
    CMP #2
    BNE tns_d
    JSR tn_mceq
    BEQ tns_d
    LDA TNHU
    BNE tns_all
    SED                       ; xmoney - moneyCount over 100: 100 more
    SEC
    LDA XMON0
    SBC TNM0
    STA TNT0
    LDA XMON1
    SBC TNM1
    STA TNT1
    LDA XMON2
    SBC TNM2
    CLD
    BNE tns_100
    LDA TNT1
    CMP #2
    BCS tns_100
    CMP #1
    BNE tns_all
    LDA TNT0
    BEQ tns_all
tns_100:
    SED
    CLC
    LDA TNM1
    ADC #1
    STA TNM1
    LDA TNM2
    ADC #0
    STA TNM2
    CLD
    JMP tns_d
tns_all:
    LDA XMON0                 ; else all of it
    STA TNM0
    LDA XMON1
    STA TNM1
    LDA XMON2
    STA TNM2
tns_d:
    JSR tn_act
    JSR tn_draw
    LDX TNSTP                 ; (one write: a write tap sees INC's first, unchanged)
    INX
    STX TNSTP
    RTS

; ---- the buttons (two-button mode: bit 7 set held): A and TMAP, those pressed now: bit 7
; the first (start), bit 6 the second (attack) ----
tn_btn:
    LDA INPT1
    ASL A
    LDA INPT0
    ROR A
    AND #$C0
    TAX
    EOR TNPRV
    STX TNPRV
    AND TNPRV
    STA TMAP
    RTS

; ---- moneyCount = xmoney: Z set ----
tn_mceq:
    LDA TNM0
    CMP XMON0
    BNE tnq_r
    LDA TNM1
    CMP XMON1
    BNE tnq_r
    LDA TNM2
    CMP XMON2
tnq_r:
    RTS

; ---- alarm[1]: drawLoot + 1; still below 0: again in 30 (1 hurried) ----
tn_al1:
    INC TNDL
    LDA TNDL
    BPL tna1_r
    LDA #30
    LDX TNHU
    BEQ tna1_s
    LDA #1
tna1_s:
    STA TNA1
tna1_r:
    RTS

; ---- alarm[0]: the next icon (above) ----
tn_al0:
    LDA TNDL
    BNE tna0_k
    LDA TNPXH                 ; drawLoot 0: x past 272: 100, y + 2 (past 87: 83)
    BEQ tna0_m
    LDA TNPXL
    CMP #<273
    BCC tna0_m
    LDA #100
    STA TNPXL
    LDA #0
    STA TNPXH
    LDA TNPY
    CLC
    ADC #2
    CMP #88
    BCC tna0_y
    LDA #83
    BNE tna0_y
tna0_k:
    LDA TNPXH                 ; else x past 232: 96, y + 2 (past 95: 91)
    BNE tna0_k2
    LDA TNPXL
    CMP #233
    BCC tna0_m
tna0_k2:
    LDA #96
    STA TNPXL
    LDA #0
    STA TNPXH
    LDA TNPY
    CLC
    ADC #2
    CMP #96
    BCC tna0_y
    LDA #91
tna0_y:
    STA TNPY
tna0_m:
    LDA #0                    ; the icon (oSprite) at drawPos, no sprite yet
    STA TNSPR
    LDA TNPXL
    STA TNIX
    LDA TNPY
    STA TNIY
    LDA TNDL                  ; drawLoot below 0: nothing more
    BMI tna0_a
    LDX #0                    ; the loot, in its order
tna0_l:
    LDY TNLOOT,X
    BMI tna0_nl
    LDA CNT,Y
    BNE tna0_lt
    INX
    BNE tna0_l
tna0_lt:
    SEC
    SBC #1
    STA CNT,Y
    INY
    STY TNSPR
    LDA #1
    STA TNIL
    BNE tna0_a
tna0_nl:
    LDA TNDL                  ; no loot left: drawLoot 0 -> 1, at 96, 91
    BNE tna0_kl
    LDA #96
    STA TNPXL
    STA TNIX
    LDA #91
    STA TNPY
    STA TNIY
    LDA #1
    STA TNDL
tna0_kl:
    LDX #0                    ; the kills, in their order
tna0_kk:
    LDY TNKILL,X
    BMI tna0_nk
    LDA CNT,Y
    BNE tna0_kt
    INX
    BNE tna0_kk
tna0_kt:
    SEC
    SBC #1
    STA CNT,Y
    INY
    STY TNSPR
    LDA #1
    STA TNIK
    BNE tna0_a
tna0_nk:
    LDA #2                    ; none left: drawLoot 2, the icon gone
    STA TNDL
    LDA #0
    STA TNSPR
tna0_a:
    LDA TNDL                  ; drawPosX: + 4 (drawLoot 0), + 8 (1, 2)
    BMI tna0_re
    LDX #4
    CMP #0
    BEQ tna0_x
    LDX #8
tna0_x:
    TXA
    CLC
    ADC TNPXL
    STA TNPXL
    BCC tna0_re
    INC TNPXH
tna0_re:
    LDA TNDL                  ; again in 3 (1 hurried), till drawLoot 2
    CMP #2
    BEQ tna0_r
    LDA #3
    LDX TNHU
    BEQ tna0_s
    LDA #1
tna0_s:
    STA TNA0
tna0_r:
    RTS

; ---- the draw: the rows' text (oTransition's draw event) ----
; (each row written over itself and only its rest blanked, never cleared first: a step's
; draw may run into the picture, the heart's do, and cleared rows would flicker)
tn_draw:
    LDY #0                    ; row 0 (y 48, yellow): LEVEL n COMPLETED!
    LDA #<TNS_LEVEL
    LDX #>TNS_LEVEL
    JSR tn_puts
    LDX GLV
    DEX
    TXA
    JSR tn_dec8
    LDA #<TNS_COMP
    LDX #>TNS_COMP
    JSR tn_puts
    JSR tn_rest
    LDY #32                   ; row 1 (y 64): TIME  = m:ss / m2:ss2 (drawLoot over -2)
    LDA #<TNS_TIME
    LDX #>TNS_TIME
    JSR tn_puts
    LDA TNDL
    CMP #$FE
    BEQ tnd_l
    LDA LTM
    LDX LSTEPL
    STX TNT0
    LDX LSTEPH
    JSR tn_mss
    LDA #<TNS_SL2             ; (" / ")
    LDX #>TNS_SL2
    JSR tn_puts
    LDA GTM
    LDX GTL
    STX TNT0
    LDX GTH
    JSR tn_mss
tnd_l:
    JSR tn_rest
    LDY #64                   ; row 2 (y 80): LOOT  = (NONE: drawLoot 1 or 2, no loot)
    LDA #<TNS_LOOT
    LDX #>TNS_LOOT
    JSR tn_puts
    LDA TNDL
    BMI tnd_k
    BEQ tnd_k
    LDA TNIL
    BNE tnd_k
    LDA #<TNS_NONE
    LDX #>TNS_NONE
    JSR tn_puts
tnd_k:
    JSR tn_rest
    LDY #96                   ; row 3 (y 96): KILLS = (NONE: drawLoot 2, no kills)
    LDA #<TNS_KILLS
    LDX #>TNS_KILLS
    JSR tn_puts
    LDA TNDL
    CMP #2
    BNE tnd_m
    LDA TNIK
    BNE tnd_m
    LDA #<TNS_NONE
    LDX #>TNS_NONE
    JSR tn_puts
tnd_m:
    JSR tn_rest
    LDY #128                  ; row 4 (y 112): MONEY = $moneyCount / $money (drawLoot 2)
    LDA #<TNS_MONEY
    LDX #>TNS_MONEY
    JSR tn_puts
    LDA TNDL
    CMP #2
    BNE tnd_r
    LDA #4                    ; $
    JSR tn_pc
    LDA TNM2
    LDX TNM1
    STX TNT1
    LDX TNM0
    JSR tn_bcd
    LDA #<TNS_SLASH
    LDX #>TNS_SLASH
    JSR tn_puts
    LDA MONEY2
    LDX MONEY1
    STX TNT1
    LDX MONEY0
    JSR tn_bcd
tnd_r:
    JSR tn_rest
    LDY #160                  ; row 5 (y 216, from x 128): MY HERO! (kissed; the tunnel
    LDA TMH                   ;   man there: his talk alone)
    BEQ tnd_h
    JMP tm_text
tnd_h:
    LDA TNKD
    BEQ tn_rest
    LDA #<TNS_HERO
    LDX #>TNS_HERO
    JSR tn_puts

; ---- the row's rest from Y (its place in the rows, 32 each) blank ----
tn_rest:
    LDA #0
    STA TNTX,Y
    INY
    TYA
    AND #31
    BNE tn_rest
    RTS

; ---- the people, a step: the heart, the damsel's kiss, then oPDummy; their headers ----
tn_act:
    LDA TNHT                  ; the heart: up a line, its frames in turn, 30 steps
    BEQ tnc_k
    INC TNHT
    JSR tn_heart
tnc_k:
    LDA TNKT                  ; the kiss: its 14th step the heart, after the 18th kissed
    BEQ tnc_p
    INC TNKT
    LDA TNKT
    CMP #14
    BNE tnc_k2
    LDA #1
    STA TNHT
    JSR tn_heart
    LDA #SN_KISS
    JSR sfx_req
tnc_k2:
    LDA TNKT
    CMP #19
    BNE tnc_p
    LDA #0
    STA TNKT
    INC TNKD
tnc_p:
    LDA TNPG                  ; leaving: the next frame, then gone
    BEQ tnc_w
    CMP #16
    BEQ tnc_dj
    INC TNPG
    CLC
    ADC #8                    ; (7 + its frame, one on)
    STA TNPF
    BNE tnc_dj
tnc_w:
    LDA TNPT                  ; standing
    BEQ tnc_m
    BMI tnc_dj                ; (before the tunnel man: till he is answered)
    DEC TNPT
    BNE tnc_d
    LDA TNPS                  ; (sRunLeft's image_index as he stopped)
    STA TNPF
    JMP tnc_go
tnc_m:
    LDA TNPX
    CMP #136                  ; x 280: the exit
    BNE tnc_s
    LDX TNPF                  ; (sPExit from the walk's image_index: 0, or 1 past the
    INX                       ;   tunnel man)
    STX TNPG
    TXA
    CLC
    ADC #7
    STA TNPF
    LDA #SN_STEPS
    JSR sfx_req
tnc_dj:
    JMP tnc_d
tnc_s:
    CMP #TMPX                 ; the tunnel man there, not met yet: he talks
    BNE tnc_s2
    LDA TMH
    BEQ tnc_go
    LDA TMTK
    BNE tnc_go
    INC TMTK
    LDA #6
    STA TNPF
    LDA #$FF
    STA TNPT
    BNE tnc_d
tnc_s2:
    CMP #81                   ; x 170, the damsel there: she kisses
    BNE tnc_go
    LDA TNDM
    BEQ tnc_go
    LDA TNPF
    STA TNPS
    LDA #30
    STA TNPT
    LDA #6
    STA TNPF
    LDA #1
    STA TNKT
    BNE tnc_d
tnc_go:
    INC TNPX
    LDX TNPF
    INX
    CPX #6
    BCC tnc_f
    LDX #0
tnc_f:
    STX TNPF
tnc_d:                        ; the headers: his frame and place (gone: off the screen)
    JSR tm_step               ; (first oTunnelMan's step)
    LDX TNPF
    LDY TNPX
    LDA TNPG
    CMP #16
    BNE tnc_d1
    LDX #0
    LDY #168
tnc_d1:
    LDA TNFLO,X
    STA TNLPL
    LDA TNFHI,X
    STA TNLPL+2
    STY TNLPL+3
    LDY #168                  ; hers: 23 + the kiss's frame (1 + (its step - 1) / 2; 0)
    LDA TNDM
    BEQ tnc_d3
    LDY #88
    LDA TNKT
    BEQ tnc_d2
    CLC
    ADC #1
    LSR A
tnc_d2:
    CLC
    ADC #23
    TAX
    LDA TNFLO,X
    STA TNLDM
    LDA TNFHI,X
    STA TNLDM+2
tnc_d3:
    STY TNLDM+3
    LDA #24                   ; Kali's ball and chain, if he has one (bank 5: kb_rs)
    JMP b5_call

; ---- the heart at its step TNHT: its 16 lines into MARIA's $5000 (line y at page $50 + 15
; - (y & 15), column 4 * ((y - 128) >> 4)), from line 169 - TNHT; its own last line is blank,
; so it wipes what it leaves. Step 31: blank, and none ----
tn_heart:
    LDX #0
    LDA TNHT
    CMP #31
    BCC tnh_a
    LDX #128                  ; (the blank one: after the two)
    BNE tnh_b
tnh_a:
    LSR A
    BCC tnh_b                 ; (frame 1 on its odd steps)
    LDX #64
tnh_b:
    LDA #41                   ; its first line from y 128
    SEC
    SBC TNHT
    STA TNT0
    LDA #0
    STA PTR
    LDA #16
    STA TNT1
tnh_l:
    LDA TNT0
    AND #15
    EOR #$DF                  ; (the CPU's $D0 + 15 - it)
    STA PTR+1
    LDA TNT0
    LSR A
    LSR A
    AND #$FC
    TAY
    LDA #4
    STA TNT2
tnh_c:
    LDA TNHB,X
    STA (PTR),Y
    INX
    INY
    DEC TNT2
    BNE tnh_c
    INC TNT0
    DEC TNT1
    BNE tnh_l
    LDA TNHT
    CMP #31
    BCC tnh_r
    LDA #0
    STA TNHT
tnh_r:
    RTS

; ---- the string at X:A (glyph codes, $FF ends) at the row's place Y; Y moves on ----
tn_puts:
    STA PTR3
    STX PTR3+1
    STY TNT2
    LDY #0
tnp_l:
    LDA (PTR3),Y
    CMP #$FF
    BEQ tnp_e
    INY
    STY TNT1
    LDY TNT2
    STA TNTX,Y
    INY
    STY TNT2
    LDY TNT1
    JMP tnp_l
tnp_e:
    LDY TNT2
    RTS

; ---- one glyph at Y, Y + 1 ----
tn_pc:
    STA TNTX,Y
    INY
    RTS

; ---- A in decimal, no leading zeros (string()) ----
tn_dec8:
    LDX #0                    ; hundreds
tnd8_h:
    CMP #100
    BCC tnd8_t
    SBC #100
    INX
    BNE tnd8_h
tnd8_t:
    STA TNT1
    TXA
    BEQ tnd8_t0
    CLC
    ADC #16
    JSR tn_pc
    LDX #$80                  ; (a hundreds digit shown: the tens always)
    BNE tnd8_t1
tnd8_t0:
    LDX #0
tnd8_t1:
    STX TNT2
    LDA TNT1
    LDX #0                    ; tens
tnd8_tl:
    CMP #10
    BCC tnd8_o
    SBC #10
    INX
    BNE tnd8_tl
tnd8_o:
    STA TNT1
    TXA
    ORA TNT2
    BEQ tnd8_on
    TXA
    CLC
    ADC #16
    JSR tn_pc
tnd8_on:
    LDA TNT1                  ; ones
    CLC
    ADC #16
    JMP tn_pc

; ---- m:ss: A the minutes, X:TNT0 the steps past them (below 2000); the seconds
; floor(30 * steps / 1000) = floor(3 * steps / 100), two digits ----
tn_mss:
    STX TNT1                  ; (steps high)
    PHA
    LDA TNT0                  ; 3 * steps (to 5997)
    ASL A
    STA TNT2
    LDA TNT1
    ROL A
    TAX
    LDA TNT2
    CLC
    ADC TNT0
    STA TNT0
    TXA
    ADC TNT1
    STA TNT1
    LDX #0                    ; / 100
tnms_l:
    LDA TNT0
    SEC
    SBC #100
    STA TNT2
    LDA TNT1
    SBC #0
    BCC tnms_d
    STA TNT1
    LDA TNT2
    STA TNT0
    INX
    BNE tnms_l
tnms_d:
    STX TNT0                  ; (the seconds)
    PLA
    JSR tn_dec8
    LDA #26                   ; :
    JSR tn_pc
    LDA TNT0
    LDX #0
tnms_t:
    CMP #10
    BCC tnms_o
    SBC #10
    INX
    BNE tnms_t
tnms_o:
    STA TNT1
    TXA
    CLC
    ADC #16
    JSR tn_pc
    LDA TNT1
    CLC
    ADC #16
    JMP tn_pc

; ---- six BCD digits (A high, TNT1, X low) at Y, no leading zeros ("0" for none) ----
tn_bcd:
    STX TNT0                  ; (TNT0 low, TNT1, TNT2 high)
    STA TNT2
    LDA #0
    STA PTR3                  ; (a digit shown)
    LDX #2
tnb_l:
    LDA TNT0,X
    PHA
    LSR A
    LSR A
    LSR A
    LSR A
    JSR tnb_dg
    PLA
    AND #$0F
    CPX #0
    BNE tnb_n
    INC PTR3                  ; (the last digit always)
tnb_n:
    JSR tnb_dg
    DEX
    BPL tnb_l
    RTS
tnb_dg:
    CMP #0
    BNE tnb_s
    LDA PTR3
    BEQ tnb_r
    LDA #0
tnb_s:
    INC PTR3
    CLC
    ADC #16
    STA TNTX,Y
    INY
tnb_r:
    RTS

; ---- the tables ----
TNLOOT:                       ; the loot's counters, in oTransition's order
    .byte 0,4,6,8,1,2,3,5,7,9,KC_XDAMSELS,KC_SCARABS,KC_IDOLS,$FF
TNKILL:                       ; the kills'
    .byte KC_BATS,KC_SNAKES,KC_SPIDERS,KC_SKELETONS,KC_CAVEMEN,KC_GIANTSPIDERS
    .byte KC_DAMSELSKILLED,KC_SHOPKEEPERS,$FF
TNS_LEVEL:
    .byte $2C,$25,$36,$25,$2C,$00,$FF
TNS_COMP:
    .byte $00,$23,$2F,$2D,$30,$2C,$25,$34,$25,$24,$01,$FF
TNS_TIME:
    .byte $34,$29,$2D,$25,$00,$00,$1D,$00,$FF
TNS_LOOT:
    .byte $2C,$2F,$2F,$34,$00,$00,$1D,$00,$FF
TNS_KILLS:
    .byte $2B,$29,$2C,$2C,$33,$00,$1D,$00,$FF
TNS_MONEY:
    .byte $2D,$2F,$2E,$25,$39,$00,$1D,$00,$FF
TNS_NONE:
    .byte $2E,$2F,$2E,$25,$FF
TNS_SLASH:
    .byte $00,$0F,$00,$04,$FF
TNS_SL2:
    .byte $00,$0F,$00,$FF
TNS_HERO:
    .byte $2D,$39,$00,$28,$25,$32,$2F,$01,$FF
