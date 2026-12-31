;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
; Push blocks (oPushBlock, an oMoveableSolid): the first things in the level that
; move. docs/GAME.md, "Push blocks".
;
; Each is a 16 x 16 solid at (x, y), the original's pixels. They fall when inside the
; original's view (gameStepEvent, before the player's step: 0.6 more a step, at most
; 8, until a solid is a pixel below), and the player pushes them a pixel at a time
; (moveTo). Their falling speed is kept in tenths, as the original's 0.6 steps are.
; The player's solid tests take in the blocks near the player (blk_near, each step).
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

BKXL       = $1F20            ; 16 blocks: x, y, falling speed (tenths)
BKXH       = $1F30
BKYL       = $1F40
BKYH       = $1F50
BKV        = $1F60
NBK        = $1F70            ; how many
NNEAR      = $1F71            ; the blocks near the player this step
NEARI      = $1F72            ;   ... their numbers (4 at most)
QX1L       = $1F78            ; a query's box, inclusive, the original's pixels
QX1H       = $1F79
QX2L       = $1F7A
QX2H       = $1F7B
QY1L       = $1F7C
QY1H       = $1F7D
QY2L       = $1F7E
QY2H       = $1F7F
BKHIT      = $1F80            ; the block a query met
BSKIP      = $1F81            ; a block a query leaves out ($FF: none)
OVYL       = $1F82            ; the original's view's y (320 x 240, border 96)
OVYH       = $1F83
CSL        = $1F84            ; colSolidLeft, colSolidRight: a block a pixel out
CSR        = $1F85
BI         = $1F86
BYPL       = $1F87
BYPH       = $1F88
BN         = $1F89
BT0        = $1F8A
BT1        = $1F8B
BJ         = $1F8C            ; box_solid's block
BREST      = $1FA0            ; 16: a block found resting; any block's move clears all
BDIR       = $1F8D            ; a push's way: 1 right, $FF left
CLSN       = $1F8E            ; the climbing sound: the steps to it (oPlayer1's alarm 2; 0 none),
                              ;   bit 7 climbSndToggle (bank 0's gh_game)
BPSH       = $1F8F            ; the block just pushed ($FF: none): what was on it may fall
TRENV      = $1F76            ; ENVG when the blocks were last looked at for that (th's tr_loose)
SBN        = $1F77            ; the spikes bloodied, drawn over (bank 0's sb_*): how many
PCRCK      = $7E3E            ; look if a block crushes the player (pl_crush): bit 0 one moved,
                              ;   bit 7 he walked on at one that can't move

; ---- the blocks at a level's start ----

; ---- gravity (gameStepEvent, lines 235-258): each block in the original's view ----
blk_gravity:
    LDX #0
kbg_l:
    CPX NBK
    BCC kbg_one
    LDA #$FF
    STA BSKIP
    RTS
kbg_one:
    STX BI
    LDA BREST,X                 ; resting, and nothing has moved since: the original's
    BNE kbg_nj                  ;   check would find the same support (yVel 0.6, then 0),
    JSR blk_inview              ;   in view or not
    BCC kbg_nj
    LDX BI
    LDA BKV,X                   ; yVel += 0.6, at most 8
    CLC
    ADC #6
    CMP #81
    BCC kbg_v
    LDA #80
kbg_v:
    STA BKV,X
    CLC                         ; for (y = y; y < yPrev + yVel; y++): ceil(yVel) pixels
    ADC #9
    LDY #0
kbg_div:
    CMP #10
    BCC kbg_n
    SBC #10
    INY
    JMP kbg_div
kbg_nj:
    JMP kbg_next
kbg_n:
    STY BN
    BEQ kbg_next
kbg_px:
    LDX BI                      ; a solid a pixel below: stop
    STX BSKIP
    JSR blk_box_x               ; QX = x .. x+15
    LDA BKYL,X                  ; QY = y+1 .. y+16
    CLC
    ADC #1
    STA QY1L
    LDA BKYH,X
    ADC #0
    STA QY1H
    LDA BKYL,X
    CLC
    ADC #16
    STA QY2L
    LDA BKYH,X
    ADC #0
    STA QY2H
    JSR box_solid
    BEQ kbg_fall
    LDX BI
    LDA BKV,X                   ; it fell (yVel > 0.6): sndThud
    CMP #7
    BCC kbg_q
    LDA #SN_THUD
    JSR sfx_req
kbg_q:
    LDA #0
    STA BKV,X
    LDA #1                      ; on something: resting until something moves
    STA BREST,X
    BNE kbg_next
kbg_fall:
    JSR rest_clear              ; a block moves: every block checks again
    LDX BI
    INC BKYL,X
    BNE kbg_f1
    INC BKYH,X
kbg_f1:
    DEC BN
    BNE kbg_px
kbg_next:
    LDX BI
    INX
    JMP kbg_l

ENVG       = $7FEF            ; what things rest on changed (a block moved, a blast)
rest_clear:                     ; every block's resting flag cleared
    INC ENVG
    LDA #1
    STA PCRCK                   ; (it may be on the player: pl_crush)
    LDA #0
    LDX #15
krc_l:
    STA BREST,X
    DEX
    BPL krc_l
    RTS

blk_box_x:                      ; QX = block X's x .. x+15
    LDA BKXL,X
    STA QX1L
    CLC
    ADC #15
    STA QX2L
    LDA BKXH,X
    STA QX1H
    ADC #0
    STA QX2H
    RTS

; carry set: block BI inside the original's view (x > OVX-16, x < OVX+320,
; y > OVY-16, y < OVY+240)
blk_inview:
    LDX BI
    LDA BKXL,X                  ; d = x - OVX
    SEC
    SBC VXL
    STA BT0
    LDA BKXH,X
    SBC VXH
    STA BT1
    JSR in_range                ; -16 < d < 320
    BCC kbiv_no
    LDX BI
    LDA BKYL,X
    SBC OVYL
    STA BT0
    LDA BKYH,X
    SBC OVYH
    STA BT1
    LDA #<240
    STA BN
    LDA #>240
    JMP in_range2
kbiv_no:
    RTS
in_range:                       ; carry set: -16 < BT < 320
    LDA #<320
    STA BN
    LDA #>320
in_range2:                      ; carry set: -16 < BT < (A:BN)
    STA BYPH
    LDA BT1
    BMI kir_neg
    CMP BYPH                    ; BT < limit (both positive)
    BCC kir_yes
    BNE kir_no
    LDA BT0
    CMP BN
    BCC kir_yes
kir_no:
    CLC
    RTS
kir_neg:
    CMP #$FF                    ; -16 < BT: high $FF and low > $F0
    BNE kir_no
    LDA BT0
    CMP #$F1
    BCC kir_no
kir_yes:
    SEC
    RTS

; ---- a box against the solids: the map's cells and every block but BSKIP ----
; Z clear (A non-zero) if it meets one.
box_solid:
    JSR box_map
    BNE kbs_ret
    LDX #0
kbs_l:
    CPX NBK
    BCS kbs_none
    CPX BSKIP
    BEQ kbs_n
    STX BJ                      ; (not BI: the gravity loop's)
    JSR blk_meets
    LDX BJ
    BCS kbs_hit
kbs_n:
    INX
    JMP kbs_l
kbs_hit:
    STX BKHIT
    LDA #2
    RTS
kbs_none:
    JSR bl_meets                ; (the boulder, while there is one)
    BCC kbs_no
    LDA #$FF
    STA BKHIT
    LDA #2
    RTS
kbs_no:
    LDA #0
kbs_ret:
    RTS

; ---- carry set: the boulder (BLS) meets the query box: its sprite's box, the slot ..
; + 31 each way (oBoulder's mask, as collision_point/rectangle see it) ----
bl_meets:
    LDX BLS
    BEQ blme_out
    DEX
    LDA QX2L                    ; x <= QX2
    SEC
    SBC EXL,X
    LDA QX2H
    SBC EXH,X
    BMI blme_out
    LDA EXL,X                   ; QX1 <= x + 31
    CLC
    ADC #31
    STA BT0
    LDA EXH,X
    JSR sf_bt1                ; BT1 and the carry; A = BT0
    SBC QX1L
    LDA BT1
    SBC QX1H
    BMI blme_out
    LDA QY2L                    ; y <= QY2
    SEC
    SBC EYL,X
    LDA QY2H
    SBC EYH,X
    BMI blme_out
    LDA EYL,X                   ; QY1 <= y + 31
    CLC
    ADC #31
    STA BT0
    LDA EYH,X
    JSR sf_bt1                ; BT1 and the carry; A = BT0
    SBC QY1L
    LDA BT1
    SBC QY1H
    BMI blme_out
    SEC
    RTS
blme_out:
    CLC
    RTS

box_map:                        ; the map's solid cells under the box (2 x 2 at most)
    LDA #1
    STA CMASK
    LDA QY1L
    STA MT0
    LDA QY1H
    STA MT1
    JSR cell_of
    STA CROW
    JSR kbm_row
    BNE kbm_ret
    LDA QY2L
    STA MT0
    LDA QY2H
    STA MT1
    JSR cell_of
    CMP CROW
    BEQ kbm_no
    STA CROW
    BNE kbm_row
kbm_no:
    LDA #0
kbm_ret:
    RTS
kbm_row:
    LDA QX1L
    STA MT0
    LDA QX1H
    STA MT1
    JSR cell_of
    STA CCOL
    JSR cell_at
    BNE kbm_ret2
    LDA QX2L
    STA MT0
    LDA QX2H
    STA MT1
    JSR cell_of
    CMP CCOL
    BEQ kbm_no2
    STA CCOL
    JMP cell_at
kbm_no2:
    LDA #0
kbm_ret2:
    RTS

; carry set: block X (BI) meets the query box: x .. x+15 against QX1..QX2, and y
blk_meets:
    LDA QX2L                    ; x <= QX2
    SEC
    SBC BKXL,X
    LDA QX2H
    SBC BKXH,X
    BMI kbm_out
    LDA BKXL,X                  ; QX1 <= x + 15
    CLC
    ADC #15
    STA BT0
    LDA BKXH,X
    ADC #0                    ; BT1 and the carry; A = BT0
    STA BT1
    LDA BT0
    SEC
    SBC QX1L
    LDA BT1
    SBC QX1H
    BMI kbm_out
    LDA QY2L                    ; y <= QY2
    SEC
    SBC BKYL,X
    LDA QY2H
    SBC BKYH,X
    BMI kbm_out
    LDA BKYL,X                  ; QY1 <= y + 15
    CLC
    ADC #15
    STA BT0
    LDA BKYH,X
    ADC #0                    ; BT1 and the carry; A = BT0
    STA BT1
    LDA BT0
    SEC
    SBC QY1L
    LDA BT1
    SBC QY1H
    BMI kbm_out
    SEC
    RTS
kbm_out:
    CLC
    RTS

; ---- the blocks near the player: within 40 pixels each way (a step's tests) ----
blk_near:
    LDA #0
    STA NNEAR
    LDX #0
kbn_l:
    CPX NBK
    BCS kbn_done
    LDA BKV,X                   ; (bit 7: asleep, outside oLevel's regions: lv_bkact)
    BMI kbn_n
    LDA BKXL,X                  ; |x + 8 - px| < 40: x - px + 47 in 0..78
    SEC
    SBC PXL
    STA BT0
    LDA BKXH,X
    SBC PXH
    STA BT1                   ; A:BT0 + 47
    LDA BT0
    CLC
    ADC #47
    STA BT0
    LDA BT1
    ADC #0
    BNE kbn_n
    LDA BT0
    CMP #79
    BCS kbn_n
    LDA BKYL,X                  ; the same for y
    SEC
    SBC PYL
    STA BT0
    LDA BKYH,X
    SBC PYH
    STA BT1                   ; A:BT0 + 47
    LDA BT0
    CLC
    ADC #47
    STA BT0
    LDA BT1
    ADC #0
    BNE kbn_n
    LDA BT0
    CMP #79
    BCS kbn_n
    LDY NNEAR
    CPY #4
    BCS kbn_done
    TXA
    STA NEARI,Y
    INC NNEAR
kbn_n:
    INX
    JMP kbn_l
kbn_done:
    RTS
; the near blocks against the query box: carry set and BKHIT if one meets it
blk_query:
    LDY #0
kbq_l:
    CPY NNEAR
    BCS kbq_none
    LDA NEARI,Y
    TAX
    STY BN
    JSR blk_meets
    LDY BN
    BCS kbq_hit
    INY
    BCC kbq_l
kbq_hit:
    LDA NEARI,Y
    STA BKHIT
    SEC
    RTS
kbq_none:
    JSR bl_meets                ; (the boulder, while there is one: BKHIT $FF)
    BCC kbq_no
    LDA #$FF
    STA BKHIT
    RTS
kbq_no:
    CLC
    RTS

; ---- a push (moveTo): block BKHIT a pixel along A (+1 right, -1 left) if nothing is
; there; the player moves on either way ----
blk_push:
    STA BDIR                    ; (not BT0: box_solid uses it)
    LDX BKHIT
    STX BSKIP
    JSR blk_box_x
    LDA BDIR                    ; the box shifted a pixel
    BMI kbp_l
    INC QX1L
    BNE kbp_r1
    INC QX1H
kbp_r1:
    INC QX2L
    BNE kbp_y
    INC QX2H
    JMP kbp_y
kbp_l:
    LDA QX1L
    BNE kbp_l1
    DEC QX1H
kbp_l1:
    DEC QX1L
    LDA QX2L
    BNE kbp_l2
    DEC QX2H
kbp_l2:
    DEC QX2L
kbp_y:
    LDX BKHIT
    LDA BKYL,X
    STA QY1L
    CLC
    ADC #15
    STA QY2L
    LDA BKYH,X
    STA QY1H
    ADC #0
    STA QY2H
    JSR box_solid
    BNE kbp_stay                 ; a solid there: it stays
    LDA #SN_PUSH                ; sndPush, unless it plays
    CMP SFXID+1
    BEQ kbp_q
    JSR sfx_req
kbp_q:
    JSR rest_clear              ; it moves: every block checks again
    LDX BKHIT
    STX BPSH                    ; (what was on it: tr_blocks)
    LDA BDIR
    BMI kbp_ml
    INC BKXL,X
    BNE kbp_done
    INC BKXH,X
    RTS
kbp_ml:
    LDA BKXL,X
    BNE kbp_ml1
    DEC BKXH,X
kbp_ml1:
    DEC BKXL,X
    JMP kbp_done
kbp_stay:
    LDA #$80
    STA PCRCK
kbp_done:
    LDA #$FF
    STA BSKIP
    RTS

; ---- the blocks drawn (build_spr): each a 16-line part, x / 2 ----
blk_draw:
    LDX #0
kbd_l:
    CPX NBK
    BCS kbd_done
    STX BI
    LDA BKXH,X
    LSR A
    STA SXH
    LDA BKXL,X
    ROR A
    STA SXL
    LDA BKYL,X
    STA SYL
    LDA BKYH,X
    STA SYH
    LDA #PB_GLO
    STA SGLO
    LDA #PB_PW
    STA SPW
    LDA #PB_PG
    STA SPG
    JSR spr_emit
    LDX BI
    INX
    JMP kbd_l
kbd_done:
    RTS
