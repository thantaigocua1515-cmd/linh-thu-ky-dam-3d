# Port notes from old TS (src/game/Combat.ts, Game.ts, Actor.ts, Dungeon.ts)
## Damage (Combat.damage)
mitigated = atk*(60/(60+def'*2.2)), def'=def*0.8 if attacker passive 'xuyen'. atk*1.2 if passive 'cuong' & hp<50%; *1.25 if buff>0.
dmg = mitigated*power*elemMult(el, t.element); crit (rand<st.crit) *1.7; target passive 'giap' *0.9; hero target ('hero' passive) *0.55; *rand(0.9..1.1); max(1,round).
shield absorbs first. passive 'hut' heals attacker 8% dmg. onHit: wild hit -> aggro + same-species within 9m aggro. crit -> hitstop 0.07, shake.
heal(t, amt) round. Status: poison->poison=max(4) (dot), burn->poison=max(3), slow->slow=max(3) (speed*0.55), stun->stun=max(0.9).
skillPower = power*(1+max(0,lvl-unlock)*0.03); skillCd = cd*max(0.7, 1-max(0,lvl-unlock)*0.008); passive 'toc' cd*0.88. after cast global skillCd 0.8.
readySkill: player uses highest ready; allies auto-cast all but top skill; enemies random ready. ult = unlock>=25.
Skill kinds behaviour: nova(radius around caster, wind+0.06), bolt(hits n homing projectiles pw/max(1.6,n*0.75) each, speed 15/18 sword), strike(telegraph at target pos, land 0.22s, hits n each pw/n in radius), beam(len=min(11,dist+2.5), width radius, hits n pw/n), vortex(pull 0.16/tick 12 ticks 0.12s, slow 0.5, every 3rd tick pw/5, final burst pw/3), quake(steps=max(3,round(r/1.8)) zigzag every 1.9m, each hit once pw), buff(allies in radius buff=8s), heal(allies hp*pw, pw>0.5 cleanses poison; if sk.status damages foes 1.6+pw), shield(shield=hp*pw*0.6; pw>=1 also heal 25%), dash(len=min(9,dist+2.5) move caster 8 steps, hit radius*0.6 pw), rain(n=hits??8 drops in radius*1.5 square, each 1.6m radius dmg pw/(n*0.45)), chain(5 hops, pw*(1-i*0.12), next target nearest unhit within ~7m).
Hero basic: shoot homing projectile power 1 speed 24, atkCd 0.38, target current(<13m) or nearest within 12. Hero skills: unlock by hero lvl, cd skillCd(sk, lvl); heal also clears poison/slow.
Beast basic attack: ranged -> projectile speed 14; melee -> slash dmg power 1. attackRate from species.
## Capture (F) 
nearest wild within 9m (any wild, not only aggro). pickTalisman: element-specific catch item (fx.el == element, Kim->Thổ) unless phuThan & rarity>=4; phuThan if rarity>=4; phuCao if rarity>=3; phu; phuCao; phuThan. consume. chance formula (see summary). ok=rand<chance. phuThan success: IV min 20.
stages: throw arc 0.45s (height +2.2) -> absorb dissolve 0.55s -> shakes every 0.6s (ok?3:1+floor(chance*3)) -> finish. success: addBeast (auto fighter if <2 fighters), xp 10+lvl*3*rarity, banner if shiny or rarity>=4. fail: reappears, aggro.
## Wild defeated
gold round((4+lv*2)*(1+(r-1)*0.5)); res[produce]+=1..2; gainXp(8+lv*4*r, team). egg drop p=0.09+r*0.02 tier (rand<0.08r?3: rand<0.3?2:1) el=element. biome mat 35%; 'vayRong' volcano 0.012r; random shop item (price>0, rarity<=min(3,r), not ruong) 15%; tuiVang 6%; chest 0.03+0.01r (r>=4 ruongNgoc, r>=3 ruongDong, else ruongGo); gear 0.025r rarity clamp(r-1 (+1 20%),1,5).
## XP
hero: xp>=xpNeed(lvl)*2 -> lvl up, toast newly unlocked hero skills. team: fighters get n*0.8, mount n*0.5; beast lvl cap 60; lvl up restat keep hp frac>=0.6; refreshSkills banner for new skill.
heroDown(world): lose 10% gold, respawn spawn, invuln 3, wilds de-aggro. dungeon: fail + exit.
Fainted ally revives after 20s in world.
## Wild AI
aggressive species aggro if hero <6.5m & not in town. leash 26 from home or entering town -> reset full hp. wander: every 2.5-6.5s pick point within 5m of home, speed*0.35; regen 2%/s when not aggro. despawn if >62m & !aggro. spawn every 0.35s if <18 wilds: ring 20-42m from hero, not town (>TOWN_R+5), not liquid; pool = catchable species of biome weight (1/rarity)^(lure?0.4:1.5) * (night&Quang?3:1). lvl = levelAt(distance)+rand(-1..1); aggressive 40% pairs. shiny toast.
## Hero movement
speed = hero spd or mount spd*mount.speed when riding; slow*0.6; speed item *1.4. lava blocks unless mount terrain lava/fly; steep slope blocks unless fly; water/poison: *0.55 unless terrain water/fly; poison water 4%hp/s dmg. regen 1.5%/s if no foes. Mount terrain values: null, 'water', 'lava', 'fly'.
## Sanctuary/eggs/shop
sanctRate=(0.8+lvl*0.06)*(1+0.25*(rarity-1))*(passive 'phu'?1.25:1)*(shiny?1.5:1) per minute, cap 480 min. upgradeSanct cost 250n gold + khoangThach 8n + linhThao 6n (max 8). upgradeIncub 400n gold + hoaTinh 10n + quangTinh 4n (max 3).
incubate dur [0,90,200,420][tier] s. hatch: pool catchable (el filter unless 'any'), weight 1/rarity^(tier==3?0.6:1.3); makeBeast(sp, 1+tier*2, bonus tier-1). speedHatch cost quangTinh ceil(left/30).
sellRes price quangTinh 6, hoaTinh/docDich 4, else 3. sellGear 30*r*r+lvl*4. release: +3+lvl of produce res.
useItem fx.t: healTeam(v), healHero, revive(v), buff(v sec), shield(v), cleanse(+30% heal), cdReset, xp(v to fighters), iv(v points to fighter1), nature, passive, speed(v sec), home, gold(v*rand(0.7..1.5)), chest(tier), egg(el,tier), lure(v sec), sanct(v hours), catch(no-op).
openChest(tier): 2+tier items from non-ruong/vat with rarity in [min(tier,3)-1, tier+1] (phu r1 x5), gold 40t^2+rand60, gear chance [0,.25,.6,.9,1][tier] rarity min(5,tier(+1 30%)).
Fruit 'qua': heals all 50%.
## Dungeon/Arena (DUN_LV per biome; BOSS map biome->boss id)
waves 1..3: n=2+wave enemies from biome pool lvl base=DUN_LV+wave-1 (+3 first of wave3), wave 4 boss lvl DUN_LV+4 + 2 adds. 3s between waves. win: clears++, gold 150*tier*(first?2:1), egg (el Mộc/Độc/Hỏa tier first||30%?3:2), chest first?ruongThien: tier>=3?ruongNgoc:ruongDong, gear rarity min(5,tier+1+first), res (linhThao/docDich/hoaTinh)+=12*tier, quangTinh+=2tier, xp 120*tier.
Duel: my fighters+mount vs opponent team (<=3) or 3 random catchable at my avg lvl; hero invuln, can't act; countdown 3.5s; 90s limit -> compare hp fractions. Arena floor radius 24, separate location.
