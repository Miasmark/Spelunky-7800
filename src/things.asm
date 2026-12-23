;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
; Things common to every area, in bank 2 after the shell (play-time code, called
; through the fixed bank's th_call: A = an entry's offset in the shell's header; the
; caller's bank back after). Nothing here switches banks. docs/GAME.md.
;
; The treasure (oTreasure and its kinds; src/treasure.asm keeps the names, tr_bank and
; obj_hide in the fixed bank):
; - the level's treasures are the builder's list (TRXL.. TRK TRC: src/treasure.asm),
;   still. TRK: the kind (bits 0-5), bit 6 loose (nothing holds it: it falls when in
;   the view), bit 7 taken or moving;
; - moving treasure is a slot: type 20 small (origin 2), 21 big (4), 22 the gold bars
;   (8), 23 a gold bar (4); x - origin, y - origin kept (EX, EY), EHP its kind, ECNT
;   its rank in the order made (the level's keep theirs; made in play: TRNR on), EAL0
;   its alarm[0] (canCollect at 0), the speeds 8.8 (ESTRT en_grav's run);
; - each step after the player's: the counting, the pickup (the level's and the
;   slots'), then the loose level treasures in the view become slots (TRCHK: look again
;   for loose ones: the level's start, a blast);
; - a slot's step (oTreasure's, in the view +-16): tr_body.
; Per kind (stbuild.py, after this code): TKVL/TKVH the value (BCD), TKX0..TKY1 its
; sprite's box from the origin, TKOX/TKOY the origin, TKW 1 if alarm[0] 20 (gems),
; TKT the slot type, TKGLO/TKPW/TKPG its sprite's header.
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

; (the scarab's temporaries in bank 4 at the same addresses: never at once)
TRMXL      = $4F14            ; a treasure made: x, y (the original's), kind, speeds
TRMXH      = $4F15
TRMYL      = $4F16
TRMYH      = $4F17
TRMK       = $4F18
TRMVX      = $4F19            ; (whole, signed)
TRMVY      = $4F1A
TRQXL      = $4F1B            ; the treasure looked at: x, y, kind
TRQXH      = $4F1C
TRQYL      = $4F1D
TRQYH      = $4F1E
TRQK       = $4F1F
TRCL       = TRMXL            ; (tr_body's collisions: left, right, bottom)
TRCR       = TRMXH
TRCB       = TRMYL

; ---- each step after the player's ----
tr_step:
    JSR tr_count
    JSR tr_pick
    JMP tr_loose

tr_count:
    LDA CCNT                  ; the counting
    BEQ tr_pay
    DEC CCNT
    RTS
tr_pay:
    LDA COLL2                 ; more than 100: 100 of it
    BNE tr_100
    LDA COLL1
    CMP #2
    BCS tr_100
    CMP #1
    BNE tr_all
    LDA COLL0
    BEQ tr_all
tr_100:
    SED
    CLC
    LDA MONEY1
    ADC #1
    STA MONEY1
    LDA MONEY2
    ADC #0
    STA MONEY2
    CLC                       ; (global.xmoney too)
    LDA XMON1
    ADC #1
    STA XMON1
    LDA XMON2
    ADC #0
    STA XMON2
    SEC
    LDA COLL1
    SBC #1
    STA COLL1
    LDA COLL2
    SBC #0
    STA COLL2
    CLD
    RTS
tr_all:
    LDA COLL1                 ; none collected (COLL2 is 0 here): nothing to add, so no
    ORA COLL0                 ;   call (tests in the caller: docs/DISPLAYBANKS.md 6)
    BEQ tra_r
    LDA #27
    JMP b0_call               ; all of it
tra_r:
    RTS

; ---- the pickup (not dead, not stunned): the nearest treasure, if a box met the
; player's; the level's within two rows of the player's (TRROW), then the slots ----
tr_pick:
    LDA DEAD
    ORA STUNNED
    BEQ tp_go
    RTS
tp_go:
    LDA #0
    STA TRHIT
    LDA #$FF
    STA TRDL
    STA TRDH
    LDA PYH                   ; the player's row, and the treasures two rows either side
    ASL A
    ASL A
    ASL A
    ASL A
    STA TRSL
    LDA PYL
    LSR A
    LSR A
    LSR A
    LSR A
    ORA TRSL
    PHA
    CLC
    ADC #3
    CMP #TRLH+1
    BCC tr_e
    LDA #TRLH
tr_e:
    TAX
    LDA TRROW,X
    STA TREND
    PLA
    SEC
    SBC #2
    BCS tr_s
    LDA #0
tr_s:
    CMP #TRLH+1
    BCC tr_s1
    LDA #TRLH
tr_s1:
    TAX
    LDA TRROW,X
    CMP TREND
    BCS tp_sl
    TAX
tr_l:
    STX TRI
    LDA TRK,X
    BMI tp_n                  ; (taken, or moving: a slot)
    JSR trs_ld
    JSR tr_one
tp_n:
    LDX TRI
    INX
    CPX TREND
    BNE tr_l
tp_sl:
    LDX #0                    ; the moving ones (active)
tp_sll:
    CPX NEN
    BCS tp_end
    LDA ETYP,X
    CMP #ET_TRS
    BCC tp_sn
    CMP #ET_TRBAR+1
    BCS tp_sn
    LDA EACT,X
    BEQ tp_sn
    TXA
    ORA #$80
    STA TRI
    JSR trd_ld
    JSR tr_one
    LDA TRI
    AND #$7F
    TAX
tp_sn:
    INX
    JMP tp_sll
tp_end:
    LDA TRHIT                 ; a box met: collect the nearest, if it can be
    BEQ tr_r
    LDX TRBEST
    BMI tp_slot
    LDA TRK,X
    AND #$3F
    TAY
    LDA TKW,Y
    BEQ tr_take
    LDA LSTEPH                ; (the big gems: from their 20th step)
    BNE tr_take
    LDA LSTEPL
    CMP #20
    BCC tr_r
tr_take:
    JMP tr_collect
tp_slot:
    TXA
    AND #$7F
    TAX
    LDA EAL0,X                ; (canCollect: its alarm done)
    BNE tr_r
    JMP tr_scol
tr_r:
    RTS

trs_ld:                       ; the level's treasure X: TRQ (x, y, kind)
    LDA TRK,X
    AND #$3F
    STA TRQK
    LDA TRXL,X
    STA TRQXL
    LDA TRXH,X
    STA TRQXH
    LDA TRYL,X
    STA TRQYL
    LDA TRYH,X
    STA TRQYH
    RTS
trd_ld:                       ; slot X's treasure: TRQ (x, y the original's, kind)
    LDY EHP,X
    STY TRQK
    LDA EXL,X
    CLC
    ADC TKOX,Y
    STA TRQXL
    LDA EXH,X
    ADC #0
    STA TRQXH
    LDA EYL,X
    CLC
    ADC TKOY,Y
    STA TRQYL
    LDA EYH,X
    ADC #0
    STA TRQYH
    RTS

to_r0:
    RTS
tr_one:                       ; the treasure TRQ (TRI its number; bit 7: a slot): does
    LDA TRQXL                 ;   its box meet the player's; is it the nearest so far
    SEC                       ; dx: within 32
    SBC PXL
    STA TRDX
    TAY
    LDA TRQXH
    SBC PXH
    JSR tr_near
    BCS to_r0
    LDA TRQYL                 ; dy: within 32
    SEC
    SBC PYL
    STA TRDY
    TAY
    LDA TRQYH
    SBC PYH
    JSR tr_near
    BCS to_r0
    LDY TRQK                  ; the box against the player's: x + L <= px + 8 and
    LDA TRDX                  ;   x + R >= px - 8 (and y), as dx + L + 128 <= 136
    CLC                       ;   and dx + R + 128 >= 120
    ADC TKX0,Y
    EOR #$80
    CMP #137
    BCS to_d
    LDA TRDX
    CLC
    ADC TKX1,Y
    EOR #$80
    CMP #120
    BCC to_d
    LDA TRDY
    CLC
    ADC TKY0,Y
    EOR #$80
    CMP #137
    BCS to_d
    LDA TRDY
    CLC
    ADC TKY1,Y
    EOR #$80
    CMP #120
    BCC to_d
    LDA #1
    STA TRHIT
to_d:
    LDA TRDX                  ; dx^2 + dy^2
    JSR tr_abs
    TAY
    LDA SQL,Y
    STA TRSL
    LDA SQH,Y
    STA TRSH
    LDA TRDY
    JSR tr_abs
    TAY
    LDA SQL,Y
    CLC
    ADC TRSL
    STA TRSL
    LDA SQH,Y
    ADC TRSH
    STA TRSH
    LDA TRSL                  ; nearer, or as near and made first: the nearest
    CMP TRDL
    LDA TRSH
    SBC TRDH
    BCC to_best
    LDA TRSL
    CMP TRDL
    BNE to_r
    LDA TRSH
    CMP TRDH
    BNE to_r
    JSR tr_rank
    CMP TRBR
    BCS to_r
to_best:
    LDA TRSL
    STA TRDL
    LDA TRSH
    STA TRDH
    LDA TRI
    STA TRBEST
    JSR tr_rank
    STA TRBR
to_r:
    RTS

tr_rank:                      ; TRI's rank in the order made
    LDX TRI
    BMI tk_s
    LDA TRC,X
    RTS
tk_s:
    TXA
    AND #$7F
    TAX
    LDA ECNT,X
    RTS

tr_near:                      ; A (high), Y (low): C clear if -31..31
    CMP #0
    BEQ tn_p
    CMP #$FF
    BNE tn_far
    CPY #$E1
    BCC tn_far
    CLC
    RTS
tn_p:
    CPY #32
    RTS
tn_far:
    SEC
    RTS

tr_abs:                       ; |A|
    BPL ta_r
    EOR #$FF
    CLC
    ADC #1
ta_r:
    RTS

tr_value:                     ; kind Y's value to the collected, 20 on the counter
    TYA                       ; (its counter: TKCNT; G3-9)
    PHA
    LDA TKCNT,Y
    JSR kc_inc
    PLA
    TAY
    LDA #SN_GEM               ; (sound: gold the coin, kinds 0, 1, 5, 6; gems the gem)
    CPY #2
    BCC trv_c
    CPY #5
    BCC trv_s
    CPY #7
    BCS trv_s
trv_c:
    LDA #SN_COIN
trv_s:
    JSR sfx_req
    SED                       ;   (100 at most)
    CLC
    LDA COLL0
    ADC TKVL,Y
    STA COLL0
    LDA COLL1
    ADC TKVH,Y
    STA COLL1
    LDA COLL2
    ADC #0
    STA COLL2
    CLD
    LDA CCNT
    CLC
    ADC #20
    CMP #101
    BCC tv_c
    LDA #100
tv_c:
    STA CCNT
    RTS

TKCNT:                        ; the kinds' counters (levelbuild.TREASURES, then the made
    .byte 2,3,9,7,5,0,1,4,6,8 ;   ones: goldbar, goldbars, bigrubies, bigsapphires,
                              ;   bigemeralds, gold, nuggets, emeralds, sapphires, rubies)
tr_scol:                      ; slot X's treasure collected: its value; the slot gone
    LDY EHP,X
    JSR tr_value
    LDX TRBEST
    TXA
    AND #$7F
    TAX
    LDA #ET_NONE
    STA ETYP,X
    DEC NITEM
    RTS

tr_collect:                   ; the level's treasure X: collected
    LDA TRK,X
    AND #$3F
    TAY
    LDA TRK,X
    ORA #$80
    STA TRK,X
    JSR tr_value
    LDX TRBEST
tr_hide:                      ; the level's treasure X (kind Y): its sprite hidden
    LDA TRXL,X                ; its table entry: x (x - ox) / 2, y - oy
    SEC
    SBC TKOX,Y
    STA MT0
    LDA TRXH,X
    SBC #0
    CMP #$80
    ROR A
    STA MT1
    ROR MT0
    LDA TRYL,X
    SEC
    SBC TKOY,Y
    STA MT2
    LDA TRYH,X
    SBC #0
    STA MT3
    LDA #24
    JMP b0_call

; ---- the loose level treasures: looked for again when TRCHK is set (the level's start,
; a blast); in the view (+-16) they become slots, keeping their rank ----
tr_loose:
    LDA ENVG                  ; a push block moved: what was on it, or beside it
    CMP TRENV
    BEQ tlo_b
    STA TRENV
    JSR tr_blocks
tlo_b:
    LDA TRCHK
    BEQ tlo_c
    LDA #0
    STA TRCHK
    LDA #80                    ;@PROF
    STA MARK                  ;@PROF
    JSR tr_check
    LDA #81                    ;@PROF
    STA MARK                  ;@PROF
    JSR im_check              ; (the rocks, skulls, jars: src/items.asm)
    LDA #$FF                  ; (the blast's rectangle: empty again)
    STA BRX0
    STA BRY0
    LDA #0
    STA BRX1
    STA BRY1
    LDA #82                    ;@PROF
    STA MARK                  ;@PROF
tlo_c:
    LDA TRNL
    BEQ tlo_r
    LDX #0
tlo_l:
    CPX LVNTR
    BCS tlo_r
    LDA TRK,X
    AND #$C0
    CMP #$40
    BNE tlo_n
    STX TRI
    JSR trs_ld
    JSR tr_view
    BCC tlo_n1
    JSR tr_conv
tlo_n1:
    LDX TRI
tlo_n:
    INX
    JMP tlo_l
tlo_r:
    RTS

tr_blocks:                    ; each block falling, or just pushed: the cells about it
    LDX #0                    ;   (a column to its left, two to its right, a row up and
tbk_l:                        ;   down) into the loose checks' rectangle
    CPX NBK
    BCS tbk_r
    LDA BKV,X
    BMI tbk_n                 ; (asleep)
    BNE tbk_a
    CPX BPSH
    BNE tbk_n
tbk_a:
    LDA BKXL,X
    LDY BKXH,X
    JSR tbk_cell
    CMP BRX0
    BCS tbk_1
    STA BRX0
tbk_1:
    CLC
    ADC #3
    CMP BRX1
    BCC tbk_2
    STA BRX1
tbk_2:
    LDA BKYL,X
    LDY BKYH,X
    JSR tbk_cell
    CMP BRY0
    BCS tbk_3
    STA BRY0
tbk_3:
    CLC
    ADC #2
    CMP BRY1
    BCC tbk_4
    STA BRY1
tbk_4:
    LDA #1
    STA TRCHK
tbk_n:
    INX
    JMP tbk_l
tbk_r:
    LDA #$FF
    STA BPSH
    RTS
tbk_cell:                     ; Y:A >> 4, less 1 (X kept)
    LSR A
    LSR A
    LSR A
    LSR A
    STA XMT
    TYA
    ASL A
    ASL A
    ASL A
    ASL A
    ORA XMT
    SEC
    SBC #1
    RTS

tr_check:                     ; each level treasure not taken: loose (bit 6) if nothing
    LDA #0                    ;   is under it, or a wall on one side only (it would
    STA TRNL                  ;   move: oTreasure's step)
    LDX #0
tck_l:
    CPX LVNTR
    BCS tck_r
    LDA TRK,X
    BMI tck_n
    JSR tr_inbr               ; outside the blast's cells: as it was
    BCS tck_in
    LDA TRK,X
    AND #$40
    BEQ tck_n
    INC TRNL
    BNE tck_n
tck_in:
    LDA TRK,X
    AND #$BF
    STA TRK,X
    STX TRI
    JSR trs_ld
    JSR tr_setcol
    JSR en_near               ; (the push blocks about it: one may hold it up)
    JSR ecol_bot
    BEQ tck_lo
    JSR ecol_left
    STA TRMVY
    JSR ecol_right
    CMP TRMVY
    BEQ tck_n1
tck_lo:
    LDX TRI
    LDA TRK,X
    ORA #$40
    STA TRK,X
    INC TRNL
tck_n1:
    LDX TRI
tck_n:
    INX
    JMP tck_l
tck_r:
    RTS

tr_inbr:                      ; level treasure X's cell in BRX0..BRX1, BRY0..BRY1: carry
    LDA TRXH,X                ;   set (X kept)
    ASL A
    ASL A
    ASL A
    ASL A
    STA XMT
    LDA TRXL,X
    LSR A
    LSR A
    LSR A
    LSR A
    ORA XMT
    CMP BRX0
    BCC tib_no
    CMP BRX1
    BEQ tib_y
    BCS tib_no
tib_y:
    LDA TRYH,X
    ASL A
    ASL A
    ASL A
    ASL A
    STA XMT
    LDA TRYL,X
    LSR A
    LSR A
    LSR A
    LSR A
    ORA XMT
    CMP BRY0
    BCC tib_no
    CMP BRY1
    BEQ tib_in
    BCS tib_no
tib_in:
    SEC
    RTS
tib_no:
    CLC
    RTS

tr_setcol:                    ; TRQ as a slot for the collision tests: EXC, EYC (x, y
    LDY TRQK                  ;   less the origin), its type's bounds
    LDA TRQXL
    SEC
    SBC TKOX,Y
    STA EXCL
    LDA TRQXH
    SBC #0
    STA EXCH
    LDA TRQYL
    SEC
    SBC TKOY,Y
    STA EYCL
    LDA TRQYH
    SBC #0
    STA EYCH
    LDA EXCL                  ; (a new base for ebase)
    EOR #$FF
    STA ECKXL
    LDA #0
    STA EBIG
    LDA TKT,Y
    TAY
    LDA ETBL,Y
    STA EBL
    LDA ETBT,Y
    STA EBT
    LDA ETBR,Y
    STA EBR
    LDA ETBB,Y
    STA EBB
    RTS

tr_view:                      ; TRQ in oTreasure's view: x > VX - 16, x < VX + 336, y >
    LDA TRQXL                 ;   OVY - 16, y < OVY + 256: carry set
    SEC
    SBC VXL
    STA MT0
    LDA TRQXH
    SBC VXH
    STA MT1
    LDA MT0
    CLC
    ADC #15
    STA MT0
    LDA MT1
    ADC #0
    BMI tv_no
    BEQ tv_y
    CMP #1
    BNE tv_no
    LDA MT0
    CMP #95                   ; (350 - 256 + 1)
    BCS tv_no
tv_y:
    LDA TRQYL
    SEC
    SBC OVYL
    STA MT0
    LDA TRQYH
    SBC OVYH
    STA MT1
    LDA MT0
    CLC
    ADC #15
    STA MT0
    LDA MT1
    ADC #0
    BMI tv_no
    BEQ tv_yes
    CMP #1
    BNE tv_no
    LDA MT0
    CMP #15                   ; (270 - 256 + 1)
    BCS tv_no
tv_yes:
    SEC
    RTS
tv_no:
    CLC
    RTS

tr_conv:                      ; the level's treasure TRI (TRQ loaded) to a slot: taken
    LDX TRI                   ;   from the list, its sprite hidden, the slot made with
    LDA TRK,X                 ;   its rank, still; a gem's alarm what is left of its 20
    ORA #$80
    STA TRK,X
    DEC TRNL
    LDY TRQK
    JSR tr_hide
    LDA TRQXL
    STA TRMXL
    LDA TRQXH
    STA TRMXH
    LDA TRQYL
    STA TRMYL
    LDA TRQYH
    STA TRMYH
    LDA TRQK
    STA TRMK
    LDA #0
    STA TRMVX
    STA TRMVY
    LDX TRI
    LDA TRC,X
    JSR tr_new
    BCS tcv_r
    LDA EAL0,X                ; (made with 20: what is left of it at this step)
    BEQ tcv_r
    LDA LSTEPH
    BNE tcv_0
    LDA #20
    SEC
    SBC LSTEPL
    BCS tcv_a
tcv_0:
    LDA #0
tcv_a:
    STA EAL0,X
tcv_r:
    RTS

; ---- a treasure made (SH_TRMAKE): TRM (x, y the original's, kind, whole speeds); its
; rank the next made in play ----
tr_make:
    LDA TRNR
    CMP #$FF
    BEQ tm_k
    INC TRNR
tm_k:
tr_new:                       ; (A: its rank) slot X, carry clear; carry set: no slot
    PHA
    JSR en_new
    PLA
    BCS tn_r
    STA ECNT,X
    LDY TRMK
    TYA
    STA EHP,X
    LDA TKT,Y
    STA ETYP,X
    LDA TRMXL
    SEC
    SBC TKOX,Y
    STA EXL,X
    LDA TRMXH
    SBC #0
    STA EXH,X
    LDA TRMYL
    SEC
    SBC TKOY,Y
    STA EYL,X
    LDA TRMYH
    SBC #0
    STA EYH,X
    LDA #0
    STA EVXL,X
    STA EVYL,X
    LDA TRMVX
    STA EVXH,X
    LDA TRMVY
    STA EVYH,X
    LDA #$FF                  ; (a new run for en_grav)
    STA ESTRT,X
    LDA TKW,Y                 ; the gems: alarm[0] 20
    BEQ tn_a
    LDA #20
tn_a:
    STA EAL0,X
    LDA #1                    ; makeActive
    STA EACT,X
    LDA TKGLO,Y
    STA EN0GLO,X
    LDA TKPW,Y
    STA EN0PW,X
    LDA TKPG,Y
    STA EN0PG,X
    INC NITEM
    CLC
tn_r:
    RTS

; ---- a moving treasure's step (SH_TRBODY; slot EK, en_load done): oTreasure's, in
; its view: the walls and the floor before moveTo; gravity 0.6 off the floor (8 at
; most); a ceiling turns it (* 0.8) or puts it a pixel down; a wall halves and turns
; xVel; the floor: friction (0.3, 0 under 0.1), a pixel up if it can't stay a pixel
; lower, yVel 0; a wall on one side: a pixel off it ----
tr_body:
    LDX EK
    LDA ESTAT,X               ; made among this step's steps: its own from the next
    BPL tb_old                ;   (ESTAT bit 7, set by its maker)
    LDA #0
    STA ESTAT,X
    RTS
tb_old:
    JSR trd_ld
    JSR tr_view
    BCS tb_go
    RTS
tb_go:
    LDX EK                    ; at rest, nothing about it changed: as the last step
    LDA ESTAT,X
    AND #$40
    BEQ tb_full
    LDA EANL,X
    CMP ENVG
    BNE tb_full
    LDA EVXL,X
    ORA EVXH,X
    ORA EVYL,X
    ORA EVYH,X
    BNE tb_full
    RTS
tb_full:
    LDA ESTAT,X
    AND #$BF
    STA ESTAT,X
    LDA EXCL
    STA TBS0
    LDA EXCH
    STA TBS1
    LDA EYCL
    STA TBS2
    LDA EYCH
    STA TBS3
    JSR tb_body
    LDX EK                    ; nothing changed: at rest
    LDA EXCL
    CMP TBS0
    BNE tb_mv
    LDA EXCH
    CMP TBS1
    BNE tb_mv
    LDA EYCL
    CMP TBS2
    BNE tb_mv
    LDA EYCH
    CMP TBS3
    BNE tb_mv
    LDA EVXL,X
    ORA EVXH,X
    ORA EVYL,X
    ORA EVYH,X
    BNE tb_mv
    LDA ESTRT,X
    CMP #$FF
    BNE tb_mv
    LDA ESTAT,X
    ORA #$40
    STA ESTAT,X
    LDA ENVG
    STA EANL,X
tb_mv:
    RTS
TBS0       = $7F98            ; (x, y before the step)
TBS1       = $7F99
TBS2       = $7F9A
TBS3       = $7F9B
tb_body:
    JSR ecol_left
    STA TRCL
    JSR ecol_right
    STA TRCR
    JSR ecol_bot
    STA TRCB
    JSR en_moveto
    LDA TRCB
    BNE tb_cap
    LDX EK                    ; yVel + 0.6: exact tenths (en_grav) if a sum of tenths
    LDA EVYL,X
    STA MT0
    LDA EVYH,X
    STA MT1
    JSR abs_mt
    LDA MT0
    CMP #101
    BEQ tb_gt
    LDX #9
tb_gl:
    CMP TENFR,X
    BEQ tb_gt
    DEX
    BPL tb_gl
    LDX EK
    LDA EVYL,X
    CLC
    ADC #154
    STA EVYL,X
    LDA EVYH,X
    ADC #0
    STA EVYH,X
    LDA #$FE
    STA ESTRT,X
    JMP tb_cap
tb_gt:
    LDA #6
    JSR en_grav
tb_cap:
    LDX EK                    ; at most 8
    LDA EVYH,X
    BMI tb_top
    CMP #8
    BCC tb_top
    BNE tb_c8
    LDA EVYL,X
    BEQ tb_top
tb_c8:
    LDA #8
    STA EVYH,X
    LDA #0
    STA EVYL,X
    LDA #$FF
    STA ESTRT,X
tb_top:
    JSR ecol_top              ; a ceiling: rising, yVel = -yVel * 0.8; else down a pixel
    BEQ tb_wall
    LDX EK
    LDA EVYH,X
    BPL tb_t1
    LDA EVYL,X
    STA MT0
    LDA EVYH,X
    STA MT1
    LDA #4
    LDY #5
    JSR vscale_mt
    LDX EK
    LDA #0
    SEC
    SBC MP0
    STA EVYL,X
    LDA #0
    SBC MP1
    STA EVYH,X
    LDA #$FF
    STA ESTRT,X
    JMP tb_wall
tb_t1:
    INC EYCL
    BNE tb_wall
    INC EYCH
tb_wall:
    LDA TRCL                  ; a wall: xVel = -xVel * 0.5
    ORA TRCR
    BEQ tb_flo
    LDX EK
    LDA EVXL,X
    STA MT0
    LDA EVXH,X
    STA MT1
    LDA #1
    LDY #2
    JSR vscale_mt
    LDX EK
    LDA #0
    SEC
    SBC MP0
    STA EVXL,X
    LDA #0
    SBC MP1
    STA EVXH,X
tb_flo:
    LDA TRCB
    BEQ tb_side
    LDX EK                    ; |xVel| under 0.1: 0; else * 0.3
    LDA EVXL,X
    STA MT0
    LDA EVXH,X
    STA MT1
    JSR abs_mt
    LDA MT1
    BNE tb_f3
    LDA MT0
    CMP #26
    BCS tb_f3
    LDX EK
    LDA #0
    STA EVXL,X
    STA EVXH,X
    JMP tb_up
tb_f3:
    LDX EK
    LDA EVXL,X
    STA MT0
    LDA EVXH,X
    STA MT1
    LDA #3
    LDY #10
    JSR vscale_mt
    LDX EK
    LDA MP0
    STA EVXL,X
    LDA MP1
    STA EVXH,X
tb_up:
    LDA EYCL                  ; a pixel up; back down if it can't stay up; yVel 0
    BNE tb_u1
    DEC EYCH
tb_u1:
    DEC EYCL
    JSR ecol_bot
    BNE tb_u2
    INC EYCL
    BNE tb_u2
    INC EYCH
tb_u2:
    LDX EK
    LDA #0
    STA EVYL,X
    STA EVYH,X
    LDA #$FF
    STA ESTRT,X
tb_side:
    LDA TRCL                  ; a wall on the left: right a pixel (not walled both
    BEQ tb_sr                 ;   sides); on the right: left a pixel
    LDA TRCR
    BNE tb_r
    INC EXCL
    BNE tb_r
    INC EXCH
    RTS
tb_sr:
    LDA TRCR
    BEQ tb_r
    LDA EXCL
    BNE tb_s1
    DEC EXCH
tb_s1:
    DEC EXCL
tb_r:
    RTS
