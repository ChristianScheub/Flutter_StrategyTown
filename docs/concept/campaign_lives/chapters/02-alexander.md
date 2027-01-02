# Chapter 2: Alexander

One life, ten missions, a great battle at the end. Status: proposal; numbers are tuned with the test player.

## 1. Life and story arc

Alexander III of Macedon (356 to 323 BC). The question of the chapter: **how far is far enough?** At first he has to prove
himself (1), then he crosses into Asia and keeps winning (2 to 6), goes past the point where the war was about revenge
(7, 8), goes into India (9, 10), and afterwards his own army stops him (epilogue).

Thread: **Darius III** is the face of the enemy from mission 3 to 6; the quiet figure is **Parmenion** (the old general who
advises caution) and, after him, the men who want to go home. Bucephalus, his horse, is mentioned in 1 and 10.

Tone: bright at the start, more tired at the end. The enemies are not villains; Porus is treated with respect, as the
sources say Alexander did.

## 2. History and simplifications

| Documented | Simplified for the game |
|---|---|
| Sacred Band destroyed at Chaeronea 338 BC, Alexander leading the left (Plutarch) | a small opening battle |
| Granicus 334 BC: fought across a river, he nearly died (Cleitus saved him) | river with fords, "protect the commander" |
| Issus 333 BC: narrow coastal plain, Darius fled | two shores make the narrows |
| Siege of Tyre 332 BC: a causeway (mole) to the island city; fire ships attacked it before Alexander's fleet arrived | the order is turned round for the game: the player wins the sea first, the Tyrian sally comes later |
| Gaugamela 331 BC: chariots, a gap in the Persian line, charge against Darius | great numbers, a gap opens on a set round |
| Persian Gates 330 BC: pass defended, turned by a mountain path | a second, hidden path |
| Jaxartes 329 BC: Scythians beaten with artillery covering the river crossing | catapults on the bank |
| Spitamenes 329-328 BC: he was never caught; his own allies killed him | catching him is a game device (mission 8) |
| Hydaspes 326 BC: crossing upstream at night in a storm while Craterus held the camp, Porus's elephants, 85 to 200 by different sources | two-bank battle, 14 elephants |
| The army refused to go beyond the Hyphasis | epilogue |

The Macedonian phalanx is not added: **pikemen** stand for it (owner). Numbers are game-sized.

## 3. Card and epilogue

| | en | de |
|---|---|---|
| title | Alexander | Alexander |
| card | A king of twenty, a horse nobody else could ride, and a map that stops too early. | Ein König mit zwanzig Jahren, ein Pferd, das sonst keiner reiten konnte, und eine Karte, die zu früh aufhört. |
| epilogue | He wanted to march on. His army would not. Three years later he died in Babylon, and his generals divided what he had built. | Er wollte weiterziehen. Sein Heer wollte nicht. Drei Jahre später starb er in Babylon, und seine Generäle teilten auf, was er gebaut hatte. |

## 4. The missions

Ids: `alexander_01` to `alexander_10`.

Common: era Antiquity; locks as today's `antiquity` (eras after the second are closed, nothing else). Base techs ("Macedon"): `bronze_weapons`, `horseback_riding`,
`archery`, `drill`, `pike_formations`, `tools`, `writing`, `mathematics`. Riders are the Companions. Missions without a city
carry food for the whole army up to the limit.

Orders have no memory: a one-time signal ("once your men stand on the bank or the road") is a trigger plus `Fired(id)`,
otherwise the enemy goes back as soon as the player leaves the area.

All timed movements (from round N, only in act 3, arrivals) are orders with `when` or a `Spawn`: a side's role never
starts later, and unarmed units move only by an order. Every defeat line also includes the round limit. The number of
fighters you start with is well above the defeat threshold, so losses alone do not end the mission early.

Every mission gives the player research and an army; every side with technologies has a library among its pieces. Missions
marked **Town** give the player a city (with library and farms), the finale among them, so training and research work there.
A goal to take an enemy building (camp, tent, lighthouse, fort, standard) is met when it no longer belongs to the enemy:
capturing and razing both count, so ranged units and siege engines cannot lead into a dead end. Mountains are impassable and
give no bonus: a "height" or "rock" is grass inside a ring of mountains. There are no bridges: a crossing is a ford or a strip
of land. Every goal area has a visible building or piece of terrain that the text names. Computer sides see everything: an
"ambush" or a crossing works through orders that wait until the player's units stand in an area, or through a `Spawn`.

### 4.1 Chaeronea (338 BC): the king's son

- **Goal**: (1) "Break the Greek wing" (2) "Beat the Sacred Band at the stone fort".
- **Defeat**: your commander falls, or fewer than 6 fighters are left; the round limit passes.
- **Town**: your camp town behind your line.
- **Twist**: the Greek centre comes forward when your commander advances too far.
- **Map**: a valley between two ridges, a stream; the Greek line across it; the Sacred Band at its end facing your left wing,
  in front of a stone fort.
- **Troops**: you 6 pikemen, 4 soldier troops, 4 riders, 1 commander (15); allied (your father's) 6 pikemen. Greeks 14
  soldier troops, 4 archers, 6 Sacred Band (24).
- Built with 2 more riders: the Sacred Band comes out of its fort to whoever comes near.
- **Limit**: 50. **Food**: 2400. **Stars**: see Texts.
- **Briefing** en: "Your father leads the right wing; the left is yours. There stands the Sacred Band, who have never run. Beat them. If you fall, it is over." / de: „Dein Vater führt den rechten Flügel; der linke ist deiner. Dort steht die Heilige Schar, die nie geflohen ist. Schlag sie. Fällst du, ist alles aus.“
- **Hint** en: "Riders beat archers; pikes beat riders." / de: „Reiter schlagen Bogenschützen, Piken schlagen Reiter.“
- **Texts**: Ziele de: (1) „Brich den griechischen Flügel“ (2) „Schlag die Heilige Schar am Steinfort“. Sterne en: "Lose at most 4 fighters"; "Win by round 30". Sterne de: „Verliere höchstens 4 Kämpfer“; „Siege bis Runde 30“.

### 4.2 The Granicus (334 BC)

- **Goal**: (1) "Get across the river" (2) "Beat the Persian cavalry" (3) "Take their camp".
- **Defeat**: your commander falls, or fewer than 8 fighters are left; the round limit passes.
- **Twist**: a Persian lord strikes at your commander when you have crossed; losing the commander loses the mission.
- **Map**: a river with three fords, a steep far bank (mountains with two cuts), Greek mercenaries on a hill behind.
- **Troops**: you 14 pikemen, 10 riders, 6 archers, 1 commander (31). Persians 14 riders, 8 archers, 10 mercenaries (32).
- **Limit**: 60. **Food**: 3800. **Stars**: see Texts.
- **Briefing** en: "Behind this water waits the first Persian army, looking for your helmet. Cleitus rides beside you. Cross, beat their horse and take their camp." / de: „Hinter diesem Wasser wartet das erste Heer der Perser und sucht deinen Helm. Kleitos reitet neben dir. Setz über, schlag ihre Reiter und nimm ihr Lager.“
- **Hint** en: "Cross at a ford. Keep your commander covered." / de: „Überquere an einer Furt. Halte deinen Feldherrn gedeckt.“
- **Texts**: Ziele de: (1) „Komm über den Fluss“ (2) „Schlag die persische Reiterei“ (3) „Nimm ihr Lager“. Sterne en: "Lose at most 4 riders"; "Win by round 25". Sterne de: „Verliere höchstens 4 Reiter“; „Siege bis Runde 25“.

### 4.3 Issus (333 BC)

- **Goal**: (1) "Break through the narrows" (2) "Take the royal tent".
- **Defeat**: your commander falls, or fewer than 10 fighters are left; the round limit passes.
- **Twist**: Darius flees when his guard is beaten; the war goes on (no chase).
- **Map**: a narrow plain between sea and mountains with a river across; the Persians behind it, too many for the room.
- **Troops**: you 14 pikemen, 6 soldier troops, 8 riders, 7 archers, 1 commander (36). Persians 24 soldier troops, 12
  riders, 12 archers, royal guard 6 mercenaries (54); only a part can reach at once.
- **Limit**: 60. **Food**: 5000. **Stars**: see Texts.
- **Briefing** en: "Darius has cut your road home. But the valley is narrow, and his numbers get in their own way. Break through and take his tent." / de: „Darius hat dir den Rückweg abgeschnitten. Doch das Tal ist eng, und seine Massen stehen sich selbst im Weg. Brich durch und nimm sein Zelt ein.“
- **Texts**: Ziele de: (1) „Brich durch die Enge“ (2) „Nimm das Königszelt“. Sterne en: "Lose at most 5 pikemen"; "Win by round 25". Sterne de: „Verliere höchstens 5 Pikeniere“; „Siege bis Runde 25“.
- **Hint** en: "Fight in the narrow place; only a few of them can reach you." / de: „Kämpfe in der Enge; nur wenige von ihnen erreichen dich.“

### 4.4 Tyre (332 BC)

- **Goal**: (1) "Sink the Tyrian galleys" (2) "Take the island city".
- **Defeat**: your town is lost, or no galley and no galley can be built any more; the round limit passes.
- **Town**: your town with harbour on the coast.
- **Twist**: the Tyrians sally by sea against your engines when your ram reaches the causeway; your allied fleet decides it.
- **Map**: your camp and harbour on the coast, the walled island opposite, a narrow strip of land (the mole) to it.
- **Troops**: you 6 pikemen, 4 soldier troops, 2 catapults, 2 rams, 4 galleys, 1 commander, 2 architects (19 fighters).
  Tyre 4 galleys, 8 soldier troops, 4 archers, walls and 2 towers.
- **Tech**: plus `sawmilling`, `seafaring`, `siege_engineering`, `siege_crews`. **Limit**: 80. **Food**: town with 3
  farms and a harbour. **Stars**: see Texts.
- **Briefing** en: "The city says it cannot be taken, because it stands in the sea. Win the sea first, then bring the land to it. Keep your own town safe." / de: „Die Stadt sagt, sie sei nicht einzunehmen, weil sie im Meer steht. Gewinne erst das Meer, dann bring das Land zu ihr. Schütze deine Stadt.“
- **Hint** (sea) en: "Their galleys fight as one. Build more at your harbour and keep yours together." / de: „Ihre Galeeren kämpfen gemeinsam. Baue im Hafen weitere und halte deine zusammen.“
- **Hint** en: "Engines hit walls from three tiles away. Keep guards by them." / de: „Belagerungsgeräte treffen Mauern aus drei Feldern Entfernung. Gib ihnen Wachen.“
- **Texts**: Ziele de: (1) „Versenke die Galeeren von Tyros“ (2) „Nimm die Inselstadt ein“. Sterne en: "Lose no galley"; "Win by round 45". Sterne de: „Verliere keine Galeere“; „Siege bis Runde 45“.

### 4.5 The Pass of the Persians (330 BC)

- **Goal**: (1) "Get round behind the gate" (2) "Take the gate tower" (3) "Take Persepolis".
- **Defeat**: your commander falls, or fewer than 6 fighters are left; the round limit passes.
- **Twist and decision**: storm the gate directly (many losses) or send a column over the hidden path; the fog keeps the
  path secret until scouted.
- **Map**: a narrow gorge with a wall across it; a winding side path through forest and mountains behind it; a city behind.
- **Troops**: you 10 pikemen, 4 soldier troops, 4 riders, 3 archers, 1 commander (22). Defenders 10 soldier troops, 8
  archers, 1 tower; guard at Persepolis 6 (24).
- **Limit**: 60. **Food**: 3800. **Stars**: see Texts. **Fog**: on.
- **Briefing** en: "The gate to Persepolis will cost you many men if you knock. A shepherd knows a path around it. Find it, strike from both sides and take the city." / de: „Das Tor nach Persepolis kostet dich viele Männer, wenn du anklopfst. Ein Hirte kennt einen Pfad darum herum. Finde ihn, greif von zwei Seiten an und nimm die Stadt.“
- **Texts**: Ziele de: (1) „Komm hinter das Tor“ (2) „Nimm den Torturm“ (3) „Nimm Persepolis“. Sterne en: "Lose at most 4 fighters"; "Win by round 30". Sterne de: „Verliere höchstens 4 Kämpfer“; „Siege bis Runde 30“.
- **Station**: the gate to Persepolis, and a shepherd who knows another way.
- **Hint** en: "A shepherd's path leads round the wall." / de: „Ein Hirtenpfad führt um die Mauer herum.“

### 4.6 Gaugamela (331 BC): first great battle

See the three acts in section 5.

- **Goal**: (1) "Hold your wings until the gap opens" (2) "Break through to the Great King" (3) "Take the royal tent".
- **Defeat**: your commander falls, the allied wing is wiped out before the gap opens, or fewer than 15 fighters are left; the round limit passes.
- **Twist**: chariots (riders) charge at round 3; a gap opens in the Persian centre at round 8.
- **Map**: a wide flat plain, two low ridges as landmarks, the royal tent (fortress) behind the Persian centre.
- **Troops**: you 18 pikemen, 10 soldier troops, 8 riders (Companions), 6 archers, 1 commander (43); Parmenion's wing, led by your general (a side of its own in the game): 8 soldier troops, 6 riders. Persians 36 soldier troops, 28 riders, 16 archers, guard 8 mercenaries (88).
- Built with 2 more archers beside the guard at the tent: on foot alone it was worn down by archers who step back.
- **Limit**: 80. **Food**: 10500. **Stars**: see Texts.
- **Briefing** en: "Darius has a wider army than yours. Parmenion holds your other side. Wait for the gap, then ride straight at the Great King's tent. If Parmenion's wing falls too soon, all is lost." / de: „Darius hat ein breiteres Heer als du. Parmenion hält deine andere Seite. Warte auf die Lücke und reite dann geradewegs auf das Zelt des Großkönigs zu. Fällt Parmenions Flügel zu früh, ist alles verloren.“
- **Hint** en: "Parmenion holds one side. Do not ride before the gap is there." / de: „Parmenion hält eine Seite. Reite erst los, wenn die Lücke da ist.“
- **Texts**: Ziele de: (1) „Halte die Flügel, bis die Lücke da ist“ (2) „Durchbrich bis zum Großkönig“ (3) „Nimm das Königszelt“. Sterne en: "Lose at most 4 riders"; "Win by round 30". Sterne de: „Verliere höchstens 4 Reiter“; „Siege bis Runde 30“.

### 4.7 The Jaxartes (329 BC)

- **Goal**: (1) "Bring 3 catapults to the river bank" (2) "Drive the riders from the other bank" (3) "Beat the riders when they turn back".
- **Defeat**: your commander falls, fewer than 3 catapults are left before they stand on the bank, or fewer than 8 fighters are
  left; the round limit passes.
- **Twist**: the Scythians pretend to flee (`Flee`), then turn and come over the ford (`Assault`). You need not cross.
- **Map**: a broad river with one ford, open steppe on the far side.
- **Troops**: you 8 pikemen, 6 riders, 9 archers, 4 catapults, 1 commander (28). Scythians 20 riders, 10 archers.
- **Tech**: plus `siege_engineering`, `siege_crews`. **Limit**: 60. **Food**: 4200. **Stars**: "Lose no catapult"; "Win by
  round 30".
- **Briefing** en: "They jeer from the other bank that you dare not cross. Bring your catapults to the river, answer them, then beat their riders when they turn back. Lose your catapults on the way and it is over." / de: „Vom anderen Ufer spotten sie, du würdest dich nicht hinübertrauen. Bring deine Katapulte ans Ufer, antworte ihnen und schlag ihre Reiter, wenn sie umkehren. Verlierst du unterwegs deine Katapulte, ist alles aus.“
- **Texts**: Ziele de: (1) „Bring 3 Katapulte ans Flussufer“ (2) „Vertreibe die Reiter vom anderen Ufer“ (3) „Schlag die Reiter, wenn sie umkehren“. Sterne en: "Lose no catapult"; "Win by round 30". Sterne de: „Verliere kein Katapult“; „Siege bis Runde 30“.
- **Hint** en: "Catapults reach over the river." / de: „Katapulte reichen über den Fluss.“

### 4.8 The Raids of Spitamenes (329-328 BC)

- **Station**: the war that no great battle ends.
- **Goal**: (1) "Hold all three villages 8 rounds in a row" (counted from the first raid on) (2) "Catch Spitamenes at his camp".
- **Defeat**: your town is lost, your commander falls, or fewer than 6 fighters are left; the round limit passes.
- **Town**: your town in the valley (city, library, farms), behind the three villages.
- **Twist**: the raiders strike one village after another; when you have held all three, Spitamenes comes out.
- **Map**: a wide valley, three villages (towers) far apart, rivers with fords between them, the raiders' camp on a grass
  field inside mountains.
- **Troops**: you 6 pikemen, 8 riders, 4 archers, 1 commander (19). Raiders 3 bands of 6 riders (18), Spitamenes 6 riders.
- **Limit**: 60. **Food**: 3600. **Stars**: see Texts.
- **Briefing** en: "He does not stand and fight: he burns a village and is gone. Hold the three villages. He will grow bold, and then you catch him." / de: „Er stellt sich nicht: Er brennt ein Dorf nieder und ist fort. Halte die drei Dörfer. Dann wird er leichtsinnig, und du fängst ihn.“
- **Texts**: Ziele de: (1) „Halte alle drei Dörfer 8 Runden in Folge“ (2) „Fang Spitamenes in seinem Lager“. Sterne en: "Lose no village tower"; "Win by round 35". Sterne de: „Verliere keinen Dorfturm“; „Siege bis Runde 35“.
- **Hint** en: "One fighter on each village; riders to where the smoke rises." / de: „Ein Kämpfer in jedes Dorf; die Reiter dorthin, wo Rauch aufsteigt.“

### 4.9 The Hill Forts (327 BC): the road into India

- **Station**: Alexander's generals Hephaestion and Perdiccas took the Cophen valley; he fought the forts in the hills.
- **Goal**: (1) "Take the two hill forts" (2) "Reach the camp on the Hydaspes".
- **Defeat**: both carts are lost, or fewer than 8 fighters are left; the round limit passes.
- **Town**: your camp town at the start of the road.
- **Twist**: a second fort's garrison sallies against your baggage.
- **Map**: two valleys with a fort each, a long mountain spur between them, a ford at the end. The camp on the Hydaspes, where mission 9 ends, is marked by four houses of yours.
- **Troops**: you 10 pikemen, 6 soldier troops, 4 riders, 4 archers, 1 ram, 1 commander, 2 farmers (26 fighters).
  Hill people 2 forts with 8 soldier troops and 4 archers each, sally 6.
- **Limit**: 70. **Food**: 4800. **Stars**: see Texts.
- **Briefing** en: "Beyond these hills lies the river, and beyond it a king who will not bow. Take the two forts and reach the camp. Keep your carts alive." / de: „Hinter diesen Hügeln liegt der Fluss und dahinter ein König, der sich nicht beugt. Nimm die zwei Festungen und erreiche das Lager. Schütze die Karren.“
- **Texts**: Ziele de: (1) „Nimm die zwei Bergfestungen“ (2) „Erreiche das Lager am Hydaspes“. Sterne en: "Lose no cart"; "Win by round 40". Sterne de: „Verliere keinen Karren“; „Siege bis Runde 40“.
- **Hint** en: "Guard your carts when the second fort opens its gate." / de: „Schütze die Karren, wenn die zweite Festung ihr Tor öffnet.“

### 4.10 The Hydaspes (326 BC): the last battle

See section 5.

- **Goal**: (1) "Cross at the upper ford, upriver" (2) "Break the elephants" (3) "Beat Porus until he surrenders" (his army
  breaks).
- **Defeat**: your commander falls, your camp town is lost, or fewer than 15 fighters are left; the round limit passes.
- **Town**: your camp town on your bank (city, library, farms); it is yours, and Craterus stands in it.
- **Twist**: Porus's line holds (`Hold`) until your men stand on his bank; then his son's vanguard comes. Craterus stays at the
  camp as bait.
- **Map**: a wide river, your camp opposite the Indian camp, a wooded bend upstream with a ford, an island in the middle,
  wet ground on the far bank.
- **Troops**: you (crossing force) 18 pikemen, 8 riders, 8 horse archers (riders), 6 archers, 1 commander (41); Craterus
  (allied, holds the camp) 12 pikemen, 6 soldier troops, 4 riders (22). Porus 40 soldier troops, 16 riders, 14 war
  elephants, 12 archers, 4 riders (chariots; not knights, which would show as "Ritter") (86).
- **Limit**: 90. **Food**: 12000. **Stars**: see Texts.
- **Briefing** en: "The king waits on the other bank with elephants, and your horses will not stand against them. Cross upriver where he does not expect you, let your camp make a lot of noise, and beat him until he yields." / de: „Der König wartet am anderen Ufer mit Elefanten, und deine Pferde halten ihnen nicht stand. Setz flussaufwärts über, wo er dich nicht erwartet, lass dein Lager viel Lärm machen und schlag ihn, bis er sich ergibt.“
- **Hint** en: "Archers weaken elephants. Pikes are the wall they run into." / de: „Bogenschützen schwächen Elefanten. Piken sind die Wand, in die sie laufen.“
- **Texts**: Ziele de: (1) „Geh an der oberen Furt flussaufwärts hinüber“ (2) „Brich die Elefanten“ (3) „Schlag Poros, bis er sich ergibt“. Sterne en: "Lose at most 5 riders"; "Win by round 40". Sterne de: „Verliere höchstens 5 Reiter“; „Siege bis Runde 40“.

## 5. The great battles in three acts

| Act | Gaugamela | Hydaspes |
|---|---|---|
| 1 Set up | wings (you and Parmenion), centre, the Companions in reserve | camp holds with Craterus; the main force crosses at the upper ford |
| 2 Battle | chariots, then the Persian right presses Parmenion and raids the baggage; hold the wing and save the baggage | the son's vanguard comes once your men are across; then the main line with elephants: pikes hold, archers wear them down |
| 3 Decision | the gap: ride through to the tent; the army breaks when the king's guard is gone | Craterus crosses when you engage and strikes the back (allied spawn); army breaks when half is gone and then Porus surrenders, as he did ("treat me like a king") |

## 6. Variety and difficulty

| # | Task | Terrain | Size (you : enemy) | Difficulty |
|---|---|---|---|---|
| 1 | wing attack | valley | 15+6 : 24 | easy |
| 2 | river crossing, protect the commander | river | 23 : 30 | easy-medium |
| 3 | narrows | coast | 33 : 54 | medium |
| 4 | siege with fleet | island | 19 : 16 + walls | medium-hard |
| 5 | pass turned | mountains, fog | 22 : 24 | medium |
| 6 | great battle | plain | 43 + 14 : 88 | hard |
| 7 | artillery across a river | steppe | 25 : 30 | medium (breather) |
| 8 | hold villages, catch raiders | valley | 19 : 24 | medium |
| 9 | two forts | hills | 26 : 30 | medium-hard |
| 10 | greatest battle | river and plain | 41 + 22 : 86 | hardest |

## 7. Building blocks used

Names as in `../building_blocks.md`: orders `Hold` and `Advance` with conditions (6, 10), allied army with its own order
(1, 6, 10), army break (6, 10), `GroupIn` for area goals. No new block is asked for. No goal relies on a terrain bonus;
enemy sides never carry troops by ship (the Tyrian sally is galleys attacking the engines from the sea). Hints that speak of high ground mean
the way, not a combat bonus.

## 8. Sources

- Arrian, *Anabasis*; Plutarch, *Alexander*; Diodorus 17; Curtius Rufus.
- Web: [Battle of the Hydaspes](https://en.wikipedia.org/wiki/Battle_of_the_Hydaspes),
  [Hydaspes (Livius)](https://www.livius.org/battle/hydaspes/),
  [Chronology (Livius)](https://www.livius.org/articles/person/alexander-the-great/alexander-the-great-5/). Sources differ on
  army sizes (elephants 85 or 200); the game does not use literal numbers. To be confirmed by the history review.

## 9. As built

Tuned with the test player (`packages/game_scenarios/test/support/solutions_alexander.dart`); the numbers in
`packages/game_scenarios/lib/src/campaign/alexander/a*.dart` count. Differences from the design: mission 1 has 10 Greek
soldier troops, 3 archers and 4 in the Sacred Band; mission 5 takes the gate tower and then the city centre of
Persepolis; mission 6 opens the gap when your riders swing far out to the side; in mission 7 riders who crossed lower
down go for the catapults on their way to the river; in mission 8 the three raids come in the first rounds. At the
Hydaspes the king stands behind his fortress in a corner walled by mountains, the way in held by six men, so that no
ride round his army reaches him (`hydaspes_test.dart`). One star asks to stay at the ford until the elephants break: marching at
the nearest enemy wins without it (`naive_player_test.dart`).

Garrisons react (2027): the camp at the Granicus comes out to whoever comes near it, so you have 4 more pikemen, 2 more
riders and 2 more archers there, and 2 archers stand with the mercenaries. At Tyre the galleys row out to meet yours and the men of the island meet whoever lands; nobody runs
down the mole (`garrisons_test.dart`). At Issus the guard of the tent comes out to whoever comes near, and you have 3
more archers. At the Jaxartes the riders and archers of the bank come to the water and shoot back, never across it, and
you have 3 more archers: put them beside the catapults. At the Hill Forts each garrison comes out a short way from its
fort.

## 10. After the history review

- Mission order in the campaign: Gaugamela (id `alexander_06`, 331 BC) comes before the Persian Gates (`alexander_05`,
  330 BC).
- Gaugamela: the gap opens when your riders ride far out to the side, not on a set round.
- Simplifications, not shown in play: after Tyre many were executed and the rest sold into slavery; the allied fleet is
  your galleys; Coenus spoke for the army at the Hyphasis; Parmenion and Cleitus died by Alexander's order and hand;
  Darius was murdered by his own men. They belong in the epilogue, which the game does not show yet.
