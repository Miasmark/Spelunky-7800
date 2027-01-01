;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
; The shell (bank 2 of the CPU's half): what runs only at the boot, on the title
; and at a level's start, out of the fixed bank. docs/GAME.md "Banks".
;
; Called through the fixed bank's sh_go (A = the entry's offset below), which puts
; this bank in (CURBANK) and jumps; each entry returns to sh_go's caller. Nothing
; here switches banks: the copies from bank 0 go through the fixed bank's bank_copy,
; which puts this bank back. MARIA reads none of this bank: during a load her DMA
; is off, and the title draws from her fixed half and console RAM.
;
; Assembled by stbuild.py after the fixed bank, with its symbols (none redefined);
; then src/things.asm, the unpackers (tools/pack.py: pk_runs, pk_lz) and its tables (the
; palettes, the HUD's headers, the title's list, the packed RAM tables TABPK and the
; area's packed sprite image SPRPK).
PKSRC      = PTR2             ; (the unpackers' pointers: free during a load)
PKDST      = PTR
PKREF      = MT0
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

    .org $8000
    JMP sh_boot               ; SH_BOOT   $00
    JMP sh_title              ; SH_TITLE  $03
    JMP sh_clear              ; SH_CLEAR  $06
    JMP sh_copy               ; SH_COPY   $09
    JMP sh_start              ; SH_START  $0C
    JMP tr_step               ; SH_TRSTEP $0F (play time: src/things.asm)
    JMP tr_body               ; SH_TRBODY $12
    JMP tr_make               ; SH_TRMAKE $15
    JMP im_keys               ; SH_IMKEYS $18 (src/items.asm)
    JMP im_use                ; SH_IMUSE  $1B
    JMP im_hold               ; SH_IMHOLD $1E
    JMP im_cvp                ; SH_IMCVP  $21
    JMP im_lock               ; SH_IMLOCK $24
    JMP en_held               ; SH_ENHELD $27
    JMP im_exit               ; SH_IMEXIT $2A
    JMP im_carry              ; SH_IMCARRY $2D
    JMP snd_fill              ; SH_SNDFILL $30 (src/sound.asm)
    JMP snd_start             ; SH_SNDSTART $33
    JMP im_gone               ; SH_IMGONE $36 (an item's slot gone: slot X)
    JMP im_free               ; SH_IMFREE $39 (a shopkeeper angered: the shop's bags free)
    JMP im_mkq                ; SH_IMMAKE $3C (an item of kind IMQK at IMQ: the shotgun)
    JMP im_prize              ; SH_PRIZE $3F (the dice house's prize won: a seven)
    JMP snd_frame             ; SH_SNDFRAME $42 (the transition room's sound)
    JMP MU_STOP               ; SH_MUSTOP $45
    JMP shop_art              ; SH_SPARK $48 (a level's start: the shop's art, the sparkle)
    JMP sh_icons              ; SH_ICONS $4B (the level-complete room's icons unpacked)
    JMP im_hurt               ; SH_IMHURT $4E (hurt with a thing held: it flies off)

; ---- the boot: the two buttons, RAM and MARIA's RAM cleared, the preloaded level and
; the tables, POKEY; a test's seed. A = 1: on to the title; 0: a new game ----
sh_boot:
    LDA #0                    ; the RAM no mirror covers, $2000-$203F and $2100-$213F (the
    LDX #$3F                  ;   sound ring, the music player, CARRY, DMSAVED, SKCRIME):
sb_z:                         ;   sh_clear leaves it to keep across a load, so zero it once
    STA $2000,X               ;   here (MU_MUTE $2131 is never written: power-on junk there
    STA $2100,X               ;   muted voices)
    DEX
    BPL sb_z
    LDA #$40                  ; the CPU's bank RAM, $4000-$7FFF, zero too: MAME starts it at
    LDX #64                   ;   zero, a flash cart with what was there (the slots' ECFL,
    JSR sc_pages              ;   the foot's re-check, ENVG, the builder's STK, the view's
    LDA #SHELL                ;   key were read before written); CURBANK ($4DDB) again
    STA CURBANK
    LDA #$80                  ; the banked calls' jumps: their high bytes, for good
    STA A2V+1
    LDA #$9D
    STA A2W+1
    LDA #0
    STA SWCHB                 ; the two buttons: port B bit 2 an output, low (port 1)
    LDA #$04
    STA CTLSWB
    JSR sh_clear
    LDA #$C0                  ; MARIA's RAM, all zero (the CPU writes it through $C000-$FFFF)
    LDX #64
    JSR sc_pages
    JSR sh_copy               ; the preloaded level and the tables (bank 0)
    LDA #LVGEN                ; a generated level: POKEY's RANDOM at the title's press (its
    BEQ sb_new                ;   counters start alike at every boot), or a test's seed
    LDA #3                    ; POKEY out of its reset: the counters run
    STA SKCTL
    LDA #GSFIX
    BNE sb_fix
    LDA #162                  ; the saved records (src/save.asm)
    JSR b0_call
    LDA #1
    RTS
sb_fix:
    LDA #GSEED0
    STA XS0
    LDA #GSEED1
    STA XS1
    LDA #GSEED2
    STA XS2
    LDA #GSEED3
    STA XS3
sb_new:
    LDA #0
    RTS

; ---- the zero page (from $40) and the lists' RAM ($1800-$1FFF, $2200-$27FF: $2000-$21FF
; holds the zero page and stack mirrors), cleared ----
sh_clear:
    LDA #0
    LDX #$40
sc_z:
    STA $00,X
    INX
    BNE sc_z
    LDA #$18                  ; the lists' RAM: $1800-$1FFF and $2200-$27FF
    LDX #8
    JSR sc_pages
    LDA #$22
    LDX #6
    JSR sc_pages
    LDA #$D0                  ; MARIA's $5000-$5FFF and $7000-$7FFF zero (a straddling
    LDX #16                   ;   sprite of the RAM block reads them; the map's rows
    JSR sc_pages              ;   come after)
    LDA #$F0
    LDX #16
    JSR sc_pages
    LDA #<SPR6                ; the area's sprite block, packed in bank 6 (R1): unpacked
    STA PTR2                  ;   to the CPU's $6800 (the level's own RAM, made again after
    LDA #>SPR6                ;   this), then its 16 pages to MARIA's $6000 (the CPU writes
    STA PTR2+1                ;   her RAM through $E000)
    LDX #SPRPG
    LDA #$68
    LDY #0
    JSR sh_unpk
    LDA #$E0
sh_mar:                         ; 16 pages from the CPU's $6800 to MARIA's page A - $80
    STA PTR+1
    LDA #0
    STA PTR2
    STA PTR
    LDA #$68
    STA PTR2+1
    LDX #16
    JMP bank_copy

; ---- the level-complete room's icons, from bank 6 to the CPU's $6800 (IKART), then its
; tables (TNLSI on), from bank 5 to where the icons end (R5) ----
sh_icons:
    LDA #<IK6
    STA PTR2
    LDA #>IK6
    STA PTR2+1
    LDX #IKNPG
    LDA #$68
    LDY #0
    JSR sh_unpk
    LDA #5
    STA BCB
    LDA #<RM5
    STA PTR2
    LDA #>RM5
    STA PTR2+1
    LDX #RM5PG
    LDA #>RMTAB
    LDY #<RMTAB
    JMP sh_unpb

; ---- the ghost's frames (R5), packed in two blocks in bank 6: to the CPU's $65B8 and
; $7200, which nothing uses in play (between GGRID and GFLG, and past LVABUF; the
; generator's clear runs over them, so after it). Through the lists' RAM, $2200: DMA is
; off, and it is zero again after ----
sh_ghost:
    LDA #6
    STA BCB
    LDA #<GH6
    STA PTR2
    LDA #>GH6
    STA PTR2+1
    LDA #0
    STA PTR
    LDA #$22
    STA PTR+1
    LDX #GH6PG
    JSR bank_copy
    LDA #0
    STA PKSRC
    LDA #$22
    STA PKSRC+1
    LDA #<GHR0
    STA PKDST
    LDA #>GHR0
    STA PKDST+1
    JSR pk_lz
    INC PKSRC                 ; (past the end mark, never a page's last byte: stbuild.py
    LDA #<GHR1                ;   asserts it)
    STA PKDST
    LDA #>GHR1
    STA PKDST+1
    JSR pk_lz
    LDA #$22
    LDX #GH6PG
    JMP sc_pages

; ---- X pages at (PTR2) in bank 6, packed (lz): through the CPU's $6000 (8 pages at most:
; free during a load), unpacked to page A, low byte Y ----
sh_unpk:
    PHA
    LDA #6
    STA BCB
    PLA
sh_unpb:                        ; (bank BCB)
    PHA
    TYA
    PHA
    JSR s2_p60                ; PTR = $6000
    JSR bank_copy
    LDA #0
    STA PKSRC
    LDA #$60
    STA PKSRC+1
    PLA
    STA PKDST
    PLA
    STA PKDST+1
    JMP pk_lz
sc_pages:                       ; X pages from page A (the CPU's), zero
    STA PTR+1
    LDA #0
    STA PTR
    TAY
scp_l:
    STA (PTR),Y
    INY
    BNE scp_l
    INC PTR+1
    DEX
    BNE scp_l
    RTS

; ---- the preloaded level (--fixed) and the tables, from bank 0: the characters (16
; pages to MARIA's $4000), the map (6 to her $6000), the logic map (6 to $4000), the RAM
; tables (TABPG to TABRAM) ----
sh_copy:
    LDA #LVGEN                ; (a generated level: only the tables)
    BEQ shc_pre
    JMP shc_tab
shc_pre:
    LDA #PREB                 ; (the test cart's image: bank 5 from $8000; the
    STA BCB                   ;   characters and the level's block packed, R4)
    LDA #<CHRSRC
    STA PTR2
    LDA #>CHRSRC
    STA PTR2+1
    LDX #CHRPG
    LDA #$68
    LDY #0
    JSR sh_unpb
    LDA #$C0
    JSR sh_mar
    LDA #<MAPSRC              ; the map: to the CPU's $7000 first (the generator's RAM,
    STA PTR2                  ;   filled again below), then a row a page to MARIA's
    LDA #>MAPSRC              ;   $50D6
    STA PTR2+1
    LDX #MAPPG                ; (packed, as the others)
    LDA #$70
    LDY #0
    JSR sh_unpb
    JSR s2_p60                ; PTR = $7000
    LDA #$70
    STA PTR+1
    LDA #$D6
    STA PTR2
    LDA #$D0
    STA PTR2+1
    LDX #MAPROWS
shm_r:
    LDY #0
shm_c:
    LDA (PTR),Y
    STA (PTR2),Y
    INY
    CPY #MAPCOLS
    BNE shm_c
    LDA PTR
    CLC
    ADC #MAPCOLS
    STA PTR
    BCC shm_n
    INC PTR+1
shm_n:
    INC PTR2+1
    DEX
    BNE shm_r
    LDA #<LMSRC
    STA PTR2
    LDA #>LMSRC
    STA PTR2+1
    LDX #LMPG                 ; (the logic map, packed too, to $4000)
    LDA #$40
    LDY #0
    JSR sh_unpb
    LDA #<LBSRC               ; the level's block, packed in bank 5 too, to TABRAM
    STA PTR2
    LDA #>LBSRC
    STA PTR2+1
    LDX #LBPG
    LDA #>TABRAM
    LDY #<TABRAM
    JSR sh_unpb
shc_tab:
    LDA #<TAB6                ; the tables' constants, packed in bank 6, to TABDST (O13)
    STA PTR2
    LDA #>TAB6
    STA PTR2+1
    LDX #TABPKPG
    LDA #>TABDST
    LDY #<TABDST
    JSR sh_unpk
    LDA #LVGEN                ; a preloaded level: its play state from bank 5 at PSTSRC
    BNE shc_r                 ;   (the generator's RAM, the overlays, the builder's tables)
    LDA #PREB
    STA BCB
    LDA #0
    STA PTR2
    STA PTR
    LDA #>PSTSRC
    STA PTR2+1
    LDA #$60
    STA PTR+1
    LDX #32
    JSR bank_copy
    LDA #$46
    STA PTR+1
    LDX #3
    JSR bank_copy
    LDA #$4A
    STA PTR+1
    LDX #1
    JSR bank_copy
shc_r:
    RTS

; ---- the title: the licence's notice (320A text, the font and the lines in MARIA's
; fixed half at $D000, the list copied to $1800, no DLIs) until the button is pressed;
; the press stirs the generator's numbers from POKEY's RANDOM ----
sh_title:
    LDA #$60                  ; DMA off while the list is set up
    STA CTRL
    LDA #6                    ; the title's list: a page from bank 6 to $1800 (O13)
    STA BCB
    LDA #<TTL6
    STA PTR2
    LDA #>TTL6
    STA PTR2+1
    LDA #0
    STA PTR
    LDA #$18
    STA PTR+1
    LDX #1
    JSR bank_copy
    LDA #0
    STA BACKGRND
    LDA #$0F                  ; palette 0 white, palette 1 gold (320A: every colour of
    STA $21                   ;   the palette set alike)
    STA $22
    STA $23
    LDA #$1A
    STA $25
    STA $26
    STA $27
    LDA #$D0
    STA CHBASE
    LDA #>$1800
    STA DPPH
    LDA #<$1800
    STA DPPL
st_v1:                        ; DMA on at a vertical blank
    BIT MSTAT
    BMI st_v1
st_v2:
    BIT MSTAT
    BPL st_v2
    LDA #$43                  ; DMA on, one-byte characters, 320A
    STA CTRL
    LDA #1                    ; the title's song (snd_quiet emptied the rings; level_new
    JSR snd_song              ;   quiets the chips after the press)
st_w1:                        ; the buttons up, then either pressed (two-button mode:
    JSR st_frame              ;   bit 7 set while held), the sound a frame
    LDA INPT0
    ORA INPT1
    BMI st_w1
st_w2:
    JSR st_frame
    LDA SWCHB                 ; SELECT: the high scores, the title again
    AND #2
    BNE st_w3
    LDA #159
    JSR b0_call
    JMP sh_title
st_w3:
    LDA INPT0
    ORA INPT1
    BPL st_w2
    LDA RANDOM
    EOR XS0
    STA XS0
    LDA RANDOM
    EOR XS1
    STA XS1
    LDA RANDOM
    EOR XS2
    STA XS2
    LDA RANDOM
    EOR XS3
    STA XS3
    RTS
st_frame:                     ; the next vertical blank, then the sound's frame
    BIT MSTAT
    BMI st_frame
stf_v:
    BIT MSTAT
    BPL stf_v
    JMP snd_frame

; ---- a level's start, its state: the colours (the title changes some), the level's
; time, the player at the entrance, falling (characterCreateEvent), the push blocks,
; the HUD's headers (zone 0 of both sets, $1900 and $2200; the frame builder steps over
; them) and its icons and values ----
sh_start:
    JSR sh_ghost
    LDX #0
ss_pal:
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
    BNE ss_pal
    LDA #BGCOL
    STA BACKGRND
    LDA #0
    STA LSTEPL
    STA LSTEPH
    STA LTM
    STA XMON0                 ; (global.xmoney: oLevel's create)
    STA XMON1
    STA XMON2
    STA DTIME
    STA PEXIT
    LDA #GSTART               ; (a test's own start, on a generated level)
    BEQ ss_ent
    LDA #<PX0
    STA LVPX0
    LDA #>PX0
    STA LVPX0+1
    LDA #<PY0
    STA LVPY0
    LDA #>PY0
    STA LVPY0+1
ss_ent:
    LDA LVPX0
    STA PXL
    LDA LVPX0+1
    STA PXH
    LDA LVPY0
    STA PYL
    LDA LVPY0+1
    STA PYH
    LDA #ST_FALL
    STA PST
    STA PST1
    STA PST2
    LDA #0                    ; holding nothing; whoaTimer at its most
    STA HOLD
    LDA #30
    STA WHOAT
    LDA #0                    ; no hurt yet; not whipping or running; no whip
    STA WFRONT
    STA WPRE
    STA CANTJ
    STA WHIP
    STA RUNH
    STA RUNK
    STA INVINC
    STA BLINK
    STA ANIML                 ; (image_index 0, image_speed 1: a new instance's)
    STA ANIMH
    STA IMSL
    LDA #1
    STA IMSH
    LDA #0
    STA STUNNED
    STA DEAD
    STA PFIRE                 ; (firing 0)
    STA BOWN                  ; (the bow not drawn)
    STA WALLH                 ; (wallHurt 0)
    STA PBET                  ; (no bet: oPlayer1's, made again each level)
    STA PBET+1
    STA JPFUEL                ; (G5: no fuel, nothing open)
    STA KJUMPED
    STA CAPEO
    STA PARAO
    STA PARAU
    STA JPALM
    STA TIKIT                 ; (no tiki armed, no boulder, no hole)
    STA BLS
    STA TIKIH
    STA KALIT                 ; (the Kali head: no alarm, no hole; no defile under way)
    STA FBF                   ; (the fake bones: not looked for yet, none rising)
    STA FBE
    STA GHS                   ; (no ghost yet; the level's time: 0, a test's SPL_LTIME)
    STA GHE
    LDA #GSLTL
    STA GXTL
    LDA #GSLTH
    STA GXTH
    LDA #0
    STA KALIH
    STA KBUSY
    STA BLCOL
    STA STUNT
    STA FALLT
    STA BOUNCED
    STA BLTOG
    STA KRAW
    STA CLSN
    STA SBN
    STA PCRCK
    LDA #$FF                  ; (vgrav: no run yet)
    STA PSTRT
    STA BPSH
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
    LDA #GLRL                 ; the level stream (gmrun.LEVEL_SEED $ACE1; tests:
    LDX #GLRH                 ;   SPL_LRSEED); no things yet. A real game (GLRV):
    LDY #GLRV                 ;   the generator's state after the level instead, so
    BEQ ss_lr                 ;   each level's first rolls differ (the original's
    LDA XS0                   ;   random runs on across levels; D12). Bit 0 set:
    ORA #1                    ;   the LFSR can't be zero
    LDX XS1
ss_lr:
    STA LRNL
    STX LRNH
    LDA #0
    STA NITEM
    STA BURN
    STA PHIDE
    STA RCNT
    STA VIEWC
    STA SPKF
    STA TTN
    STA TTINIT
    LDA #$FF                  ; the push blocks (src/blocks.asm)
    STA BSKIP
    LDA #21
    JSR b0_call
    LDY #0                    ; the HUD's headers
ss_h:
    LDA HUDHDR,Y
    STA $1900,Y
    STA $2200,Y
    INY
    CPY #HUDHN
    BNE ss_h
    LDA #HUDDBG
    BNE ss_hud
    LDA #22                   ; the heart, the bomb, the rope, the dollar (characters
    STA HUDMAP                ;   11-14)
    LDA #24
    STA HUDMAP+3
    LDA #26
    STA HUDMAP+6
    LDA #28
    STA HUDMAP+9
ss_hud:
    LDA #$FF                  ; (its small icons: to write)
    STA HUEQ+1
    LDA #9                  ; the HUD (bank 0)
    JMP b0_call

; ---- the tables (stbuild.py: PALS, HUDHDR, TITLEIMG) follow ----
