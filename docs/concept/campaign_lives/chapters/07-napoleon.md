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
| 1815 Waterloo: Grouchy is away, the Prussians arrive, the Guard is repulsed. Napoleon loses. | Finale: history stays. The battle is lost; the player wins by saving the Emperor and the army, and the game says so before it starts. |
| Ney tried to rally; Rüchel's corps came late at Jena; the Austerlitz heights were given up the day before. | No text says Ney fled; at Austerlitz the game moves the withdrawal into the battle. |
| Other mid-battle turns are mostly invented (the Saxons changing sides, Platov and Uvarov at Borodino are recorded). | Game additions; no player text tells them as what happened. |

## Chapter card, epilogue and names

| Key | English | German |
|---|---|---|
| chapter title | Napoleon | Napoleon |
| chapter card | Toulon, 1793. A thin young gunner looks at the harbour: whoever holds that hill holds the city. | Toulon 1793. Ein junger Artillerist blickt auf den Hafen: Wer den Hügel hat, hat die Stadt. |
| epilogue | He gives up the throne again and dies in 1821 on Saint Helena. His wars cost countless lives. | Er dankt erneut ab und stirbt 1821 auf St. Helena. Seine Kriege kosteten ungezählte Leben. |

Faction names are translated under `faction:<mission id>.<side>`. Mission ids: `napoleon_01` to `napoleon_10`, texts under `campaign:<id>`.

## Era, research and rules for all ten missions

Era III, as Frederick (musketeers, dragoons, cannons). Everything after is closed; training and research stay open. The Imperial Guard is a named group (no new unit); grenadiers are soldier troops, which can take buildings. Missions 4, 9 and 10 give you a city; the others have none, so the food stock must last.

## The ten missions

Sizes are fighting units on the field (allies included in their side). Food is the player's start stock: upkeep of the whole army (late arrivals included, from round 1) times the round limit plus a fifth, rounded up, also in city missions. City missions have a library, a barracks and farms; every other mission places a library at the start camp, so the research holds.

### 1. Toulon / Toulon

**Station:** December 1793.

**Briefing**

- EN: The British hold the harbour of Toulon. Take the fort on the hill and drag your guns up: from there they command the harbour.
- DE: Die Briten halten den Hafen von Toulon. Nimm das Fort auf dem Hügel und schaff deine Geschütze hinauf: Von dort beherrschen sie den Hafen.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| fort | Take the fort on the hill | Nimm das Fort auf dem Hügel ein |
| guns | Place 2 cannons on the hill | Stell 2 Geschütze auf den Hügel |
| landing | Throw the landing back into the sea | Wirf die Gelandeten ins Meer zurück |

**Defeat:** Fewer than 2 cannons of yours are left. Also lost when round 30 ends without a win.

**Twist and decision:** The fort's guns shoot back; the infantry goes first or the cannons duel from range.

**Mid-battle turn:** When the fort falls, a British landing comes ashore behind your battery: your guns must turn round while the infantry is still up the hill.

**Map:** A bay with a harbour below, the fort on a grass rise ringed by mountains, one path up and one along the shore.

| Side | Order in the script | Troops |
|---|---|---|
| You (12) | — | 1 commander, 5 musketeers, 3 soldier troops, 3 cannons |
| Fort (7) | guard: hold the fort | 5 musketeers, 2 cannons |
| British landing (8) | guard: Spawn on the shore when the fort has fallen, then `Assault` | 6 musketeers, 2 dragoons |

**Round limit:** 30 · **Food:** 1300

**Bonus stars**

| English | German |
|---|---|
| Keep all 3 cannons | Behalte alle 3 Geschütze |
| Win by round 25 | Siege bis Runde 25 |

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

**Defeat:** Fewer than 6 units of yours are left. Also lost when round 35 ends without a win.

**Twist and decision:** Dragoons can use a ford far away; the infantry crosses the bridge.

**Mid-battle turn:** As soon as your first unit is over, the Austrian horse reappears on your own bank: the crossing is now fought in both directions.

**Countdown:** Until round 8 the Austrians can be caught at the river; then their guns are reinforced by a second battery (Spawn).

**Map:** A broad river with one crossing (a strip of land) in the middle and one far ford; a village on your bank.

| Side | Order in the script | Troops |
|---|---|---|
| You (15) | — | 1 commander, 6 musketeers, 3 soldier troops, 3 dragoons, 2 cannons |
| Austrian rearguard (11) | guard: hold the far bank | 8 musketeers, 3 cannons |
| Austrian horse (4) | assault: charge whoever crosses | 4 dragoons |
| Returning horse (6) | guard: Spawn on your bank when a unit of yours is across, then `Assault` | 6 dragoons |
| Second battery (2) | guard: Spawn on the far bank at round 8, `Hold` | 2 cannons |

**Round limit:** 35 · **Food:** 1900

**Bonus stars**

| English | German |
|---|---|
| Lose at most 9 units | Verliere höchstens 9 Einheiten |
| Win by round 16 | Siege bis Runde 16 |

**Hint**: EN: Guns first, then the bridge. / DE: Erst die Geschütze, dann die Brücke.

**New building blocks:** none

### 3. The Pyramids / Die Pyramiden

**Station:** July 1798, Egypt.

**Briefing**

- EN: "Forty centuries look down on you." The Mamluk horse is magnificent. Form squares and let them break against them.
- DE: „Vierzig Jahrhunderte blicken auf euch herab.“ Die Mamlukenreiter sind prächtig. Bilde Karrees und lass sie daran zerschellen.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| charges | Break all three Mamluk charges | Zerschlage alle drei Mamlukenangriffe |
| camp | Catch the Mamluk baggage train before the Nile | Fang den Mamlukentross vor dem Nil ab |

**Defeat:** The camp reaches the Nile, or fewer than 12 units of yours are left. Also lost when round 35 ends without a win.

**Twist and decision:** The squares (two marked areas) protect each other: one that stands alone is surrounded.

**Mid-battle turn:** The charges come from three sides one after another; when the third breaks, their camp flees towards the Nile with its guns: catch it before it gets there. Squares that drifted apart are cut off.

**Countdown:** The third charge comes when the second is broken, or at round 14 at the latest: a slow player meets two at once.

**Map:** Open desert, the Nile along the left edge, two marked squares, a camp by the river.

| Side | Order in the script | Troops |
|---|---|---|
| You (26) | — | 1 commander, 18 musketeers, 4 cannons, 3 dragoons |
| First and second charge (22) | assault: Spawn from two sides, one after the other | 12 knights, 10 riders |
| Third charge (14) | assault: Spawn from the rear when the second is broken or at round 14 | 8 knights, 6 riders |
| Mamluk camp (12) | guard: hold; `Flee(Nile)` when the third charge is beaten | 10 soldier troops, 2 cannons |

**Round limit:** 35 · **Food:** 3500

**Bonus stars**

| English | German |
|---|---|
| Lose at most 17 units | Verliere höchstens 17 Einheiten |
| Win by round 32 | Siege bis Runde 32 |

**Hint**: EN: Stay in the square; a unit alone is lost. / DE: Bleib im Karree; wer allein steht, ist verloren.

**New building blocks:** none (`Lasting`)

### 4. Marengo / Marengo

**Station:** June 1800, Italy.

**Briefing**

- EN: The battle is going badly and Desaix is far. Give ground slowly. When his drums are heard, attack.
- DE: Die Schlacht läuft schlecht, und Desaix ist weit. Weich langsam zurück. Wenn seine Trommeln zu hören sind, greif an.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| back | Bring your line back to the second village | Führ deine Linie zum zweiten Dorf zurück |
| turn | Break the Austrian army | Zerschlage das österreichische Heer |

**Defeat:** The city is lost, or your commander falls. Also lost when round 40 ends without a win.

**Twist and decision:** Fall back to call Desaix early; called before round 6 he brings the Austrian flank column onto you too.

**Mid-battle turn:** Desaix comes when your line reaches the second village, or at round 12. He leads one charge and falls (his group is removed by script, `Rout`); Kellermann's dragoons stay yours and finish it.

**Map:** Farm villages along a long road from left to right, vineyards (forest) on the flanks.

| Side | Order in the script | Troops |
|---|---|---|
| You (27) | — | 1 commander, 18 musketeers, 4 dragoons, 4 cannons |
| Ally: Desaix (13) | guard: arrives with the turn, `Advance(road)`, then `Rout` by a trigger: he falls | 1 commander, 12 musketeers |
| Austrians (41) | assault: advance along the road | 28 musketeers, 8 dragoons, 5 cannons |
| Flank column (16) | guard: Spawn on the vineyard flank only if Desaix is called before round 6 | 10 musketeers, 6 dragoons |

**Round limit:** 40 · **Food:** 5200 · **Start:** a city on the village road with barracks, library and farms; Kellermann (8 dragoons, yours) arrives with Desaix when your line reaches the second village, or at round 12

**Bonus stars**

| English | German |
|---|---|
| Still have 7 units when you win | Habe beim Sieg noch 7 Einheiten |
| Win by round 22 | Siege bis Runde 22 |

**Hint**: EN: Fall back from village to village. / DE: Zieh dich von Dorf zu Dorf zurück.

**New building blocks:** `Advance`

### 5. Austerlitz / Austerlitz

**Station:** 2 December 1805.

**Briefing**

- EN: Give up the heights and let them think your right wing is weak. When they come down, take the heights behind them.
- DE: Räume die Höhe und lass sie deinen rechten Flügel für schwach halten. Kommen sie herab, nimm die Höhe hinter ihnen.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| leave | Give up the Pratzen heights: fall back over the stream | Räume die Pratzenhöhe: zurück hinter den Bach |
| heights | Take the heights back | Nimm die Höhe zurück |
| army | Break their army | Zerschlage ihr Heer |

**Defeat:** Your right wing is wiped out before you have taken the heights back, or your commander falls. Also lost when round 50 ends without a win.

**Twist and decision:** The weak wing is yours to defend: too strong and it draws nobody, too weak and it breaks.

**Mid-battle turn:** You begin on the Pratzen heights and have to give them up. When the enemy has come down to chase your weak wing, you go back up into their middle, and the Russian Guard strikes you from behind.

**Countdown:** If you have not left the heights by round 8, they attack you there.

**Map:** The Pratzen plateau in the middle, where your army starts; the stream behind it; frozen ponds on the right (water).

| Side | Order in the script | Troops |
|---|---|---|
| You (37) | — | 1 commander, 24 musketeers, 8 dragoons, 4 cannons |
| Ally: Davout (16) | guard: Spawn on the right wing when that wing is half gone, `Hold` there | 12 musketeers, 4 dragoons |
| Attack columns (35) | guard: `Assault` once your centre has left the heights and fewer than 16 of your units stand on the right wing (one-time trigger), or at round 8 if you never leave | 26 musketeers, 6 dragoons, 3 cannons |
| Enemy centre (17) | guard: `Advance(heights)` on the same trigger | 14 musketeers, 3 cannons |
| Russian Guard (14) | guard: Spawn behind your line when you have taken the heights back (stage `army`), then `Assault` | 8 dragoons, 6 musketeers |

**Round limit:** 50 · **Food:** 6900

**Bonus stars**

| English | German |
|---|---|
| Win by round 33 | Siege bis Runde 33 |
| Keep at least 9 units | Behalte mindestens 9 Einheiten |

**Hint**: EN: Give ground on the right, then strike the middle. / DE: Weich rechts zurück, dann schlag in der Mitte zu.

**New building blocks:** conditional `Hold`, `Advance`, army break (`Rout`)

### 6. Jena / Jena

**Station:** October 1806.

**Briefing**

- EN: The Prussians march in two halves. Beat the first before the second hears the guns. Far away, Davout fights another Prussian army alone.
- DE: Die Preußen marschieren in zwei Teilen. Schlage den ersten, bevor der zweite die Kanonen hört. Weit entfernt kämpft Davout allein gegen ein zweites preußisches Heer.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| first | Beat the first Prussian corps | Schlage das erste preußische Korps |
| second | Beat the second before it joins | Schlage das zweite, bevor es sich vereint |

**Defeat:** Both corps join on the marked road, or your commander falls. Also lost when round 45 ends without a win.

**Twist and decision:** The foggy plateau has one road down; a force blocking it delays the second corps.

**Mid-battle turn:** The beaten first corps does not end it: Rüchel's corps arrives late as a third force on your flank.

**Countdown:** The second corps marches from the start: the road it needs is visible, and it arrives about round 12 if nobody blocks it.

**Map:** A plateau with a single steep path, a river valley, two towns.

| Side | Order in the script | Troops |
|---|---|---|
| You (43) | — | 1 commander, 28 musketeers, 10 dragoons, 4 cannons |
| First corps (24) | assault: attack | 16 musketeers, 5 dragoons, 3 cannons |
| Second corps (29) | guard: `Advance(join road)` | 20 musketeers, 6 dragoons, 3 cannons |
| Rüchel's corps (16) | guard: Spawn on your flank when the first corps is broken, then `Assault` | 10 musketeers, 6 dragoons |

**Round limit:** 45 · **Food:** 7200

**Bonus stars**

| English | German |
|---|---|
| Win by round 30 | Siege bis Runde 30 |
| Lose at most 24 units | Verliere höchstens 24 Einheiten |

**Hint**: EN: Fast troops to block, slow ones to kill. / DE: Schnelle Truppen blockieren, langsame schlagen zu.

**New building blocks:** `Advance`, GroupIn

### 7. Borodino / Borodino

**Station:** September 1812.

**Briefing**

- EN: The road to Moscow. You will not go round their redoubts. Take the small ones, then the Great Redoubt.
- DE: Die Straße nach Moskau. Du willst ihre Schanzen nicht umgehen. Nimm die kleinen Schanzen, dann die Große Schanze.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| fleches | Take the small redoubts | Nimm die kleinen Schanzen |
| redoubt | Take the Great Redoubt and keep your camp | Nimm die Große Schanze und halte dein Lager |

**Defeat:** Your camp is lost, or fewer than 12 units of yours are left. Also lost when round 55 ends without a win.

**Twist and decision:** Your eight grenadiers are the Guard, the only soldier troops in the army: send them for the last redoubt or save them.

**Mid-battle turn:** When the small redoubts fall, Cossacks and Russian horse ride round the flank at your camp: a second front, while the Great Redoubt still has to be stormed. A redoubt you leave empty is retaken by fresh Russian infantry (Spawn).

**Countdown:** The horsemen reach your camp three rounds after they appear.

**Map:** Three walled redoubts on low ridges; a river on one side, a forest on the other with a flanking path.

| Side | Order in the script | Troops |
|---|---|---|
| You (51) | — | 1 commander, 27 musketeers, 8 soldier troops, 9 dragoons, 6 cannons |
| Russian redoubts (24) | garrison: hold their redoubt, go up to who comes to it or shoots at it, never outside it (a cannon 4 tiles north stays unanswered) | 18 musketeers, 6 cannons |
| Russian reserve (24) | guard: one group `Assault` when a redoubt has fallen | 16 musketeers, 8 dragoons |
| Platov and Uvarov (18) | guard: Spawn on the flank when the small redoubts have fallen, `Advance(your camp)` | 12 riders, 6 dragoons |
| Fresh infantry (8) | guard: Spawn into a small redoubt that has been taken and left empty (one-time trigger), `Hold` | 8 musketeers |

**Round limit:** 55 · **Food:** 10800

**Bonus stars**

| English | German |
|---|---|
| Keep all your grenadiers (the Guard) | Behalte alle Grenadiere (die Garde) |
| Keep at least 18 units | Behalte mindestens 18 Einheiten |

**Hint**: EN: Cannons on the redoubts, then the columns. / DE: Geschütze auf die Schanzen, dann die Kolonnen.

**New building blocks:** `GroupLeft` for the Guard star

### 8. The Berezina / Die Beresina

**Station:** November 1812: the retreat from Moscow, at the Berezina.

**Briefing**

- EN: The army that marched in does not march out. Eblé's men have built two bridges in the icy water. Get the carts and the wounded over; those left behind are lost. Eblé will then set the bridges on fire.
- DE: Das Heer, das einmarschiert ist, kommt nicht zurück. Eblés Männer haben zwei Brücken ins eisige Wasser gebaut. Bring Wagen und Verwundete hinüber; wer zurückbleibt, ist verloren. Danach zündet Eblé die Brücken an.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| carts | Bring 5 carts across the river | Bring 5 Wagen über den Fluss |

**Defeat:** Fewer than 5 carts are left. Also lost when round 40 ends without a win.

**Twist and decision:** Two crossings: one is closer to the Russians. Splitting the guard or giving up one crossing is the decision.

**Mid-battle turn:** The first cart across wakes Chichagov on the far bank; when 3 carts are over, Cossacks fall on the ones still waiting. Which side gets your dragoons is decided twice. The Cossacks appear far enough behind that the waiting carts have two rounds to be covered.

**Countdown:** At round 30 more Russian guns appear (Spawn). The briefing says that Eblé will set the bridges alight, so hurry; only the round limit ends the mission, as a defeat if the carts are not across.

**Map:** A winding river with two crossings (strips of land, Eblé's bridges); forest beyond; the carts on the near bank. Chichagov's guns stand on the far bank and fire on the crossings.

| Side | Order in the script | Troops |
|---|---|---|
| You (31) | — | 1 commander, 20 musketeers, 6 dragoons, 4 cannons, 8 carts |
| Wittgenstein (22) | assault: press from behind | 12 musketeers, 8 riders, 2 cannons |
| Chichagov (14) | guard: `Hold`, then `Assault` when the first cart is across | 10 musketeers, 4 dragoons |
| Cossacks (10) | guard: Spawn behind the waiting carts when 3 carts are across, then `Assault` | 10 riders |
| Guns on the far bank (3) | guard: hold the far bank | 3 cannons |
| More guns (2) | guard: Spawn on the far bank at round 30 | 2 cannons |

**Round limit:** 40 · **Food:** 5000

**Bonus stars**

| English | German |
|---|---|
| Lose no cart | Verliere keinen Wagen |
| Keep 10 fighting units | Behalte 10 kämpfende Einheiten |

**Hint**: EN: Clear the far bank first, then send the carts. / DE: Räum erst das andere Ufer, dann die Wagen.

**New building blocks:** GroupIn

### 9. Leipzig / Leipzig

**Station:** October 1813.

**Briefing**

- EN: The allied armies close round Leipzig and your Saxons are wavering. Hold the city, then get what you can over the one bridge.
- DE: Die verbündeten Heere schließen sich um Leipzig, und deine Sachsen wanken. Halte die Stadt, dann bring über die einzige Brücke, was du kannst.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| storm | Throw back the first storm at all three gates | Wirf den ersten Sturm an allen drei Toren zurück |
| out | Bring 10 units over the bridge | Bring 10 Einheiten über die Brücke |

**Defeat:** Leipzig is lost before all three storms are thrown back, or fewer than 10 units of yours are left. Also lost when round 45 ends without a win.

**Twist and decision:** The Saxons change sides in round 6 (`ChangeSide`). Raiders appear at the bridge in round 24: keep a force there or fight your way out.

**Mid-battle turn:** In the middle of the first storm the Saxons turn their guns round inside your line; later raiders appear at the bridge behind you. Three gates, a traitor and the way out, all at once.

**Countdown:** The bridge raiders appear at round 24 as the sign that the way out is closing; leaving late means fighting through them.

**Map:** A walled town in a river bend with three gates (a tower at each), one towards each army; one crossing (a strip of land) out.

| Side | Order in the script | Troops |
|---|---|---|
| You (41) | — | 1 commander, 28 musketeers, 8 dragoons, 4 cannons |
| Ally: Saxons (until round 6) (13) | guard: `ChangeSide(saxons, to: russians)` at round 6 | 10 musketeers, 3 cannons |
| Austrians (26) | assault: from one side | 20 musketeers, 6 dragoons |
| Prussians (21) | assault: from the second | 18 musketeers, 3 cannons |
| Russians (22) | assault: from the third | 16 musketeers, 6 dragoons |
| Bridge raiders (8) | guard: Spawn at the bridge at round 24, then `Assault` | 8 riders |

**Round limit:** 45 · **Food:** 6900 · **Start:** Leipzig is your city with barracks, library and farms

**Bonus stars**

| English | German |
|---|---|
| Still have 20 units when you win | Habe beim Sieg noch 20 Einheiten |
| Win by round 29 | Siege bis Runde 29 |

**Hint**: EN: Hold the gates; send the reserve to the bridge in time. / DE: Halte die Tore; schick die Reserve rechtzeitig zur Brücke.

**New building blocks:** `ChangeSide`, GroupIn

### 10. Waterloo / Waterloo

**Station:** 18 June 1815, after abdication, exile on Elba and the return.

**Briefing**

- EN: This battle was lost, and you will not win it: save yourself and your army. You gave up the throne and came back from Elba. Wellington waits on the ridge, the Prussians are coming.
- DE: Diese Schlacht ging verloren, und du wirst sie nicht gewinnen: Rette dich und dein Heer. Du hast abgedankt und bist von Elba zurückgekehrt. Wellington wartet auf dem Höhenzug, und die Preußen kommen.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| farms | Act 1: Put 8 units around Hougoumont | Akt 1: Stelle 8 Einheiten um Hougoumont |
| centre | Act 2: Take La Haye Sainte, clear Plancenoit | Akt 2: Nimm La Haye Sainte, räum Plancenoit frei |
| home | Act 3: Get the Emperor and 16 units to the inn | Akt 3: Bring den Kaiser und 16 Einheiten zum Gasthof |

**Defeat:** Your commander falls, Plancenoit is lost before the Guard has attacked, or fewer than 17 units of yours are left (the Emperor included). Also lost when round 50 ends without a win.

**Twist and decision:** In act 3 the Imperial Guard storms the ridge and is thrown back by script, as it was. Send a rider to Grouchy at the mill (a building) at the right edge of the field and the second Prussian wave comes smaller. It buys time, nothing more.

**Mid-battle turn:** Three turns: the Prussians appear in your flank; the Guard is thrown back; and then your line breaks, part of the army flees and the allies pour through the hole. The Old Guard forms squares on the road and covers the Emperor.

**Countdown:** The second Prussian wave arrives at round 20; the Guard goes up when Plancenoit is cleared.

**Map:** A shallow valley between two ridges; Hougoumont and La Haye Sainte as walled farms; Plancenoit behind your right; an inn (a building) at the rear marks the way to France; a mill at the right edge; the Prussians come from beyond it.

| Side | Order in the script | Troops |
|---|---|---|
| You (51) | — | 1 commander, 28 musketeers, 10 dragoons, 8 cannons, 4 riders |
| Ally: Centre corps (12) | guard: `Advance(La Haye Sainte)` in stage 2 | 8 musketeers, 4 dragoons |
| Ally: Imperial Guard (8) | guard: `Advance(ridge)` in stage 3, then `Rout` by a trigger | 8 musketeers |
| Ally: Old Guard (4) | guard: `Hold` on the road; not part of the `Rout` | 4 musketeers |
| Wellington's line (40) | guard: hold the ridge; `Assault` in stage 3 | 28 musketeers, 6 dragoons, 6 cannons |
| Hougoumont (10) | guard: hold the farm | 10 musketeers |
| Prussians (32) | assault: Spawn in two waves at rounds 14 and 20 (the second smaller if the rider reached the mill), then `Advance(Plancenoit)` | 22 musketeers, 6 dragoons, 4 cannons |

**Round limit:** 50 · **Food:** 9600 · **Start:** Plancenoit is your city with barracks, library and farms

**Bonus stars**

| English | German |
|---|---|
| Still have 26 units at the end | Habe am Ende noch 26 Einheiten |
| Keep Plancenoit until the Emperor is out | Halte Plancenoit, bis der Kaiser in Sicherheit ist |

**Hint**: EN: Leave a rearguard at Plancenoit; the rest goes for the road. / DE: Lass eine Nachhut in Plancenoit; der Rest zieht zur Straße.

**New building blocks:** `Advance`, conditional orders, `Rout` on an allied side, `GroupIn`, `GroupLeft`; the end screen of this mission says "Army saved" / "Armee gerettet" instead of victory (a screen text, to be agreed with the UX expert)

## The finale in three acts

| Act | Your sections | Enemy plan | Ally | Decision |
|---|---|---|---|---|
| 1 Attack | Left at Hougoumont, guns in front, centre, reserve towards Plancenoit. The farm need not fall. | Wellington `Hold`s behind the ridge. | The centre corps waits. | Where the guns stand. |
| 2 Battle | Take La Haye Sainte; throw the Prussians out of the houses before Plancenoit with the reserve. | Prussians march on Plancenoit in two waves. | The centre corps (under Ney) storms La Haye Sainte. | Send the rider to Grouchy or keep every sword. |
| 3 Rescue | The Guard is thrown back (script); cover the road, bring the Emperor out. | Wellington and the Prussians `Assault`. | Your centre breaks and flees (`Rout`). | Who stays behind so the others get out. |

The success message is "Army saved" / "Armee gerettet", never a victory at Waterloo. Epilogue: abdication, Saint Helena, the dead.

## Variety and difficulty curve

| # | Kind of task | Your army | Enemy | New for the player | Difficulty |
|---|---|---|---|---|---|
| 1 | take a height with guns | 12 | 16 | artillery wins | easy |
| 2 | storm a crossing | 15 | 23 | a narrow passage under fire | easy to medium |
| 3 | defensive squares | 26 | 48 | formation: hold together | medium |
| 4 | lost battle turned | 27 + 13 allied | 57 | fall back to bring help, then counter | hard |
| 5 | trap: lure the enemy off the heights | 37 + 16 allied | 66 | strategic bait; the chapter's summit | hard |
| 6 | beat a split army one half at a time | 43 | 69 | interior lines | medium |
| 7 | frontal assault on redoubts | 45 | 74 | attrition: what a victory costs | hard |
| 8 | escort across a river under attack | 31 | 51 | protect the carts with a shrinking army | hard |
| 9 | holding battle against the allied armies, then one bridge | 41 + 13 allied | 77 | an ally changes sides | very hard |
| 10 | great battle in three acts: attack, then get out | 51 + 24 allied | 82 | everything; knowing when it is lost | very hard |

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

- Waterloo stays a defeat; the winnable goal is the rescue (coordinator's decision, the owner may change it).
- Strengths at Waterloo: about 72,000 French, 68,000 under Wellington, up to 50,000 Prussians; game numbers are scaled.
- As built (PR 779): army sizes, positions, round limits and star thresholds differ.

## Sources

- [Battle of Waterloo (National Army Museum)](https://www.nam.ac.uk/explore/waterloo)
- [Waterloo order of battle (Wikipedia)](https://en.wikipedia.org/wiki/Order_of_Battle_at_Waterloo)
- [Battle of Austerlitz (Wikipedia)](https://en.wikipedia.org/wiki/Battle_of_Austerlitz)
- [Battle of Marengo (Wikipedia)](https://en.wikipedia.org/wiki/Battle_of_Marengo)
- [Battle of Leipzig (Wikipedia)](https://en.wikipedia.org/wiki/Battle_of_Leipzig)
- [Battle of the Berezina (Wikipedia)](https://en.wikipedia.org/wiki/Battle_of_Berezina)
