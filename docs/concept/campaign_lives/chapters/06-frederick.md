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
| Leuthen, 5 December 1757: a feint on one wing, a march behind low hills, an attack in echelon on the other; the Austrians had roughly twice the men. | Finale in three acts; the odds are softened to about 60 against 82. |
| The war goes on until 1763 (Kunersdorf, Torgau); Silesia stays Prussian. | Epilogue. |
| Schwerin was killed at Prague. | His survival is only a bonus star; the star text says what really happened. |
| Rossbach was a collapse of the allied army. | The column's turn on your guns is a game addition, and no text presents it as history. |
| Other mid-battle turns are mostly invented (the cavalry fleeing at Mollwitz, the Austrians in Chotusitz and the plundered camp at Soor are recorded). | Game additions; no player text tells them as what happened. |
| Schwerin led his column himself and fell. | In the game he stays behind his column, so that he can be kept alive (a simplification for the star). |

## Chapter card, epilogue and names

| Key | English | German |
|---|---|---|
| chapter title | Frederick the Great | Friedrich der Große |
| chapter card | Berlin, 1740. The new king loves music. His father left him eighty thousand soldiers. | Berlin 1740. Der neue König liebt Musik. Sein Vater hinterließ ihm achtzigtausend Soldaten. |
| epilogue | Leuthen makes him a legend. Five more years of war follow. Silesia stays his, and the dead are past counting. | Leuthen macht ihn zur Legende. Fünf weitere Kriegsjahre folgen. Schlesien bleibt sein, und die Toten sind nicht zu zählen. |

Faction names are translated under `faction:<mission id>.<side>`. Mission ids: `frederick_01` to `frederick_10`, texts under `campaign:<id>`.

## Era, research and rules for all ten missions

Era III. Known at start: the ancient and medieval land technologies, gunpowder, cavalry tactics, artillery (musketeers, dragoons, cannons). Everything after Era III is closed; training and research stay open. Musketeers are the line infantry (range 2), dragoons the heavy cavalry, riders the hussars, cannons break walls and hit from four tiles. Missions 2, 5 and 10 give you a city; the others have none, so the food stock must last.

## The ten missions

Sizes are fighting units on the field (allies included in their side). Food is the player's start stock: upkeep of the whole army (late arrivals included, from round 1) times the round limit plus a fifth, rounded up, also in city missions. City missions have a library, a barracks and farms; every other mission places a library at the start camp, so the research holds.

### 1. Mollwitz / Mollwitz

**Station:** April 1741, Silesia: the first battle.

**Briefing**

- EN: Your cavalry is running and the generals beg you to leave. The infantry stays. Hold the line. Keep at least 4 musketeers.
- DE: Deine Reiterei flieht, und die Generäle bitten dich zu gehen. Das Fußvolk bleibt. Halte die Linie. Behalte mindestens 4 Musketiere.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| charge | Beat off the Austrian horse | Schlage die österreichische Reiterei zurück |
| drive | Drive the Austrians from the field | Vertreibe die Österreicher vom Feld |

**Defeat:** Fewer than 4 musketeers are left. Also lost when round 35 ends without a win.

**Twist and decision:** The king may ride back to the mill behind the line and be safe, as he did; the star asks that he stays by the line, where the Austrian horse can reach him.

**Mid-battle turn:** Your own horse (an allied side) runs when the Austrian dragoons close in; the gap on your right has to be filled with infantry while their foot attacks.

**Map:** A snowfield with a village on each flank; your line across the middle; the Austrian horse on your right flank.

| Side | Order in the script | Troops |
|---|---|---|
| You (12) | — | 1 commander, 8 musketeers, 2 riders, 1 cannon |
| Ally: Prussian horse (6) | guard: `Flee(rear)` once the Austrian horse is near (`Fired`) | 6 riders |
| Austrian horse (4) | assault: charge your right | 4 dragoons |
| Austrian foot (8) | guard: `Advance(your line)` when `RoundReached(3)` | 7 musketeers, 1 cannon |

**Round limit:** 35 · **Food:** 1600

**Bonus stars**

| English | German |
|---|---|
| Your king stays by the line | Dein König bleibt an der Linie |
| Lose at most 3 units | Verliere höchstens 3 Einheiten |

**Hint**: EN: Stand still and let them walk into your fire. / DE: Bleib stehen und lass sie in dein Feuer laufen.

**New building blocks:** `Advance`

### 2. Chotusitz / Chotusitz

**Station:** May 1742, Bohemia.

**Briefing**

- EN: You are Prince Leopold with the main army in Chotusitz. The king is ahead with the vanguard. Hold the village until he is back, then strike. If Chotusitz falls, it is lost.
- DE: Du bist Fürst Leopold mit dem Hauptheer in Chotusitz. Der König ist mit der Vorhut voraus. Halte das Dorf, bis er zurück ist, dann schlag zu. Fällt Chotusitz, ist es verloren.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| village | Throw the first assault out of Chotusitz | Wirf den ersten Sturm aus Chotusitz hinaus |
| flank | Break the Austrian line | Zerschlage die österreichische Linie |

**Defeat:** Chotusitz is lost, or fewer than 6 units of yours are left. Also lost when round 35 ends without a win.

**Twist and decision:** Hold in the houses until the vanguard can strike from behind.

**Mid-battle turn:** The Austrians break into the houses around Chotusitz (never the town centre itself); the king's vanguard arrives at round 6 behind them, not beside you.

**Map:** A village of houses with a pond in the centre left; a hill with a road from the right for the reinforcements.

| Side | Order in the script | Troops |
|---|---|---|
| You (11) | — | 8 musketeers, 2 dragoons, 1 cannon |
| Austrians (18) | assault: attack the village | 12 musketeers, 4 dragoons, 2 cannons |

**Round limit:** 35 · **Food:** 2300 · **Start:** Chotusitz is your city with barracks, library and farms; the king's vanguard (commander, 3 musketeers, 3 dragoons) arrives at round 6

**Bonus stars**

| English | German |
|---|---|
| Lose at most 3 musketeers | Verliere höchstens 3 Musketiere |
| Win by round 20 | Siege bis Runde 20 |

**Hint**: EN: Hide behind the houses until the vanguard is here. / DE: Bleib bei den Häusern, bis die Vorhut da ist.

**New building blocks:** `Advance`

### 3. To Hohenfriedberg / Nach Hohenfriedberg

**Station:** June 1745.

**Briefing**

- EN: The Saxons stand on one wing. Fall on them at first light, before the Austrians are ready.
- DE: Die Sachsen stehen auf einem Flügel. Fall im Morgengrauen über sie her, bevor die Österreicher bereit sind.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| saxons | Beat the Saxons before round 16 | Schlage die Sachsen vor Runde 16 |
| austrians | Beat the Austrians | Schlage die Österreicher |

**Defeat:** Round 15 ends with the Saxons still standing, or fewer than 8 units of yours are left.

**Twist and decision:** The Austrians stand still until the Saxons are broken. Every unit saved in the first fight counts in the second.

**Mid-battle turn:** The Austrians wake as soon as the Saxons are broken and come across the stream on two crossings.

**Map:** Two camps in one valley, separated by a stream with two crossings; you come over a ridge.

| Side | Order in the script | Troops |
|---|---|---|
| You (21) | — | 1 commander, 10 musketeers, 5 dragoons, 3 riders, 2 cannons |
| Saxons (12) | guard: hold their camp | 9 musketeers, 2 dragoons, 1 cannon |
| Austrians (20) | guard: `Hold`, then `Advance(your line)` when the Saxons are broken (`GroupBroken`) | 12 musketeers, 6 dragoons, 2 cannons |

**Round limit:** 30 · **Food:** 2400

**Bonus stars**

| English | German |
|---|---|
| Beat the Saxons by round 13 | Schlage die Sachsen bis Runde 13 |
| Lose at most 8 units | Verliere höchstens 8 Einheiten |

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

**Defeat:** Fewer than 6 units of yours are left. Also lost when round 35 ends without a win.

**Twist and decision:** Uphill on a narrow road under fire, or with the dragoons through the wooded hollow behind the height, out of range but slow.

**Mid-battle turn:** As the battery falls, Austrian hussars plunder your own camp behind you: take the field or save the camp.

**Map:** Your camp below; a grass height ringed by mountains with the battery on it, one road up, a wooded way round the back.

| Side | Order in the script | Troops |
|---|---|---|
| You (17) | — | 1 commander, 9 musketeers, 5 dragoons, 2 cannons |
| Battery (8) | guard: hold the height | 4 cannons, 4 musketeers |
| Austrians (16) | guard: `Advance(your camp)` when `RoundReached(4)` | 10 musketeers, 6 dragoons |
| Hussars (8) | guard: Spawn at your camp when the battery is destroyed, then `Assault` | 8 riders |

**Round limit:** 35 · **Food:** 2200

**Bonus stars**

| English | German |
|---|---|
| Keep your camp: no building lost | Behalte dein Lager: Verliere kein Gebäude |
| Lose at most 6 units | Verliere höchstens 6 Einheiten |

**Hint**: EN: Cannons reach four tiles: stay out of it until the dragoons are behind them. / DE: Geschütze reichen vier Felder: Bleib außerhalb, bis die Dragoner hinter ihnen sind.

**New building blocks:** none

### 5. Lobositz / Lobositz

**Station:** October 1756: Saxony's army is shut in at Pirna.

**Briefing**

- EN: The Saxon army is trapped at Pirna. An Austrian column is coming to free it. Stop the column; the Saxons will yield and be pressed into your army. No Austrians may reach the camp.
- DE: Das sächsische Heer sitzt bei Pirna in der Falle. Eine österreichische Kolonne will es befreien. Halte sie auf; die Sachsen werden aufgeben und in dein Heer gepresst. Kein Österreicher darf das Lager erreichen.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| relief | Stop the relief column | Halte die Entsatzkolonne auf |
| camp | Throw the Saxon sortie back into the camp | Wirf den sächsischen Ausfall ins Lager zurück |

**Defeat:** A column unit reaches the Saxon camp. Also lost when round 45 ends without a win.

**Twist and decision:** Lobosch hill looks over the column's way; guns up there meet it first.

**Mid-battle turn:** When your guns engage the column, the Saxons break out of their camp: two fronts with your back to the river.

**Map:** The Saxon camp (a fortress) ringed by your posts on the left; a river with one crossing; a grass height ringed by mountains, open towards your side, over two roads from the right.

| Side | Order in the script | Troops |
|---|---|---|
| You (24) | — | 1 commander, 12 musketeers, 4 dragoons, 4 riders, 3 cannons |
| Saxons (11) | guard: hold the camp; `Assault` once your guns engage the column (one-time trigger) | 10 musketeers, 1 cannon |
| Relief column (22) | guard: `Advance(Saxon camp)` | 14 musketeers, 6 dragoons, 2 cannons |

**Round limit:** 45 · **Food:** 4000 · **Start:** one city of level 2 with barracks, library and farms (the ring's depot)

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

- EN: Schwerin leads the attack over the drained ponds before Prague. Break the Austrian wing.
- DE: Schwerin führt den Angriff über die abgelassenen Teiche vor Prag. Zerschlage den österreichischen Flügel.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| wing | Break the Austrian right wing | Zerschlage den rechten Flügel der Österreicher |
| army | Break the Austrian army | Zerschlage das österreichische Heer |

**Defeat:** Fewer than 10 units of yours are left. Also lost when round 50 ends without a win.

**Twist and decision:** Break the wing over the narrow ways first, then the army behind it (it breaks and flees at half strength). Schwerin's survival is a star.

**Mid-battle turn:** Breaking the wing opens a gap, and the Austrian reserve pours into it against your flank.

**Map:** Drained fish ponds (strips of water with narrow ways) before the Austrian wing; Prague's walls behind.

| Side | Order in the script | Troops |
|---|---|---|
| You (28) | — | 1 commander, 16 musketeers, 8 dragoons, 3 cannons |
| Ally: Schwerin (6) | guard: `Advance(ponds)`; the musketeers `Protect` him | 5 musketeers, 1 commander |
| Austrian wing (15) | guard: hold the ponds | 12 musketeers, 3 cannons |
| Austrian army (22) | guard: Spawn at round 6, then `Hold` | 14 musketeers, 8 dragoons |
| Charles's reserve (14) | guard: Spawn on your flank when the wing is broken, then `Assault` | 8 dragoons, 6 musketeers |

**Round limit:** 50 · **Food:** 5200

**Bonus stars**

| English | German |
|---|---|
| Keep Schwerin alive (in truth he fell here) | Schwerin überlebt (in Wahrheit fiel er hier) |
| Lose at most 10 units | Verliere höchstens 10 Einheiten |

**Hint**: EN: The passages are narrow: break them with cannons first. / DE: Die Durchgänge sind eng: Brich sie erst mit Geschützen auf.

**New building blocks:** army break (`Rout`), `Protect`, GroupIn

### 7. Kolin / Kolin

**Station:** June 1757: the first great defeat.

**Briefing**

- EN: The Austrians hold the heights with far more men. Try to take them. When it fails, bring the army home.
- DE: Die Österreicher halten die Höhen mit weit mehr Leuten. Versuch sie zu nehmen. Wenn es scheitert, bring das Heer heim.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| try | Destroy the first battery on the heights | Zerstöre die erste Batterie auf der Höhe |
| home | Get 12 units off the field | Bring 12 Einheiten vom Feld |

**Defeat:** Fewer than 12 units of yours are left. Also lost when round 30 ends without a win.

**Twist and decision:** Once the battery falls, the longer you linger, the closer their horse.

**Mid-battle turn:** The first battery falls and it looks won; then the Austrian cavalry comes down both ends of the ridge and the road home is the fight.

**Map:** A long ridge above an open slope; the road of retreat behind you through a defile with a stream.

| Side | Order in the script | Troops |
|---|---|---|
| You (31) | — | 1 commander, 18 musketeers, 6 dragoons, 3 riders, 3 cannons |
| Austrians on the heights (27) | guard: hold | 22 musketeers, 5 cannons |
| Austrian cavalry (10) | guard: `Assault` when the first battery is destroyed | 10 dragoons |

**Round limit:** 30 · **Food:** 3500

**Bonus stars**

| English | German |
|---|---|
| Still have 20 units when you win | Habe beim Sieg noch 20 Einheiten |
| Destroy 8 enemy units | Vernichte 8 feindliche Einheiten |

**Hint**: EN: Leave a rearguard in the defile. / DE: Lass eine Nachhut in der Schlucht.

**New building blocks:** conditional `Hold`, GroupIn

### 8. Rossbach / Roßbach

**Station:** November 1757: French and Imperial troops march round your flank.

**Briefing**

- EN: They march past you in a long column, sure of themselves. Seydlitz waits behind the hill. Break them before they reach the far farm.
- DE: Sie ziehen in langer Kolonne an dir vorbei, ganz sorglos. Seydlitz wartet hinter dem Hügel. Zerschlage sie, bevor sie den Gutshof drüben erreichen.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| column | Break the column before it turns | Zerschlage die Kolonne, bevor sie schwenkt |

**Defeat:** The column reaches the far farm, or your commander falls. Also lost when round 30 ends without a win.

**Twist and decision:** The column marches on; it forms up to fight once your units stand close to it. Strike when its head is in the narrow place by the hill.

**Mid-battle turn:** The rear of the column swings round the hill towards your guns for a short moment.

**Map:** A wide plain, one long hill your cavalry starts behind, the column's way along the lower side towards a farm (a building) at the far end.

| Side | Order in the script | Troops |
|---|---|---|
| You (30) | — | 1 commander, 8 musketeers, 12 dragoons, 6 riders, 3 cannons |
| French and Imperial column (38) | guard: first matching order wins: `Assault` once your units stand near the column; else the rear group `Advance(your guns)` once the head is engaged (trigger); else `Advance(far farm)` | 26 musketeers, 8 dragoons, 4 cannons |

**Round limit:** 30 · **Food:** 3400

**Bonus stars**

| English | German |
|---|---|
| Lose at most 3 units | Verliere höchstens 3 Einheiten |
| Win by round 12 | Siege bis Runde 12 |

**Hint**: EN: Dragoons at the head, cannons from the hill. / DE: Die Dragoner an die Spitze, die Geschütze auf den Hügel.

**New building blocks:** `Advance` (march order that fights back), army break (`Rout`)

### 9. The Bakery of Neumarkt / Brot aus Neumarkt

**Station:** December 1757: the march to Leuthen.

**Briefing**

- EN: The army marches from Parchwitz to Leuthen, short of bread. The Austrians bake at Neumarkt. Take their ovens and march on to Leuthen.
- DE: Das Heer zieht von Parchwitz nach Leuthen und hat wenig Brot. Die Österreicher backen in Neumarkt. Nimm ihre Öfen und marschiere weiter nach Leuthen.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| bakery | Take the bakery at Neumarkt | Nimm die Bäckerei in Neumarkt ein |
| march | Bring 18 units to the watchtower before Leuthen | Bring 18 Einheiten zum Wachturm vor Leuthen |

**Defeat:** Fewer than 18 units of yours are left. Also lost when round 30 ends without a win.

**Twist and decision:** Storm the town from the road or go round its walls through the woods and take the bakery from behind, where only a few guard it.

**Mid-battle turn:** Once you hold the ovens, an Austrian force comes for them and Croats close the road ahead: defend, then break out.

**Map:** Winter road with two rivers; the town with its bakery half way; a longer detour through woods.

| Side | Order in the script | Troops |
|---|---|---|
| You (34) | — | 1 commander, 18 musketeers, 8 dragoons, 4 riders, 3 cannons |
| Neumarkt garrison (13) | guard: hold the town | 10 musketeers, 3 dragoons |
| Croat outposts (16) | assault: harass the road | 10 riders, 6 musketeers |
| Austrian corps (16) | guard: Spawn when the bakery is taken, then `Assault` | 10 musketeers, 6 dragoons |

**Round limit:** 30 · **Food:** 3800

**Bonus stars**

| English | German |
|---|---|
| Still have 28 units when you arrive | Habe bei der Ankunft noch 28 Einheiten |
| Arrive by round 24 | Komm bis Runde 24 an |

**Hint**: EN: Draw the outposts away before you go for the town. / DE: Lock die Vorposten weg, bevor du die Stadt angreifst.

**New building blocks:** none

### 10. Leuthen / Leuthen

**Station:** 5 December 1757.

**Briefing**

- EN: Their line runs for miles. Show them your army at Nippern, then march behind the hills and strike at Sagschütz.
- DE: Ihre Linie ist meilenlang. Zeig ihnen dein Heer bei Nippern, dann führ es hinter den Hügeln nach Sagschütz und schlag dort zu.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| feint | Act 1: Show 6 units before the village of Nippern | Akt 1: Zeig 6 Einheiten vor dem Dorf Nippern |
| march | Act 2: Bring 20 units behind the hills to Sagschütz | Akt 2: Führ 20 Einheiten hinter den Hügeln nach Sagschütz |
| village | Act 3: Take Leuthen and break their army | Akt 3: Nimm Leuthen ein und zerschlage ihr Heer |

**Defeat:** Your commander falls, or fewer than 14 units of yours are left. Also lost when round 60 ends without a win.

**Twist and decision:** While your units stand before Nippern, the Austrians move towards it (orders with a condition); they turn back when your main force reaches Sagschütz.

**Mid-battle turn:** In act 3, as you storm Leuthen, Lucchesi's horse comes at your flank in full strength; if Driesen is already spent, the day turns.

**Map:** A long Austrian line from the village of Nippern to the village of Sagschütz, with Leuthen (walls and houses) between; a row of low hills in front as a barrier you march behind; frozen fields.

| Side | Order in the script | Troops |
|---|---|---|
| You (46) | — | 1 commander, 26 musketeers, 10 dragoons, 4 riders, 5 cannons |
| Ally: Zieten (9) | guard: `Hold` at Sagschütz, `Assault` when your main force arrives (Nádasdy) | 5 dragoons, 4 riders |
| Ally: Driesen (5) | guard: `Hold`, then `Advance(Nippern road)` when Lucchesi rides | 5 dragoons |
| Austrian left (21) | guard: hold; the target | 18 musketeers, 3 cannons |
| Austrian centre (23) | guard: `Hold`, then `Advance(Leuthen)` in stage 3 | 20 musketeers, 3 cannons |
| Austrian right (22) | guard: `Advance(feint area)`, then `Advance(Leuthen)` when your main force reaches the other wing | 14 musketeers, 8 dragoons |
| Lucchesi's horse (16) | guard: `Assault` in stage 3 | 14 dragoons, 2 cannons |

**Round limit:** 60 · **Food:** 10300 · **Start:** your depot city behind the line, with barracks, library and farms

**Bonus stars**

| English | German |
|---|---|
| Keep at least 30 units | Behalte mindestens 30 Einheiten |
| Win by round 34 | Siege bis Runde 34 |

**Hint**: EN: Do not attack their centre. Go round the hills. / DE: Greif nicht ihre Mitte an. Geh um die Hügel herum.

**New building blocks:** army break (`Rout`), conditional `Hold`, `Advance`, GroupIn

## The finale in three acts

| Act | Your sections | Enemy plan | Ally | Decision |
|---|---|---|---|---|
| 1 Deploy | Feint force before Nippern, main force behind the hills, guns, reserve. | `Hold`; the right `Advance`s on the feint. | Zieten waits at Sagschütz. | How much to leave at Nippern. |
| 2 Battle | March to Sagschütz and break that wing. | Centre turns; the right comes back. | Zieten fights Nádasdy and keeps your flank free. | March long (safer) or short (earlier). |
| 3 Decision | Storm Leuthen. | Lucchesi's horse counter-attacks. | Driesen falls on Lucchesi. | Army break: half of them gone. |

## Variety and difficulty curve

| # | Kind of task | Your army | Enemy | New for the player | Difficulty |
|---|---|---|---|---|---|
| 1 | hold the line while the cavalry breaks | 12 + 6 allied | 12 | musket range 2 | easy |
| 2 | hold a village, then counter | 11 | 18 | dragoons, two halves of an army | easy to medium |
| 3 | two enemy wings, one after the other | 21 | 32 | timing, attack before the enemy is ready | medium |
| 4 | storm a battery uphill | 17 | 32 | silencing a battery | medium |
| 5 | stop a relief column | 24 | 33 | a city that must be starved | medium |
| 6 | assault across marshy ground | 28 + 6 allied | 51 | the commander can fall | hard |
| 7 | a lost battle, save the army | 31 | 37 | retreat as victory condition | hard |
| 8 | ambush a marching army from beyond a hill | 30 | 38 | hide behind the hill, strike the column | medium |
| 9 | forced march for bread | 34 | 45 | food as a goal: capture supplies | medium |
| 10 | great battle in three acts | 46 + 14 allied | 82 | the oblique order | very hard |

## Building blocks this chapter needs

No routine missions: each turns in the middle of the fight (a trigger with `Spawn`, `ChangeSide`, `Rout` or an order held by `Fired`), no goal is only "wait until round N", and the great battles fight on more than one front with mixed arms.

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

No further engine blocks are asked for. Marks and sections are areas and groups. Terrain gives no combat bonus, and nothing is hidden from computer sides: woods, reeds and hills only shape the ways, and what an enemy does is decided by where your units stand (conditions on orders). Mountains cannot be entered: a height to stand on is a grass field ringed by mountains. There are no bridge tiles: a bridge is a strip of land in the water, named as a crossing. A goal to take a place is met when the enemy holds it no longer (`Not(HeldPlace(side: enemy))`), so wrecking it counts too; cannons, catapults, musketeers and archers wreck but never capture. Enemy city centres, towers and fortresses cannot be entered, so goal areas lie around them, not on them. Every hold goal has a duration or a round, so none is met at the start. Orders have no memory, so whatever starts when your units come near (camps waking, a sally, the elephants leaving the gate, a flank path, a column turning to fight, a wing following the feint or turning back) is a one-time trigger, and the order holds `when: Fired(id)`; it does not reverse when you pull back. This applies to Genghis 4, 9 and 10, Frederick 8 and 10 and Napoleon 5. Where a goal asks to bring units home and the player cannot train (no city), the mission is lost with fewer units than the goal asks for, so there is no dead end. There are no road tiles: the end of a road is a building the player sees. Maps stay within about 48 x 32 tiles.

## Open points for the story and history review

- Strengths at Leuthen vary (33,000 to 39,000 against 60,000 to 66,000).
- The relief and the Saxon camp lay far apart in 1756; the game joins them on one map.
- Missions 7 and 9 ask to bring home fewer units than the army has, on purpose: a rearguard may stay.
- As built (PR 778): army sizes, positions, round limits and some thresholds differ; Leuthen's Austrians are 66 plus the general and break at 33.
- Act message M10: "Die Finte wirkt. Jetzt marschiere hinter den Hügeln." Side names 07 Height guard / Höhenbesatzung, 08 Farm guard / Gutshofwache, 09 Tower guard / Turmwache.

## Sources

- [Battle of Leuthen (Wikipedia)](https://en.wikipedia.org/wiki/Battle_of_Leuthen)
- [Battle of Mollwitz (Wikipedia)](https://en.wikipedia.org/wiki/Battle_of_Mollwitz)
- [Frederick the Great at Leuthen: the oblique order (Warfare History Network)](https://warfarehistorynetwork.com/article/frederick-the-great-at-leuthen-the-oblique-order/)
- [Battle of Leuthen (British Battles)](https://britishbattles.com/frederick-the-great-wars/seven-years-war/battle-of-leuthen)
- [Era of Frederick the Great (EBSCO)](https://ebsco.com/research-starters/history/era-frederick-great)

## As built (where the game differs from the tables above)

- **Chotusitz:** the second Austrian line holds until its third loss (or until act 2 or round 10), then it attacks.
- **Kolin:** the ridge is held by 10 more musketeers; the way home counts 12 units of the army at once, at the earliest in the fourth
  round of that act.
- **Neumarkt:** the Austrian corps stands across the road beyond the second stream from the first round. It holds until it is shot
  at. Nothing appears in the middle of the map.
- **Leuthen:** the army flees below 33 of 66. The general's fall counts from act 3 and only once fewer than 45 are left. Attacking
  head-on brings their reserve of 24 dragoons: announced two rounds ahead, it comes in at the far map edge.
