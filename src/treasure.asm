;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
; Treasure: collecting the level's gold and gems, and the money they make
; (oPlayer1's "Collect" block and its oTreasure pickup). docs/GAME.md.
;
; The level's treasures are the builder's list, sorted by y (LVNTR;
; TRXL/TRXH/TRYL/TRYH their position, TRK their kind, bit 7 once collected, TRC
; their rank in the order made), and TRROW[r] the first with y >= 16 r. Per kind
; (stbuild.py's tables): TKVL/TKVH the value (BCD), TKX0/TKX1/TKY0/TKY1 the box
; from the origin (inclusive), TKOX/TKOY the sprite's origin, TKW 1 if it can't be
; collected for its first 20 steps (the big gems' alarm[0]).
;
; Each step after the player's:
; - the counting: with the counter at 0, up to 100 of the collected (COLL) goes to
;   the money, else the counter counts down;
; - the pickup (not dead, not stunned): if a treasure's box meets the player's
;   (x - 8 .. x + 8, y - 8 .. y + 8), the nearest treasure (instance_nearest: the
;   first made at the least distance) is collected if it can be: its value to
;   COLL, 20 on the counter (100 at most), its sprite hidden (its table entry's x
;   high byte $40: off to the right). A touching one is within 23 of the player, so
;   a nearer one is within 32: only the rows two above to two below the player's
;   are looked at (TRROW).
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

COLL0      = $4E0B            ; global.collect: six BCD digits, low first
COLL1      = $4E0C
COLL2      = $4E0D
CCNT       = $4E0E            ; global.collectCounter
TRHIT      = $4E0F            ; a treasure's box met the player's
TRBEST     = $4E10            ; the nearest: its number
TRDL       = $4E11            ; ... its distance squared ($FFFF: none yet)
TRDH       = $4E12
TRDX       = $4E13            ; a treasure's dx, dy from the player (-31..31)
TRDY       = $4E14
TRI        = $4E15            ; the treasure being looked at
TRSL       = $4E16            ; its distance squared
TRSH       = $4E17
TREND      = $4E18            ; one past the last treasure looked at
TRBR       = $4E19            ; the nearest's rank
TRLH       = 34               ; the rows (TRROW has TRLH + 1)
TRNR       = $4DDD            ; the next rank for treasure made in play
TRCHK      = $4DDE            ; look for loose level treasures (the level's start, a blast)
TRNL       = $4DDF            ; the loose level treasures not yet moving

; ---- the still sprite at (MT0/MT1, MT2/MT3: the table's x and y) hidden: its x high
; byte $40, off to the right ----
obj_hide:
    LDX #0
tc_l:
    CPX LVNOBJ
    BEQ tc_r
    LDA OXL,X
    CMP MT0
    BNE tc_n
    LDA OXH,X
    CMP MT1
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
    CLD
    LDA #0
    STA COLL0
    STA COLL1
    STA COLL2
    RTS
