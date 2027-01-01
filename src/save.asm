; ==========================================================================
; The high scores saved (bank 0, after src/scores.asm): the High Score Cart, else a SaveKey
; or an AtariVox in port 2. The devices' routines are Triangulum Privateer's (src/save.asm).
;
; The save is 25 bytes, the size of one high score table, the same on both: the records as
; they are in RAM (RMON0 on: SVREC bytes), zeros kept for what later carts add (whatever is
; there is written back as read), and a checksum: the bytes and SVVER sum to 0.
; The extended stats are four more like it (parts 1-4: 24 bytes, a checksum; the last with
; 7 counters to spare).
; - The HSC: our tables in its battery RAM as 7800basic's games keep theirs (our ID, the part
;   as the difficulty, five of its 69 slots).
; - The SaveKey: 32-byte records in its 7800basic area (our ID, the part, the 25 bytes, 4
;   zeros).
; Saving goes to the HSC while it has our slot or a free one, else to the SaveKey. Reading
; takes the HSC's if it is good, else the SaveKey's. Always with DMA off (the RIOT's port),
; but for the death's save:
; - The death (rc_die) saves part 0, the records, at once, as the original does, while the
;   game goes on: a second program with its own stack (sv_tick, after each flip), which stops
;   after SKWN bytes on the wire (sk_win), so the port is used in the vertical blank only. An
;   HSC needs no port: done in one go.
; What is read never lowers a record (sv_merge), at the boot or before a save: a device
; missed at the boot, or plugged in since, does not lose its records.
; ==========================================================================
SVIDH      = $53                  ; our ID ("SP": the user's choice)
SVIDL      = $50
SVVER      = $01
SVLEN      = 25
SWACNT     = $0281                ; (the RIOT's port A: 1 = an output, a bit)
SVREC      = 16                   ; part 0, the records' bytes: RMON0 .. RTUN2
SVSTN      = 24                   ; parts 1-4, the extended stats': 12 counters each
SVPARTS    = 4                    ; (the last)
SVBUF      = $47A0                ; the save's bytes; the routines' own (past the overlays'
SKB        = $47C0                ;   160 at most, src/levelbuild.asm)
SKA        = $47C1
SKAH       = $47C2
SKAL       = $47C3
SKT        = $47C4                ; (2)
SKM        = $47C6
SKC        = $47C7
SKK        = $47C8
SKH        = $47C9                ; (3)
HSNEW      = $47CC
SVP        = $47CD                ; the part
SKMS       = $47CF                ; (SKSP $47CE) the main program's stack pointer
SKW        = $47D0                ; the bytes left this blank (0: no limit, DMA is off)
SKN        = $47D1                ; (the last place read to)
SKWN       = 5                    ; the bytes a blank
SVSTK      = $BA                  ; the death's save's own stack: $01BA down (the game's comes
                              ;   down to $01D4; above DKFH, $019F)

; ---- the boot (the shell's sh_boot, a real game): the saved records ----
sv_load:
    LDA #SVPARTS
    STA SVP
svd_l:
    JSR sv_part
    DEC SVP
    BPL svd_l
    RTS
sv_part:                      ; part SVP read, then:
    JSR sv_read
sv_merge:                     ; each number in SVBUF higher than RAM's into RAM: BCD, low byte
    JSR sv_ptr                ;   first, 2 bytes each; part 0's first and last (the money, the
    TAY                       ;   tunnel man's) 3
svg_f:
    LDX #2
    LDA SVP
    BNE svg_c
    CPY #SVREC-1
    BEQ svg_3
    CPY #2
    BNE svg_c
svg_3:
    INX
svg_c:
    LDA SVBUF,Y
    CMP (PTR2),Y
    BEQ svg_e
    BCC svg_s
svg_k:
    LDA SVBUF,Y
    STA (PTR2),Y
    DEY
    DEX
    BNE svg_k
    BEQ svg_n
svg_e:
    DEY
    DEX
    BNE svg_c
    BEQ svg_n
svg_s:
    DEY
    DEX
    BNE svg_s
svg_n:
    TYA
    BPL svg_f
    RTS
sv_ptr:                       ; part SVP's place in RAM: PTR2; A its last byte's number
    LDX SVP
    LDA SVPL,X
    STA PTR2
    LDY #>STB
    LDA #SVSTN-1
    DEX
    BPL svt_s
    LDY #>RMON0
    LDA #SVREC-1
svt_s:
    STY PTR2+1
    RTS
SVPL:
    .byte <RMON0,<STB,<STB+24,<STB+48,<STB+72

; ---- the game over's end: the records saved, then shown (sc_run) ----
sv_over:
    JSR kl_add                ; the stats: the last level's kills, the death by its level
    LDA GLV                   ;   (5 on together)
    CMP #5
    BCC svo_l
    LDA #5
svo_l:
    ASL A
    ADC #SX_LEVEL-2
    TAY
    JSR st_inc
    JSR snd_quiet
    LDA #$60                  ; DMA off
    STA CTRL
svo_f:                        ; (the death's save, if not done yet)
    LDA SKSP
    BEQ svo_s
    JSR svk_g
    JMP svo_f
svo_s:
    JSR sv_save
    JMP sc_run

; ---- the death's save: after a flip, with SKSP not 0 ----
sv_tick:
    LDA SHHI                  ; (no idle loops: the step ended inside the blank, too little of
    BNE svk_g                 ;   it may be left)
    LDA SHLO
    CMP #3
    BCC svk_r
svk_g:
    LDA #SKWN
    STA SKW
    TSX
    STX SKMS
    LDX SKSP
    DEX
    BEQ svk_s
    INX                       ; on from where it stopped
    TXS
    PLP
svk_r:
    RTS
svk_s:                        ; its start
    LDX #SVSTK
    TXS
    LDA #0
    STA SVP
    JSR svs_p
    LDA #0
    STA SKSP
    STA SKW
    LDX SKMS
    TXS
    RTS
sk_yd:                        ; the rest in the next blank, if in the death's save
    LDA SKW
    BNE svw_y
svw_r:
    RTS
sk_win:                       ; a byte is through (the clock low: the bus can wait): the last
    LDA SKW                   ;   of this blank's? Carry kept
    BEQ svw_r
    DEC SKW
    BNE svw_r
svw_y:
    PHP
    TSX
    STX SKSP
    LDX SKMS
    TXS
    RTS
sv_save:                      ; every part
    LDA #SVPARTS
    STA SVP
svs_p:
    JSR sv_part
    JSR sv_ptr
    TAY
svs_c:
    LDA (PTR2),Y
    STA SVBUF,Y
    DEY
    BPL svs_c
    LDA #$00                  ; the checksum
    STA SVBUF+SVLEN-1
    JSR sv_sum
    EOR #$FF
    CLC
    ADC #$01
    STA SVBUF+SVLEN-1
    JSR hs_save
    BCC svs_n
    JSR sk_save               ; (nowhere to: the records last till the power goes)
svs_n:
    DEC SVP
    BPL svs_p
    RTS

sv_clr:                       ; every record and stat 0 (scrResetHighscores), and what is saved:
    LDX #SVREC                ;   our tables in the HSC and our records in the SaveKey, each
    LDA #$00                  ;   if it is there (RNEW too: after the records)
svc_l:
    STA RMON0,X
    DEX
    BPL svc_l
    LDX #95
svc_t:
    STA STB,X
    DEX
    BPL svc_t
    LDA #SVPARTS
    STA SVP
svc_p:
    JSR hs_read
    BCS svc_k
    JSR svc_z
    JSR hs_save
svc_k:
    JSR sk_load
    BCS svc_n
    JSR svc_z
    JSR sk_save
svc_n:
    DEC SVP
    BPL svc_p
    RTS
svc_z:                        ; an empty save, its checksum right
    JSR svr_z
    LDA #$100-SVVER
    STA SVBUF+SVLEN-1
    RTS

sv_read:                      ; the save into SVBUF: carry clear; none good: zeros, carry
    JSR hs_read               ;   set
    BCS svr_k
    JSR sv_sum
    BCC svs_r
svr_k:
    JSR sk_load
    BCS svr_z
    JSR sv_sum
    BCC svs_r
svr_z:
    LDX #SVLEN-1
    LDA #$00
svr_l:
    STA SVBUF,X
    DEX
    BPL svr_l
    SEC
svs_r:
    RTS

sv_sum:                       ; carry clear if SVBUF's bytes and SVVER sum to 0
    LDA #SVVER
    LDX #SVLEN-1
svm_l:
    CLC
    ADC SVBUF,X
    DEX
    BPL svm_l
    CMP #$01
    RTS

; ---- the High Score Cart ----
HSID1      = $1029                ; its battery RAM ($1000-$17FF; 7800basic's
HSID2      = $106E                ;   includes/hiscore.asm): each of its 69 slots' ID (two
HSDIFF     = $10B3                ;   bytes), difficulty ($7F unused), index; the tables,
HSINDEX    = $10F8                ;   25 bytes each, down from $17FA
HSSLOTS    = 69
hs_here:                      ; carry clear if an HSC is plugged in (its ROM's signature)
    LDA $3900
    CMP #$C6
    BNE hsh_n
    LDA $3904
    CMP #$FE
    BNE hsh_n
    CLC
    RTS
hsh_n:
    SEC
    RTS

hs_slot:                      ; our slot in Y (carry clear), from the top down as 7800basic
    LDA #$FF                  ;   finds its own; else carry set, HSNEW the first unused
    STA HSNEW                 ;   slot ($FF none: the HSC full)
    LDY #HSSLOTS
hss_l:
    DEY
    BMI hss_n
    LDA HSDIFF,Y
    CMP #$7F
    BEQ hss_e
    CMP SVP                   ; (our difficulty: the part)
    BNE hss_l
    LDA HSID1,Y
    CMP #SVIDH
    BNE hss_l
    LDA HSID2,Y
    CMP #SVIDL
    BNE hss_l
    CLC
    RTS
hss_e:
    STY HSNEW
hss_n:
    SEC
    RTS

hs_ptr:                       ; slot Y's table: PTR = $17FA less 25 for each slot from Y up
    LDA #$FA
    STA PTR
    LDA #$17
    STA PTR+1
hsp_l:
    LDA PTR
    SEC
    SBC #25
    STA PTR
    BCS hsp_c
    DEC PTR+1
hsp_c:
    INY
    CPY #HSSLOTS
    BNE hsp_l
    RTS

hs_read:                      ; our table into SVBUF: carry clear; set if no HSC or no table
    JSR hs_here
    BCS hsr_r
    JSR hs_slot
    BCS hsr_r
    JSR hs_ptr
    LDY #SVLEN-1
hsr_l:
    LDA (PTR),Y
    STA SVBUF,Y
    DEY
    BPL hsr_l
    CLC
hsr_r:
    RTS

hs_save:                      ; SVBUF to our table (a new slot if none, as 7800basic makes
    JSR hs_here               ;   one): carry clear; set if no HSC, or no slot free
    BCS hsw_r
    JSR hs_init
    JSR hs_slot
    BCC hsw_w
    LDY HSNEW
    BMI hsw_full
    LDA #SVIDH                ; (the new slot: our ID, the part; the indices from it up
    STA HSID1,Y               ;   renumbered 1, 2, ... as 7800basic does)
    LDA #SVIDL
    STA HSID2,Y
    LDA SVP
    STA HSDIFF,Y
    LDX #$00
hsw_i:
    INX
    TXA
    STA HSINDEX,Y
    INY
    CPY #HSSLOTS
    BNE hsw_i
    LDY HSNEW
hsw_w:
    JSR hs_ptr
    LDY #SVLEN-1
hsw_l:
    LDA SVBUF,Y
    STA (PTR),Y
    DEY
    BPL hsw_l
    CLC
hsw_r:
    RTS
hsw_full:
    SEC
    RTS

hs_init:                      ; an HSC never set up (its first page all $FF or all $00):
    LDY #$00                  ;   its header and every slot unused, as 7800basic does it
    LDA #$FF
hsi_a:
    AND $1000,Y
    DEY
    BNE hsi_a
    CMP #$FF
    BEQ hsi_go
    LDA #$00
hsi_o:
    ORA $1000,Y
    DEY
    BNE hsi_o
    CMP #$00
    BEQ hsi_go
    RTS
hsi_go:
    LDA #$03
    STA $1028
    LDY #$27
hsi_h:
    LDA #$00
    CPY #HSHEADN
    BCS hsi_z
    LDA HSHEAD,Y
hsi_z:
    STA $1000,Y
    DEY
    BPL hsi_h
    LDY #$89
    LDA #$7F
hsi_s:
    STA HSDIFF,Y
    DEY
    CPY #$FF
    BNE hsi_s
    RTS
HSHEAD:                       ; (7800basic's hscheader: then 28 zeros and a 3)
    .byte $00,$00,$68,$83,$AA,$55,$9C,$FF,$07,$12,$02,$1F
HSHEADN    = 12

; ---- the SaveKey: a 24LC256 on I2C, SDA on port 2's pin 3 (SWCHA bit 2), its clock on pin
; 4 (bit 3): an output drives the bit written, an input lets the line go (pulled up: high).
; None there: no ACK, and a save or a load stops at its first byte. Port 1's bits stay
; inputs ----
SK_SDA     = $04
SK_SCL     = $08
SK_BOTH    = $0C                  ; (both)
SK_DEV     = $A0                  ; the SaveKey's address on the bus (writing; + 1 reading)

sk_start:                     ; a start: SDA falls with the clock high (then the clock low)
    LDA #SK_BOTH
    STA SWCHA
    STA SWACNT
    LDA #SK_SCL
    STA SWCHA
    LDA #$00
    STA SWCHA
    RTS

sk_stop:                      ; a stop: SDA rises with the clock high; then both let go
    LDA #$00
    STA SWCHA
    LDA #SK_BOTH
    STA SWACNT
    LDA #SK_SCL
    STA SWCHA
    LDA #SK_BOTH
    STA SWCHA
    LDA #$00
    STA SWACNT
    RTS

sk_wbyte:                     ; A sent, high bit first (the clock low before and after):
    STA SKB                   ;   carry clear if the SaveKey took it (ACK), set if not
    LDA #SK_BOTH
    STA SWACNT
    LDX #8
skw_l:
    LDA #$00
    ASL SKB
    BCC skw_0
    LDA #SK_SDA
skw_0:
    STA SWCHA                 ; (the bit, the clock low; high; low)
    ORA #SK_SCL
    STA SWCHA
    AND #SK_SDA
    STA SWCHA
    DEX
    BNE skw_l
    LDA #SK_SCL               ; its ACK: SDA let go, the clock high, SDA read (bit 2 to
    STA SWACNT                ;   the carry: low, clear)
    STA SWCHA
    LDA SWCHA
    LSR A
    LSR A
    LSR A
    LDA #$00
    STA SWCHA
    JMP sk_win

sk_rbyte:                     ; A = a byte read, high bit first; then SKA sent after it ($00
    LDA #SK_SCL               ;   ACK: more to read; SK_SDA none: the last)
    STA SWACNT
    LDX #8
skr_l:
    LDA #SK_SCL
    STA SWCHA
    LDA SWCHA
    LSR A
    LSR A
    LSR A
    ROL SKB
    LDA #$00
    STA SWCHA
    DEX
    BNE skr_l
    LDA SKA
    STA SWCHA
    LDA #SK_BOTH
    STA SWACNT
    LDA SKA
    ORA #SK_SCL
    STA SWCHA
    LDA SKA
    STA SWCHA
    JSR sk_win
    LDA SKB
    RTS

sk_free:                      ; the bus freed: nine clocks with SDA let go (a SaveKey left
    JSR sk_yd
    LDA #SK_SCL               ;   mid-byte lets go of it by the ninth), then a stop
    STA SWACNT
    LDX #9
skf_l:
    LDA #$00
    STA SWCHA
    LDA #SK_SCL
    STA SWCHA
    DEX
    BNE skf_l
    JMP sk_stop

sk_addr:                      ; a start, the SaveKey written to, the address SKAH, SKAL:
    JSR sk_start              ;   carry set if it did not answer
    LDA #SK_DEV
    JSR sk_wbyte
    BCS skad_r
    LDA SKAH
    JSR sk_wbyte
    BCS skad_r
    LDA SKAL
    JSR sk_wbyte
skad_r:
    RTS

sk_poll:                      ; after a page written (a stop): until the SaveKey answers
    LDA #$00                  ;   again, its write done (5 ms at most; tried 512 times, about
    STA SKT                   ;   40 ms): carry set if it never does
    LDA #$02
    STA SKT+1
skp_l:
    JSR sk_start
    LDA #SK_DEV
    JSR sk_wbyte
    BCC skp_ok
    DEC SKT
    BNE skp_l
    DEC SKT+1
    BNE skp_l
    JSR sk_stop
    SEC
    RTS
skp_ok:
    JSR sk_stop
    CLC
    RTS

; ---- the SaveKey: one record ----
SKM_SAVE   = 0
SKM_CHECK  = 1
SKREC      = 32                   ; a record: the ID, the part, 25 bytes, 4 zeros
sk_save:                      ; SVBUF to our record (or the first unused): carry clear
    JSR sk_free
    LDA #SKM_SAVE
    STA SKM
    JSR sv_find
    BCS sksv_r
    JSR sk_addr
    BCS sksv_f
    LDA #SVIDH
    JSR sk_wbyte
    BCS sksv_f
    LDA #SVIDL
    JSR sk_wbyte
    BCS sksv_f
    LDA SVP                   ; (the part)
    JSR sk_wbyte
    BCS sksv_f
    LDA #$00
    STA SKC
sksv_l:
    LDX SKC                   ; (the 25 bytes, then zeros to the record's end)
    LDA #$00
    CPX #SVLEN
    BCS sksv_z
    LDA SVBUF,X
sksv_z:
    JSR sk_wbyte
    BCS sksv_f
    INC SKC
    LDA SKC
    CMP #SKREC-3
    BNE sksv_l
    JSR sk_stop
    JMP sk_poll
sksv_f:
    JSR sk_stop
    SEC
sksv_r:
    RTS

sk_load:                      ; our record's 25 bytes into SVBUF: carry clear; set if none
    JSR sk_free
    LDA #SKM_CHECK
    STA SKM
    JSR sv_find
    BCS sksv_r
    LDA SKAL                  ; (past the ID and the part)
    ADC #3
    STA SKAL
    LDX #0
    LDA #SVLEN-1
sk_rn:                        ; the bytes at SKAH, SKAL into SVBUF+X .. SVBUF+A: carry clear;
    STX SKC                   ;   set if the SaveKey does not answer. The bus stopped
    STA SKN
    JSR sk_addr
    BCS sksv_f
    JSR sk_start
    LDA #SK_DEV+1
    JSR sk_wbyte
    BCS sksv_f
skld_l:
    LDX SKC
    LDA #$00                  ; (an ACK after each but the last)
    CPX SKN
    BNE skld_a
    LDA #SK_SDA
skld_a:
    STA SKA
    JSR sk_rbyte
    LDX SKC
    STA SVBUF,X
    INC SKC
    CPX SKN
    BNE skld_l
    JSR sk_stop
    CLC
    RTS

sv_find:                      ; our record at SKAH, SKAL (carry clear), from $6000:
    LDA #$60                  ;   its ID's and part's, or (saving) the first unused; carry
    STA SKAH                  ;   set if none (or no SaveKey)
    LDA #$00
    STA SKAL
    LDA #255
    STA SKK
svf_l:
    LDX #SKH-SVBUF            ; (its first three bytes)
    LDA #SKH-SVBUF+2
    JSR sk_rn
    BCS svf_r
    LDA SKH                   ; unused: the save's, if saving
    CMP #$FF
    BEQ svf_free
    CMP #SVIDH
    BNE svf_n
    LDA SKH+1
    CMP #SVIDL
    BNE svf_n
    LDA SKH+2                 ; (the part)
    CMP SVP
    BNE svf_n
    CLC
    RTS
svf_free:
    LDA SKM
    CMP #$01
    RTS
svf_n:
    LDA SKAL                  ; the next record
    CLC
    ADC #SKREC
    STA SKAL
    BCC svf_c
    INC SKAH
svf_c:
    DEC SKK
    BNE svf_l
    SEC                       ; (the area full)
svf_r:
    RTS
