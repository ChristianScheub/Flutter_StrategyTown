# Chapter 7: Napoleon

> Concept draft, not implemented. Numbers are proposals; figures from history are approximate and are checked by the history session.

## Life and narrative arc

A lieutenant from Corsica with a talent for artillery rises through the Revolution to emperor, masters a continent, overreaches in Russia and loses everything in a field in Belgium. Arc: rise (1-4), the summit at Austerlitz (5) and Jena (6), the turn (7-9), the last day (10). Recurring figures: Desaix, Ney, Davout, Grouchy. Tone: fascination without worship; the losses of Russia are named.

## History and what the game simplifies

| Recorded history | What the game does |
|---|---|
| 1793 Toulon: Bonaparte's guns on the heights over the harbour force the British out. | Mission 1. |
| 1796 Lodi: the bridge is stormed. 1798 the Pyramids: squares against Mamluk horsemen. | Missions 2 and 3. |
| 1800 Marengo: the battle seems lost until Desaix arrives; Desaix is killed. | Mission 4: hold until the reinforcement, then turn. |
| 1805 Austerlitz: a weak right wing lures the allies off the Pratzen heights, which the French then take. | Mission 5, the middle of the chapter. |
| 1806 Jena: the Prussians are beaten while marching apart. 1812 Borodino: a bloody frontal fight. 1812 Berezina: the retreating army crosses on improvised bridges. | Missions 6 to 8; the winter is told, the game has no weather. |
| 1813 Leipzig: surrounded, the Saxons change sides, the only bridge is blown too early. | Mission 9. |
| 1815 Waterloo: Grouchy is away, the Prussians arrive, the Guard is repulsed. Napoleon loses. | Finale: the player can win what Napoleon lost; the epilogue says what really happened. |

## Chapter card, epilogue and names

| Key | English | German |
|---|---|---|
| chapter title | Napoleon | Napoleon |
| chapter card | Toulon, 1793. A short, thin captain of artillery looks at the harbour and says: whoever holds that hill holds the city. | Toulon 1793. Ein kleiner, hagerer Artilleriehauptmann blickt auf den Hafen und sagt: Wer diesen Hügel hat, hat die Stadt. |
| epilogue | That day at Waterloo went otherwise. In the real one the Guard fell back, and the man who had ruled Europe died on a rock in the South Atlantic. | An jenem Tag von Waterloo kam es anders. In Wirklichkeit wich die Garde zurück, und der Mann, der Europa beherrscht hatte, starb auf einem Felsen im Südatlantik. |

Faction names stay English, as in the existing missions. Mission ids: `napoleon_01` to `napoleon_10`, texts under `campaign:<id>`.

## Era, research and rules for all ten missions

Era III, as Frederick (musketeers, dragoons, cannons). Everything after is closed; training and research stay open. The Imperial Guard is a named group (no new unit); grenadiers are soldier troops, which can take buildings. Missions 1 to 9 are without an own city unless named: food is the clock.

## The ten missions

Sizes are fighting units on the field (allies included in their side). Food is the player's start stock in missions without a city: upkeep of the starting army times the round limit plus a fifth, rounded up; in missions with a city the farms carry it and the figure is the start stock.

### 1. Toulon / Toulon

**Station:** December 1793.

**Briefing**

- EN: The British fleet lies in the harbour. Take the fort on the hill, drag your guns up, and the ships must leave.
- DE: Die britische Flotte liegt im Hafen. Nimm das Fort auf dem Hügel, schaff deine Geschütze hinauf, und die Schiffe müssen fort.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| fort | Take the fort on the hill | Nimm das Fort auf dem Hügel ein |
| guns | Place 2 cannons on the hill | Stell 2 Geschütze auf den Hügel |

**Defeat:** Fewer than 2 cannons of yours are left.

**Twist and decision:** The fort's guns shoot back; the infantry goes first or the cannons duel from range.

**Map:** A bay with a harbour below, a fort on the rise, one path up and one along the shore.

| Side | Order in the script | Troops |
|---|---|---|
| You (12) | — | 1 commander, 5 musketeers, 3 soldier troops, 3 cannons |
| Fort (8) | guard: hold the fort | 6 musketeers, 2 cannons |
| Sortie (4) | guard: `Assault` when `RoundReached(8)` | 4 musketeers |

**Round limit:** 30 · **Food:** 1300

**Bonus stars**

| English | German |
|---|---|
| Keep all 3 cannons | Behalte alle 3 Geschütze |
| Win by round 14 | Siege bis Runde 14 |

**Hint**: EN: Cannons break walls; only your grenadiers can take the fort. / DE: Geschütze brechen Mauern; nur deine Grenadiere nehmen das Fort ein.

**New building blocks:** none

### 2. The Bridge at Lodi / Die Brücke von Lodi

**Station:** May 1796, Italy.

**Briefing**

- EN: One bridge, their guns at the far end. Send the grenadiers, or find the ford the Austrians forgot.
- DE: Eine Brücke, am anderen Ende ihre Geschütze. Schick die Grenadiere oder finde die Furt, die die Österreicher vergessen haben.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| cross | Bring 6 units across the river | Bring 6 Einheiten über den Fluss |
| guns | Destroy the Austrian guns | Zerstöre die österreichischen Geschütze |

**Defeat:** Fewer than 8 units of yours are left.

**Twist and decision:** Dragoons can use a ford far away; the infantry crosses the bridge.

**Map:** A broad river with one bridge tile in the middle and one far ford; a village on your bank.

| Side | Order in the script | Troops |
|---|---|---|
| You (15) | — | 1 commander, 9 musketeers, 3 dragoons, 2 cannons |
| Austrian rearguard (11) | guard: hold the far bank | 8 musketeers, 3 cannons |
| Austrian horse (4) | assault: charge whoever crosses | 4 dragoons |

**Round limit:** 35 · **Food:** 2000

**Bonus stars**

| English | German |
|---|---|
| Lose at most 4 units | Verliere höchstens 4 Einheiten |
| Win by round 16 | Siege bis Runde 16 |

**Hint**: EN: Guns first, then the bridge. / DE: Erst die Geschütze, dann die Brücke.

**New building blocks:** none

### 3. The Pyramids / Die Pyramiden

**Station:** July 1798, Egypt.

**Briefing**

- EN: Forty centuries look down on you. The Mamluk horse is magnificent. Form squares and let them break.
- DE: Vierzig Jahrhunderte blicken auf euch herab. Die Mamlukenreiter sind prächtig. Bildet Karrees und lasst sie daran zerschellen.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| square | Hold the two squares 6 rounds in a row | Halte die beiden Karrees 6 Runden in Folge |
| camp | Take the Mamluk camp | Nimm das Lager der Mamluken ein |

**Defeat:** Fewer than 8 units of yours are left.

**Twist and decision:** The squares (two marked areas) protect each other: one that stands alone is surrounded.

**Map:** Open desert, the Nile along the right edge, two marked squares, a camp by the river.

| Side | Order in the script | Troops |
|---|---|---|
| You (20) | — | 1 commander, 14 musketeers, 3 cannons, 2 dragoons |
| Mamluk horse (20) | assault: charge in waves | 12 knights, 8 riders |
| Mamluk camp (8) | guard: hold | 8 soldier troops |

**Round limit:** 35 · **Food:** 2700

**Bonus stars**

| English | German |
|---|---|
| Lose at most 3 units | Verliere höchstens 3 Einheiten |
| Win by round 18 | Siege bis Runde 18 |

**Hint**: EN: Stay in the squares; a unit alone is lost. / DE: Bleibt in den Karrees; wer allein steht, ist verloren.

**New building blocks:** none (`Lasting`)

### 4. Marengo / Marengo

**Station:** June 1800, Italy.

**Briefing**

- EN: The battle is going badly and Desaix is far. Give ground slowly. When his drums are heard, turn.
- DE: Die Schlacht läuft schlecht, und Desaix ist weit. Weich langsam zurück. Wenn seine Trommeln zu hören sind, wende.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| hold | Hold the village road until round 10 | Halte die Dorfstraße bis Runde 10 |
| turn | Break the Austrian army | Zerschlage das österreichische Heer |

**Defeat:** The road is lost before round 10, or your commander falls.

**Twist and decision:** Desaix arrives at round 10. Sacrificing a rearguard buys time but costs a star.

**Map:** Farm villages along a long road from left to right, vineyards (forest) on the flanks.

| Side | Order in the script | Troops |
|---|---|---|
| You (18) | — | 1 commander, 12 musketeers, 3 dragoons, 2 cannons |
| Austrians (32) | assault: advance along the road | 20 musketeers, 8 dragoons, 4 cannons |

**Round limit:** 40 · **Food:** 2700 · **Start:** Desaix (12 musketeers, 4 dragoons) joins at round 10

**Bonus stars**

| English | German |
|---|---|
| Keep 12 units alive until Desaix arrives | Halte 12 Einheiten am Leben, bis Desaix da ist |
| Win by round 22 | Siege bis Runde 22 |

**Hint**: EN: Fall back from village to village. / DE: Zieh dich von Dorf zu Dorf zurück.

**New building blocks:** `Advance`

### 5. Austerlitz / Austerlitz

**Station:** 2 December 1805.

**Briefing**

- EN: Let them think your right wing is weak. When they come down the Pratzen heights, take the heights behind them.
- DE: Lass sie glauben, dein rechter Flügel sei schwach. Wenn sie von der Pratzenhöhe herabsteigen, nimm die Höhe hinter ihnen.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| bait | Lure the Allies off the Pratzen heights | Locke die Verbündeten von der Pratzenhöhe |
| heights | Take the heights | Nimm die Höhe ein |
| army | Break their army | Zerschlage ihr Heer |

**Defeat:** Your right wing loses all units before the Allies have left the heights, or your commander falls.

**Twist and decision:** The weak wing is yours to defend: too strong and they do not come, too weak and it breaks.

**Map:** A plateau in the middle, frozen ponds on the right (water), your army in three parts.

| Side | Order in the script | Troops |
|---|---|---|
| You (37) | — | 1 commander, 24 musketeers, 8 dragoons, 4 cannons |
| Ally: Davout (8) | guard: Spawn at round 8, `Hold` on the right wing | 8 musketeers |
| Allied attack columns (35) | assault: go for the weak wing | 26 musketeers, 6 dragoons, 3 cannons |
| Allied centre (17) | guard: hold the heights | 14 musketeers, 3 cannons |
| Russian Guard (14) | guard: `Assault` when your units stand on the heights | 8 dragoons, 6 musketeers |

**Round limit:** 50 · **Food:** 6900

**Bonus stars**

| English | German |
|---|---|
| Win by round 24 | Siege bis Runde 24 |
| Keep at least 25 units | Behalte mindestens 25 Einheiten |

**Hint**: EN: Give ground on the right, then strike the middle. / DE: Weich rechts zurück, dann schlag in der Mitte zu.

**New building blocks:** conditional `Hold`, `Advance`, army break (`Rout`)

### 6. Jena / Jena

**Station:** October 1806.

**Briefing**

- EN: The Prussians march in two halves. Beat the first before the second hears the guns.
- DE: Die Preußen marschieren in zwei Teilen. Schlage den ersten, bevor der zweite die Kanonen hört.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| first | Beat the first Prussian corps | Schlage das erste preußische Korps |
| second | Beat the second before it joins | Schlage das zweite, bevor es sich vereint |

**Defeat:** Both corps join on the marked road, or your commander falls.

**Twist and decision:** The foggy plateau has one road down; a force blocking it delays the second corps.

**Map:** A plateau with a single steep path, a river valley, two towns.

| Side | Order in the script | Troops |
|---|---|---|
| You (35) | — | 1 commander, 22 musketeers, 8 dragoons, 4 cannons |
| Ally: Davout (12) | guard: blocks the second road | 10 musketeers, 2 cannons |
| First corps (24) | assault: attack | 16 musketeers, 5 dragoons, 3 cannons |
| Second corps (29) | guard: `Advance(join road)` | 20 musketeers, 6 dragoons, 3 cannons |

**Round limit:** 45 · **Food:** 5900

**Bonus stars**

| English | German |
|---|---|
| Keep the two corps apart to the end | Halte die beiden Korps bis zum Ende getrennt |
| Lose at most 8 units | Verliere höchstens 8 Einheiten |

**Hint**: EN: Fast troops to block, slow ones to kill. / DE: Schnelle Truppen blockieren, langsame schlagen zu.

**New building blocks:** `Advance`, GroupIn

### 7. Borodino / Borodino

**Station:** September 1812.

**Briefing**

- EN: The road to Moscow. Their redoubts will not be turned. Take the Great Redoubt, whatever it costs.
- DE: Die Straße nach Moskau. Ihre Schanzen lassen sich nicht umgehen. Nimm die Große Schanze, koste es, was es wolle.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| fleches | Take the two small redoubts | Nimm die beiden kleinen Schanzen |
| redoubt | Take the Great Redoubt | Nimm die Große Schanze |

**Defeat:** Fewer than 12 units of yours are left.

**Twist and decision:** Your Guard may be sent in for the last redoubt or saved (star): saving it makes the storm longer.

**Map:** Three walled redoubts on low ridges; a river on one side, a forest on the other with a flanking path.

| Side | Order in the script | Troops |
|---|---|---|
| You (45) | — | 1 commander, 24 musketeers, 8 soldier troops, 6 dragoons, 6 cannons |
| Russian redoubts (24) | guard: hold | 18 musketeers, 6 cannons |
| Russian reserve (24) | guard: one group `Assault` when a redoubt has fallen | 16 musketeers, 8 dragoons |

**Round limit:** 55 · **Food:** 8800

**Bonus stars**

| English | German |
|---|---|
| Keep your whole Guard alive | Halte deine ganze Garde am Leben |
| Keep at least 20 units | Behalte mindestens 20 Einheiten |

**Hint**: EN: Cannons on the redoubts, then the columns. / DE: Geschütze auf die Schanzen, dann die Kolonnen.

**New building blocks:** `GroupLeft` for the Guard star

### 8. The Berezina / Die Beresina

**Station:** November 1812: the retreat from Moscow.

**Briefing**

- EN: The army that marched in does not march out. Hold the bridges until the carts and the wounded are over.
- DE: Das Heer, das einmarschiert ist, kommt nicht zurück. Halte die Übergänge, bis Wagen und Verwundete drüben sind.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| carts | Bring 5 carts across the river | Bring 5 Wagen über den Fluss |

**Defeat:** Fewer than 6 of your 8 carts are left.

**Twist and decision:** Two crossings: one is closer to the Russians. Splitting the guard or giving up one crossing is the decision.

**Map:** A winding river with two fords; forest beyond; the carts on the near bank.

| Side | Order in the script | Troops |
|---|---|---|
| You (21) | — | 1 commander, 14 musketeers, 4 dragoons, 2 cannons, 8 carts |
| Kutuzov's vanguard (22) | assault: press from behind | 12 musketeers, 8 riders, 2 cannons |
| Far-bank force (14) | assault: block the other side | 10 musketeers, 4 dragoons |

**Round limit:** 30 · **Food:** 1800

**Bonus stars**

| English | German |
|---|---|
| Bring all 8 carts across | Bring alle 8 Wagen hinüber |
| Keep 10 fighting units | Behalte 10 kämpfende Einheiten |

**Hint**: EN: Clear the far bank first, then send the carts. / DE: Räum erst das andere Ufer, dann die Wagen.

**New building blocks:** GroupIn

### 9. Leipzig / Leipzig

**Station:** October 1813.

**Briefing**

- EN: Three armies close round Leipzig and your Saxons are wavering. Get out over the one bridge.
- DE: Drei Heere schließen sich um Leipzig, und deine Sachsen wanken. Kämpf dich über die einzige Brücke hinaus.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| hold | Hold the city until round 8 | Halte die Stadt bis Runde 8 |
| out | Bring 16 units over the bridge | Bring 16 Einheiten über die Brücke |

**Defeat:** Fewer than 18 units of yours are left.

**Twist and decision:** The Saxons change sides in round 6 (`ChangeSide`). Stay too long and the bridge is cut (enemy raiders appear at it).

**Map:** A town in the middle of a river bend, three enemy approaches, one bridge.

| Side | Order in the script | Troops |
|---|---|---|
| You (41) | — | 1 commander, 28 musketeers, 8 dragoons, 4 cannons |
| Ally: Saxons (until round 6) (8) | guard: `ChangeSide(saxons, to: austrians)` at round 6 | 8 musketeers |
| Austrians (26) | assault: from one side | 20 musketeers, 6 dragoons |
| Prussians (21) | assault: from the second | 18 musketeers, 3 cannons |
| Russians (22) | assault: from the third | 16 musketeers, 6 dragoons |
| Bridge raiders (8) | guard: Spawn at the bridge at round 14, then `Assault` | 8 riders |

**Round limit:** 30 · **Food:** 4600

**Bonus stars**

| English | German |
|---|---|
| Bring 28 units out | Bring 28 Einheiten hinaus |
| Destroy the turned Saxons | Vernichte die übergelaufenen Sachsen |

**Hint**: EN: Hold the approaches, then fall back together. / DE: Halte die Zugänge, dann zieht gemeinsam zurück.

**New building blocks:** `ChangeSide`, GroupIn

### 10. Waterloo / Waterloo

**Station:** 18 June 1815.

**Briefing**

- EN: The ground is wet, the guns cannot move yet. Wellington waits on the ridge. Break him before the Prussians come.
- DE: Der Boden ist nass, die Geschütze kommen noch nicht vorwärts. Wellington wartet auf dem Höhenzug. Brich ihn, bevor die Preußen da sind.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| farms | Act 1: Take Hougoumont | Akt 1: Nimm Hougoumont ein |
| centre | Act 2: Take La Haye Sainte and hold Plancenoit | Akt 2: Nimm La Haye Sainte ein und halte Plancenoit |
| guard | Act 3: Break Wellington's line | Akt 3: Zerschlage Wellingtons Linie |

**Defeat:** Plancenoit is lost, or your commander falls, or round 40 ends.

**Twist and decision:** Send a rider to Grouchy (trigger): his corps arrives 8 rounds later on the Prussian flank, or keep the rider and fight alone.

**Map:** A shallow valley between two ridges; Hougoumont and La Haye Sainte as walled farms; Plancenoit behind your right; the Prussian road from the right.

| Side | Order in the script | Troops |
|---|---|---|
| You (61) | — | 1 commander, 26 musketeers, 6 soldier troops, 14 dragoons, 10 cannons, 4 riders |
| Ally: Grouchy (only if fetched) (12) | assault: falls on the Prussians | 10 musketeers, 2 dragoons |
| Wellington's line (40) | guard: hold the ridge; one group `Assault` when your units reach it | 28 musketeers, 6 dragoons, 6 cannons |
| Hougoumont (10) | guard: hold the farm | 10 musketeers |
| Prussians (32) | assault: Spawn in two waves at rounds 14 and 20, then `Advance(Plancenoit)` | 22 musketeers, 6 dragoons, 4 cannons |

**Round limit:** 40 · **Food:** 9000

**Bonus stars**

| English | German |
|---|---|
| Grouchy arrives | Grouchy trifft ein |
| Win by round 30 | Siege bis Runde 30 |

**Hint**: EN: Grapeshot the farms; keep the Guard for the last push. / DE: Beschieß die Höfe; heb dir die Garde für den letzten Stoß auf.

**New building blocks:** army break (`Rout`), conditional `Hold`, `Advance`, `Protect`, GroupIn

## The finale in three acts

| Act | Your sections | Enemy plan | Ally | Decision |
|---|---|---|---|---|
| 1 Deploy | Left wing at Hougoumont, centre facing the ridge, guns in front, right wing and reserve towards Plancenoit. | Wellington waits behind the ridge (conditional `Hold`). | Grouchy is away. | Where the guns stand. |
| 2 Battle | Take the farm in the centre, hold Plancenoit with the reserve. | Prussian columns march on Plancenoit in two waves; Wellington counter-attacks once. | Grouchy, if fetched, appears on the Prussian flank. | Send the rider or keep every sword. |
| 3 Decision | The Guard (your reserve group) storms the ridge. | Line and guns. | Holds the Prussians. | When to send the Guard. |

## Variety and difficulty curve

| # | Kind of task | Your army | Enemy | New for the player | Difficulty |
|---|---|---|---|---|---|
| 1 | take a height with guns | 12 | 12 | artillery wins | easy |
| 2 | storm a crossing | 15 | 15 | a narrow passage under fire | easy to medium |
| 3 | defensive squares | 20 | 28 | formation: hold together | medium |
| 4 | lost battle turned | 18 | 32 | hold until reinforcements, then counter | hard |
| 5 | trap: lure the enemy off the heights | 37 + 8 allied | 66 | strategic bait; the chapter's summit | hard |
| 6 | beat a split army one half at a time | 35 + 12 allied | 53 | interior lines | medium |
| 7 | frontal assault on redoubts | 45 | 48 | attrition: what a victory costs | hard |
| 8 | escort across a river under attack | 21 | 36 | protect the carts with a shrinking army | hard |
| 9 | breakout from a ring, one bridge | 41 + 8 allied | 77 | an ally changes sides | very hard |
| 10 | great battle in three acts | 61 + 12 allied | 82 | everything; fetch Grouchy | very hard |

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

- Whether it is right to let the player win Waterloo: the epilogue names the real outcome. The historian may prefer a goal that ends honourably instead.
- Strengths at Waterloo vary (French about 73,000, Wellington about 68,000, Prussians up to 50,000 by evening); game numbers are scaled.
- Mission 9 lets the player destroy former allies as a star; check the tone.

## Sources

- [Battle of Waterloo (National Army Museum)](https://www.nam.ac.uk/explore/waterloo)
- [Waterloo order of battle (Wikipedia)](https://en.wikipedia.org/wiki/Order_of_Battle_at_Waterloo)
- [Battle of Austerlitz (Wikipedia)](https://en.wikipedia.org/wiki/Battle_of_Austerlitz)
- [Battle of Marengo (Wikipedia)](https://en.wikipedia.org/wiki/Battle_of_Marengo)
- [Battle of Leipzig (Wikipedia)](https://en.wikipedia.org/wiki/Battle_of_Leipzig)
- [Battle of the Berezina (Wikipedia)](https://en.wikipedia.org/wiki/Battle_of_Berezina)
