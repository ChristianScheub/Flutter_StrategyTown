# Chapter 5: Genghis Khan

> Concept draft, not implemented. Numbers are proposals; figures from history are approximate and are checked by the history session.

## Life and narrative arc

An outcast boy of the steppe becomes the lord of everything between the Chinese walls and the Indus. The chapter follows one thread: Temüjin learns that loyalty is won, not inherited (missions 1-6), and then turns the united riders outwards against walls and empires (7-10). Tone: sober and direct, no glorification; the briefings say what the conquests cost the people in their way. Recurring figures: Börte (his wife), Jamukha (sworn brother, then rival), Subutai and Jebe (generals from mission 5 on), Jalal al-Din (the opponent of the finale).

## History and what the game simplifies

| Recorded history | What the game does |
|---|---|
| Born about 1162; childhood in poverty after his father was poisoned. | The chapter starts with the young Temüjin already leading a few riders (about 1180); the childhood is told in the card. |
| Börte is carried off by the Merkits; Temüjin frees her with help from Toghrul and Jamukha. | Mission 1: one camp, one cart to bring home, two small allied bands. |
| About 1187 he is beaten by Jamukha (Dalan Balzhut). | Mission 2 is a fighting retreat that is won by saving the army. |
| 1202 he destroys the Tatars and forbids plundering before the enemy is beaten. | The order becomes a bonus star in mission 3. |
| 1203 surprise attack on Toghrul (Ong Khan); 1204 victory over the Naimans, many campfires to seem stronger. | Missions 4 and 5; the campfires are told in the briefing. |
| 1206 Kurultai: proclaimed Genghis Khan. 1209 war on Western Xia; the Mongols lack siege craft. | The kurultai is the card between missions 5 and 6; mission 6 is the first siege. |
| 1211 battle at Yehuling (Badger Pass) against a much larger Jin army; 1215 fall of Zhongdu after a long blockade. | Missions 7 and 8: break a weak centre; cut the grain convoys. |
| 1218 the governor of Otrar kills a Mongol caravan; 1220 march through the Kyzylkum, fall of Bukhara and Samarkand; a sally with elephants at Samarkand is drawn out and destroyed. | Mission 9: one march, one city, one sally lured into an ambush. |
| 1221 Jalal al-Din is caught at the Indus and leaps with his horse into the river; reports praise his courage. | Finale. Enemy numbers are raised for the game; the Mongols were probably the larger army. Where reports differ, the game picks the simplest. |
| Cities that resisted were often massacred. | Not played. Briefings and the epilogue name it plainly; no goal asks the player to kill civilians. |

## Chapter card, epilogue and names

| Key | English | German |
|---|---|---|
| chapter title | Genghis Khan | Dschingis Khan |
| chapter card | A boy with no herd and no clan, only a few horses. In the steppe that is nothing. Or a beginning. | Ein Junge ohne Herde und ohne Sippe, nur ein paar Pferde. In der Steppe ist das nichts. Oder ein Anfang. |
| epilogue | Jalal al-Din is across the river and the khan lets him go. Six years later Genghis Khan dies. His riders have joined east and west, and left burnt cities behind. | Dschalal ad-Din ist über dem Fluss, und der Khan lässt ihn ziehen. Sechs Jahre später stirbt Dschingis Khan. Seine Reiter haben Ost und West verbunden – und verbrannte Städte hinterlassen. |

Faction names stay English, as in the existing missions. Mission ids: `genghis_01` to `genghis_10`, texts under `campaign:<id>`.

## Era, research and rules for all ten missions

Era II. Known at start: tools, writing, mathematics, bronze weapons, archery, horseback riding, ironworking; from mission 6 also siege engineering and siege crews (catapults). Everything of a later era is closed; training and research stay open. Mongol horse archers are archers (4 actions, range 3), light horse are riders (4 actions, fast and weak), heavy horse are knights. Every mission but 6 and 8 is without an own city, so the food stock is the clock.

## The ten missions

Sizes are fighting units on the field (allies included in their side). Food is the player's start stock in missions without a city: upkeep of the starting army times the round limit plus a fifth, rounded up; in missions with a city the farms carry it and the figure is the start stock.

### 1. The Stolen Bride / Die geraubte Braut

**Station:** About 1180, the Selenge forests: the Merkits have carried off Börte.

**Briefing**

- EN: The Merkits have taken Börte. Toghrul and Jamukha lend you riders. Break their camp and bring her home.
- DE: Die Merkiten haben Börte verschleppt. Toghrul und Jamukha leihen dir Reiter. Zerschlag ihr Lager und hol sie heim.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| camp | Destroy the Merkit camp | Zerstöre das Lager der Merkiten |
| home | Bring Börte's cart back to your tents | Bring Börtes Wagen zurück zu deinen Zelten |

**Defeat:** Börte's cart is destroyed, or no fighter of yours is left.

**Twist and decision:** The guards fight only near the camp; when it falls, a Merkit war band comes after the cart from the flank. Decide: leave a rearguard at the ford or run with everything.

**Map:** Your tents bottom left, a river with two fords across the middle, the camp in a forest clearing top right; a second, longer way round the forest.

| Side | Order in the script | Troops |
|---|---|---|
| You (9) | — | 1 commander, 5 riders, 3 archers |
| Ally: Toghrul's riders (3) | assault: ride at the camp guards | 3 riders |
| Merkit camp (6) | guard: hold the camp | 4 soldier troops, 2 archers |
| Merkit pursuit (4) | assault: Spawn when the camp falls, then hunts the cart | 4 riders |

**Round limit:** 40 · **Food:** 1200 · **Start:** Börte's cart (your side) appears by Spawn at the camp tent when the camp is destroyed, in whatever round that is

**Bonus stars**

| English | German |
|---|---|
| Lose at most 2 units | Verliere höchstens 2 Einheiten |
| Win by round 18 | Siege bis Runde 18 |

**Hint**: EN: Riders are fast but thin: hit the guards with your archers first. / DE: Reiter sind schnell, aber verwundbar: Triff die Wachen zuerst mit deinen Schützen.

**New building blocks:** `GroupIn` or `Units` (the cart is your only farmer-type unit); Spawn for the cart

### 2. Thirteen Camps / Dreizehn Lager

**Station:** About 1187, Dalan Balzhut: Jamukha, once a sworn brother, comes with more riders.

**Briefing**

- EN: Jamukha was your sworn brother. Now he comes with twice your riders. Get your people through the gorge alive.
- DE: Jamukha war dein Blutsbruder. Jetzt kommt er mit doppelt so vielen Reitern. Bring deine Leute lebend durch die Schlucht.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| retreat | Get 7 of your units beyond the gorge | Bring 7 deiner Einheiten hinter die Schlucht |

**Defeat:** Fewer than 9 units of yours are left.

**Twist and decision:** The gorge is one tile wide. Who holds it lets the rest pass but may not come out.

**Map:** A broad plain on the left, a mountain chain with one gorge and one long mountain path, safe ground beyond on the right.

| Side | Order in the script | Troops |
|---|---|---|
| You (14) | — | 1 commander, 6 riders, 5 archers, 2 soldier troops |
| Jamukha (25) | assault: chase the nearest of your units | 14 riders, 8 archers, 3 knights |

**Round limit:** 30 · **Food:** 1300

**Bonus stars**

| English | German |
|---|---|
| Get 11 units beyond the gorge | Bring 11 Einheiten hinter die Schlucht |
| Keep your commander and both soldier troops | Behalte deinen Anführer und beide Soldatentrupps |

**Hint**: EN: A unit in the gorge holds off many; fire past it with archers. / DE: Eine Einheit in der Schlucht hält viele auf; schieß mit Schützen an ihr vorbei.

**New building blocks:** none

### 3. The Tatar Reckoning / Die Rechnung mit den Tataren

**Station:** 1202, the eastern steppe: the Tatars, who poisoned his father.

**Briefing**

- EN: The Tatars poisoned your father. Beat their army first. No one touches the tents before the last rider is down.
- DE: Die Tataren haben deinen Vater vergiftet. Schlag zuerst ihr Heer. Keiner rührt die Zelte an, bevor der letzte Reiter gefallen ist.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| army | Beat the Tatar army | Besiege das Heer der Tataren |
| tents | Take the Tatar camp | Nimm das Lager der Tataren ein |

**Defeat:** No fighter of yours is left.

**Twist and decision:** The camp's herds give food when a unit reaches them (Give). Taking them early is tempting and costs the second star.

**Map:** Open steppe with two low ridges; the camp at the far right behind a stream; herds (wheat tiles) off to the lower side.

| Side | Order in the script | Troops |
|---|---|---|
| You (16) | — | 1 commander, 7 riders, 6 archers, 2 knights |
| Ally: Toghrul (4) | assault: fight beside you | 4 riders |
| Tatar army (18) | assault: attack | 9 riders, 6 archers, 3 soldier troops |
| Tatar camp (4) | guard: hold the camp | 4 soldier troops |

**Round limit:** 45 · **Food:** 2300

**Bonus stars**

| English | German |
|---|---|
| No unit of yours stands on the herds before the army is beaten | Keine deiner Einheiten betritt die Weiden, bevor das Heer besiegt ist |
| Lose at most 4 units | Verliere höchstens 4 Einheiten |

**Hint**: EN: Let their riders come to your archers. / DE: Lass ihre Reiter zu deinen Schützen kommen.

**New building blocks:** none

### 4. The Night at the Khan's Tent / Die Nacht am Zelt des Khans

**Station:** 1203, Jer Qabchiqai: Toghrul has turned against him and feasts, sure of victory.

**Briefing**

- EN: Toghrul, your old protector, wants you dead. Tonight he feasts. Reach him before the whole valley wakes.
- DE: Toghrul, dein alter Gönner, will deinen Tod. Heute Nacht feiert er. Erreiche ihn, bevor das ganze Tal erwacht.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| khan | Defeat Toghrul and his guard before round 14 ends | Besiege Toghrul und seine Wache bis zum Ende von Runde 14 |

**Defeat:** Round 14 ends and Toghrul lives, or your commander falls.

**Twist and decision:** From round 6 the other camps wake one by one (Spawn). Short way past two camps or long way through the wood past none.

**Map:** A long valley with three camps along the floor; Toghrul's tent at the end; a forest path along the upper edge, longer but hidden.

| Side | Order in the script | Troops |
|---|---|---|
| You (17) | — | 1 commander, 6 riders, 6 archers, 4 knights |
| Kereit guard (11) | guard: ring round the tent | 4 knights, 4 soldier troops, 3 archers |
| Kereit camps (12) | assault: Spawn in three waves at rounds 6, 9 and 12 | 8 riders, 4 soldier troops |

**Round limit:** 14 · **Food:** 800

**Bonus stars**

| English | German |
|---|---|
| Win by round 10 | Siege bis Runde 10 |
| Lose at most 3 units | Verliere höchstens 3 Einheiten |

**Hint**: EN: Do not fight the camps. They only slow you down. / DE: Kämpf nicht gegen die Lager. Sie halten dich nur auf.

**New building blocks:** `Protect` for the guard

### 5. The Thousand Fires / Die tausend Feuer

**Station:** 1204, Chakirmaut: the Naimans, the last great power of the steppe.

**Briefing**

- EN: At night every rider lit five fires, and the Naimans think you are many. Their khan hesitates on the hill. Strike.
- DE: Nachts zündete jeder Reiter fünf Feuer an, und die Naimanen halten euch für viele. Ihr Khan zögert auf dem Hügel. Schlag zu.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| tayang | Defeat Tayang Khan or half of his army | Besiege Tayang Khan oder die Hälfte seines Heeres |

**Defeat:** Your commander falls, or fewer than 8 units of yours are left.

**Twist and decision:** Jamukha's riders stand with the Naimans and leave when they see the first Naiman wing broken. Subutai's and Jebe's detachments are allied and take a flank each.

**Map:** A hill with the Naiman khan on it, forest on one side, a river on the other; your army in the plain below.

| Side | Order in the script | Troops |
|---|---|---|
| You (19) | — | 1 commander, 8 riders, 7 archers, 3 knights |
| Ally: Jebe (6) | assault: take the river flank | 4 riders, 2 archers |
| Ally: Subutai (6) | assault: take the forest flank | 4 riders, 2 archers |
| Naimans (22) | guard: `Advance(plain)` when `RoundReached(3)` | 6 knights, 10 soldier troops, 6 archers |
| Tayang Khan (4) | guard: hold the hilltop | 1 commander, 3 knights |
| Jamukha (8) | guard: `Flee(forest edge)` when the Naimans' front is broken (`GroupBroken`) | 8 riders |

**Round limit:** 45 · **Food:** 2700

**Bonus stars**

| English | German |
|---|---|
| Defeat Tayang Khan himself | Besiege Tayang Khan selbst |
| Lose at most 8 units, allies not counted | Verliere höchstens 8 Einheiten, Verbündete zählen nicht |

**Hint**: EN: When their khan falls the whole army runs. / DE: Fällt ihr Khan, läuft das ganze Heer davon.

**New building blocks:** army break (`Rout`), conditional `Hold`, `Protect`

### 6. Walls of Xia / Die Mauern der Xia

**Station:** 1209, Western Xia: all the steppe is his; the first walled enemy.

**Briefing**

- EN: Arrows do not open gates. Build engines from captured timber and take the fortress that guards the road to Xia.
- DE: Pfeile öffnen keine Tore. Baue Belagerungsgerät und nimm die Festung, die die Straße nach Xia bewacht.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| fort | Take the Xia fortress | Nimm die Festung der Xia ein |

**Defeat:** Your camp city is lost.

**Twist and decision:** A relief army arrives in round 20. Storm early with what you have, or wait and fight it in the open first.

**Map:** Your camp town with forest and iron on the left; the fortress with two walls on a neck of land between a river and mountains on the right.

| Side | Order in the script | Troops |
|---|---|---|
| You (16) | — | 1 commander, 5 riders, 6 archers, 2 knights, 2 catapults |
| Xia garrison (11) | guard: hold the fortress | 6 soldier troops, 5 archers |
| Xia relief (16) | assault: Spawn at round 20 | 4 knights, 8 soldier troops, 4 archers |

**Round limit:** 60 · **Food:** 300 · **Start:** one city of level 3 with barracks and farms, stock for about ten more units

**Bonus stars**

| English | German |
|---|---|
| Take the fortress before the relief army arrives | Nimm die Festung ein, bevor das Entsatzheer kommt |
| Lose no catapult | Verliere kein Katapult |

**Hint**: EN: Catapults break walls from three tiles away; guard them. / DE: Katapulte brechen Mauern aus drei Feldern Entfernung; beschütze sie.

**New building blocks:** none

### 7. Badger Pass / Der Dachspass

**Station:** 1211, Yehuling: the Jin field army waits behind the pass, far larger.

**Briefing**

- EN: The Golden Emperor's army fills the pass. It is long and thin. Break its middle and go for the general.
- DE: Das Heer des Goldenen Kaisers füllt den Pass. Es ist lang und dünn. Durchbrich die Mitte und hol dir den Feldherrn.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| break | Defeat the Jin general or half of his army | Besiege den Feldherrn der Jin oder die Hälfte seines Heeres |

**Defeat:** Your commander falls, or fewer than 10 units of yours are left.

**Twist and decision:** The Jin wings need rounds to turn inward (conditional `Hold`). Who breaks the centre fast fights one third of the army.

**Map:** A wide pass between two mountain walls, the Jin line across it in three blocks, a narrow goat path over one mountain to the general.

| Side | Order in the script | Troops |
|---|---|---|
| You (27) | — | 1 commander, 10 riders, 10 archers, 6 knights |
| Ally: Jebe (7) | assault: take the goat path | 5 riders, 2 knights |
| Jin centre (18) | assault: press forward | 10 soldier troops, 8 pikemans |
| Jin wings (20) | guard: `Hold`, then `Advance(centre)` when `RoundReached(6)` | 12 archers, 8 knights |
| Jin general (4) | guard: behind the centre | 1 commander, 3 knights |

**Round limit:** 45 · **Food:** 3800

**Bonus stars**

| English | German |
|---|---|
| Win by round 20 | Siege bis Runde 20 |
| Lose at most 10 units | Verliere höchstens 10 Einheiten |

**Hint**: EN: Pikemen stop riders; shoot them down first. / DE: Pikeniere halten Reiter auf; schieß sie zuerst nieder.

**New building blocks:** army break (`Rout`), conditional `Hold`

### 8. The Hungry Capital / Die hungernde Hauptstadt

**Station:** 1215, Zhongdu: walls too strong to storm, so the grain must not arrive.

**Briefing**

- EN: Zhongdu cannot be stormed, but it can starve. Let no grain cart reach the gate.
- DE: Zhongdu lässt sich nicht stürmen, aber aushungern. Lass keinen Getreidewagen ans Tor.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| convoys | Destroy all three grain convoys | Vernichte alle drei Getreidezüge |

**Defeat:** A grain cart reaches the city gate.

**Twist and decision:** Three convoys on three roads, announced one after the other; the garrison makes a sally when the second appears.

**Map:** The walled city in the middle, three roads to it from three sides, wide fields between them so that riders can switch.

| Side | Order in the script | Troops |
|---|---|---|
| You (23) | — | 1 commander, 10 riders, 8 archers, 4 knights |
| Grain convoys, three groups of 3 carts, 2 soldier troops, 1 archer (9) | guard: convoy 1 placed, convoys 2 and 3 Spawn at rounds 8 and 16; each with `Advance(gate)`; escorts `Protect(carts)` | 9 carts, 6 soldier troops, 3 archers |
| Zhongdu garrison (16) | guard: hold the walls; one group `Assault` when `RoundReached(12)` | 8 soldier troops, 8 archers |

**Round limit:** 50 · **Food:** 3600

**Bonus stars**

| English | German |
|---|---|
| Lose at most 4 units | Verliere höchstens 4 Einheiten |
| Win by round 35 | Siege bis Runde 35 |

**Hint**: EN: Meet the carts far from the walls. / DE: Fang die Wagen weit vor den Mauern ab.

**New building blocks:** `Advance` for carts, GroupIn

### 9. Out of the Desert / Aus der Wüste

**Station:** 1220, Samarkand: across the Kyzylkum, where no army was expected.

**Briefing**

- EN: The Shah's city has elephants and walls. Show them a few riders, run, and let them follow.
- DE: Die Stadt des Schahs hat Elefanten und Mauern. Zeig ihnen ein paar Reiter, flieh und lass sie folgen.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| sally | Draw the garrison out and destroy its elephants | Locke die Besatzung heraus und vernichte ihre Elefanten |
| city | Take Samarkand | Nimm Samarkand ein |

**Defeat:** No fighter of yours is left, or your commander falls.

**Twist and decision:** The elephants only leave the gate when your riders come close and then turn away. Wait in the reed beds (forest) with the knights.

**Map:** Desert edge on the left with one oasis, forest strips on both sides of the road, the walled city on the right.

| Side | Order in the script | Troops |
|---|---|---|
| You (29) | — | 1 commander, 8 riders, 10 archers, 8 knights, 2 catapults |
| Sally force (17) | guard: `Assault` when your units stand near the gate (`Units` in an area) | 5 war elephants, 8 soldier troops, 4 knights |
| City guard (16) | guard: hold the walls | 8 soldier troops, 8 archers |

**Round limit:** 50 · **Food:** 4600

**Bonus stars**

| English | German |
|---|---|
| Lose no knight | Verliere keinen Ritter |
| Win by round 30 | Siege bis Runde 30 |

**Hint**: EN: Elephants are slow. Keep your distance and shoot. / DE: Elefanten sind langsam. Halte Abstand und schieß.

**New building blocks:** conditional `Hold`, released by `Units` near the gate

### 10. The Indus / Am Indus

**Station:** 1221, the Indus: Jalal al-Din stands with the river at his back.

**Briefing**

- EN: Jalal al-Din has beaten your generals. Now the river is behind him. This ends here.
- DE: Dschalal ad-Din hat deine Feldherren geschlagen. Jetzt hat er den Fluss im Rücken. Hier endet es.

**Goals** (stage by stage)

| Stage | English | German |
|---|---|---|
| lineup | Act 1: Put 6 units each into the left and right areas | Akt 1: Stelle je 6 Einheiten in das linke und das rechte Feld |
| centre | Act 2: Hold your centre 5 rounds in a row | Akt 2: Halte dein Zentrum 5 Runden in Folge |
| decide | Act 3: Break Jalal al-Din's army | Akt 3: Zerschlage das Heer Dschalal ad-Dins |

**Defeat:** Your commander falls, or fewer than 15 units of yours are left.

**Twist and decision:** The path over the mountain: send the detachment early (it is missing at the centre) or late (the breakthrough comes later). Jalal al-Din flees into the river; letting him is one star.

**Map:** The river along the whole right edge; a mountain ridge on the upper side with one hidden path round it; open ground for a crescent; the Khwarazm line bends with both ends on river and mountain.

| Side | Order in the script | Troops |
|---|---|---|
| You (52) | — | 1 commander, 20 riders, 20 archers, 11 knights |
| Ally: Bela Noyan (12) | guard: `Hold` behind the mountain, then `Advance(flank)` when your rider stands at the foot of the path | 8 riders, 4 knights |
| Khwarazm centre (28) | guard: `Hold`, then `Advance(your centre)` in stage 2 (`InStage`) | 12 knights, 16 soldier troops |
| Khwarazm wings (32) | guard: hold the flanks | 20 archers, 12 soldier troops |
| Jalal's guard (13) | guard: `Assault` in stage 3 (`InStage`) | 1 commander, 12 knights |
| Late troops (7) | assault: Spawn in stage 2 | 7 riders |

**Round limit:** 80 · **Food:** 13000

**Bonus stars**

| English | German |
|---|---|
| Jalal al-Din reaches the river alive | Dschalal ad-Din erreicht lebend den Fluss |
| Keep at least 35 units | Behalte mindestens 35 Einheiten |

**Hint**: EN: Do not storm the centre. Let it come to you and close the wings. / DE: Stürm nicht ins Zentrum. Lass es kommen und schließ die Flügel.

**New building blocks:** army break (`Rout`), conditional `Hold`, `Advance`, `Protect`

## The finale in three acts

| Act | Your sections | Enemy plan | Ally | Decision |
|---|---|---|---|---|
| 1 Deploy | Left wing, centre, right wing, reserve: two areas show where the wings belong. | Stands still (conditional `Hold`), shoots what comes into reach. | Waits behind the mountain. | How many riders stay in reserve. |
| 2 Battle | Centre: hold 5 rounds. Wings: pin the archers. Reserve: plug the gap. | The centre charges; late riders arrive. | Starts over the mountain path when your commander's side calls it: a rider in the area at the foot of the path (`Units` trigger). | Send the detachment now or later. |
| 3 Decision | Close the crescent. | The guard charges at your commander. | Falls on the Khwarazm flank. | Kill the guard and the army breaks; Jalal al-Din rides for the river. |

## Variety and difficulty curve

| # | Kind of task | Your army | Enemy | New for the player | Difficulty |
|---|---|---|---|---|---|
| 1 | raid and escort | 9 + 3 allied | 10 | moving as a stack, attacking a camp | easy |
| 2 | fighting retreat | 14 | 25 | knowing when not to fight | easy to medium |
| 3 | battle, then plunder | 16 + 4 allied | 22 | discipline: army first, loot later | medium |
| 4 | surprise strike against the clock | 17 | 23 | round pressure, one high-value target | medium |
| 5 | battle against a commander | 19 + 12 allied | 34 | army break: the commander is the key | medium to hard |
| 6 | first siege | 16 | 27 | catapults, training on the spot | medium |
| 7 | breakthrough against superior numbers | 27 + 7 allied | 42 | concentrate on one point | hard |
| 8 | blockade | 23 | 25 | stop columns, do not storm | medium |
| 9 | feigned retreat and ambush | 29 | 33 | lure the enemy out | hard |
| 10 | great battle in three acts | 52 + 12 allied | 80 | everything | very hard |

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

- Order of battle and numbers at the Indus differ widely between accounts; the mountain detachment (Bela Noyan) rests on the Persian chronicles and needs checking.
- Whether the khan really forbade shooting at the swimming Jalal al-Din is a story told by the chroniclers; the star text avoids claiming it.
- Mission 4: the date and place of the night attack on Toghrul.

## Sources

- [Genghis Khan (Wikipedia)](https://en.wikipedia.org/wiki/Genghis_Khan)
- [Genghis Khan (World History Encyclopedia)](https://www.worldhistory.org/Genghis_Khan/)
- [Battle of the Indus (Wikipedia)](https://en.wikipedia.org/wiki/Battle_of_the_Indus)
- [Battle of the Indus, 24 November 1221 (historyofwar.org)](https://www.historyofwar.org/articles/battles_indus_1221.html)
- [Jalal al-Din Mangburni (Wikipedia)](https://en.wikipedia.org/wiki/Jalal_al-Din_Mangburni)
- Primary tradition: The Secret History of the Mongols; Juvayni, History of the World Conqueror (not consulted directly).
