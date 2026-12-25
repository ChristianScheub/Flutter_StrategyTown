# Chapter 6: Frederick the Great

> Concept draft, not implemented. Numbers are proposals; figures from history are approximate and are checked by the history session.

## Life and narrative arc

A young king who would rather play the flute inherits the best drilled army of Europe and uses it at once to take Silesia. Seventeen years later he has to defend what he took against three great powers. The thread: from a king who leaves his first battlefield early to the commander of Leuthen. Recurring figures: Field Marshal Schwerin (teacher, falls at Prague), Seydlitz and Zieten (cavalry), Maria Theresia (never on the map). Tone: dry, precise, with the price named: Frederick started the war for Silesia.

## History and what the game simplifies

| Recorded history | What the game does |
|---|---|
| 1740 Frederick invades Silesia without a declaration. | The card and mission 1 say plainly that he attacked. |
| 1741 Mollwitz: the Prussian cavalry breaks, the king rides off, Schwerin wins with the infantry. | Mission 1: the king may leave; the infantry must stand. |
| 1742 Chotusitz; 1745 Hohenfriedberg (night march, Saxons beaten before the Austrians are ready) and Soor (surprised in camp, attacks uphill). | Missions 2 to 4. |
| 1756 Lobositz stops the Austrian relief; the Saxon army at Pirna surrenders. | Mission 5: stop the relief column. |
| 1757 Prague (Schwerin falls), Kolin (first heavy defeat), Rossbach (French and Imperial army struck on the march), Leuthen. | Missions 6, 7, 8, 10. |
| Before Leuthen the Prussians seized the Austrian field bakery at Neumarkt and the king spoke to his officers at Parchwitz. | Mission 9; the speech is a briefing. |
| Leuthen, 5 December 1757: a feint on one wing, a march behind low hills, an attack in echelon on the other; the Austrians had roughly twice the men. | Finale in three acts; the odds are softened to about 58 against 82. |
| The war goes on until 1763 (Kunersdorf, Torgau); Silesia stays Prussian. | Epilogue. |

## Chapter card, epilogue and names

| Key | English | German |
|---|---|---|
| chapter title | Frederick the Great | Friedrich der Große |
| chapter card | Berlin, 1740. The old king is dead. His son loves music and philosophy, and his father left him eighty thousand soldiers. | Berlin 1740. Der alte König ist tot. Sein Sohn liebt Musik und Philosophie – und der Vater hat ihm achtzigtausend Soldaten hinterlassen. |
| epilogue | Leuthen is the day he is called the Great. Six more years of war follow, and Silesia stays his. The fields do not ask who was great. | Nach Leuthen nennt man ihn den Großen. Sechs weitere Kriegsjahre folgen, und Schlesien bleibt sein. Die Felder fragen nicht, wer groß war. |

Faction names stay English, as in the existing missions. Mission ids: `frederick_01` to `frederick_10`, texts under `campaign:<id>`.

## Era, research and rules for all ten missions

Era III. Known at start: the ancient and medieval land technologies, gunpowder, cavalry tactics, artillery (musketeers, dragoons, cannons). Everything after Era III is closed; training and research stay open. Musketeers are the line infantry (range 2), dragoons the heavy cavalry, riders the hussars, cannons break walls and hit from four tiles. No mission has an own city except 5: food is the clock.

## The ten missions

Sizes are fighting units on the field (allies included in their side). Food is the player's start stock in missions without a city: upkeep of the starting army times the round limit plus a fifth, rounded up; in missions with a city the farms carry it and the figure is the start stock.

### 1. Mollwitz / Mollwitz

**Station:** April 1741, Silesia: the first battle.

**Briefing**

- EN: Your cavalry is running and the generals beg you to leave. The infantry stays. Hold the line.
- DE: Deine Reiterei flieht, und die Generäle bitten dich zu gehen. Das Fußvolk bleibt. Halte die Linie.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| hold | Hold the line 6 rounds in a row | Halte die Linie 6 Runden in Folge |
| drive | Drive the Austrians from the field | Vertreibe die Österreicher vom Feld |

**Defeat:** Fewer than 4 musketeers are left.

**Twist and decision:** The king (commander) may leave the map's rear edge; leaving costs a star, staying costs him if the flank breaks.

**Map:** A snowfield with a village on each flank; your line across the middle; the Austrian horse on your right flank.

| Side | Order in the script | Troops |
|---|---|---|
| You (12) | — | 1 commander, 8 musketeers, 2 riders, 1 cannon |
| Austrian horse (4) | assault: charge your right | 4 dragoons |
| Austrian foot (8) | guard: `Advance(your line)` when `RoundReached(3)` | 7 musketeers, 1 cannon |

**Round limit:** 35 · **Food:** 1600

**Bonus stars**

| English | German |
|---|---|
| Your king stays on the field | Dein König bleibt auf dem Feld |
| Lose at most 3 units | Verliere höchstens 3 Einheiten |

**Hint**: EN: Stand still and let them walk into your fire. / DE: Bleib stehen und lass sie in dein Feuer laufen.

**New building blocks:** `Advance`

### 2. Chotusitz / Chotusitz

**Station:** May 1742, Bohemia.

**Briefing**

- EN: The advance guard is in Chotusitz. The main army needs time. Hold the village, then strike the flank.
- DE: Die Vorhut steht in Chotusitz. Das Hauptheer braucht Zeit. Halte das Dorf, dann stoß in die Flanke.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| village | Hold the village until round 8 | Halte das Dorf bis Runde 8 |
| flank | Break the Austrian line with the main army | Zerschlage die österreichische Linie mit dem Hauptheer |

**Defeat:** The village is lost before round 8, or fewer than 6 units of yours are left.

**Twist and decision:** The main army arrives at round 6 on one of two sides: you pick by where your rider waits (trigger).

**Map:** A village of houses with a pond in the centre left; a hill with a road from the right for the reinforcements.

| Side | Order in the script | Troops |
|---|---|---|
| You (11) | — | 1 commander, 6 musketeers, 3 dragoons, 1 cannon |
| Austrians (18) | assault: attack the village | 12 musketeers, 4 dragoons, 2 cannons |

**Round limit:** 35 · **Food:** 1400 · **Start:** main army of 5 musketeers and 3 dragoons arrives at round 6

**Bonus stars**

| English | German |
|---|---|
| Keep the village to the end | Halte das Dorf bis zum Ende |
| Win by round 20 | Siege bis Runde 20 |

**Hint**: EN: Hide behind the houses until the main army is here. / DE: Bleib bei den Häusern, bis das Hauptheer da ist.

**New building blocks:** `Advance`

### 3. Night March to Hohenfriedberg / Nachtmarsch nach Hohenfriedberg

**Station:** June 1745.

**Briefing**

- EN: The Saxons camp apart from the Austrians. Fall on them at first light, before their friends are awake.
- DE: Die Sachsen lagern getrennt von den Österreichern. Fall im Morgengrauen über sie her, bevor ihre Freunde wach sind.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| saxons | Beat the Saxons before round 9 ends | Schlage die Sachsen bis zum Ende von Runde 9 |
| austrians | Beat the Austrians | Schlage die Österreicher |

**Defeat:** Round 9 ends with the Saxons still standing, or fewer than 8 units of yours are left.

**Twist and decision:** The Austrians stand still until round 9 (conditional `Hold`). Every round saved in the first fight is a round to reform.

**Map:** Two camps in one valley, separated by a stream with two crossings; you come over a ridge.

| Side | Order in the script | Troops |
|---|---|---|
| You (21) | — | 1 commander, 10 musketeers, 5 dragoons, 3 riders, 2 cannons |
| Saxons (12) | guard: hold their camp | 9 musketeers, 2 dragoons, 1 cannon |
| Austrians (20) | guard: `Hold`, then `Advance(your line)` when `RoundReached(9)` | 12 musketeers, 6 dragoons, 2 cannons |

**Round limit:** 30 · **Food:** 2400

**Bonus stars**

| English | German |
|---|---|
| Beat the Saxons by round 6 | Schlage die Sachsen bis Runde 6 |
| Lose at most 6 units | Verliere höchstens 6 Einheiten |

**Hint**: EN: Dragoons ride round the camp; musketeers hold the front. / DE: Dragoner reiten ums Lager; die Musketiere halten die Front.

**New building blocks:** conditional `Hold`

### 4. Surprised at Soor / Überrascht bei Soor

**Station:** September 1745.

**Briefing**

- EN: The Austrians stand on the height above your camp with all their guns. There is only one answer: up.
- DE: Die Österreicher stehen mit allen Geschützen auf der Höhe über deinem Lager. Es gibt nur eine Antwort: hinauf.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| guns | Destroy the battery on the height | Zerstöre die Batterie auf der Höhe |
| field | Drive off the rest | Vertreibe den Rest |

**Defeat:** Fewer than 6 units of yours are left.

**Twist and decision:** Uphill on a narrow road under fire, or with the dragoons through the wooded hollow behind the height, out of range but slow.

**Map:** Your camp below; a mountain spur with the battery on top, one road up, a wooded hollow round the back.

| Side | Order in the script | Troops |
|---|---|---|
| You (17) | — | 1 commander, 9 musketeers, 5 dragoons, 2 cannons |
| Battery (8) | guard: hold the height | 4 cannons, 4 musketeers |
| Austrians (16) | guard: `Advance(your camp)` when `RoundReached(4)` | 10 musketeers, 6 dragoons |

**Round limit:** 35 · **Food:** 2200

**Bonus stars**

| English | German |
|---|---|
| Capture the height by round 10 | Nimm die Höhe bis Runde 10 ein |
| Lose at most 5 units | Verliere höchstens 5 Einheiten |

**Hint**: EN: Cannons reach four tiles: stay out of it until the dragoons are behind them. / DE: Geschütze reichen vier Felder: Bleib außerhalb, bis die Dragoner hinter ihnen sind.

**New building blocks:** none

### 5. Lobositz / Lobositz

**Station:** October 1756: Saxony's army is shut in at Pirna.

**Briefing**

- EN: The Saxon army is trapped. An Austrian column is coming to free it. Stop the column, and the Saxons must yield.
- DE: Das sächsische Heer sitzt in der Falle. Eine österreichische Kolonne will es befreien. Halte sie auf, dann müssen die Sachsen aufgeben.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| relief | Stop the relief column | Halte die Entsatzkolonne auf |
| camp | Hold the ring round the camp 4 rounds in a row | Halte den Ring ums Lager 4 Runden in Folge |

**Defeat:** A column unit reaches the Saxon camp.

**Twist and decision:** The column marches by the river road or the hill road; your scouts see which one only late. Lobosch hill looks over both.

**Map:** The Saxon camp ringed by your posts on the left; a river with a bridge ford; a hill (Lobosch) over two roads from the right.

| Side | Order in the script | Troops |
|---|---|---|
| You (24) | — | 1 commander, 12 musketeers, 4 dragoons, 4 riders, 3 cannons |
| Saxons (11) | guard: hold the camp; `Assault` when `RoundReached(10)` | 10 musketeers, 1 cannon |
| Relief column (22) | guard: `Advance(Saxon camp)` | 14 musketeers, 6 dragoons, 2 cannons |

**Round limit:** 45 · **Food:** 900 · **Start:** one city of level 2 with farms (the ring's depot)

**Bonus stars**

| English | German |
|---|---|
| The column never crosses the river | Die Kolonne kommt nie über den Fluss |
| Lose at most 6 units | Verliere höchstens 6 Einheiten |

**Hint**: EN: Put cannons on the hill above the road. / DE: Stell Geschütze auf den Hügel über der Straße.

**New building blocks:** `Advance`, GroupIn

### 6. Prague / Prag

**Station:** May 1757.

**Briefing**

- EN: Schwerin leads the attack over the ponds below Prague. Break the Austrian wing and keep the old marshal alive.
- DE: Schwerin führt den Angriff über die Teiche vor Prag. Zerschlage den Flügel und bring den alten Marschall lebend durch.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| wing | Break the Austrian right wing | Zerschlage den rechten Flügel der Österreicher |
| army | Beat the army before it reaches the city | Schlage das Heer, bevor es die Stadt erreicht |

**Defeat:** Fewer than 10 units of yours are left.

**Twist and decision:** The beaten Austrians flee towards Prague (army break (`Rout`) plus an area they head for); Schwerin's survival is a star.

**Map:** Ponds and marsh (water tiles with narrow passages) before the Austrian wing; Prague's walls behind.

| Side | Order in the script | Troops |
|---|---|---|
| You (28) | — | 1 commander, 16 musketeers, 8 dragoons, 3 cannons |
| Ally: Schwerin (6) | assault: lead the right column | 5 musketeers, 1 commander |
| Austrian wing (15) | guard: hold the ponds | 12 musketeers, 3 cannons |
| Austrian army (22) | guard: Spawn at round 6, then `Hold` | 14 musketeers, 8 dragoons |

**Round limit:** 50 · **Food:** 5200

**Bonus stars**

| English | German |
|---|---|
| Schwerin survives | Schwerin überlebt |
| Lose at most 10 units | Verliere höchstens 10 Einheiten |

**Hint**: EN: The passages are narrow: break them with cannons first. / DE: Die Durchgänge sind eng: Brich sie erst mit Geschützen auf.

**New building blocks:** army break (`Rout`), `Protect`, GroupIn

### 7. Kolin / Kolin

**Station:** June 1757: the first great defeat.

**Briefing**

- EN: The Austrians hold the heights and are twice as many. Try to take them. When it fails, bring the army home.
- DE: Die Österreicher halten die Höhen und sind doppelt so viele. Versuch sie zu nehmen. Wenn es scheitert, bring das Heer heim.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| try | Hold out until round 6 | Halte bis Runde 6 durch |
| home | Get 12 units off the field | Bring 12 Einheiten vom Feld |

**Defeat:** Fewer than 14 units of yours are left.

**Twist and decision:** How long you attack is your choice: every destroyed Austrian unit lowers the pursuit (stars), every round costs lives.

**Map:** A long ridge above an open slope; the road of retreat behind you through a defile with a stream.

| Side | Order in the script | Troops |
|---|---|---|
| You (31) | — | 1 commander, 18 musketeers, 6 dragoons, 3 riders, 3 cannons |
| Austrians on the heights (27) | guard: hold | 22 musketeers, 5 cannons |
| Austrian cavalry (10) | guard: `Assault` when `RoundReached(6)` | 10 dragoons |

**Round limit:** 30 · **Food:** 3500

**Bonus stars**

| English | German |
|---|---|
| Get 20 units off the field | Bring 20 Einheiten vom Feld |
| Destroy 8 enemy units | Vernichte 8 feindliche Einheiten |

**Hint**: EN: Leave a rearguard in the defile. / DE: Lass eine Nachhut in der Schlucht.

**New building blocks:** conditional `Hold`, GroupIn

### 8. Rossbach / Roßbach

**Station:** November 1757: French and Imperial troops march round your flank.

**Briefing**

- EN: They march past you in a long column, sure of themselves. Seydlitz waits behind the hill.
- DE: Sie ziehen in langer Kolonne an dir vorbei, ganz sorglos. Seydlitz wartet hinter dem Hügel.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| column | Break the column before it turns | Zerschlage die Kolonne, bevor sie schwenkt |

**Defeat:** The column reaches the far road, or your commander falls.

**Twist and decision:** Strike too early and the column turns into line; too late and it is past. The best moment is when its head is past the hill.

**Map:** A wide plain, one long hill hiding your cavalry, the column moving along the lower road.

| Side | Order in the script | Troops |
|---|---|---|
| You (30) | — | 1 commander, 8 musketeers, 12 dragoons, 6 riders, 3 cannons |
| French and Imperial column (38) | guard: `Advance(far road)`; `Assault` once your units stand near the column | 26 musketeers, 8 dragoons, 4 cannons |

**Round limit:** 30 · **Food:** 3400

**Bonus stars**

| English | German |
|---|---|
| Lose at most 3 units | Verliere höchstens 3 Einheiten |
| Win by round 12 | Siege bis Runde 12 |

**Hint**: EN: Dragoons at the head, cannons from the hill. / DE: Die Dragoner an die Spitze, die Geschütze auf den Hügel.

**New building blocks:** `Advance` (march order that fights back), army break (`Rout`)

### 9. The Bakery of Neumarkt / Die Bäckerei von Neumarkt

**Station:** December 1757: the march to Leuthen.

**Briefing**

- EN: The army is tired and short of bread. The Austrians bake at Neumarkt. Take their ovens, then march on.
- DE: Das Heer ist müde und hat wenig Brot. Die Österreicher backen in Neumarkt. Nimm ihre Öfen, dann weiter.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| bakery | Take the bakery at Neumarkt | Nimm die Bäckerei in Neumarkt ein |
| march | Bring 18 units to the Parchwitz road's end | Bring 18 Einheiten ans Ende der Straße |

**Defeat:** Fewer than 20 units of yours are left (hunger included).

**Twist and decision:** Taking the bakery gives food (Give). The fast route through Neumarkt is guarded; the detour is hungry.

**Map:** Winter road with two rivers; the town with its bakery half way; a longer detour through woods.

| Side | Order in the script | Troops |
|---|---|---|
| You (34) | — | 1 commander, 18 musketeers, 8 dragoons, 4 riders, 3 cannons |
| Neumarkt garrison (13) | guard: hold the town | 10 musketeers, 3 dragoons |
| Croat outposts (16) | assault: harass the road | 10 riders, 6 musketeers |

**Round limit:** 30 · **Food:** 1400

**Bonus stars**

| English | German |
|---|---|
| Arrive with 28 units | Komm mit 28 Einheiten an |
| Arrive by round 16 | Komm bis Runde 16 an |

**Hint**: EN: Without the bakery your army starves on the road. / DE: Ohne die Bäckerei verhungert dein Heer unterwegs.

**New building blocks:** none (Give and food as today)

### 10. Leuthen / Leuthen

**Station:** 5 December 1757.

**Briefing**

- EN: Their line runs for miles. Show them your army on one side, then take it behind the hills and strike the other.
- DE: Ihre Linie ist meilenlang. Zeig ihnen dein Heer auf der einen Seite, dann führ es hinter den Hügeln weg und schlag auf die andere.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| feint | Act 1: Show 6 units in front of their one wing | Akt 1: Zeig 6 Einheiten vor ihrem einen Flügel |
| march | Act 2: Bring 20 units behind the hills to the other wing | Akt 2: Bring 20 Einheiten hinter den Hügeln zum anderen Flügel |
| village | Act 3: Take Leuthen and break their army | Akt 3: Nimm Leuthen ein und zerschlage ihr Heer |

**Defeat:** Your commander falls, or fewer than 14 units of yours are left.

**Twist and decision:** The longer the feint holds, the more Austrians move to the wrong wing (conditional `Hold` until your strike reaches the other wing).

**Map:** A long Austrian line with a village (Leuthen, walls of houses) left of centre; a row of low hills in front that hides movement; frozen fields.

| Side | Order in the script | Troops |
|---|---|---|
| You (44) | — | 1 commander, 24 musketeers, 10 dragoons, 4 riders, 5 cannons |
| Ally: Zieten and Driesen (14) | guard: `Hold`, then `Advance(Lucchesi's way)` when he rides | 10 dragoons, 4 riders |
| Austrian left (21) | guard: hold; the target | 18 musketeers, 3 cannons |
| Austrian centre (23) | guard: `Hold`, then `Advance(Leuthen)` in stage 3 | 20 musketeers, 3 cannons |
| Austrian right (22) | guard: `Advance(feint area)`, then `Advance(Leuthen)` when your main force reaches the other wing | 14 musketeers, 8 dragoons |
| Lucchesi's horse (16) | guard: `Assault` in stage 3 | 14 dragoons, 2 cannons |

**Round limit:** 60 · **Food:** 9800

**Bonus stars**

| English | German |
|---|---|
| Keep at least 30 units | Behalte mindestens 30 Einheiten |
| Win by round 30 | Siege bis Runde 30 |

**Hint**: EN: Do not attack their centre. Go round the hills. / DE: Greif nicht ihre Mitte an. Geh um die Hügel herum.

**New building blocks:** army break (`Rout`), conditional `Hold`, `Advance`, GroupIn

## The finale in three acts

| Act | Your sections | Enemy plan | Ally | Decision |
|---|---|---|---|---|
| 1 Deploy | Feint force in front, main force behind the hills, guns, cavalry reserve. | Stands in line (conditional `Hold`). The right chases the feint. | Zieten waits on the far wing. | How much to leave as feint. |
| 2 Battle | Main force marches behind the hills to the other wing and breaks it. | Centre turns; the right comes back. | Guards your open flank. | March long (safer) or short (earlier). |
| 3 Decision | Storm Leuthen; hold the cavalry for Lucchesi. | Lucchesi's horse counter-attacks. | Falls on Lucchesi from behind. | Cavalry strike now or keep it. |

## Variety and difficulty curve

| # | Kind of task | Your army | Enemy | New for the player | Difficulty |
|---|---|---|---|---|---|
| 1 | hold the line while the cavalry breaks | 12 | 12 | musket range 2 | easy |
| 2 | hold a village, then counter | 11 | 18 | dragoons, two halves of an army | easy to medium |
| 3 | two enemy wings, one after the other | 21 | 32 | timing, attack before the enemy is ready | medium |
| 4 | storm a battery uphill | 17 | 24 | silencing a battery | medium |
| 5 | stop a relief column | 24 | 33 | a city that must be starved | medium |
| 6 | assault across marshy ground | 28 + 6 allied | 37 | the commander can fall | hard |
| 7 | a lost battle, save the army | 31 | 37 | retreat as victory condition | hard |
| 8 | ambush a marching army | 30 | 38 | hide behind the hill, strike the column | medium |
| 9 | forced march for bread | 34 | 29 | food as a goal: capture supplies | medium |
| 10 | great battle in three acts | 44 + 14 allied | 82 | the oblique order | very hard |

## Building blocks this chapter needs

Names and behaviour follow `../building_blocks.md`. There today and used as is: stages, triggers (`Spawn`, `SetRelation`, `Give`), `Lasting`, `HeldPlace`, `Units` in an area, `GroupBeaten`, `LostAtMost`, `ByRound`, seat roles guard and assault, an allied computer side (an alliance plus a war entry; not yet covered by a test, so this chapter's tests cover it).

| Block (being built by the engine session) | Used here for |
|---|---|
| Order `Hold(area)` | camps, redoubts, lines that wait |
| Order `Advance(area)` | marching columns, carts, flank attacks, allied corps |
| Order `Protect(group)` | guards around a general |
| Order `Assault` | a sortie or counter-attack by one group of a guard side |
| Conditional orders, `Fired`, `InStage` | "hold until round N or the trigger, then assault", cues between the acts |
| Army break (`GroupBeaten` or `GroupBroken`, then `Rout`) | general beaten or too few left: the rest flees |
| `GroupIn`, `GroupLeft` | arrival and escape goals; named groups that must survive |
| `ChangeSide(side, to)` | only Napoleon, mission 9: the Saxons change sides |

The finale is played without fog of war, so the act panel can show the enemy's strength. The epilogue appears only after mission 10.

No further engine blocks are asked for. Marks and sections are areas and groups. Terrain gives no combat bonus, so hills, woods and rivers only shape the ways. Only units that strike from the next tile (riders, knights, dragoons, soldier troops, commander) take buildings; archers, musketeers, cannons and catapults cannot, though cannons and catapults wreck them. Maps stay within about 48 x 32 tiles.

## Open points for the story and history review

- Frederick's own role at Mollwitz (he left before the battle was won) is told as his choice, not as cowardice; check the wording.
- Numbers for Leuthen (about 33,000 to 36,000 Prussians against 60,000 to 66,000 Austrians) and the episode with the Neumarkt bakery need checking.
- Schwerin is an ally unit led by the computer; the player cannot steer him.

## Sources

- [Battle of Leuthen (Wikipedia)](https://en.wikipedia.org/wiki/Battle_of_Leuthen)
- [Battle of Mollwitz (Wikipedia)](https://en.wikipedia.org/wiki/Battle_of_Mollwitz)
- [Frederick the Great at Leuthen: the oblique order (Warfare History Network)](https://warfarehistorynetwork.com/article/frederick-the-great-at-leuthen-the-oblique-order/)
- [Battle of Leuthen (British Battles)](https://britishbattles.com/frederick-the-great-wars/seven-years-war/battle-of-leuthen)
- [Era of Frederick the Great (EBSCO)](https://ebsco.com/research-starters/history/era-frederick-great)
