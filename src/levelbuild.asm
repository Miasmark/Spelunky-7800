;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
; The level builder (bank 6 of the CPU's half): from what the level generator
; (bank 5, src/gen.asm) leaves in the CPU's bank RAM to what a level is drawn and
; played from. tools/levelbuild.py is its model, and tools/lbcmp.py compares the
; two byte for byte.
;
; In:  the generator's grid (GGRID), flags (GFLG), things (GOFF), solids (GSOL)
;      and extras (GEXT).
; Out: MARIA's RAM (written through $C000-$FFFF): the characters ($4000-$4FFF:
;      the digits 1-16, then a character for each distinct stack of visible
;      layers, in the order the rows meet them) and the map ($6000);
;      the CPU's: the logic map ($4000) and the level's block (TABRAM: the
;      start, the counts, the palette runs, the still sprites by y, the push
;      blocks, the enemies' slots).
;
; Runs with MARIA's DMA off (a load: pure CPU time). Uses zero page $80-$8B (the
; frame builder's, rebuilt every frame) and, as work space, the CPU's bank RAM
; $4600-$4D3F (the slots' room before en_init) and $7E00-$7E3F (the generator's
; room path, done with).
;
; Its equates (the generator's, the level's block, the templates) come first and
; its tables (the area's layers and the things' sprites) after it, from
; levelbuild.builder_lines().
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

MAPW       = $D0D6            ; MARIA's map ($50D6: row r at + 256 r), as the CPU writes it
LMAP       = $4000            ; the logic map (the CPU's)

Z0         = $80              ; pointers: the grid's row, the things
Z1         = $82              ;   the flags' row
Z2         = $84              ;   the map's row (MARIA)
Z3         = $86              ;   the logic map's row
ZA         = $88              ;   a layer's bytes; the runs; a grid row
ZB         = $8A              ;   a character's bytes (MARIA)

OVY        = $4600            ; the overlays: row, column, layer (256 each)
OVX        = $4700
OVL        = $4800
RL0        = $4900            ; a row's stacks: layer k of column x at RL0 + 48 k + x
RCNT       = $49C0            ; ... how many
RPAL       = $49F0            ; ... the character's palette ($FF: empty)
STK        = $4A20            ; the stack being resolved (4)
SINGLE     = $4A40            ; a one-layer stack's character, by layer (64; 0: none yet)
CPAL       = $4A80            ; a character's palette (128) (both kept through play)
MS0        = $4C80            ; the deeper stacks seen: layer k at MS0 + 32 k (32 of them)
MSN        = $4D00            ; ... their depth
MSC        = $4D20            ; ... their character

NOV        = $7E00            ; overlays
NCH        = $7E01            ; the next character
NMS        = $7E02            ; deeper stacks seen
BY         = $7E03            ; the row
BX         = $7E04            ; the column
BL         = $7E05            ; a layer
BR         = $7E06            ; its rank
BC         = $7E07            ; a stack's depth
PS0L       = $7E08            ; the stack's pull in palette 0
PS0H       = $7E09
PS1L       = $7E0A            ; ... in palette 1
PS1H       = $7E0B
BP         = $7E0C            ; a palette
BN         = $7E0D            ; a character
CUR        = $7E0E            ; the run's palette ($FE: none yet)
BK         = $7E0F            ; a counter, a position
BT         = $7E10            ; a temporary
NOB        = $7E11            ; the still sprites' parts
NEB        = $7E12            ; the enemies
NPBB       = $7E13            ; the push blocks
PXL0       = $7E14            ; a thing's x, y (pixels)
PXH0       = $7E15
PYL0       = $7E16
PYH0       = $7E17
TK         = $7E18            ; its kind
TCX        = $7E19            ; its cell
TCY        = $7E1A
NTH        = $7E1B            ; things left
TI         = $7E1C            ; a template's part
TE         = $7E1D            ; ... its end
AX         = $7E1E            ; the anchor cell
AY         = $7E1F
RBL        = $7E20            ; where the next row's runs go
RBH        = $7E21
SOLL       = $7E22            ; solids left
SOLH       = $7E23
TAL        = $7E24            ; 0: the thing is on the grid
NPART      = $7E25            ; a sprite's 16-line parts
BJ         = $7E26            ; a layer's place in the stack
EXL        = $7E27            ; a part going into the table
EXH        = $7E28
EYL        = $7E29
EYH        = $7E2A
EGLO       = $7E2B
EPW        = $7E2C
EPG        = $7E2D
CMPL       = $7E2E            ; a y to count below
CMPH       = $7E2F
TLL        = $7E30            ; 16 r
TLH        = $7E31
BOV        = $7E32            ; the overlay being placed
BSV        = $7E33            ; a deeper stack's place
NTRB       = $7E34            ; the treasures
CFX        = $7E35            ; lb_cellfix's cell
CFY        = $7E36
LBRT       = $7E37            ; 1 in play
BDONE      = $7E3F            ; $A5: built

    .org $8000
    JMP lb_build              ; $8000: a level
    JMP lb_cellfix            ; $8003: a cell again (CFX, CFY), in play

lb_build:
    JSR lb_clear
    JSR lb_digits
    LDA #1+NDIG
    STA NCH
    LDA #0
    STA NMS
    STA NOB
    STA NEB
    STA NPBB
    STA NTRB
    JSR lb_overlays
    JSR lb_rows
    JSR lb_things
    JSR lb_ystart
    JSR lb_trrow
    JSR lb_pushes
    JSR lb_start
    LDA NOB
    STA LVNOBJ
    LDA NEB
    STA LVNEN
    LDA NPBB
    STA LVNPB
    LDA NTRB
    STA LVNTR
    LDA #$A5
    STA BDONE
    RTS

; ---- clear what the build fills: the level's block, the logic map, MARIA's
; characters and map, the one-layer stacks' table ----
lb_clear:
    LDA #<TABRAM
    STA Z0
    LDA #>TABRAM
    STA Z0+1
    LDY #0
    LDX #>LVLEN
    BEQ lbc_1
    LDA #0
lbc_b:
    STA (Z0),Y
    INY
    BNE lbc_b
    INC Z0+1
    DEX
    BNE lbc_b
lbc_1:
    LDY #<LVLEN
    BEQ lbc_2
    LDA #0
lbc_r:
    DEY
    STA (Z0),Y
    CPY #0
    BNE lbc_r
lbc_2:
    LDA #>LMAP
    LDX #6
    JSR lb_zero
    LDA #$C0
    LDX #16
    JSR lb_zero
    ; (the map's pages: cleared by the shell, with the area's sprites)
    LDA #0                    ; the one-layer stacks' table (64)
    LDX #63
lbc_s:
    STA SINGLE,X
    DEX
    BPL lbc_s
    STA LBRT                  ; (the build, not play)
    RTS
lb_zero:                      ; X pages from page A, zero
    STA Z0+1
    LDA #0
    STA Z0
    TAY
lbz_l:
    STA (Z0),Y
    INY
    BNE lbz_l
    INC Z0+1
    DEX
    BNE lbz_l
    RTS

; ---- the digits: characters 1-16, 32 bytes a page (DIGP) ----
lb_digits:
    LDA #<DIGP
    STA Z0
    LDA #>DIGP
    STA Z0+1
    LDA #2
    STA Z1
    LDA #$C0
    STA Z1+1
lbd_p:
    LDY #31
lbd_b:
    LDA (Z0),Y
    STA (Z1),Y
    DEY
    BPL lbd_b
    LDA Z0
    CLC
    ADC #32
    STA Z0
    BCC lbd_n
    INC Z0+1
lbd_n:
    INC Z1+1
    LDA Z1+1
    CMP #$D0
    BNE lbd_p
    RTS

; ---- the overlays: the layers things, the dice sign and the extras put on cells
; (row, column, layer), in the order the original adds them ----
lb_overlays:
    LDA #0
    STA NOV
    LDA #<GOFF
    STA Z0
    LDA #>GOFF
    STA Z0+1
    LDA GNOFF
    STA NTH
    BNE lbo_t
    JMP lbo_dice
lbo_t:
    LDY #0
    LDA (Z0),Y                ; the kind: its overlays (TOVL: 1 Kali, 2 tiki, 3 web)
    TAX
    LDA TOVL,X
    BEQ lbo_n
    STA BT
    LDY #2
    LDA (Z0),Y
    STA AX
    INY
    LDA (Z0),Y
    STA AY
    LDA BT
    CMP #1
    BNE lbo_2
    LDY #1                    ; the Kali: its body, its head by var
    LDA (Z0),Y
    CLC
    ADC #T_KALI
    JSR lb_emit
    JMP lbo_n
lbo_2:
    CMP #2
    BNE lbo_3
    LDA #T_TIKIB              ; the tiki: its body, its arms (var: right | left << 4)
    JSR lb_emit
    LDY #1
    LDA (Z0),Y
    AND #15
    CLC
    ADC #T_ARMR
    JSR lb_emit
    LDY #1
    LDA (Z0),Y
    LSR A
    LSR A
    LSR A
    LSR A
    CLC
    ADC #T_ARML
    JSR lb_emit
    JMP lbo_n
lbo_3:
    LDY #4                    ; a web: in a cell when on the grid
    LDA (Z0),Y
    INY
    ORA (Z0),Y
    AND #15
    BNE lbo_n
    LDY #4
    LDA (Z0),Y
    JSR lb_asr4
    CLC
    ADC AX
    STA AX
    LDY #5
    LDA (Z0),Y
    JSR lb_asr4
    CLC
    ADC AY
    STA AY
    LDA #T_WEB
    JSR lb_emit
lbo_n:
    LDA Z0
    CLC
    ADC #6
    STA Z0
    BCC lbo_c
    INC Z0+1
lbo_c:
    DEC NTH
    BEQ lbo_dice
    JMP lbo_t
lbo_dice:
    LDA #<GFLG                ; the dice sign, a poster: GFLG bit 7 on its top-left cell
    STA Z1
    LDA #>GFLG
    STA Z1+1
    LDA #0
    STA AY
lbo_dr:
    LDY #0
lbo_dc:
    LDA (Z1),Y
    BPL lbo_dn
    STY AX
    STY BK
    LDX #T_WANT               ; (bits 5-6 too: a wanted poster)
    AND #$60
    CMP #$60
    BEQ lbo_dw
    LDX #T_DICE
lbo_dw:
    TXA
    JSR lb_emit
    LDY BK
lbo_dn:
    INY
    CPY #GW
    BNE lbo_dc
    LDA Z1
    CLC
    ADC #GW
    STA Z1
    BCC lbo_dd
    INC Z1+1
lbo_dd:
    INC AY
    LDA AY
    CMP #LH
    BNE lbo_dr
    LDX #0                    ; the extras: 20 of (half, column, row)
lbo_e:
    LDA GEXT+1,X
    STA AX
    LDA GEXT+2,X
    STA AY
    LDA GEXT,X
    CLC
    ADC #T_EXT
    STX BK
    JSR lb_emit
    LDX BK
    INX
    INX
    INX
    CPX #60
    BNE lbo_e
    RTS

lb_emit:                      ; template A at the anchor (AX, AY): its parts on the level
    TAX
    LDA TPLS,X
    STA TI
    CLC
    ADC TPLN,X
    STA TE
lbe_l:
    LDX TI
    CPX TE
    BEQ lbe_r
    LDA TPDX,X
    CLC
    ADC AX
    CMP #LW
    BCS lbe_n
    STA BT
    LDA TPDY,X
    ADC AY
    CMP #LH
    BCS lbe_n
    LDY NOV
    CPY #160                  ; (the page's end: the extended stats, STB)
    BCS lbe_n
    STA OVY,Y
    LDA BT
    STA OVX,Y
    LDA TPLY,X
    STA OVL,Y
    INC NOV
    BNE lbe_n
    BRK                       ; more than 255 overlays
lbe_n:
    INC TI
    JMP lbe_l
lbe_r:
    RTS

lb_asr4:                      ; A >> 4, signed
    CMP #$80
    ROR A
    CMP #$80
    ROR A
    CMP #$80
    ROR A
    CMP #$80
    ROR A
    RTS

; ---- the rows: each cell's stack -> its character; the map, the logic map, the
; palette runs ----
lb_rows:
    LDA #<GGRID
    STA Z0
    LDA #>GGRID
    STA Z0+1
    LDA #<GFLG
    STA Z1
    LDA #>GFLG
    STA Z1+1
    LDA #<MAPW
    STA Z2
    LDA #>MAPW
    STA Z2+1
    LDA #<LMAP
    STA Z3
    LDA #>LMAP
    STA Z3+1
    LDA #<RUNS
    STA RBL
    LDA #>RUNS
    STA RBH
    LDA #0
    STA BY
lbr_row:
    LDY #0                    ; each cell: its grid layer and overhang, its logic bits
lbr_b:
    LDA #0
    STA RCNT,Y
    LDA (Z0),Y
    TAX
    LDA LMK,X
    STA (Z3),Y
    LDA KLAYER,X
    BEQ lbr_o
    STY BX
    JSR lb_insert
    LDY BX
lbr_o:
    LDA (Z1),Y
    AND #$60
    BEQ lbr_bn
    LSR A
    LSR A
    LSR A
    LSR A
    LSR A
    TAX
    LDA OVHL,X
    BEQ lbr_bn
    STY BX
    JSR lb_insert
    LDY BX
lbr_bn:
    INY
    CPY #LW
    BNE lbr_b
    LDX #0                    ; the overlays on this row, in their order
lbr_ov:
    CPX NOV
    BEQ lbr_res
    LDA OVY,X
    CMP BY
    BNE lbr_on
    LDA OVX,X
    STA BX
    LDA OVL,X
    STX BOV
    JSR lb_insert
    LDX BOV
lbr_on:
    INX
    JMP lbr_ov
lbr_res:
    LDY #0                    ; each cell's character
lbr_c:
    STY BX
    JSR lb_resolve
    LDY BX
    STA (Z2),Y
    LDA BP
    STA RPAL,Y
    INY
    CPY #LW
    BNE lbr_c
    JSR lb_runs
    LDA Z0                    ; the next row
    CLC
    ADC #GW
    STA Z0
    BCC lbr_n1
    INC Z0+1
lbr_n1:
    LDA Z1
    CLC
    ADC #GW
    STA Z1
    BCC lbr_n2
    INC Z1+1
lbr_n2:
    INC Z2+1                  ; the map's next row: a page on
lbr_n3:
    LDA Z3
    CLC
    ADC #LW
    STA Z3
    BCC lbr_n4
    INC Z3+1
lbr_n4:
    INC BY
    LDA BY
    CMP #LH
    BEQ lbr_end
    JMP lbr_row
lbr_end:
    LDA RBL                   ; the runs must fit their room (RUNLIM: one past it)
    CMP #<RUNLIM
    LDA RBH
    SBC #>RUNLIM
    BCC lbr_ok
    BRK
lbr_ok:
    RTS

lb_insert:                    ; layer A into column BX's stack, far first: after every
    STA BL                    ;   layer as far or farther (so equal depths keep their
    TAX                       ;   order)
    LDA LYRANK,X
    STA BR
    LDX BX
    LDA RCNT,X
    CMP #4
    BCC lbi_ok
    BRK                       ; more than 4 layers
lbi_ok:
    STA BK
lbi_l:
    LDX BK
    BEQ lbi_put
    LDA M48-1,X               ; the layer at BK - 1
    CLC
    ADC BX
    TAY
    LDX RL0,Y
    LDA LYRANK,X
    CMP BR
    BCS lbi_put
    TXA                       ; nearer: one place on
    STA RL0+48,Y
    DEC BK
    BCC lbi_l
lbi_put:
    LDX BK
    LDA M48,X
    CLC
    ADC BX
    TAY
    LDA BL
    STA RL0,Y
    LDX BX
    INC RCNT,X
    RTS

lb_resolve:                   ; column BX's character: A = its index (2 n; 0 empty),
    LDX BX                    ;   BP its palette ($FF empty)
    LDA RCNT,X
    BNE lbs_1
    LDA #$FF
    STA BP
    LDA #0
    RTS
lbs_1:
    STA BC
    LDY #0
lbs_cp:
    LDA M48,Y
    CLC
    ADC BX
    TAX
    LDA RL0,X
    STA STK,Y
    INY
    CPY BC
    BNE lbs_cp
    LDA BC
    CMP #1
    BNE lbs_m
    LDX STK                   ; one layer: by the layer
    LDA SINGLE,X
    BEQ lbs_s1
    JMP lbs_have
lbs_s1:
    JSR lb_new
    LDX STK
    STA SINGLE,X
    JMP lbs_have
lbs_m:
    LDA LBRT                  ; in play: a new one (the list's RAM is the enemies' now)
    BEQ lbs_m0
    JSR lb_new
    JMP lbs_have
lbs_m0:
    LDX #0                    ; deeper: the ones seen
lbs_ml:
    CPX NMS
    BEQ lbs_mnew
    LDA MSN,X
    CMP BC
    BNE lbs_mn
    LDA MS0,X
    CMP STK
    BNE lbs_mn
    LDA MS0+32,X
    CMP STK+1
    BNE lbs_mn
    LDA BC
    CMP #3
    BCC lbs_mf
    LDA MS0+64,X
    CMP STK+2
    BNE lbs_mn
    LDA BC
    CMP #4
    BCC lbs_mf
    LDA MS0+96,X
    CMP STK+3
    BNE lbs_mn
lbs_mf:
    LDA MSC,X
    JMP lbs_have
lbs_mn:
    INX
    JMP lbs_ml
lbs_mnew:
    CPX #32
    BCC lbs_mok
    BRK                       ; more than 32 deeper stacks
lbs_mok:
    LDA BC
    STA MSN,X
    LDA STK
    STA MS0,X
    LDA STK+1
    STA MS0+32,X
    LDA STK+2
    STA MS0+64,X
    LDA STK+3
    STA MS0+96,X
    INC NMS
    STX BSV
    JSR lb_new
    LDX BSV
    STA MSC,X
lbs_have:
    TAX
    LDA CPAL,X
    STA BP
    TXA
    ASL A
    RTS

lb_new:                       ; a new character from STK (BC layers): A = its number
    LDA NCH
    CMP #128
    BCC lbn_ok
    BRK                       ; more than one set of characters
lbn_ok:
    STA BN
    INC NCH
    LDA #0                    ; its palette: 0 if a layer forces it (pull 255), else the
    STA PS0L                  ;   home with more pull (0 on a tie)
    STA PS0H
    STA PS1L
    STA PS1H
    STA BP
    LDY #0
lbn_p:
    LDX STK,Y
    LDA LYPULL,X
    CMP #255
    BEQ lbn_pal
    LDA LYHOME,X
    BNE lbn_p1
    LDA LYPULL,X
    CLC
    ADC PS0L
    STA PS0L
    BCC lbn_pn
    INC PS0H
    BCS lbn_pn
lbn_p1:
    LDA LYPULL,X
    CLC
    ADC PS1L
    STA PS1L
    BCC lbn_pn
    INC PS1H
lbn_pn:
    INY
    CPY BC
    BNE lbn_p
    LDA PS0L
    CMP PS1L
    LDA PS0H
    SBC PS1H
    BCS lbn_pal
    LDA #1
    STA BP
lbn_pal:
    LDX BN
    LDA BP
    STA CPAL,X
    LDA BN                    ; its bytes: row r in MARIA's page $CF - r, at 2 n and 2 n + 1
    ASL A
    STA ZB
    LDA #$CF
    STA ZB+1
    LDA #0
    STA BT                    ; the byte: 2 r + b
lbn_byte:
    LDA #0
    STA BK                    ; the byte so far
    LDY #0
lbn_lay:
    STY BJ
    LDX STK,Y                 ; each layer, far to near: its colours in the palette, its
    LDA LYDLO,X               ;   pixels over what's below
    STA ZA
    LDA LYDHI,X
    STA ZA+1
    LDA LYHOME,X
    CMP BP
    PHP
    LDY BT
    LDA (ZA),Y
    TAX
    PLP
    BEQ lbn_same
    LDA BP
    BNE lbn_to1
    LDA X10,X
    JMP lbn_x
lbn_to1:
    LDA X01,X
lbn_x:
    TAX
lbn_same:
    LDA BK
    AND NMASK,X
    STA BK
    TXA
    ORA BK
    STA BK
    LDY BJ
    INY
    CPY BC
    BNE lbn_lay
    LDA BT
    AND #1
    TAY
    LDA BK
    STA (ZB),Y
    INC BT
    LDA BT
    AND #1
    BNE lbn_byte
    DEC ZB+1
    LDA BT
    CMP #32
    BNE lbn_byte
    LDA BN
    RTS

lb_runs:                      ; row BY's runs: (column, code) where the code changes; a
    LDX BY                    ;   cell's code: palette << 5; in a stretch of 3 or more
    LDA RBL                   ;   empty cells, 1 (a header into the DMA hole); another
    STA RUNLO,X               ;   empty cell, the run it's in (0 at the start); then
    STA ZA                    ;   (LW, 0) (levelbuild.row_runs)
    LDA RBH
    STA RUNHI,X
    STA ZA+1
    LDA #0                    ; (BL: any stretch)
    STA BL
    LDX #0                    ; the stretches: RPAL $FE
lbg_l:
    CPX #LW
    BCS lbg_d
    LDA RPAL,X
    CMP #$FF
    BEQ lbg_s
    INX
    JMP lbg_l
lbg_s:
    STX BK
lbg_e:
    INX
    CPX #LW
    BCS lbg_x
    LDA RPAL,X
    CMP #$FF
    BEQ lbg_e
lbg_x:
    STX BT
    TXA
    SEC
    SBC BK
    CMP #3
    BCC lbg_l
    LDX BK
    STX BL
    INC BL
lbg_m:
    LDA #$FE
    STA RPAL,X
    INX
    CPX BT
    BNE lbg_m
    BEQ lbg_l
lbg_d:
    LDA #$FE                  ; (none yet)
    STA CUR
    LDX #0
    LDY #0
lbu_l:
    LDA RPAL,X
    CMP #$FE
    BEQ lbu_g
    CMP #$FF
    BNE lbu_c
    LDA CUR
    CMP #$FE
    BNE lbu_p
    LDA #0
    BEQ lbu_p
lbu_g:
    LDA #1
    BNE lbu_p
lbu_c:
    ASL A
    ASL A
    ASL A
    ASL A
    ASL A
lbu_p:
    CMP CUR
    BEQ lbu_n
    STA CUR
    TXA
    STA (ZA),Y
    INY
    LDA CUR
    STA (ZA),Y
    INY
lbu_n:
    INX
    CPX #LW
    BNE lbu_l
    LDA #LW
    STA (ZA),Y
    INY
    LDA #0
    STA (ZA),Y
    INY
    LDA BL                    ; gaps: the runs so far, this row's and 16 a row after it
    BEQ lbu_ok                ;   must fit (RUNLIM: one past the room); else plain
    LDA #LH-1
    SEC
    SBC BY
    STA BT
    LDA #0
    STA BK
    ASL BT
    ROL BK
    ASL BT
    ROL BK
    ASL BT
    ROL BK
    ASL BT
    ROL BK
    TYA
    CLC
    ADC BT
    STA BT
    LDA BK
    ADC #0
    STA BK
    LDA BT
    CLC
    ADC RBL
    STA BT
    LDA BK
    ADC RBH
    STA BK
    LDA BT
    CMP #<RUNLIM
    LDA BK
    SBC #>RUNLIM
    BCC lbu_ok
    LDX #0                    ; plain: the stretches back to empty cells
lbu_z:
    LDA RPAL,X
    CMP #$FE
    BNE lbu_z1
    LDA #$FF
    STA RPAL,X
lbu_z1:
    INX
    CPX #LW
    BNE lbu_z
    LDA #0
    STA BL
    JMP lbg_d
lbu_ok:
    TYA
    CLC
    ADC RBL
    STA RBL
    BCC lbu_r
    INC RBH
lbu_r:
    RTS

; ---- the things: logic bits for those on the grid, the enemies' slots, the still
; sprites' parts into the table by y ----
lb_things:
    LDA #<GOFF
    STA Z0
    LDA #>GOFF
    STA Z0+1
    LDA GNOFF
    STA NTH
    BNE lbt_t
    RTS
lbt_t:
    LDY #0
    LDA (Z0),Y
    BNE lbt_go
    JMP lbt_n
lbt_go:
    STA TK
    LDY #2                    ; x = 16 cx + dx
    LDA (Z0),Y
    STA TCX
    JSR lb_m16
    STA PXL0
    LDA BT
    STA PXH0
    LDY #4
    LDA (Z0),Y
    STA BT
    CLC
    ADC PXL0
    STA PXL0
    LDA BT
    BPL lbt_x1
    LDA #$FF
    BMI lbt_x2
lbt_x1:
    LDA #0
lbt_x2:
    ADC PXH0
    STA PXH0
    LDY #3                    ; y = 16 cy + dy
    LDA (Z0),Y
    STA TCY
    JSR lb_m16
    STA PYL0
    LDA BT
    STA PYH0
    LDY #5
    LDA (Z0),Y
    STA BT
    CLC
    ADC PYL0
    STA PYL0
    LDA BT
    BPL lbt_y1
    LDA #$FF
    BMI lbt_y2
lbt_y1:
    LDA #0
lbt_y2:
    ADC PYH0
    STA PYH0
    LDX TK                    ; a treasure: into the list (position, kind)
    LDA TTRK,X
    BEQ lbt_nt
    LDY NTRB
    CPY #TRMAX
    BCC lbt_t1
    BRK                       ; more than TRMAX treasures
lbt_t1:
    JSR lb_treas
lbt_nt:
    LDY #4                    ; on the grid: its logic bits on its cell
    LDA (Z0),Y
    INY
    ORA (Z0),Y
    AND #15
    STA TAL
    BNE lbt_na
    LDX TK
    LDA TLM,X
    BEQ lbt_na
    STA BL
    LDY #4
    LDA (Z0),Y
    JSR lb_asr4
    CLC
    ADC TCX
    CMP #LW
    BCS lbt_na
    STA BX
    LDY #5
    LDA (Z0),Y
    JSR lb_asr4
    CLC
    ADC TCY
    CMP #LH
    BCS lbt_na
    TAX
    LDA LMRL,X
    STA ZA
    LDA LMRH,X
    STA ZA+1
    LDY BX
    LDA (ZA),Y
    ORA BL
    STA (ZA),Y
lbt_na:
    LDA TAL                   ; drawn in the cells (a web, the Kali's head): no sprite
    BNE lbt_en
    LDX TK
    LDA TSTAT,X
    BEQ lbt_en
    JMP lbt_n
lbt_en:
    LDX TK                    ; an enemy: a slot (and a sprite if not run yet)
    LDA TENEMY,X
    BEQ lbt_spr
    LDY NEB
    CPY #ENMAX
    BCC lbt_e1
    BRK                       ; more than 32 enemies
lbt_e1:
    LDA TET,X
    STA EN0T,Y
    LDA PXL0
    STA EN0XL,Y
    LDA PXH0
    STA EN0XH,Y
    LDA PYL0
    STA EN0YL,Y
    LDA PYH0
    STA EN0YH,Y
    LDA TVXL,X
    STA EN0VXL,Y
    LDA TVXH,X
    STA EN0VXH,Y
    LDA TF,X
    STA EN0F,Y
    LDA ENRL,Y
    STA EN0RL,Y
    LDA ENRH,Y
    STA EN0RH,Y
    LDA TGLO0,X
    STA EN0GLO,Y
    LDA TPW,X
    STA EN0PW,Y
    LDA TPG0,X
    STA EN0PG,Y
    INC NEB
    LDA TET,X
    CMP #$FF
    BEQ lbt_spr
    JMP lbt_n
lbt_spr:
    LDX TK                    ; its parts: x (x - ox) / 2, y - oy (+ 16 a part)
    LDA PXL0
    SEC
    SBC TOX,X
    STA EXL
    LDA PXH0
    SBC #0
    CMP #$80
    ROR A
    STA EXH
    ROR EXL
    LDY #4                    ; in a brick (a thing on its own cell): hidden behind it, as the
    LDA (Z0),Y                ;   original's depth 101 (G5-8; bank 0's br_look shows it):
    INY                       ;   its x's high byte bit 5, a treasure's bit 4
    ORA (Z0),Y
    AND #$F0
    BNE lbt_nb
    LDY TCY
    CPY #LH
    BCS lbt_nb
    LDA GRL,Y
    STA ZA
    LDA GRH,Y
    STA ZA+1
    LDY TCX
    LDA (ZA),Y
    AND #31
    CMP #GK_BRICK
    BNE lbt_nb
    LDY #$20
    LDA TTRK,X
    BEQ lbt_ib
    LDY #$10
lbt_ib:
    TYA
    ORA EXH
    STA EXH
lbt_nb:
    LDA PYL0
    SEC
    SBC TOY,X
    STA EYL
    LDA PYH0
    SBC #0
    STA EYH
    LDA TPW,X
    STA EPW
    LDA TGLO0,X
    STA EGLO
    CPX #GO_DICE              ; a die: its face (var: its value; sDice1-6 side by side,
    BNE lbt_nd                ;   2 columns each)
    LDY #1
    LDA (Z0),Y
    ASL A
    CLC
    ADC EGLO
    SEC
    SBC #2
    STA EGLO
    LDX TK
lbt_nd:
    LDA TPG0,X
    STA EPG
    LDA TNP,X
    STA NPART
    JSR lb_part
    DEC NPART
    BEQ lbt_n
    LDX TK
    LDA TGLO1,X
    STA EGLO
    LDA TPG1,X
    STA EPG
    LDA EYL
    CLC
    ADC #16
    STA EYL
    BCC lbt_p2
    INC EYH
lbt_p2:
    JSR lb_part
lbt_n:
    LDA Z0
    CLC
    ADC #6
    STA Z0
    BCC lbt_c
    INC Z0+1
lbt_c:
    DEC NTH
    BEQ lbt_r
    JMP lbt_t
lbt_r:
    RTS

lb_part:                      ; the part (EX, EY, EGLO, EPW, EPG) into the table, after
    LDX NOB                   ;   every part with y no greater
    CPX #OBJMAX
    BCC lbp1_l
    BRK                       ; more than OBJMAX parts
lbp1_l:
    CPX #0
    BEQ lbp1_put
    LDA EYL
    CMP OYL-1,X
    LDA EYH
    SBC OYH-1,X
    BCS lbp1_put
    LDA OXL-1,X
    STA OXL,X
    LDA OXH-1,X
    STA OXH,X
    LDA OYL-1,X
    STA OYL,X
    LDA OYH-1,X
    STA OYH,X
    LDA OGLO-1,X
    STA OGLO,X
    LDA OPW-1,X
    STA OPW,X
    LDA OPG-1,X
    STA OPG,X
    DEX
    JMP lbp1_l
lbp1_put:
    LDA EXL
    STA OXL,X
    LDA EXH
    STA OXH,X
    LDA EYL
    STA OYL,X
    LDA EYH
    STA OYH,X
    LDA EGLO
    STA OGLO,X
    LDA EPW
    STA OPW,X
    LDA EPG
    STA OPG,X
    INC NOB
    RTS

lb_treas:                     ; treasure kind A + 1 at (PX0, PY0) into the list, after
    SEC                       ;   every one with y no greater; its rank the count so far
    SBC #1
    STA BL
    LDX NTRB
lbq_l:
    CPX #0
    BEQ lbq_put
    LDA PYL0
    CMP TRYL-1,X
    LDA PYH0
    SBC TRYH-1,X
    BCS lbq_put
    LDA TRXL-1,X
    STA TRXL,X
    LDA TRXH-1,X
    STA TRXH,X
    LDA TRYL-1,X
    STA TRYL,X
    LDA TRYH-1,X
    STA TRYH,X
    LDA TRK-1,X
    STA TRK,X
    LDA TRC-1,X
    STA TRC,X
    DEX
    JMP lbq_l
lbq_put:
    LDA PXL0
    STA TRXL,X
    LDA PXH0
    STA TRXH,X
    LDA PYL0
    STA TRYL,X
    LDA PYH0
    STA TRYH,X
    LDA BL
    STA TRK,X
    LDA NTRB
    STA TRC,X
    INC NTRB
    RTS

lb_trrow:                     ; TRROW[r]: the treasures with y < 16 r (r 0..LH)
    LDA #0
    STA BK
lbw_l:
    LDA BK
    JSR lb_m16
    STA CMPL
    LDA BT
    STA CMPH
    LDX #0
lbw_c:
    CPX NTRB
    BEQ lbw_s
    LDA TRYL,X
    CMP CMPL
    LDA TRYH,X
    SBC CMPH
    BCS lbw_s
    INX
    BCC lbw_c
lbw_s:
    TXA
    LDX BK
    STA TRROW,X
    INC BK
    LDA BK
    CMP #LH+1
    BNE lbw_l
    RTS

lb_m16:                       ; A * 16: A low, BT high (X, Y kept)
    PHA
    LSR A
    LSR A
    LSR A
    LSR A
    STA BT
    PLA
    ASL A
    ASL A
    ASL A
    ASL A
    RTS

; ---- the table's slice for each camera row r: YSTART (parts with y < 16 r - 15) and
; YEND (y < 16 r + 192) ----
lb_ystart:
    LDA #0
    STA BK
lby_l:
    LDA BK
    JSR lb_m16
    STA TLL
    LDA BT
    STA TLH
    LDA BK
    BEQ lby_s0
    LDA TLL
    SEC
    SBC #15
    STA CMPL
    LDA TLH
    SBC #0
    STA CMPH
    JSR lb_count
    JMP lby_s1
lby_s0:
    LDA #0
lby_s1:
    LDX BK
    STA YSTART,X
    LDA TLL
    CLC
    ADC #192
    STA CMPL
    LDA TLH
    ADC #0
    STA CMPH
    JSR lb_count
    LDX BK
    STA YEND,X
    INC BK
    LDA BK
    CMP #24
    BNE lby_l
    RTS
lb_count:                     ; parts with y < CMP (the table is by y)
    LDX #0
lbk_l:
    CPX NOB
    BEQ lbk_r
    LDA OYL,X
    CMP CMPL
    LDA OYH,X
    SBC CMPH
    BCS lbk_r
    INX
    BCC lbk_l
lbk_r:
    TXA
    RTS

; ---- the push blocks, in the order made (the solids' list) ----
lb_pushes:
    LDA #<GSOL
    STA Z0
    LDA #>GSOL
    STA Z0+1
    LDA GNSOL
    STA SOLL
    LDA GNSOLH
    STA SOLH
lbp_l:
    LDA SOLL
    ORA SOLH
    BEQ lbp_r
    LDY #0
    LDA (Z0),Y
    CMP #$FF
    BEQ lbp_n
    STA TCX
    INY
    LDA (Z0),Y
    STA TCY
    TAX
    LDA GRL,X
    STA ZA
    LDA GRH,X
    STA ZA+1
    LDY TCX
    LDA (ZA),Y
    AND #31
    CMP #GK_PUSH
    BNE lbp_n
    LDX NPBB
    CPX #PBMAX
    BCC lbp_ok
    BRK                       ; more than 16 push blocks
lbp_ok:
    LDA TCX
    JSR lb_m16
    STA PB0XL,X
    LDA BT
    STA PB0XH,X
    LDA TCY
    JSR lb_m16
    STA PB0YL,X
    LDA BT
    STA PB0YH,X
    INC NPBB
lbp_n:
    LDA Z0
    CLC
    ADC #2
    STA Z0
    BCC lbp_d
    INC Z0+1
lbp_d:
    LDA SOLL
    BNE lbp_d1
    DEC SOLH
lbp_d1:
    DEC SOLL
    JMP lbp_l
lbp_r:
    RTS

; ---- the start: the first entrance, rows from the top; the player at its cell + 8 ----
lb_start:
    LDA #<GGRID
    STA ZA
    LDA #>GGRID
    STA ZA+1
    LDA #0
    STA TCY
lst_r:
    LDY #0
lst_c:
    LDA (ZA),Y
    AND #31
    CMP #GK_ENTR
    BEQ lst_f
    INY
    CPY #GW
    BNE lst_c
    LDA ZA
    CLC
    ADC #GW
    STA ZA
    BCC lst_d
    INC ZA+1
lst_d:
    INC TCY
    LDA TCY
    CMP #LH
    BNE lst_r
    LDA #1                    ; none: (16, 16)
    STA TCY
    LDY #1
lst_f:
    TYA
    JSR lb_m16
    CLC
    ADC #8
    STA LVPX0
    LDA BT
    ADC #0
    STA LVPX0+1
    LDA TCY
    JSR lb_m16
    CLC
    ADC #8
    STA LVPY0
    LDA BT
    ADC #0
    STA LVPY0+1
    RTS

; ---- in play: cell (CFX, CFY) again, from the grid, its flags and the overlays (the
; explosion's changes made first): its stack, its character (a new one if no
; one-layer character has it; none left: unchanged), the map's byte ----
lb_cellfix:
    LDA #1
    STA LBRT
    LDX CFY
    LDA GRL,X                 ; the grid's byte and the flags' (+$0A00)
    STA ZA
    LDA GRH,X
    STA ZA+1
    LDA CFX
    STA BX
    TAX
    LDA #0
    STA RCNT,X
    LDY CFX
    LDA (ZA),Y
    TAX
    LDA KLAYER,X
    BEQ lcf_o
    JSR lb_insert
lcf_o:
    LDA ZA+1
    CLC
    ADC #$0A
    STA ZA+1
    LDY CFX
    LDA (ZA),Y
    AND #$60
    BEQ lcf_v
    LSR A
    LSR A
    LSR A
    LSR A
    LSR A
    TAX
    LDA OVHL,X
    BEQ lcf_v
    JSR lb_insert
lcf_v:
    LDX #0                    ; the overlays on it
lcf_vl:
    CPX NOV
    BEQ lcf_res
    LDA OVY,X
    CMP CFY
    BNE lcf_vn
    LDA OVX,X
    CMP CFX
    BNE lcf_vn
    LDA OVL,X
    STX BOV
    JSR lb_insert
    LDX BOV
lcf_vn:
    INX
    JMP lcf_vl
lcf_res:
    LDX CFX
    LDA RCNT,X
    BEQ lcf_put               ; (empty: character 0)
    LDA NCH                   ; no character left: as it was
    CMP #128
    BCS lcf_r
    JSR lb_resolve
lcf_put:
    PHA                       ; the map's byte: MARIA's $50D6 + 256 y + x
    LDA #<MAPW
    STA ZA
    LDA CFY
    CLC
    ADC #>MAPW
    STA ZA+1
    PLA
    LDY CFX
    STA (ZA),Y
lcf_r:
    RTS

; ---- the tables (levelbuild.builder_lines) follow ----
