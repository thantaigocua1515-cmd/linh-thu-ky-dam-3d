# Linh Thú Kỳ Đàm 3D — progress

## Intent (user, 2026-12-01)
"giữ nguyên cơ chế và lối chơi của game nhưng lần này tôi muốn chuyển sang dạng 3D và làm bằng godot kết hợp blender. Bạn làm bản game chân thực và xịn nhất có thể"
- Platforms: desktop Windows/Linux (Forward+, high gfx) AND web on Vercel (gl_compatibility, reduced gfx).
- Repo: github.com/thantaigocua1515-cmd/linh-thu-ky-dam-3d (this). Old Three.js game: ../linh-thu-ky-dam (source of mechanics; do not break).
- Assets: Blender 4.2 bpy scripts (procedural, no AI; no AI keys available) + CC0 Poly Haven textures/HDRI. Vietnamese UI.

## Tools
- Godot 4.7.2 at /usr/local/bin/godot, export templates (all platforms) in ~/.local/share/godot/export_templates/4.7.2.stable
- Blender: ~/tools/blender-4.2.23-linux-x64/blender
- mesa-vulkan-drivers (lavapipe) installed via apt for Forward+ testing; display :0.

## Data
game/data/ltkd_data.json: dumped from old TS (species 18, skills per species 8 (bosses 5), heroSkills 8, items 48, natures, passives, rarity, elementColor, resourceName).
Gear: rollGear(rarity,lvl) in old src/data/items.ts lines 82-106 (GEAR_BASE slots chuong/phu/trao/hoan, GEAR_PREFIX). Port by hand.

## Mechanics to port (from old src/game/Game.ts)
- Save: gold, lvl, xp(need xpNeed(lvl)*2 for hero; xpNeed=30*lvl^1.55), res 7 kinds, items/bag, gear, eggs, beasts, mount uid, fighters[2], sanct uids/slots(3..8), sanctTick, incub/incubSlots(1..3), dex, clears, rating, wins/losses, tutorial idx. New save: starter linhho lv3 (fighter), truchung lv3 (mount), 300 gold, phu 8, phuCao 1, qua 3, bag {danHoi2,cuonVe1,ruongGo1,phuMoc2}, 1 egg any tier1.
- Beast stats(b): base*(1+iv/62); hp/atk/def *= (1+(lvl-1)*.085)*(shiny1.1); spd*=1+(lvl-1)*.006; crit+=lvl*.002; nature ±10%; passive menh +.06 crit; gear bonus. makeBeast: iv 0..31(+bonus), nature, passive, shiny 1/40.
- World: town radius 27 at origin (safe), biomes bamboo/swamp/volcano sectors at angles -0.7/1.4/3.49 rad, portals at r=120 (dungeons). Spots: spawn(0,7) shop(-13,5.5) market(-8,12) sanctuary(12.5,9) elder(7.5,6) incubator(6,13) arena(0,-15) arenaNpc(4.5,-10) fountain(0,0). Level rises with distance. Liquids: water, poison (4%hp/s dmg unless water/fly mount), lava (blocked unless lava/fly mount), steep slope blocked unless fly.
- Capture: F near wild; chance = catchRate*mult*(1.6-1.4*hpFrac)*(status?1.25)*(hp>.6?.35)*(shiny?.8) clamp .03..97; talisman pick element-specific first. Multi-stage seal animation (3 shakes).
- Wild defeat: gold (4+lv*2)*(1+(r-1)*.5), resource, xp 8+lv*4*r, egg chance .09+r*.02, biome mats, chests, gear .025*r.
- Combat: hero basic (Space, cd .38, range 12), hero 8 skills keys 1-8 unlock by level; beasts Q/E cast best ready skill, auto skill otherwise; element multiplier 1.5/0.7; statuses poison/slow/stun/burn; shield; buff.
- Allies follow hero (slots left/right/back), fight within 11 when engaged; fainted revive after 20s in world.
- Mount R: riding speed = hero spd * mount.speed*(1+lvl*.004); terrain water/lava/fly.
- Dungeons: 3 waves (2+wave enemies, lv DUN_LV bamboo7/swamp15/volcano23 + wave-1) then boss (boss_truc/boss_dam/boss_lua) +2 adds; win rewards gold 150*tier(x2 first), egg, chest, gear, resources, xp 120*tier.
- Arena duel: beasts only auto-fight 3v3, 90s limit, win +90 gold/lose +25; online opponents via /api/game 'opponents'/'result'.
- Sanctuary: produce resource rate (0.8+lvl*.06)*(1+.25*(rarity-1))*(phu?1.25)*(shiny?1.5) per min, cap 480 min; upgrade 250*n gold + khoangThach 8n + linhThao 6n.
- Incubator: dur tier [90,200,420]s; hatch weights 1/rarity^(tier3?.6:1.3), lvl 1+tier*2; speedHatch costs quangTinh ceil(left/30); upgrade 400n gold + hoaTinh 10n + quangTinh 4n.
- Items: useItem effects healTeam/healHero/revive/buff/shield/cleanse/cdReset/xp/iv/nature/passive/speed/home/gold/chest/egg/lure/sanct.
- Quests (7): catch first, sanctuary, incubate, clear bamboo, win duel, market, all 3 bosses (+100 gold each).
- Day/night cycle 420s; hours Tý..Hợi.
- Online: /api/game POST {a,id,token,name,...}: presence, listings, list, cancel, buy, defense, opponents, result (old api/_core.ts uses Upstash Redis REST; copy).

## Plan / status (2026-12-01)
- [x] Blender asset pipeline (blender/*.py -> game/assets/*.glb): 18 beasts, 2 heroes, props
- [x] Godot project, renderer per-platform (desktop Forward+, web/mobile gl_compatibility, web default quality 0)
- [x] World/terrain/biomes, water/lava/poison shaders, sky, day-night, weather
- [x] Hero controller, orbit camera (+prop pull-in), mount + terrain rules
- [x] Beasts AI, combat (12 skill kinds, 5-beat VFX, pooled), statuses, capture
- [x] UI (HUD, minimap, all menus), touch joystick/camera/buttons, no-select CSS on web
- [x] Systems: inventory/gear, shop, sanctuary, incubator, dungeons, arena, market, save local + Redis API (save/load)
- [x] Exports: Linux, Windows (build/, not committed), Web (web/, deployed to https://linh-thu-ky-dam-3d.vercel.app)
- [x] Smoke test game/tools/smoke.tscn -> SMOKE OK (menus, dungeon clear, duel, 3 biomes, reload)
- [x] Queued combat callbacks no longer touch freed units (main.discard hides then frees after 2.5 s). Latest smoke: SMOKE OK, 0 engine errors, duel win +25 rating.

## Known limits / next
- VM is software GL (llvmpipe): ~0.3-3 fps, so interactive play here feels frozen; real-GPU FPS unmeasured.
- Prims per frame (spawn, bamboo): q2 ~1.2M, q1 ~0.4M after terrain shadow off + bamboo decimation (14k -> 5k tris), q0 lower.
- Not run interactively: Windows exe, real mobile device, full market buy/sell + online arena round trip.
- Visual polish still procedural (town props, arena geometry).

## Verified env facts
- Forward+ runs on VM: `DISPLAY=:0 godot --rendering-method forward_plus` -> Vulkan llvmpipe (slow, software). Compatibility also available.
- Old repo api/_core.ts copied to artifacts/old_api_core.ts.txt (Upstash REST + in-memory fallback, actions presence/listings/list/cancel/buy/defense/opponents/result).
- Next step: write blender/build_assets.py (hero nam/nu rigged + anims idle/walk/run/attack/cast/ride/hurt; 18 beasts rigged + idle/walk/run/attack/hurt; props), export GLB to game/assets/models.

## Asset pipeline (built)
- blender/rig.py: Rig (metaball node graph -> mesh, vertex color 'Col', UV=(emit, mat/10+.05), auto armature from graph, custom distance weights, parts rigid to bone, NLA-track actions export GLB). Metaball surface radius = 0.62*radius (stiffness 2.6) — calibrated.
- blender/anims.py: quad_set (idle/walk/run/attack/cast/hurt/die). TODO bird_set, snake_set, hover_set, hero_set.
- blender/beasts.py: ALL 18 species built+exported (+ <id>.json sidecar: seat, height, head; models face -Z in Godot).
- blender/heroes.py: hero_nam/hero_nu (anims idle walk run attack cast capture hurt die ride ride_run). Leaf panels hang via rot X≈-1.5 (leaf mesh grows +Y).
- game/shaders/creature.gdshader + scripts/creature_mat.gd (CreatureMat.make/apply): material ids 0 fur..8 feather, hurt/dissolve/hue_shift.
- tools/prev.sh <id> <out> <dist> anim:t:yaw... ; tools/lineup.sh <out> <anim> <t> <yaw> ids... (renders via Godot Forward+ on llvmpipe).

## Godot code
- autoloads DB (scripts/db.gd), GS (scripts/gs.gd). main.gd coordinator, combat.gd, vfx.gd, unit.gd, modes.gd (dungeon/duel), ui.gd (code UI), world.gd, props.gd, atmo.gd.
- api/_core.ts (Redis prefix ltkd3d:, actions incl. save/load/market/duel). .vercelignore excludes build/game/blender/artifacts/tools.
- Debug tip: perf breakdown by hiding Grass / props_root / sun shadow and reading RenderingServer TOTAL_PRIMITIVES_IN_FRAME.
