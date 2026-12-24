; the effects' POKEY frames (tools/sfxconv.py; bank 2)
SFXL:
    .byte <SFX_bowpull,<SFX_climb1,<SFX_climb2,<SFX_throw,<SFX_pickup,<SFX_coin,<SFX_gem,<SFX_jump,<SFX_chestopen,<SFX_die,<SFX_damsel,<SFX_kiss,<SFX_teleport,0,0,<SFX_steps,<SFX_push,<SFX_jetpack,<SFX_whip,<SFX_break,<SFX_arrowtrap,<SFX_hit,<SFX_hurt,<SFX_crunch,<SFX_mattockbreak,0,0,0,0,0,0,<SFX_hat,<SFX_ohat,<SFX_snare,<SFX_kick,<SFX_kicksnare,<SFX_thud,<SFX_thump,<SFX_cavemandie,<SFX_explosion,<SFX_shotgun,<SFX_smallexplode,<SFX_ghost,0,0,0,0
SFXH:
    .byte >SFX_bowpull,>SFX_climb1,>SFX_climb2,>SFX_throw,>SFX_pickup,>SFX_coin,>SFX_gem,>SFX_jump,>SFX_chestopen,>SFX_die,>SFX_damsel,>SFX_kiss,>SFX_teleport,0,0,>SFX_steps,>SFX_push,>SFX_jetpack,>SFX_whip,>SFX_break,>SFX_arrowtrap,>SFX_hit,>SFX_hurt,>SFX_crunch,>SFX_mattockbreak,0,0,0,0,0,0,>SFX_hat,>SFX_ohat,>SFX_snare,>SFX_kick,>SFX_kicksnare,>SFX_thud,>SFX_thump,>SFX_cavemandie,>SFX_explosion,>SFX_shotgun,>SFX_smallexplode,>SFX_ghost,0,0,0,0
SFX_bowpull:                ; 141 frames: AUDF, AUDC (POKEY)
    .byte $8C,$F0,$87,$F0,$87,$F0,$86,$F0,$86,$F0,$86,$F0,$86,$F0,$86,$F0
    .byte $86,$F0,$86,$F0,$86,$F0,$86,$F0,$85,$F0,$84,$F0,$85,$F0,$87,$34
    .byte $C7,$F0,$86,$F0,$84,$3D,$C7,$F0,$86,$F0,$86,$3C,$C7,$F0,$85,$3F
    .byte $C6,$90,$86,$F0,$85,$34,$C6,$3D,$C6,$90,$85,$43,$C6,$90,$86,$42
    .byte $C6,$42,$C6,$43,$C6,$3A,$C6,$3F,$C6,$2D,$C6,$3A,$C6,$39,$C6,$37
    .byte $C6,$37,$C5,$34,$C6,$30,$C5,$30,$C5,$30,$C5,$2E,$C5,$2D,$C5,$2B
    .byte $C4,$2A,$C4,$28,$C4,$28,$C4,$28,$C4,$25,$C4,$24,$C3,$24,$C3,$21
    .byte $C3,$21,$C3,$F6,$A3,$EF,$A3,$E8,$A3,$E2,$A2,$DB,$A2,$D5,$A2,$CE
    .byte $A2,$C8,$A2,$C2,$A1,$BC,$A1,$B7,$A1,$B2,$A1,$AC,$A1
SFX_climb1:                ; 2 frames: AUDF, AUDC (POKEY)
    .byte $02,$14,$A5,$1A,$A2
SFX_climb2:                ; 3 frames: AUDF, AUDC (POKEY)
    .byte $03,$3F,$C6,$43,$C3,$4D,$A1
SFX_throw:                ; 13 frames: AUDF, AUDC (POKEY)
    .byte $0D,$41,$AC,$44,$A9,$47,$A6,$43,$C5,$3F,$C5,$51,$A4,$43,$C4,$43
    .byte $C3,$5D,$A3,$43,$C2,$43,$C2,$6B,$A1,$6F,$A1
SFX_pickup:                ; 29 frames: AUDF, AUDC (POKEY)
    .byte $1D,$3A,$C7,$43,$C7,$58,$A6,$57,$A6,$43,$C6,$43,$C6,$43,$C5,$43
    .byte $C5,$42,$C5,$3F,$C5,$42,$C5,$4F,$A4,$3D,$C4,$3F,$C4,$3F,$C4,$3C
    .byte $C3,$58,$A3,$5B,$A3,$4C,$A3,$43,$C3,$42,$C2,$43,$C2,$43,$C2,$44
    .byte $A2,$3F,$C2,$42,$C1,$42,$C1,$41,$A1,$4A,$A1
SFX_coin:                ; 25 frames: AUDF, AUDC (POKEY)
    .byte $19,$11,$A5,$08,$A5,$08,$A5,$08,$A4,$08,$A4,$08,$A4,$08,$A4,$08
    .byte $A3,$08,$A3,$08,$A3,$08,$A3,$08,$A3,$08,$A2,$08,$A2,$08,$A2,$08
    .byte $A2,$08,$A2,$08,$A2,$08,$A1,$08,$A1,$08,$A1,$08,$A1,$08,$A1,$08
    .byte $A1,$08,$A1
SFX_gem:                ; 18 frames: AUDF, AUDC (POKEY)
    .byte $12,$10,$A8,$10,$A6,$10,$A6,$10,$A5,$10,$A5,$31,$A5,$18,$A4,$18
    .byte $A4,$18,$A4,$18,$A3,$18,$A3,$18,$A3,$18,$A2,$18,$A2,$18,$A2,$18
    .byte $A1,$18,$A1,$18,$A1
SFX_jump:                ; 12 frames: AUDF, AUDC (POKEY)
    .byte $0C,$4C,$A6,$43,$C6,$45,$A6,$3D,$C6,$43,$C5,$3F,$C4,$43,$C4,$42
    .byte $C3,$34,$A2,$42,$C2,$2F,$A1,$2D,$A1
SFX_chestopen:                ; 18 frames: AUDF, AUDC (POKEY)
    .byte $12,$33,$CA,$43,$C8,$43,$C7,$42,$C6,$F0,$84,$42,$C3,$2E,$C3,$3A
    .byte $C3,$00,$00,$00,$00,$43,$C5,$42,$C5,$3D,$C4,$2B,$C2,$42,$C2,$43
    .byte $C1,$2B,$C1,$42,$C1
SFX_die:                ; 8 frames: AUDF, AUDC (POKEY)
    .byte $08,$3F,$C7,$43,$C7,$42,$C7,$3A,$C6,$3D,$C5,$2B,$C4,$28,$C3,$AA
    .byte $A3
SFX_damsel:                ; 6 frames: AUDF, AUDC (POKEY)
    .byte $06,$42,$C7,$3F,$C7,$3F,$C6,$34,$C4,$3F,$C2,$82,$A1
SFX_kiss:                ; 9 frames: AUDF, AUDC (POKEY)
    .byte $09,$14,$A8,$15,$A7,$17,$A6,$18,$A6,$1A,$A5,$1C,$A4,$1E,$A3,$20
    .byte $A2,$22,$A1
SFX_teleport:                ; 17 frames: AUDF, AUDC (POKEY)
    .byte $11,$43,$C7,$3F,$CC,$43,$CD,$43,$CE,$3C,$CE,$F5,$AE,$F3,$AE,$3A
    .byte $CE,$43,$CD,$43,$CD,$3A,$CC,$00,$8A,$00,$87,$00,$8C,$00,$8E,$00
    .byte $8F,$00,$85
SFX_steps:                ; 71 frames: AUDF, AUDC << 4 | AUDV (TIA)
    .byte $47,$06,$68,$0F,$67,$1F,$82,$0F,$66,$00,$00,$00,$00,$00,$00,$00
    .byte $00,$00,$00,$0F,$68,$10,$68,$0F,$67,$0A,$67,$1F,$88,$1F,$83,$00
    .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$1F,$89,$1F,$87,$07
    .byte $65,$0D,$67,$0F,$6A,$1F,$86,$1F,$83,$1F,$81,$1F,$81,$00,$00,$1F
    .byte $83,$0F,$6E,$0F,$64,$0F,$66,$0E,$67,$1F,$88,$1F,$88,$1F,$86,$1F
    .byte $84,$1F,$83,$1F,$83,$1F,$8A,$1F,$85,$0F,$69,$09,$67,$0F,$68,$1F
    .byte $87,$1F,$86,$1F,$85,$1F,$84,$1F,$84,$1F,$84,$1F,$84,$1F,$88,$1F
    .byte $89,$1F,$84,$1F,$88,$1F,$89,$1F,$85,$1F,$84,$1F,$84,$1F,$84,$1F
    .byte $84,$1F,$83,$1F,$87,$0F,$63,$0D,$63,$0E,$63,$1F,$83,$1F,$81
SFX_push:                ; 38 frames: AUDF, AUDC << 4 | AUDV (TIA)
    .byte $30,$0F,$66,$0E,$68,$07,$67,$0A,$67,$0B,$68,$0D,$68,$0C,$69,$1F
    .byte $89,$0F,$68,$0C,$66,$0D,$66,$1F,$89,$1F,$87,$1F,$86,$1F,$83,$10
    .byte $65,$0F,$67,$0F,$65,$0F,$64,$00,$00,$00,$00,$00,$00,$00,$00,$00
    .byte $00
SFX_jetpack:                ; 15 frames: AUDF, AUDC << 4 | AUDV (TIA)
    .byte $0F,$0E,$6A,$0D,$6A,$0F,$67,$0E,$69,$0E,$68,$0F,$66,$0F,$65,$0E
    .byte $66,$1F,$84,$0F,$63,$10,$63,$0F,$62,$10,$62,$1A,$C2,$10,$61
SFX_whip:                ; 8 frames: AUDF, AUDC << 4 | AUDV (TIA)
    .byte $08,$10,$69,$01,$88,$01,$88,$02,$88,$0E,$67,$0F,$66,$0E,$64,$18
    .byte $C1
SFX_break:                ; 11 frames: AUDF, AUDC << 4 | AUDV (TIA)
    .byte $0B,$00,$87,$00,$87,$02,$86,$03,$85,$0E,$66,$0E,$64,$0F,$64,$0F
    .byte $63,$1F,$83,$0C,$61,$1F,$81
SFX_arrowtrap:                ; 11 frames: AUDF, AUDC << 4 | AUDV (TIA)
    .byte $0B,$00,$82,$00,$85,$00,$89,$01,$87,$0F,$67,$03,$86,$0F,$66,$0F
    .byte $65,$0D,$64,$0F,$64,$1F,$82
SFX_hit:                ; 9 frames: AUDF, AUDC << 4 | AUDV (TIA)
    .byte $09,$01,$87,$05,$87,$0D,$66,$0F,$65,$0E,$63,$1F,$82,$1F,$84,$1F
    .byte $82,$1F,$81
SFX_hurt:                ; 7 frames: AUDF, AUDC << 4 | AUDV (TIA)
    .byte $07,$10,$68,$0D,$66,$0B,$65,$0F,$64,$1F,$83,$1F,$83,$1F,$81
SFX_crunch:                ; 15 frames: AUDF, AUDC << 4 | AUDV (TIA)
    .byte $0F,$10,$6F,$0F,$6E,$0D,$6C,$0F,$67,$0E,$68,$0F,$66,$0F,$65,$17
    .byte $86,$1D,$85,$1F,$84,$0C,$64,$0E,$63,$0C,$62,$0D,$61,$0E,$61
SFX_mattockbreak:                ; 24 frames: AUDF, AUDC << 4 | AUDV (TIA)
    .byte $18,$0A,$4E,$0A,$4C,$0A,$4A,$0A,$49,$0A,$49,$0A,$48,$0A,$48,$0A
    .byte $47,$0A,$47,$0A,$46,$0A,$46,$0A,$46,$0A,$45,$0A,$45,$0A,$44,$0B
    .byte $44,$0B,$44,$0B,$43,$0B,$43,$0B,$42,$0B,$42,$0B,$42,$0B,$41,$0B
    .byte $41
SFX_hat:                ; 3 frames: AUDF, AUDC << 4 | AUDV (TIA)
    .byte $03,$00,$86,$00,$83,$00,$81
SFX_ohat:                ; 6 frames: AUDF, AUDC << 4 | AUDV (TIA)
    .byte $06,$00,$86,$00,$85,$00,$84,$00,$83,$00,$82,$00,$81
SFX_snare:                ; 7 frames: AUDF, AUDC << 4 | AUDV (TIA)
    .byte $07,$05,$6A,$06,$8B,$07,$89,$08,$87,$09,$85,$0A,$83,$0B,$81
SFX_kick:                ; 8 frames: AUDF, AUDC << 4 | AUDV (TIA)
    .byte $08,$06,$6E,$07,$6D,$08,$6C,$0A,$6A,$0C,$68,$0D,$66,$0E,$64,$0E
    .byte $62
SFX_kicksnare:                ; 8 frames: AUDF, AUDC << 4 | AUDV (TIA)
    .byte $08,$06,$6E,$08,$6C,$06,$8B,$07,$89,$08,$87,$09,$85,$0A,$83,$0B
    .byte $81
SFX_thud:                ; 9 frames: AUDF, AUDC << 4 | AUDV (TIA)
    .byte $09,$04,$88,$0F,$68,$1F,$88,$0E,$65,$0F,$65,$1F,$82,$1F,$83,$08
    .byte $62,$1F,$81
SFX_thump:                ; 28 frames: AUDF, AUDC << 4 | AUDV (TIA)
    .byte $1C,$1F,$8E,$0E,$6E,$0F,$6E,$0E,$6E,$1F,$8F,$0C,$69,$0A,$6C,$0F
    .byte $67,$0F,$68,$0D,$6A,$0F,$69,$0D,$6B,$1F,$8C,$0E,$6B,$0E,$6C,$1F
    .byte $88,$0F,$65,$1F,$89,$10,$69,$1F,$83,$1F,$86,$1F,$88,$1F,$85,$0E
    .byte $66,$1F,$82,$0E,$63,$0F,$62,$1F,$81
SFX_cavemandie:                ; 35 frames: AUDF, AUDC << 4 | AUDV (TIA)
    .byte $23,$0E,$6F,$0F,$6E,$0F,$6E,$0E,$6D,$0F,$6C,$0E,$6C,$0A,$6C,$1F
    .byte $8A,$1F,$89,$1F,$88,$1F,$87,$1F,$87,$1F,$86,$1F,$86,$1F,$85,$1F
    .byte $85,$1F,$84,$1F,$84,$1F,$83,$1F,$83,$1F,$83,$1F,$82,$1F,$82,$1F
    .byte $88,$1F,$89,$1F,$88,$1F,$87,$1F,$84,$1F,$82,$1F,$82,$1F,$82,$1F
    .byte $81,$1F,$81,$1F,$81,$1F,$81
SFX_explosion:                ; 44 frames: AUDF, AUDC << 4 | AUDV (TIA)
    .byte $2C,$1F,$84,$0C,$66,$0F,$66,$0B,$6D,$0E,$6B,$0F,$6E,$0E,$6A,$0F
    .byte $6D,$0D,$6A,$0F,$66,$0C,$66,$0F,$63,$0F,$65,$0E,$67,$17,$87,$0D
    .byte $66,$0F,$66,$0E,$65,$0D,$65,$0F,$63,$10,$63,$0C,$61,$0B,$64,$0C
    .byte $64,$0F,$64,$0F,$64,$0A,$83,$0F,$62,$0F,$62,$0E,$61,$1F,$82,$0F
    .byte $61,$0F,$61,$1F,$81,$0B,$62,$0E,$62,$0D,$62,$0D,$61,$0F,$61,$0D
    .byte $61,$0F,$61,$0F,$61,$0E,$61,$0E,$61
SFX_shotgun:                ; 31 frames: AUDF, AUDC << 4 | AUDV (TIA)
    .byte $1F,$10,$6F,$0F,$6F,$0E,$6F,$0E,$6F,$0E,$6F,$0F,$6F,$1F,$8D,$1F
    .byte $8F,$1F,$8F,$1F,$8C,$1F,$8E,$0F,$6E,$1F,$8C,$0F,$6F,$10,$6F,$1F
    .byte $88,$10,$66,$0F,$6C,$10,$66,$1F,$88,$1F,$88,$0F,$6A,$10,$65,$0F
    .byte $67,$10,$67,$1F,$87,$10,$6A,$1F,$8D,$1F,$88,$1F,$83,$0B,$61
SFX_smallexplode:                ; 54 frames: AUDF, AUDC << 4 | AUDV (TIA)
    .byte $36,$0F,$63,$0C,$6A,$1F,$8E,$0E,$6A,$0F,$6A,$0E,$6A,$0E,$69,$0E
    .byte $67,$1F,$8A,$0C,$6A,$0C,$6A,$0F,$66,$08,$67,$0E,$6B,$1F,$8C,$1F
    .byte $89,$0B,$63,$0C,$65,$1F,$87,$1F,$85,$1F,$88,$0B,$63,$1F,$86,$1F
    .byte $88,$1F,$8A,$1F,$86,$1F,$89,$1F,$89,$1F,$88,$0F,$69,$1F,$87,$1F
    .byte $87,$1F,$86,$1F,$89,$0F,$65,$1F,$87,$0D,$66,$1F,$86,$1F,$85,$0E
    .byte $64,$1F,$83,$1F,$83,$1F,$81,$1F,$82,$1F,$81,$0D,$61,$1F,$82,$0E
    .byte $62,$0F,$61,$10,$61,$1F,$81,$1F,$81,$00,$00,$0D,$61
SFX_ghost:                ; 67 frames: AUDF, AUDC << 4 | AUDV (TIA)
    .byte $43,$1C,$CF,$1F,$CF,$0F,$6F,$0F,$6F,$10,$6F,$0F,$6E,$0F,$6E,$0F
    .byte $6E,$0C,$6E,$0F,$6E,$0F,$6E,$0F,$6E,$0F,$6D,$0D,$6D,$06,$6C,$0F
    .byte $6D,$0D,$6D,$14,$CD,$0E,$6D,$0D,$6C,$07,$6C,$0E,$6C,$0B,$6C,$0D
    .byte $6C,$0D,$6C,$0C,$6B,$0F,$6B,$0F,$6B,$0D,$6B,$0F,$6B,$0E,$6B,$1E
    .byte $CA,$0F,$6A,$09,$6A,$0F,$6A,$10,$6A,$0F,$6A,$10,$6A,$0F,$69,$09
    .byte $69,$09,$68,$0F,$69,$0B,$69,$0A,$69,$0F,$68,$0A,$69,$0A,$68,$09
    .byte $67,$0E,$68,$1F,$C8,$0E,$68,$10,$67,$0B,$67,$0B,$67,$0F,$67,$0D
    .byte $67,$0D,$67,$09,$66,$0C,$66,$0C,$66,$09,$66,$0F,$66,$0E,$66,$08
    .byte $64,$0C,$63,$0D,$62,$0C,$61
