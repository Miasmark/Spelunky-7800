# Spelunky 7800: the team's plan for the Mines and the shop (2026-12-04)

Inputs: six optimization studies (opt-fixed, opt-bank1, opt-bank2, opt-bank34, opt-spare, opt-cycles), their skeptic's check, three gap designs (gap-shop, gap-items, gap-world), their skeptic's check, and three idea sets for the other areas (area-content, area-carts, area-display). Their notes, scripts and trial carts are in `build/team/<label>/`.

Words used for figures:
- **measured**: a trial build or a MAME run by the agent named.
- **counted**: worked out from the source or the symbols, not built.
- **est.**: an estimate.

Nothing in this plan is built yet. Every step ends the usual way: build, compare, save a `KEEP_` checkpoint, and keep it until the next step proves itself.

**Before step 1:** commit the parlour work and take a Pocket test of the current build (your list's item 6). That test is the baseline for the layout changes below.

---

## 1. Optimize first

### 1.1 Two decisions the order depends on

1. **Where the fixed bank's moved code goes.** The opt-fixed study put all its moves in bank 4. Together with opt-bank1's moves, that overflows bank 4 by 460 bytes unless opt-bank34-B goes first. Most of the moved code isn't Mines code either. So the plan splits it:
   - **Mines-only helpers go to bank 4:** en_dist90 (spiders) and en_init (it then calls en_einit locally, which drops the fixed `JSR AREA_EINIT` and bank 1's stub).
   - **Code any area uses goes to bank 0:** pl_still, the bomb and rope spawn halves, hud, game_new, camera_snap, snd_quiet, blk_init, tr_bank, obj_hide.
   - **en_chance goes to bank 1** with no wrapper, as measured.
2. **One wrapper for bank 0, and it sets CURBANK.** Use opt-fixed-bank0room's 17-byte form: `STA A2V / LDA #$80 / STA A2V+1 / LDA CURBANK / PHA / LDA #0 / JMP a2_in`.
   - It keeps X, Y and carry as area2 does. opt-spare-P4's 21-byte form clobbers Y.
   - It sets CURBANK, so nested th_call, dm_call and area2 calls return to the right bank.
   - It costs about +64 cycles over a local JSR/RTS (counted).
   - Add a bank-6 entry only when play code needs one. The cell_fix style (41 cycles, doesn't set CURBANK) is for leaf code only, such as the darkness.

### 1.2 Build order

| # | Step | Bank | Frees | Costs elsewhere | Cycles | Risk | Verified / still to do |
|---|---|---|---|---|---|---|---|
| O1 | opt-fixed-dead: `input`, col_left/col_right heads, kbn_abs40 | 7 | 148 | 0 | 0 | none | measured (V1); confirm the scroll test builds, one playercmp |
| O2 | opt-fixed-dedup: abs_xv, pl_bx | 7 | 63 (about 100 if done before O11) | 0 | +3 per abs_xv, +12 a step in ladder_near | low | measured (V4, 5 runs identical); ladder and climb runs |
| O3 | opt-bank1-P3 (ex_things = wb_first), P2 (ex_one uses ex_one_box) | 1 | 30 + 57 | 0 | P2: +12 per active explosion a step | very low | measured in the bank-1 package; fullreg's webbomb, jar and blast runs |
| O4 | opt-bank1-P4: constant tables as immediates, half of CXT | 1 | 180 | stbuild asserts | -1 per load | low (the asserts stop the build if the packing changes) | measured in the package; caveman and arrow runs |
| O5 | opt-bank2-P9 (iml_f calls im_tplace), P5 (sc_pages), P7 (the cave song's order lists once) | 2 | 37 + 28 + 72 | P7 is a converter change | P9: +12 per found entry | very low | P9 and P7 counted, P5 inside the measured trial; for P7, a POKEY log over 2 song loops |
| O6 | opt-bank34-C (PW/PG by sprite and facing), F (one sk_pblood) | 3 | 248 + 27 | 0 | +12 per look call; +12 per blood event | low | C measured (4 runs); F counted |
| O7 | opt-cycles-3 (im_bags pre-pass), -2 (IGOK table), -4 (keep VBL) **with the fix** `LDA ENVG / STA VBV` in lvs_nb | 2, 7, 4 | 0 | bank 2 56, fixed 8, bank 4 1 | default run median 28,910 -> 27,688; jar1 pick-up step 70,459 -> 53,771 (measured) | low; -4 had an ENVG=$FF wrap bug, fixed above | measured in opt-cycles' tree2 (17 runs); fullreg plus one ENVG=$FF case |
| O8 | opt-spare-P1: test carts' preloaded level and play state into bank 5. Bank 3's code assembled from $8000 (dm_call `#$80`), opt-bank34-A's operand changes | test carts: 0 and 3 to 5 | bank 0 whole (16,384) and bank 3 low (9,216), in every cart | 0 code bytes | 0 | low; bank 5 of a test cart is then exactly full | measured (kiss1, dm1, shopwhip, dm2 identical); full fullreg (89 runs), gate.lua, one cart-seed run, Pocket boot |
| O9 | opt-bank34-B: the shop, parlour and message block from bank 4 to bank 3 | 4 to 3 | bank 4 3,908 | bank 3 3,976 | -61 to -64 a step per damsel, per idle or following shopkeeper, per FOLLOW; +3 per goods item and message (counted) | medium: a big mechanical move | measured (9 runs identical); fullreg plus a game-cart cart-seed run with a shop and a dark level |
| O10 | Test-only code out of the game cart: `;@VERIFY` and `;@MEASURE` line markers in stbuild (opt-fixed-testonly; opt-spare-P2's bg_verify is the same 122 bytes). bg_verify and hud_dbg go to bank 0 in the builds that keep them | 7 | 244 (202 usable: --measure keeps the 42-byte minimum, --verify a 5-byte hook) | bank 0 about 200 in those builds only | about -30 a frame | low; small stbuild change | measured (V2); build --verify (wrong run bytes 0) and --measure (HUD digits) |
| O11 | The bank-0 wrapper (17 fixed) and opt-fixed's moves, split as in 1.1 (opt-fixed enddist90, plstill, bombrope, hud, eninit, levelstart, singlebank) | 7 to 0, 4, 1 | 1,506 | bank 0 about 1,050 (est., from the measured sizes); bank 4 about 512; bank 1 +44; bank 2 +12 | +61 to +64 per moved call, on rare or per-state paths only | low. Re-run closure.py whenever pl_flags or move_* change: pl_still's tree must not reach bank-1 code | measured with all of it in bank 4 (10 runs identical, hudlog identical); re-run those 10 runs on the new homes, plus game over -> title -> new game |
| O12 | opt-bank1-P1 (the explosion's terrain part), P5 (ex_player behind a scan stub), P6 (en_einit, wb_init), P7 (bomb_blow), P8 (pl_burnf) to bank 4. After O9, ex_anger's call becomes `LDA #69 / JSR dm_call` | 1 to 4 | 2,304 (2,571 with O3 and O4, measured all2) | bank 4 2,541, plus 2 | mean -164 to -496 a step; worst step -597 to +399 (webbomb) | low to medium; the ex_meet, ar_new and w4_ web-helper copies must stay in step with bank 1's | measured (13 runs identical); fullreg, plus a shop-wall bomb (vandal anger), gold bricks, bombpick, rockbomb, jarbomb |
| O13 | opt-bank2-P1 (pack only the table constants), P3 (raw RAM sprite image in bank 6, bank_copy to MARIA), P2 (packed constants staged through CPU $6000), P4 (the title's list page) | 2 to 6 | 4,385 (4,413 with P5, measured) | bank 6 5,376; test carts: the original's 2,560-byte level block at the **top** of bank 0 ($B600-$BFFF), not at $9C00 | each level load about 37K cycles faster | low | measured (ramcmp: seed and --fixed carts identical at passes 1/100/300, title page identical); fullreg, unpackcheck.py adapted, Pocket boot |
| O14 | opt-cycles-1 (resting items skip their step), -5 (particle LFSR by table) | 1, 4 | 0 | bank 1 157; bank 4 511 (or 64 for the nibble version) | crime1 median 49,285 -> 35,236; over 6 runs, late steps 70.5% -> 47.0% (with O7) | low | measured (identical logs; -5 proved for all 65,536 states); fullreg plus gun_* and scar4 |
| O15 | A headroom.py worst-spare pass over the whole package. Fix `--prof` builds, broken today (they need about 185 fixed bytes; tools/playercmp.py --nodma passes --prof without SPL_PROFBANKED) | - | - | - | - | - | nobody has done it yet |

**Bank-4 header numbers.** Both studies used entries 99-114, so they clash. O9 frees entries 66-96: reuse them for O11's and O12's bank-4 entries, and assign every number in one table. Entry offsets are one byte; the header stays under 256.

**Every build kind must fit, not only the game cart.** That means --fixed, --verify, --measure and --prof. Room made by stripping test-only lines counts only when the largest variant still fits.

### 1.3 Room ledger

| Bank | Free now | After O1-O14 | Basis |
|---|---|---|---|
| 7 fixed | 71 | **2,007** in the game cart; keep about 230 for --prof/--measure/--verify, so **about 1,775 usable** | 71 + 1,961 (measured V1-V5) - 17 (wrapper) - 8 (VBV) |
| 0 | game cart 16,384; test carts 9,216 | **about 12,570** for code in every cart | 16,384 - about 1,050 (O11, est.) - 2,560 (test carts' level block, until cart seeds) - about 200 (verify/measure code) |
| 1 | 210 | **2,580** | 16,174 + 44 - 2,571 (measured all2) + 157 |
| 2 | 92 | **4,546** | 16,292 + 12 - 4,413 (measured trial) - 72 - 37 + 56 |
| 3 | 49 (from $A400) | **5,564**, code from $8000 | measured A+C+B (10,847 used) - 27 (F) |
| 4 | 3,573 | **about 3,910** | 12,811 + 2,541 - 3,908 (measured) + 377 + about 135 + 511 + 3 |
| 5 | 1,398 (game) | 1,398 (game), 0 (test carts) | generator only; never play code |
| 6 | 9,098 | **3,722** | measured (builder to $9C76, bank 2's data from $AB00) |
| MARIA | window $80: 0/256 used; $A0 8 free; fixed $E0 19 free; RAM $60 10 free; RAM $40 shop reserve 20 free | unchanged | window $80's safe columns are 0-213 |

Total code room after O1-O14 is **about 34.6K** in the play banks (est.), up from about 4.0K today.

**Levers kept in reserve:**
- opt-bank1-P9 (cv_col): bank 1 +334, bank 4 -433.
- opt-fixed-ecolsolid: fixed +203, bank 1 -203, 0 cycles.
- The nibble dz_rand: bank 4 +447.
- Moving comparisons to cart seeds: bank 0 +2,560, plus the ;@FIXED shell code.

### 1.4 Not taken (one line each)

- **opt-fixed-ecolsolid** (confirmed, 203): deferred. The fixed bank has room after O11, and bank 1 room is worth more. Take it if the fixed bank tightens.
- **opt-bank1-P9** (cv_col, confirmed): kept in reserve. Bank 1 doesn't need it once the boulder goes to bank 4 (see 2.2), and it adds +60 cycles a contact step.
- **opt-bank1-P10** (doubtful): an estimate (63). It breaks if the packer reorders frames, and it adds cycles to ex_draw.
- **opt-bank1-P11** (doubtful): bank 6 isn't assembled with the fixed bank's symbols, and lbcmp checks the builder. Bank 0 is the cleaner home.
- **opt-bank2-P6** (drums as bars, doubtful): est. 610. The order step isn't written and the TIA logs weren't compared. Bank 2 doesn't need the room.
- **opt-bank2-P8** (doubtful): est. 50; needs proof that no im_make caller relies on MT0-3.
- **opt-bank2-P10 / opt-spare-P1b** (the ;@FIXED shell code, the same 162-166 bytes): 0 usable while test carts carry the code. P1b also needs bank 5 room that O8 fills, and it deletes bank_copy, which O13 uses.
- **opt-bank2-P11** (sh_start to bank 6, doubtful): about 7 fixed bytes (est.), and the bank-6 entry would have to set CURBANK.
- **opt-bank2-P12** (title music staged to $6000, doubtful): needs a converter change, and it shares CPU $6000 with P2's staging and the level map.
- **opt-bank2-P13** (effect repeat flags, doubtful): sfx_new's rewrite of queued frames is a second decoder path.
- **opt-bank34-A, -E, opt-fixed-bank0room:** the same 9,216 bytes that O8 frees. Count them once; O8 and O11 take their parts.
- **opt-bank34-G:** advice not to merge the three distance routines. Agreed.
- **opt-spare-P2:** the same bytes as O10.
- **opt-spare-P4:** the 21-byte b0/b6 wrapper is replaced by the 17-byte bank-0 form, which keeps Y.
- **opt-spare-P7** (blank columns inside frames): a lead only. Look at it if the art overrun in 2.4 needs columns.
- **opt-cycles-6 to -12:** estimates, not built.
  - -7 (bullets' damsel scan), -8 (im_sload table), -9 (one im_findpt pass) and -10 (tr_loose) become cheap once bank 2 and bank 3 have room. Take them if headroom.py says so.
  - -11 (the damsel at rest) is medium risk.
  - -12 needs 416 bytes of RAM that nobody has found.

---

## 2. The Mines and shop gaps

### 2.1 Before the first gap

**Tool changes.** tools/ was off-limits in this run, so none of these exists yet:
- playertwin: dice_pay in the pay mapping (as build/team/gap-shop/twindice.py does), and letters for oDice (`D`), the idol (`I`), the Udjat eye (`U`) and the new kinds, in ITEM_LETTER and in playerlog.lua.
- Test hooks: `SPL_EQUIP` (ORs EQF/EQF2 at game_new; the twin sets global.has*), `SPL_LTIME`, `SPL_ROPES`.
- New log fields: the equipment flags (`e`), the boulder, favour and kaliGift, and a dump of the loot and kill counters at the exit.
- oWebBall's numbers taken from its creator's slot stream in the twin.
- playertwin `--png` crashes at line 390 (`a` shadowed by an int).

**New tests run on cart seeds.** opt-spare-P3 is the pipeline: cache, match the situation, check the twin's predicate, then one cart comparison. Its prototype matched jar1 on cart seed 37 over 114 steps with 0 differences. The 89 old runs stay on the preloaded levels until each has a cart-seed replacement.

**RAM.** About 25 new variables are wanted: SKSTY, PBET, PRZI, PFIRE, WALLH, EQF/EQF2, JPFUEL, ARROWS, FAVOR, KGIFT, KPUN, ALTARX/Y, TIKIT, LTIME, FCAL, CLT/CLTOG, TRFRC, DSTAT. That is about 70-110 bytes, plus about 40 for stats and 80 for 16 ropes. Nobody has located that RAM. Run the RAM checker first.

Candidates:
- $7E48-$7E51: the generator's GU0-GP3 bytes, referenced only in gen.asm.
- EN0VXH: free after en_init.
- $2134-$2139.
- ~~$7FD0-$7FEE~~: **not free** (XNN/XNI/XNX $7FD0-$7FD2, then WRP's 28 bytes $7FD3-$7FEE; FINDINGS "G0: the gun, the murder, the flare crate").
- $7E48-$7E4F (GU0-GP1) taken by W1's flare crate (FLAL..FLT1, 2026-12-04); $7E50-$7E51 (GP2, GP3) left.

Two places that are **not** free:
- EN0F is SKTURN.
- CPU $6000-$73FF is the level grid in play (MGRL; the explosion and spk_blood read and write it). area-display's S1 calls it idle; it isn't.

### 2.2 Build order

Bank figures assume O1-O14. "Shop bank" now means bank 3, because O9 moved sk_pay, sk_anger, sk_stealit, msg_show and MESSAGES there.

Placement corrections to the designs:
- **The boulder and the mattock dig go in bank 4, not bank 1.** After O12, the blast's solid removal is in bank 4: ex_solids..ex_pblocks (logic map, cell_fix, tiles above, spikes, rubble and gold numbers). So is Kali's defile hook, and so is spectacles' "cell cleared" hook.
- **The skeleton goes in bank 0**, reached through b0_call from bank 1's dispatch (+64 cycles a step per active skeleton). Bank 4 can't also hold the boulder and the web ball.
- **W4 (the transition) and W6 (the high-score screen) go in bank 0**, not bank 6. **The ghost goes in bank 0.**
- **Any bank-0 code that calls im_make, dz, lv_shake or dm_call goes through b0_call.** It is the a2_in form, which sets CURBANK.
- **One slot-type numbering for the new things.** ET_DICE=38 and items-kinds' 38-58 clash. The bank-1 dispatch (mines.asm:79-90) sends every type above ET_DAMSEL other than ET_GUN to dm_call 15, so it changes.

#### G0: bugs in what is already built (do first)

**Done 2026-12-04** (uncommitted after a157bed): the four rows below (W1 with the player's activation region, after the review); FINDINGS "A loose shotgun taken for a shop's goods" (its Fixed bullet) and "G0: the gun, the murder, the flare crate". Found on the way: the generator's level-2 difference (row added) and an older message order (bag collected on the feeling's step; low).

| Gap | Status | Bank: bytes | Art/sound | Test |
|---|---|---|---|---|
| shop-multi-keeper, part 1: skc_gun goes on past the first ET_SHOP slot (skg_no is an RTS at shopkeeper.asm:2000) | **bug, measured**: in the original the stomped exit shopkeeper takes his gun back at step 70; the cart never does | 3: about 3 | - | SPL_CRIME=2, seed 17 L2, --start 632,400, '10:-;20:l;50:-': the gun must go at step 70 in both. **Done** (tag g0gun) |
| shop-murder-frees: sk_murder calls SH_IMFREE when he dies or is crushed without being angered first | partial (im_free is called only at the first ATTACK and at a crime level's start) | 3: about 10 net | - | twin scan: a bomb into the doorway from outside the room, seed 17 L2; then walk over the bags. **Done** by an injected death (no natural blast exists there: tag g0mur, murtwin.py/murcart.lua) |
| W1: the flare crate's alarm draws 4 level-stream numbers every 2 steps while it is active | **bug, measured**: dark levels' level stream drifts. tag gap-world-dark1: treasure differs from step 71 | 2: about 45 | - | `--seed 41 --level 2 --dark --script "40:-;6:r;20:-;1:a;80:-"`, then seed 14 L2 dark; rngwho_dark.py for the draw counts. **Done**: bank 1 +41, bank 4 +220 (fl_init, fl_act), bank 2 +2; RAM $7E48-$7E4F |

| shop-loose-goods: a shotgun (or bag, pile, box) lying outside a shop is taken for goods | **bug, measured 2026-12-04** (found by the loop test): every shotgun, bag, pile and box in a level with a shop gets EFACE bit 7; cart seed level 2 after $12345678's level 1 (generator state $45D318CD) has a loose oShotgun at 216,168 (forSale 0 in the original) and a Weapon shop at 48,368; three steps in, sk_goods finds the "goods" outside the shop's room: thiefLevel 2, "COME BACK HERE, THIEF!" | the build/generator: forSale per thing (the original's shop room sets it), not by kind | - | build/o1/loopcrime2.lua on a --genseed 0x12345678 cart; then a playercmp on that level. **Done** (generator var 1 from si_put; im_conv) |
| gen-l2-seed: gencmp level 2 seed 0x2ca7e1a7: the cart's walls/end stages read 0 calls; one cell (29,28 a push block in the original), solids 788/789 | **bug, measured 2026-12-04** (older: the 5112cda build too). **Done**: GSOL full of dead entries; gsol_pack | 5: +196 | - | `gencmp.py --level 2 --seed 0x2ca7e1a7` |
| act-player-region: the slots, the cells (nb_edge) and the traps' boxes take oLevel's player region too (x-16 .. 2x by y-16 .. 2y: FINDINGS "G0: the gun, the murder, the flare crate"); the flare crate already does (fl_act) | **Done 2026-12-04** (FINDINGS "oLevel's player region for the slots, the cells, the traps and the push blocks"): no enemy steps because of it; jars/skulls at its foot, the damsel, traps on never-stepped snakes do; push blocks asleep too (older for the view's region) | 4: about 150-250; cycles: a P-rect test for slots outside the view, nb_edge's second rectangle, the neighbourhoods remade when the player moves | - | find a twin case first: pregion.py over the regression's runs and cart seeds (a snake right of the view with x > 256) |
| sk-shop-gun: an angry gunless shopkeeper takes a shop's still shotgun (oShopkeeper's collision with oShotgun: every shotgun) | **Done 2026-12-04** (FINDINGS "An angry gunless shopkeeper takes a shop's shotgun"; tag g0sgun) | 3: +302 | - | a Weapon shop with a shotgun: stomp him, throw his gun away, let him run over the shop's |
| opt-jar-rest: an at-rest shortcut for the jar's and skull's step (no view test: active ones run it every step, about 3,400 cycles; the player's region makes more of them active, as the original) | **Done 2026-12-05** (FINDINGS "The jar's and skull's rest"): b_batlr 2,204 -> 6,438; the rest of the region's cost is the original's own work | 1: about 60; needs a region version (a resting jar's floor can go to sleep without ENVG changing) and free slot fields (EANH is its frame, EAL0 an alarm for these types) | - | b_batlr steps 20-180 against 007c128 (playercmp --nodma) |
| lstep-wrap: LSTEP wraps at 2000; things.asm's big gems' 20-step wait reads it as time | older, noted (lv_step's tests now use LVF1) | - | - | a level past 2000 steps |
| msg-order: a bag collected on the step oLevel posts the feeling: the original shows the bag's message (collision phase after oLevel's step), the cart the feeling (im_bags in the player's step) | known, low | - | - | tag g0mur step 9 |

#### G1: the item framework (priority 1; everything else with equipment needs it)

**Planned 2026-12-05** (a workflow: build/team/g1/original.md, cart.md, art.md, plan.md, critique.md; steps G1-0 .. G1-11, the critique's fixes to be folded in). **The user's decisions (2026-12-05):**
- **Crate luck (critique M3, D12): vary the level stream per level** in game builds (seeded from something that varies, e.g. the generator's state after the level); test carts keep $ACE1 (or SPL_LRSEED), so the comparisons don't change. **Built 2026-12-16** (GAME.md G1, row D12: the generator's state after the level).
- **Items and gems drawn over their brick (D4): fixed with spectacles in G5**, not in G1.
- **Held weapons facing left (D2): window block $80, after a Pocket straddle test.** The test cart: build/w80/spelunky_w80.a78 (FINDINGS "Window $80's straddle test cart"). G1-10 waits for the result; if it fails, G5. **Passed on the Pocket 2026-12-19** (FINDINGS "Window $80's straddle test cart"): G1-10 goes ahead in $80. **G1-10 built 2026-12-19** (GAME.md G1: the key and six weapons, 12 columns of $80).
- Taken as the plan recommends (no question needed): D1 Kapala reserved (kind 31, type 55) until G3; D3 the eye's frame in $E0; D5 pop-ups and D6 the teleporter's animation later; D7 the texts in bank 3; D8 interim checkpoints aren't play builds; D9 the older deviations fixed on purpose; D10 the gloves' spider-sense line left out (unreachable); D11 no HUD icons in G1.

| Gap | Status | Bank: bytes (est.) | Art/sound | Test |
|---|---|---|---|---|
| items-kinds: 21 equipment kinds as items (pick up, carry, throw, drop, blasts, bricks, exit). im_sload indexed by ETYP-38 | **Done 2026-12-16** (G1-0..G1-6, G1-9; GAME.md G1): every kind picked up, carried, put down, thrown, blasted, freed from its brick, carried out; left-facing held looks built in G1-10 (window $80) | 2: about 500; 1: about 150 | held left-facing frames 22 cols; Udjat and Kapala 4 cols | seed 8 L2, SPL_MONEY=20000, --start 72,120 (pistol): buy, walk out, put down. Seed 6 L2: the machete in a brick at 408,472, bombed |
| crate-items: CRTK table, every roll made | **Done 2026-12-16** (G1-6, CRTK; D12: each level's stream seeded from the generator in a real game) | 2: about 30 | - | twin scan for crate rolls; start from 79191 --start 344,168 '10:-;1:ua;40:-' and vary the wait |
| equip-passive: EQF/EQF2, scrStealItem per kind, the cape/jetpack swap, texts | **Done 2026-12-16** (G1-7, G1-8: EQF/EQF2, sk_got, 17 YOU GOT lines, the swaps) | 3: about 250 (the sk_stealit table); 0: about 650 (texts composed into MSGB1/2); fixed: 6 | SN_PICKUP exists | seed 7 L2: spring shoes ('YOU FEEL BOUNCY.'); seed 63 L2: jetpack then cape, the jetpack drops back out |
| shop-goods (shop-equipment-goods merges in here): a cost table per kind, the goods' names, IKFL 'goods' bit in im_conv and im_free | **Done 2026-12-16** (G1-9: 20 goods from tools/stbuild.py GOODS) | 3: about 350; 2: about 100 | - | seed 39 L2: gloves, bought, too poor, stolen; then seeds 5, 8, 10, 16 per kind |
| udjat-eye: made by the locked chest, picked up | **Done 2026-12-16** (G1-7: made, flies, picked up; madeUdjatEye in the generator) | 2: about 40; 4: about 20 (poofs) | sUdjatEye counted above | seed 111 L2 --start 160,248 (locked chest), extended to pick up the falling eye |

#### G2: the shop, priority 1

| Gap | Status | Bank: bytes (est.) | Art/sound | Test |
|---|---|---|---|---|
| shop-player-shotgun, with the pistol (replaces weapons-guns): pl_fire reuses sk_gunfire's maker, the player's bullets hit enemies, PFIRE counts down in im_keys (0 fixed bytes) | **Done 2026-12-20** (G2-1..G2-3, e7f4cec; GAME.md G2) | 3: about 320; 2: about 60; the pistol about +60 | none new (SN_SHOTGUN, SN_HIT, blast flash exist) | SPL_CRIME=2 seed 17 L2: stomp the exit shopkeeper, take the gun, fire; seed 10 L2: a bought shotgun; seed 8 L2: the pistol |
| shop-dice-core: dice as items (own flight), the bet, the roll, the resolution, never FOLLOW in a dice house, 7 messages | **Done 2026-12-20** (G2-4..G2-8; GAME.md G2. The dice faces and the bet's marker hand-drawn: the user's choices) | 3: about 650 (messages about 280 of it); 1: about 80; 2: about 40 | none for the logic | seed 2 L2, SPL_MONEY=5000, --start 120,504: dicewin, dicelose, dicecheat, dicebet2, dicepoor, dicesteal (twin results in gap-shop/notes.md) |
| shop-dice-prize: won on a seven, moved 32, a new high-end prize rolled into the cage | **Done 2026-12-20** (G2-9; dice7 every step; dice7gun not clean: double noise, FINDINGS G2-9) | 3: about 150; 2: about 80 (the IT_HIGH roll) | none | dice7 (seed 2: bomb box 40 -> 72, +12 bombs); dice7gun (seed 75 L2 --start 280,248) |

Notes on G2:
- **The bet is a deviation** (the user's decision 2026-12-20: empty hands only, section 4). In the original you can bet while holding something. The port's "nothing held" gate is forced by up+B2 = throw up. twindice.py copies the same gate, so a comparison won't show it. Record it in FINDINGS (and see section 4).
- **"On the ground" is the die's own isCollisionBottom**, tested every step, held included.

#### G3: the Mines, priority 1

| Gap | Status | Bank: bytes (est.) | Art/sound | Test |
|---|---|---|---|---|
| idol: picked up (arms the trap), its own step (untrigger, sold in a shop), carried to the exit | open | 1: about 130; 2: about 100; 4: about 70 | sBigCollect 2 cols; SN_COIN exists | seed 3 L2 --start 104,376 '10:-;8:d;1:dj;5:d;3:-;200:-' (twin: idol step 19, boulder step 119, the player crushed) |
| boulder-trap: the first moving solid. Its step, its solid meeting, crushing, a floor and wall for the others, a blast meeting it, the tiki hole | open | **4: about 1,300-1,600** (next to ex_solids); fixed: 60-100 (a 29x33 box in the near list; blk_near entries are 16x16, at most 16) | boulder 32 cols, tiki hole 8; sndCrunch new | the same seed-3 run; a roll across bricks ('...;40:r;160:-'); a bomb on it. Needs a boulder log field. **Build and measure this first in G3** |
| kali-sacrifice: bodies and the damsel on the altar, favour, messages, gifts | open | 0: about 850; hooks in 1 and 3: about 12 each; 6: about 15 (the altar's place) | sndSmallExplode new | seed 54 L2 --dmat 420,472 --start 408,472 (twin: the sacrifice and a gift). sacCount goes in a freed EN0 table, **not EN0F** |
| W3 skeleton: fake bones rise; walks; death gives bones and a skull | open (no doc lists it; in about 15% of levels) | 0: about 650; 1: about 10 | about 30 cols after cuts | seed 56 L1 --start 250,232 '20:-;30:r;200:-'; check which stream the twin gives a skeleton (it is made by a drawn sprite) |
| W5 ghost: LTIME (16-bit), the 4001-step message and music fade, the ghost at 5001 | open (no doc lists it) | 0: about 900; fixed: 12; 2: about 165 (sndGhost, the fade); 3: about 60 (2 messages) | 96 cols if cut from 216; sndGhost new | SPL_LTIME=4990 with the twin's xtime; seed 79191 L2 '300:-'. The precision is your decision (section 4) |
| W4 transition room and stats: per-level loot and kill counters, the stats screen, the original's alarms | open | 0: about 2,300; hooks in 1-4: about 10 each; fixed: 7 | icons copied into MARIA RAM $4000 between levels | looptest-style exit; level 2's generator state must stay $45D318CD; a twin dump of the counters at the exit |
| W2 darkness (completes W19, the dark level): lit spans per zone, the runs clipped, sprites culled | **built 2026-12-22**: W2-1 the light, W2-2 the flares, W2-3 the falling lamp (GAME.md "The dark levels"); a Pocket test open | 6: about 2,000-2,500; fixed: 60-120 | none | **prototype first**: dark seeds 41, 14, 38 L2; a --verify-style model of the clipped headers; headroom against the same levels lit |

After G3 comes **saving** (HSC, then SaveKey, ID $53,$50; your list's item 5). **The records' save is built (2026-12-23; GAME.md "Saving"): 938 bytes of bank 0.** The estimate before it: no team designed it. Triangulum's save.asm was 1,960 bytes there (measured). Plan about 2,000 in bank 0 (est.), with shop-stats (about 70) and W6's totals as its fields.

#### G4: the shop, priority 2

**Planned and built 2026-12-22: G4 is complete** (build/team/g4/plan.md: steps G4-1..G4-6, measured on 730bbf1). Two rows were already built; one gap was added. It fits without room work; G5, G6 and saving don't (2.3, "Measured after W2").

| Gap | Status | Bank: bytes (est.) | Art/sound | Test |
|---|---|---|---|---|
| shop-multi-keeper, the rest: sk_anger picks the nearest shopkeeper; bombs and the vandal anger all of them; 'angered' kept per shopkeeper (in EN0VXH) | **Done 2026-12-22** (G4-5) | 3: about 125; 1: about 10 | - | the gunscan.txt starts; a bomb in the shop with SPL_CRIME=2 seed 17 |
| shop-throw-drop: his throw drops the player's held item at the player's new speed | **Done 2026-12-22** (G4-3) | 3: about 35 | - | a shopsteal variant holding a bag |
| shop-wallhurt: a life lost on the first wall or floor after his throw; fallTimer > 16 clears it (oPlayer1:530) | **Done 2026-12-22** (G4-2) | fixed: about 15; 1: about 35 | SN_HURT exists | SPL_CRIME=2 seed 17 --start 640,416 '80:-' (life 4 -> 2 in the twin) |
| shop-bullets-jars: bullets break jars and skulls, contents included | **Done 2026-12-20** (G2-3; dmsteal2's jar matches since 786c2f8) | 1: about 180 | SN_BREAK exists | dmsteal2: the jar at 504,122 breaks at step 59 in both |
| shop-sparkle over goods, the caged prize and the damsel for sale | **Done 2026-12-22** (G4-6) | 3: 375; 2: 257; fixed: 10 | 21 cols of window $80 (moved 2026-12-23) | snapshots: seed 17 L2, seed 12 L2, seed 2 L2 |
| shop-throw-length: his throw ends 3 steps early in one run (seed 17 L2, SPL_CRIME=2, --start 624,432 '80:-': step 10, the original's 13) | **Fixed 2026-12-22** (G4-4: GM8 takes a sprite's length off once a step) | 3: about 20 | - | that run |
| shop-dice-art: faces, roll frames, the BET arrow, poofs | **Done 2026-12-20** (G2-5, G2-7: the faces and marker hand-drawn; smoke puffs for the poofs) | 3: about 600 (512 art); 4: about 40 (DZ_POOF) | 28 cols of window $80 (moved 2026-12-23: FINDINGS "The dice's scraps") | snapshots, seed 2 L2 |

#### G5: items, priority 2

**Planned 2026-12-22** (build/team/g5/plan.md: steps G5-1..G5-11, measured on 0c2d5ed). It fits: about
2,500 bytes over seven banks, and at twice that; 146 of window $80's 192 columns, nothing cut. The
defile row is done (G3-6). The compass and the HUD go to bank 3, not 0. The HUD's layout is still the
user's decision. The table below holds the older estimates.

**Built 2026-12-22:** G5-1 (tools), G5-2 (spring shoes, gloves, spike shoes), G5-3 (the jetpack) and G5-4
(the cape; GAME.md "G5"). G5-5, the parachute, built 2026-12-23. G5-6, the compass, built 2026-12-23. G5-7, paste
and the giant spider's drop, built 2026-12-23. G5-8, the spectacles, built
2026-12-23. G5-9, the machete, built 2026-12-23. G5-10, the mattock, built 2026-12-23. G5-11, the HUD's equipment, built 2026-12-23: G5 is complete. Webs stop treasure and items
since the same day (FINDINGS "The webs and the things"; bank 1 763 free).

**G1's hooks for these rows** (build/team/g1/plan.md, "Hooks G1 leaves"): imu_use (items.asm, an RTS: the weapons' use, X the held slot, IMQK its kind); the EQF/EQF2 bits set by sk_got (the passive kinds: test them as `LDA EQF / AND #bit / BEQ` in the player code); im_throw for the mitt; the bomb spawn for paste; the still-thing list and im_check for spectacles; sk_got's cape/jetpack action for the worn cape; im_conv/im_make for the bow's first-pick-up arrows; the HUD row for icons; sk_got for pop-ups.

| Gap | Bank: bytes (est.) | Art/sound | Notes |
|---|---|---|---|
| spring-shoes | fixed: 22 | - | yAcc x1.5; yAccLimit and grav untouched (a quirk) |
| spike-shoes | fixed, 1, 3, 4: about 20 each | - | 4 stomp sites (not re-read by the skeptic); its blood draws level-stream numbers |
| gloves | 0: about 130; fixed: about 12 | - | |
| parachute | 0: about 240; fixed: about 20 | 14 cols | |
| cape | 0: about 255; fixed: about 25 | 34 cols, in window $80 (RAM $40 can't take it) | |
| jetpack | 0: about 190; 4: about 60 (spark particle); fixed: about 10 | 11 cols; sndJetpack new | |
| compass | 0: about 135; fixed: about 25 | 10-20 cols | the 176-line view is your decision |
| paste (+W17, the giant spider's drop) | 1: about 200; 4: about 30 | - | built 2026-12-23 (G5-7) |
| weapons-melee (machete and mattock: built 2026-12-23, G5-9, G5-10) | 0: about 300; 4: about 90 (dig, next to ex_solids); fixed: about 30 | 70 cols (the slash's 52 must come from $80 or be cut); sndMattockBreak and sndCrunch new | |
| kali-defile (spiders from the head) | 0: about 300; 4: about 50 | hole 8 cols (shared with the tiki hole) | destroy event not re-read by the skeptic |
| spectacles-reveal | 6: about 100; 4: about 50; 0: about 30 | - | built 2026-12-23 (G5-8) |
| hud-equipment | 0: 202; 2: 5 | none of the sprite blocks (page $90) | built 2026-12-23 (G5-11, layout B) |

#### G6: the Mines, priority 2

| Gap | Status | Bank: bytes (est.) | Art/sound | Test |
|---|---|---|---|---|
| W7 the player's exit sprite (sPExit) | built 2026-12-23 (G6-1) | 0: most of 283 with W8 | 24 cols of window $80 | looptest snapshots of the 32 exit steps |
| W14 climbing sound (climb1/climb2 every 8 steps) | built 2026-12-23 (G6-1) | fixed, 0 | climb2 | cl_lad, cl_tap |
| W10 a push block carrying treasure or items away | built 2026-12-23 (G6-1) | 2: 145 with the sounds' data | - | seed 102 L1 --start 516,168 '10:-;80:l;60:-'; seeds 99 and 85 |
| W13 16 ropes | built 2026-12-23 (FINDINGS "Room, time, 16 ropes") | 0: 2 (the test's); 80 bytes of RAM: $4E50, $69F0, $7320 | - | rope16, rope_walk, rope_dark (SPL_ROPES) |
| W8 bloodied spikes drawn | built 2026-12-23 (G6-1), as a sprite | 0; 1: -18; 3: 11 | 2 cols of window $80 | seed 3 L1 --start 584,440; lbcmp for v=$26 |
| W9 the web ball and the web it leaves (+the web cannon, merged with items' web-ball) | built 2026-12-23 (G6-3) | 0: 1,562; 1: 135; 4: 17; fixed: 14 | 10 cols of window $80 | wf_* in fullreg.sh |
| W6 game over and the high scores. In the original the scores are a room to walk in (rHighscores): trophies, and doors to three challenge rooms and the changing room. A table, the user's decision (2026-12-23) | built 2026-12-23 (GAME.md, "W6"); the room and its trophies not | 0: 836; 3: 167; 2: 15; fixed: 1 | - | scorecases.sh, scorerun.sh, gorun.sh |

#### G7: priority 3, later

- **shop-comparisons:** test work only. Take it with G4. The stomp's 1 px x lead is twin 626 against cart 625 from step 12.
- **shop-stats:** built 2026-12-24 with all the extended stats, counted, shown and saved (GAME.md, "The extended stats").
- **The tunnel man:** built 2026-12-24 (GAME.md, "G7"). Bank 0: 884; bank 5: 260; fixed: 6; 3 of the save's 11 kept bytes. (oTunnelMan; not in this plan before 2026-12-23.) In the original he stands in the room after level 4 (from the second time on), 8 and 12, asks
  for money for a shortcut ($100,000, $200,000, $300,000, paid over many games: up and down set the gift) and keeps what is paid. His shortcuts lead to the other areas, so in this
  cart he could only take the money and save it for a later one: the room's text and keys, his picture, 3-6 of the save's 11 kept bytes.
- **shop-wanted-posters:** built 2026-12-24 (bank 6 171 bytes, bank 5 13).
- **Smaller items:** teleporter, bow and mitt built 2026-12-24 (GAME.md, "G7"). The Kapala built the same day. The arrows and the Kapala's level in the status row too. Bomb arrows built 2026-12-31 (GAME.md, "Bomb arrows").
- **flares:** come with darkness and must share W1's alarm.
- **item-pop-ups**: **built 2026-12-31** in 8 cols (GAME.md, "Pick-up signs").
- **W11** blocks firing traps: **built 2026-12-31** (GAME.md, "Falling push blocks").
- **The altar's punishments 2 and 3** (the ball and chain, the darkness and the ghost): **built 2026-12-31** (GAME.md, "Kali's punishments").
- **The altar that loses its floor**: **built 2027-01-01** (GAME.md): the last of the planned small Mines items.
- **W12** a rope in a blast: built 2026-12-24 (13 bytes, bank 1).
- **W15** the trap's sound: was already in (src/mines.asm plays SN_ARROWTRAP); this row was out of date.
- **W16** the ladder outline: art only, a matter of taste.
- **W18** rubble: built 2026-12-30 (GAME.md, "The rubble"). The bones: built 2026-12-29 (GAME.md, "The bones and the ghost's music").

### 2.3 Running room ledger (code bytes free; est.)

| After | Fixed (usable) | 0 | 1 | 2 | 3 | 4 | 6 |
|---|---|---|---|---|---|---|---|
| O1-O14 | 1,775 | 12,570 | 2,580 | 4,546 | 5,564 | 3,910 | 3,722 |
| G0 bugs | 1,775 | 12,570 | 2,580 | 4,501 | 5,549 | 3,910 | 3,722 |
| G0 + extras, opt-jar-rest (measured 2026-12-05) | 1,997 | 12,570 | 2,354 | 4,467 | 5,243 | 2,261 | 3,722 |
| G1 item framework | 1,769 | 11,920 | 2,430 | 3,831 | 4,949 | 3,890 | 3,722 |
| **G1 measured** (G1-0..G1-9 + D12, 2026-12-16; bank 4's G0 use now counted) | 1,926 | 12,555 | 2,234 | 3,819 | 4,126 | 2,189 | 3,722 |
| G2 shop P1 | 1,769 | 11,920 | 2,350 | 3,651 | 3,829 | 3,890 | 3,722 |
| G3 Mines P1 | 1,580 | 7,220 | 2,188 | 3,376 | 3,747 | 2,360 | 1,457 |
| saving | 1,580 | 5,220 | 2,188 | 3,376 | 3,747 | 2,360 | 1,457 |
| G4 shop P2 | 1,565 | 5,220 | 1,963 | 3,376 | 2,987 | 2,160 | 1,457 |
| G5 items P2 | 1,341 | 3,560 | 1,743 | 3,376 | 2,967 | 1,860 | 1,357 |
| G6 Mines P2 | 1,240 | 2,910 | 1,703 | 3,341 | 2,697 | 1,160 | 1,293 |
| **Measured after W2** (730bbf1, 2026-12-22, test carts; bank 5: 1,151) | 568 | 1,631 | 832 | 2,685 | 1,056 | 405 | about 20 |
| after G4 (est. from there) | 543 | 1,631 | 782 | 2,360 | 671 | 395 | 20 |
| **Measured after G4** (2026-12-22, the game cart; 0 and 6 unchanged) | 550 | 1,631 | 785 | 2,425 | 433 | 405 | about 20 |
| after saving, G5 and G6 (est., before the room work) | 218 | **-2,679** | 522 | 2,325 | 381 | **-605** | **-144** |
| **Measured after R1-R4** (2026-12-22, every kind of cart; GAME.md "Room work before G5") | 550 | 5,826 | 806 | 1,457 | 1,404 | 807 | 987 |
| **Measured after A1** (2026-12-22, art by level; GAME.md "A1") | 550 | 5,804 | 802 | 354 | 1,404 | 807 | 987 |
| **Measured after A2** (2026-12-22, the ghost streamed; GAME.md "A2") | 550 | 4,343 | 802 | 354 | 1,404 | 807 | 987 |
| **Measured after G5-2** (2026-12-22; GAME.md "G5") | 420 | 4,343 | 799 | 342 | 1,401 | 804 | 987 |
| **Measured after G5-3** (2026-12-22; GAME.md "G5") | 346 | 3,946 | 725 | 308 | 1,401 | 752 | 987 |
| **Measured after G5-4** (2026-12-22; GAME.md "G5") | 327 | 3,675 | 725 | 299 | 1,401 | 752 | 1,011 |
| **After the shop art's move and the damsel's fixes** (2026-12-23) | 309 | 3,675 | 641 | 726 | 1,398 | 752 | 1,011 |
| **Measured after G5-5** (2026-12-23; GAME.md "G5") | 259 | 3,334 | 460 | 723 | 1,398 | 752 | 1,011 |
| **Measured after G5-6** (2026-12-23) | 250 | 3,334 | 460 | 723 | 1,204 | 752 | 1,011 |
| **Measured after G5-7** (2026-12-23) | 250 | 3,322 | 253 | 723 | 1,204 | 713 | 1,011 |
| **Measured after G5-8** (2026-12-23) | 250 | 3,209 | 248 | 723 | 1,199 | 703 | 915 |
| **Measured after G5-9** (2026-12-23) | 348 | 2,893 | 202 | 669 | 1,111 | 703 | 915 |
| **Measured after G5-10** (2026-12-23) | 266 | 2,638 | 187 | 526 | 1,111 | 373 | 947 |
| **Measured after G5-11** (2026-12-23) | 266 | 2,436 | 187 | 521 | 1,111 | 373 | 947 |
| **Measured after G6-1** (2026-12-23; window $80 18 columns) | 233 | 2,153 | 205 | 376 | 1,100 | 373 | 947 |
| **Measured after G6-2** (2026-12-23) | 177 | 2,058 | 205 | 376 | 1,100 | 373 | 947 |
| **Measured after G6-3** (2026-12-23; window $80 8 columns; banks 0 and 1 need room before W6 and saving) | 163 | 496 | 70 | 367 | 1,036 | 356 | 947 |
| **Measured after R5, R6** (2026-12-23; bank 5 280; GAME.md "Room work before the high scores and saving") | 163 | 2,835 | 743 | 318 | 1,036 | 356 | 391 |
| **Measured after W6** (2026-12-23; bank 5 280) | 162 | 1,999 | 743 | 303 | 869 | 356 | 391 |
| **Measured after saving** (2026-12-23; bank 5 280) | 162 | 1,061 | 743 | 298 | 869 | 356 | 391 |
| **Measured after R7, R8, W13, the clearing** (2026-12-23; bank 5 681) | 297 | 1,047 | 791 | 560 | 1,150 | 497 | 395 |
| **Measured after the tunnel man** (2026-12-24; bank 5 421) | 291 | 163 | 791 | 560 | 1,150 | 497 | 395 |
| **Measured after the teleporter, bow, mitt** (2026-12-24; bank 5 421; $E0 5 columns) | 274 | 156 | 637 | 225 | 168 | 497 | 395 |
| **Measured after the Kapala, posters, W12** (2026-12-24; bank 5 437) | 274 | 153 | 624 | 225 | 168 | 334 | 139 |
| **Measured after the extended stats** (2026-12-24; bank 5 437; MARIA's $D900-$DFFF now taken) | 181 | 111 | 619 | 133 | 106 | 331 | 139 |
| **Measured after the bones and the music's fade** (2026-12-29; block $E0 1 column free) | 181 | 82 | 473 | 92 | 106 | 168 | 139 |
| **Measured after the rubble** (2026-12-30; block $A0 1 column free) | 170 | 86 | 73 | 92 | 106 | 53 | 139 |
| **Measured after R9 and the bomb arrows** (2026-12-31) | 157 | 86 | 214 | 92 | 25 | 168 | 139 |
| **Measured after the pick-up signs** (2026-12-31) | 157 | 86 | 214 | 62 | 10 | 58 | 139 |
| **Measured after W11** (2026-12-31) | 157 | 86 | 144 | 62 | 10 | 58 | 139 |
| **Measured after saving at the death** (2026-12-31; the --prof cart: fixed 3) | 151 | 18 | 144 | 62 | 10 | 58 | 139 |
| **Measured after Kali's punishments** (2026-12-31; **bank 5 2,579**: the room templates packed; $E0 7 columns) | 158 | 7 | 112 | 51 | 5 | 54 | 132 |
| **Measured after the altar's own step** (2027-01-01; **bank 5 2,205**) | 158 | 7 | 112 | 46 | 5 | 40 | 132 |
| **Measured after the speed run** (2027-01-01; bank 5 2,205; GAME.md "The speed run") | 236 | 7 | 65 | 19 | 5 | 41 | 132 |
| after saving, G5 and G6 (est., from R1-R4: A1 takes 1,103 more of bank 2, A2 1,461 more of bank 0; W9's web ball in bank 0, not 4) | 225 | 816 | 546 | 1,422 | 1,114 | 507 | 823 |

**G3 took far more than its estimates, so saving, G5 and G6 no longer fit where they were placed** (banks 0, 4 and 6). A real game has 2,560 more in bank 0 than a test cart. **The room work R1-R4 (2026-12-22) makes them fit.** About 5,450 bytes stay free at the estimates; G3 and G4 took about twice theirs, and at twice these the total is still short by about 900, so measure after each row.

**Bank 4 after G0 (2026-12-05):** the player region's work took about 1,650 bytes of bank 4 (2,261 free), the room this ledger kept there for the boulder (G3, about 1,300-1,600 next to ex_solids). Before G3: move lv_step's region code (lv_preg, lv_pfoot, lv_bkact/lv_bkoff/lvb_px, the traps' and slots' second tests) to bank 0 through b0_call, or place the boulder there.

**Plainly:**
- **Code: all of priority 1 and 2 fits, with saving, at these estimates.** About 14.3K is left over, in seven pieces.
- **The estimates are ±30%.** At +30% everywhere:
  - bank 0 is exactly full (about 9,660 of work against 12,570);
  - bank 4 keeps about 340;
  - bank 6 keeps about 560.
- **What gives first, in order:**
  1. Retire the test carts' level block from bank 0 by moving the comparisons to cart seeds (+2,560 bank 0).
  2. The nibble dz_rand (+447 bank 4).
  3. W9's web ball to bank 0.
  4. opt-bank1-P9 back in only if bank 1 runs short.
  5. Then drop G6's W6 high-score screen to priority 3.
- **The boulder is the biggest unknown:** 1.3-1.6K, plus real fixed-bank work for its box. Build and measure it first in G3.

### 2.4 Art does NOT fit

Window $80 has 214 safe columns (0-213; 214-255 lie under map rows 32-33). Priority 1 and 2 want far more:

| | Columns wanted |
|---|---|
| **Priority 1:** held left frames 22, Udjat/Kapala 4, boulder 32, tiki hole 8, skeleton 30, ghost 96 (cut from 216) | 192 |
| **Priority 2:** sparkle 3, jetpack 11, parachute 14, compass 10-20, cape 34, mattock 18, slash 52, web ball 10-14, HUD icons 24 | 176-190 |
| **Total** | **368-382 of 214** |

The other blocks:
- The dice (32) fit RAM $40's shop reserve. **Wrong (2026-12-23):** what can straddle two zones can't be in
  block $40 (an open bus below it); the dice, the sparkle and the heart (51) are in window $80. Block $40's free
  columns ($A6-$BB, all 48 but in a parlour) are for art that stays on the zones' lines, as the HUD's icons.
- sPExit at 8 frames takes 16 of fixed $E0's 19.
- Particles fit window $A0 (8 free).

A cut set that lands at about 210:
- ghost 48;
- skeleton 16;
- slash 26;
- cape 16 (open, closed, back);
- compass 10 (no small set);
- parachute 8;
- web 8;
- HUD icons deferred.

That leaves no slack. Other sources: opt-spare-P7's blank columns ($E0 has 42 blank columns inside placed frames), or copying held-weapon frames into RAM $40 on pick-up, though not on parlour or dice levels. **Which art to cut is your call.**

A straddling object in block $80 also needs one Pocket test before anything relies on it. The holes above $8000 are proved on the fork only.

**Measured after G4 (2026-12-22): art is what G5 and G6 lack now.** Columns free: window $80 12 (of
214), the RAM block $60 10 (of 214), fixed $E0 17, window $A0 8: about 47 in four pieces. Wanted
(above, without the sparkle): about 150-185, or about 70-80 with the cut set. Loading art by level
(2.4b) is the way that cuts nothing: a level uses a median of 60 of the RAM block's 214.

**Measured after A1 (2026-12-22): the boulder and the skeleton load by level.** Columns free: window $80
80, block $60 10, fixed $E0 17, window $A0 8: about 115 in four pieces. G5 and G6 want about 161
without the HUD icons (those can go to hole pages, 2.4b).

**Measured after A2 (2026-12-22): the art fits.** The ghost streams from bank 0: window $80 has 192
columns free, fixed $E0 17, window $A0 8: 217, against 161, or 185 with the HUD icons. Bank 0 paid
1,461 bytes for it, so at the estimates saving, G5 and G6 leave it about 650 short, with about
3,000 free in banks 1, 3, 4 and 6: some of their code goes there. The sources as listed after A1:
- the ghost's 114 columns of window $80, streamed through two slots of 24 (2.4b): 90 more;
- equipment loaded into block $40 above the characters when it is owned: about 46.

### 2.4b More room for art: MARIA's RAM by level, and the hole pages (2026-12-04, measured)

**Corrected 2026-12-23: nothing that can straddle two zones goes in block $40** (an open bus below it: FINDINGS "The
dice's scraps"). So not the overflow or the ghost's slots named below, nor a held or thrown thing. The HUD's icons can.

The team counted only window $80. Two more pools exist.

**What the RAM sprite block holds today** (block $60, the same image every level; counted
from `area.Sprites.placed`): the giant spider 116 columns, the caveman 68, the arrow 8, the
scarab 6, the snake, bat and spider 2 each. 204 of 214.

**How often the big ones are in a level** (700 cart-seed levels from opt-spare's cache, L1,
L2, L2 dark): the giant spider 13%, the caveman 21%, both 3.4%; a tiki head (boulder
trap) or fake bones (skeleton) in many more.

**Loaded by level** (only the kinds the level holds, the giant spider and caveman as
today, plus the boulder and tiki hole 40, the skeleton 30, the dice 32): median about 60
columns; 32 of 700 levels (4.6%) over 214, the worst 256 (L1 seed 119: giant spider,
caveman, tiki). The overflow fits block $40 above the level's characters: 214 - 2 x
characters - shop art, at least 94 columns at the most characters seen (60), at least 62
with shop art. The giant spider and caveman are already in CPU ROM (the packed image), so
loading them by level costs only code (est. 0.3-0.5K) and a base column per RAM kind at
draw time; new RAM art (boulder, tiki, skeleton, ghost) needs its source in CPU ROM (about
8 bytes a column packed, est.).

**A cap on a level's sprite cost (the user's idea, 2026-12-04; measured):** 2,600 cart-seed
levels (L1 600, L2 and L2 dark 400 each, L3, L3 dark, L4, L4 dark 300 each; opt-spare's
cache), the block holding the always-present 20 columns plus the giant spider 116, the
caveman 68, the tiki and boulder 40 (est.), the skeleton 30 (est.); the dice stay in
block $40's shop reserve.
- Over 214: 35 of 2,600 (1.3%; 1.0-2.0% by level). Every one is the giant spider and the
  caveman with a tiki trap or fake bones (244 columns). The giant spider and caveman
  together (204) fit.
- With the ghost's two streamed slots (24) in the same block (a cap of 190): 98 (3.8%;
  level 1 5.5%).
- The ways to cap: make the level again from the generator's current random state (the
  twin does the same), drop the trap or the skeleton (fake bones as plain bones), or leave
  out the giant spider's flip frames (40) on those levels.
- **Decided (the user, 2026-12-04): make the level again.** Dropping a thing would skew
  what the levels hold, and cut frames would be reported as a bug. The cap is 214 in the
  RAM sprite block; the ghost's slots go in block $40 above the characters, checked by the
  same test; the twin makes the level again in the same way. **Built 2026-12-22 (A1)** without
  the ghost's slots: the cap became a rule about kinds (GAME.md "A1").

**The ghost streamed (built 2026-12-22, A2, for less: GAME.md):** sGhost is 36 frames of 24x24 (6 columns x 2 parts a frame, 216
in all). Two frame slots, written alternately so MARIA never reads a half-written frame,
take 24 columns at full quality. The cost moves to CPU ROM (5,184 bytes raw for all 36
frames; less if cut) and a copy each frame change (est. 2-3K cycles).

**What else could load by level (measured 2026-12-31, build/harness/lvart_opts.py; nothing built: the
pop-ups then fitted in $80's last 8 columns, so the dice stay; moving them is the way to more).** Over
2,600 cached levels, block $60's spare art room (the giant spider's 112 columns if there is none, the
caveman's 68 likewise, less 68 for a tiki head or fake bones): median 112, none in about 8%. Room there
isn't the limit; the packed copy is, since the CPU can't read MARIA's half and the CPU's banks have
about 1,300 bytes free in all, the most in one place bank 5's 437.

| Art | Columns | Packed bytes | Levels that need it | No room in $60 |
|---|---|---|---|---|
| dice (roll, faces, the bet's arrow) | 26 of $80 | 237 | 5.3% | 0.6% of all levels |
| shopkeeper | 84, 82 of them in $A0 | 816 | 45% (and any level after a crime) | 10% |
| shotgun blast | 38 of $A0 | 338 | wherever the shotgun goes: it is carried from level to level | - |
| flares | 9 in three blocks | 75 | dark levels | not counted |
| goods' sparkle | 7 of $80 | 19 | shops | not counted |

- The dice are the one that pays: a die can't leave its level (scrHoldItem has none), and $80 would
  have 34 safe columns free, against about 20 for the item pop-ups. The levels without room would be
  made again (gen_cap, over_cap). The bytes don't fit bank 2 (92 free) beside `lv_art`'s others.
- Not by level: equipment and the player's frames (what he owns changes in the level), the
  explosion (180 columns, any level).

**Hole pages** (read only in zones without holey DMA, so only by things that never
straddle):
- Fixed MARIA $F000-$FFFF: empty, 256 columns x 16 pages.
- Fixed MARIA $D000-$DFFF: the 320A font in pages $D2-$D7 and the title's page $D8; pages
  $D0, $D1, $D9-$DF empty.
- Window $9000 and $B000: empty in banks 0-6, 512 columns a bank (since: $B0 the room between levels, $90's columns 0-43 the HUD's icons). Play zones never read
  them (holey), so each bank's may differ: a screen drawn while only one bank is in can keep
  its own art there.
- Uses: the HUD's icons (the HUD zone is holey 16 today: `bd_hud` writes $CF; it can go
  non-holey only if no sprite ever reaches its list), the between-levels screen, the stats,
  game over and the high scores. Zones the player can walk into stay holey.
- Not checked on the Pocket: that its holes are only at A15 and A12, as the fork's.

**With both, the cut list mostly goes:** window $80 keeps the art any level may need and
that costs no CPU bytes (held frames 22, Udjat/Kapala 4, sparkle 3, jetpack 11, parachute
14, compass 20, cape 34, mattock 18, slash 52, pop-ups 20, web ball 12: 210 of 214, uncut);
the level's own art goes to RAM; the HUD icons and screens go to hole pages.

### 2.5 CPU, slots, RAM

- **CPU:** 34% of comparison steps are late today. O7 and O14 bring 6 shop-heavy runs from 70.5% late to 47.0% (measured). These add 1.5-7.5K a step each:
  - the player's bullets;
  - bullets against jars;
  - the boulder rolling;
  - the ghost's maths;
  - darkness at worst.

  Run headroom.py after every group, as the basic-game-first rule says.
- **Slots:** 32 slots, walked by every per-slot pass. New users: worn cape, jetpack and parachute, 6-bullet volleys, web balls and free webs, the boulder, the ghost, skeletons. Nobody has budgeted this. Measure the most slots in use at once on the twin.
- **RAM:** see 2.1.

### 2.6 Already done; docs to correct

**Gaps already built:**
- A murderer or thief finds the goods free at a level's start: en_einit -> SH_IMFREE (mines.asm:2447-2450). GAME.md's step-1 Checks line (about 2241) is stale.
- Arrows can be picked up: kind 4. GAME.md:871 is stale.
- Rope piles, bomb bags and boxes can be picked up.
- Gold chunks and nuggets from gold bricks, and the giant spider's gems and blood. GAME.md 760 and 980-981 are stale.
- The snake pit (part of W19).

**Other stale text:**
- GAME.md 924 (carrying the caveman, its blood), 1194, 1486, 1563 (the damsel's sound only; the climb and trap sounds are still open), 1638 (the title song).
- AREAS.md's room table (183-230).
- The build report's "tables from bank 0" line.
- mines2's header comment that nothing in it switches banks (th_call at line 275).
- shopkeeper.asm:278's '(not the dice house)', which describes the original, not the code.

**Found on the way (new):**
- The skc_gun bug (G0).
- The flare-crate stream bug (G0).
- Murder without anger leaves the still goods untouchable (G0).
- Gems and items in bricks are probably visible on the cart, while the original hides them. One snapshot will tell.
- The stomp's 1 px x lead.
- playertwin --png crashes.
- --prof builds are broken (O15).

---

## 3. The other areas

### 3.1 The honest size

| Area | Full (est.) | Core slice (est.) |
|---|---|---|
| Jungle (5-8) | 26-32K | 15-18K |
| Ice Caves (9-12) | 18-25K | 10-12K |
| Temple (13-15) | 17-22K | 12-15K |
| Olmec (16) and the end | 5-7K | - |
| **All** | **66-86K** | **42-52K** |

Estimates come from GML lines at the Mines' measured 8.7-11 B/line (range 3.6-21), so ±30%.

After section 2 and saving, this cart keeps about 14K in seven pieces. **No other area fits this cart.** Even a cut-down core slice would need the priority-3 list dropped and the test-cart level block retired, and it would be split across banks. area-content's "23-28K left" used a smaller gap estimate (11-16K) than the corrected one (about 18K plus saving).

### 3.2 The ideas, grouped

**A. Serve the Mines now and every later area (already in section 2, or free):**
- The boulder as the first moving solid. The Temple's smash and ceiling traps, the alien craft's fall and Olmec reuse its player-side collisions.
- The ghost's music slow-down (S3 is W5's fade): built 2026-12-29; it works on whatever song plays, but its tempo step is the cave's.
- Darkness (D7 is W2).
- The transition room and saving. Every cart break sits at the tunnel man's room.
- D1: area sprites may use the terrain palettes P0/P1. Build-only, 0 bytes. Measured colour error: Ice Caves 78.9 -> 61.1.
- D3: raise the character cap.
  - Option A cuts the parlour's reserve from 48 to 28 columns (cap 93). **It clashes with the dice art, which needs 32 in the same reserve**, so the reserve can only go to 32 (cap 91).
  - Option B (the parlour art to $E4-$FF, cap 114) needs a MARIA RAM check first.

**B. Plumbing any new area needs:**
- The area as a RAM variable: its header, sprite image, palettes, layers, generator rules and room height (34, 38, 42 or 55 rows). About 0.5-1K est., plus about 5 fixed bytes per new enemy type.
- The RAM sprite block filled per level, with only the types the level holds. About 0.3-0.5K. Without it no later area's art fits 214 columns, even at 2 frames a sprite.
- One caveman routine for the caveman, hawkman and yeti. That saves about 2.5K per variant. Re-run the caveman's comparisons first.
- One source tree, an `--area` switch, and the shared banks byte-identical across carts, checked by a hash gate. The first proof: after the split, the Mines cart comes out byte-identical to today's.

**C. Carts:**
- **Four carts, broken where the original breaks.** The tunnel man's rooms after levels 4, 8 and 12 are also its shortcut starts. Every cart stays 2x128K, so the no-bigger-cart rule holds.
- **The hand-off:** about 167 bits, 21 bytes plus a checksum. That is one 25-byte HSC table or one SaveKey record under $53,$50, using Triangulum's save.asm (about 1.3K generic part).
- **A password fallback:** 34 letters, about 1.5K per cart (Triangulum measured 1,491).
- **Each later cart can be played alone** from the original's shortcut start, strict (once the tunnel man is paid) or open.
- **A Jungle cart's bank map (est.):**
  - It fits at 11 B/line, and is about 5K over at 14.
  - The vampire is the overflow piece.
  - Bank 5 can take play code there, because area carts have no --fixed test carts.
- **No BankSet form gives the CPU more at 2x128K.** The spare is MARIA's ROM: window $80 in every bank, for art only.
- **Display banks and a landing pad** (docs/DISPLAYBANKS.md, parked 2026-12-20, measured): different window art per bank, with the CPU held out of other banks while MARIA draws it. In its cheap form (held only over zones that use rarely seen art) it costs about 300 cycles a step. It is needed only for several areas on one cart or art beyond one window; the four-cart plan doesn't need it. Revisit after the Mines.

**D. Display and sound, per area:**
- D2: one RAM image per area, with a variant slot for its special. The tomb lord doesn't fit.
- D4: animated lava and lit traps by rewriting one character.
- D5: map pokes for cell states, and palettes per special level.
- D6: water and lava (each needs your decision).
- D8: 160B only for Olmec's face.
- D9: Olmec's 55 rows.
- S1: songs copied to RAM at the load. **Blocked as written**: $6000 is the level grid in play.
- S2: four new songs, about 2.8K est.
- S4: about 15 new effects, about 630 bytes. They fit the free ids.

### 3.3 Recommendation

1. Finish the Mines cart: sections 1 and 2, the transition room and saving. That makes it a complete game of the original's levels 1-4, and its exit is where any later cart begins.
2. Decide the multi-cart question. This cart can't hold another area.
3. If yes, prove the build split first: the Mines cart byte-identical to today's. Then the caveman refactor (the caveman comparisons unchanged), the area variable and the per-level sprite block.
4. Before writing any area, measure all three with the twin: the most enemies active at once, the character census, the slots in use. It is cheap.
5. First new area: the **Ice Caves' core** as the proof (area-content's pick): about 10-12K est., the smallest generator data, no character overflow, no dark levels, no water, and its main enemy is a caveman variant. It runs from level 9, the original's own shortcut. Then the Jungle (cart 2 in play order, the biggest and riskiest), then the Temple with Olmec and the end. area-carts would build the Jungle cart first because it comes next in play. Both orders work; the choice is yours.

### 3.4 Questions only you can answer

1. Multi-cart: four carts (Mines; Jungle; Ice Caves; Temple with Olmec and the end), broken at the tunnel man's rooms? Or cut the specials (lake, Black Market, graveyard, Yeti lair, alien craft, City of Gold) to get to three?
2. The first new area to build: the Ice Caves (smallest, cleanest), the Temple (most reuse, leads to Olmec), or the Jungle (next in play order)?
3. May a proof or later cart start at level 5, 9 or 13 through the original's shortcut? Strictly (once the tunnel man is paid, from the records) or always open?
4. A password fallback for players with no HSC or SaveKey (about 1.5K per cart)? May a run resumed from a password set records?
5. Should records update when a run stops at a cart's end, or only at death or the ending, as in the original?
6. In each later cart, should window $80 hold that area's own art (the Jungle needs about twice the Mines' area art) or the shared art from the Mines' gaps? It can't hold both in full.
7. Should the RAM sprite block be filled per level (only the types the level holds)?
8. Water: the body drawn dark teal (costs DMA), or left as background so only its surface shows?
9. Lava: accept lava behind sprites, or add an overlay list in the frame builder (about 60-80 fixed bytes)?
10. The tomb lord: a harsh frame cut, no magma man on tomb-lord levels without lava, or room in window $80?
11. Music for the four areas: your own scores, as for the title, or the audio-analysis tools on the OGGs?

---

## 4. Open questions and risks

### Your decisions (the Mines and shop)

1. **The dice house's bet while holding something.** The original allows it; the port's up+B2 is "throw up". Keep the "nothing held" gate and record it as a deviation, or find another mapping? **Decided 2026-12-20: bet with empty hands** (up + button 2 bets only with nothing held; held, it throws up as everywhere). A deviation, recorded in FINDINGS when built.
2. **The ghost's precision.** The original moves by exact cos/sin of the direction to the player. The design used 8.16 isqrt and divides; your rule is 8.8 plus cheap tables. The skeptic proposes an octant atan table plus 8.8 cos/sin, with a slow drift over long chases. **Decided 2026-12-21: an angle table plus 8.8 cos/sin** (the 8.8 rule; a pixel's drift over a long chase accepted).
3. **The HUD's equipment icons.** No second row fits the 192-line area. Options: (a) icons right of the money; (b) passive items on the between-levels screen plus one held icon; (c) a second 16-line zone taken from the playfield. **2026-12-23: four layouts drawn** on a real screen in the cart's colours (build/harness/hudmock.py: build/hud_layouts.png, hud_close.png), for the user to choose. **B chosen and built:**
   - A, the original's: full icons over the top of the picture. The terrain hides brown ones, and while the view scrolls each icon is in two zones' lists (112 bytes each; ten icons take 40, 13 terrain runs 65), so in a full zone something would be dropped;
   - B, one row: the counts closer together, ten hand-drawn icons of 6 x 7 in two lines at the right end (there is room beside a six-digit money). Only the HUD's own list grows (20 of 112 bytes now);
   - C, the row changes to full icons for a moment, as it does for messages;
   - D, a row of its own: the picture 160 lines instead of 176, so the camera and every comparison that shows it change.
   All four have the sticky bomb's icon. The full icons need a touch-up by hand: converted, the shoes and the compass are hard to read.
4. **The compass's bottom row.** The port's view is 176 lines, the original's 240. **Built 2026-12-23 by our view** (G5-6).
5. **Bomb arrows.** **Built 2026-12-31:** down tapped with the bow fully drawn.
6. **Things inside bricks.** Hiding them (the original's depth rule) follows the quirks rule, but it changes what the cart shows today. Confirm with one snapshot first.
7. **Which art to cut** to fit window $80 (2.4). **2026-12-21:** the skeleton whole (36 columns); the ghost's disappear every other frame (19 distinct frames, 114 columns).
8. **Keep or delete --measure**, the only on-hardware spare readout. O10 keeps it as a build option.
9. **The dz_rand table** (511 bytes, fastest) or the nibble version (64 bytes, about 50 cycles a call)?

### Risks

1. **The layout steps change the load path.** O8 (test carts' level to bank 5, bank 3 from $8000) and O13 (bank 2's data to bank 6, bank_copy to MARIA) need a full fullreg, gate.lua and a Pocket boot each. Bank 5 of a test cart is then exactly full.
2. **CPU $6000-$73FF is shared.** It is the level grid in play, and O13 stages tables there at boot, before the generator clears it. Any later boot or title use of $6000 must keep that order.
3. **Caches keyed on ENVG must be checked at ENVG=$FF.** opt-cycles-4 had exactly that bug. opt-cycles-1 accepts the same 256-wrap risk as the treasure's rest.
4. **The moved code exists twice.** Copies in bank 4 (ex_meet, ar_new, the w4_ web helpers, cv_yv0 if P9) must stay in step with bank 1's. Re-run closure.py on pl_still's tree when player code changes.
5. **The combined package's worst-case spare was never measured** (O15). The per-proposal figures were step means, plus webbomb's worst step at +399.
6. **Bank 0 holds the test carts' level block** (2,560) until the comparisons move to cart seeds. Code must fit with it present.
7. **Shared art in window $80 must be identical in banks 0-6.** cell_fix visits bank 6 in mid-frame, so a mismatch breaks the build's check. Avoid columns 214-255.
8. **Estimates dominate section 2.** Bytes are ±30%; the boulder and darkness are the least certain. Darkness's zone cache will seldom hit while walking, because the camera moves on most steps. Prototype darkness before committing bank 6.
9. **Nobody has located RAM** for about 25 variables (about 150-230 bytes with stats and ropes), and nobody has budgeted the slot pool.
10. **Most new comparisons need tool changes first** (2.1). New tests should start on cart seeds (opt-spare-P3). Replacements for old runs are new references, so judge coverage per run.
11. **Converter changes** (P7's order lists, new effects, new songs) must reproduce the current data byte for byte, or give identical register logs over a loop, before src changes.
12. **Other areas:** each later cart repeats the shared banks, so every shared fix means rebuilding every cart. The Pocket's hsc.sav and savekey.sav are shared between .a78 files, which suits the hand-off but needs a two-cart test. The Concerto can't run BankSet at all.
