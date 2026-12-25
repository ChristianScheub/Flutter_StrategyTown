# Chapter 4: Caesar

Design of the fourth campaign chapter: one life, ten missions, a great battle at the end. It replaces the ten missions of
"Caesar in Gaul". Status: proposal. All numbers are proposals and are tuned with the test player.

## 1. Life and story arc

Gaius Julius Caesar (100 to 44 BC). The chapter tells one question in ten steps: **what does a man do who does not accept
being held back?** He is taken by pirates and names his own ransom (1), wins his first war (2), goes where no Roman army
has been (3), learns that he can lose (4), wins against two armies at once (5), crosses the line he may not cross (6),
beats the man he once allied with (7), gets caught in a foreign quarrel (8), fights what is left of the Republic (9, 10).

Tone: told from his side and not glorifying. Briefings are short, in the second person. Enemies have names and reasons.
The epilogue says what the victories cost.

The thread inside the chapter: **Pompey**, first mentioned in mission 2 as the other great man in Rome, named as the
rival in 6, beaten in 7, and his sons are the enemy of 10. In Gaul (2 to 5) the face of the enemy is Vercingetorix
(rumoured in 3, faced in 4 and 5).

## 2. History and simplifications

| Documented | Simplified for the game |
|---|---|
| Captured by Cilician pirates about 75 BC, ransom 50 talents, returned with ships and executed them (Plutarch, Suetonius; the year is debated) | the fleet is collected in two harbour towns; "brought to justice", no execution shown |
| 58 BC, near Bibracte: Caesar on a hill, the Helvetii attack, Boii and Tulingi strike the flank | two waves and a flank attack; the carts are a camp |
| 55 and 54 BC: two crossings to Britain, fleet damaged by storm and tide | one landing, the storm is told in the briefing |
| 52 BC Gergovia: a repulse; the Aedui wavered | the Aedui change sides on a set round |
| 52 BC Alesia: siege with an inner and outer line, relief army | walls stand ready; the player closes two gaps |
| 49 BC: Rubicon, towns of Italy open their gates, Corfinium surrenders, Pompey leaves from Brundisium | towns change sides when the army arrives |
| 48 BC Pharsalus: Caesar outnumbered, a hidden fourth line stops Pompey's cavalry | the fourth line are pikemen (the game's answer to cavalry) |
| 48 to 47 BC Alexandria: besieged in the palace quarter, fight for the Pharos, relief by Mithridates of Pergamum | one city, one island, one relief column |
| 46 BC Thapsus: against Metellus Scipio and Juba's elephants | 8 elephants |
| 45 BC Munda: uphill against Gnaeus Pompeius and Labienus; Bogud's Moorish cavalry raids the camp and the line breaks | the "hill" is a plateau with a narrow way up |

Numbers are game-sized: one unit stands for several hundred men. Legions are `legionary`, auxiliaries `soldierTroop`.

## 3. Chapter card and epilogue

| | en | de |
|---|---|---|
| title | Caesar | Caesar |
| card | A young Roman, taken by pirates, laughs at the ransom they ask. It is too low. | Ein junger Römer, von Piraten entführt, lacht über das Lösegeld. Es ist ihm zu niedrig. |
| epilogue | Rome is his. A year later, on the Ides of March, men he had pardoned stand around him with daggers. | Rom gehört ihm. Ein Jahr später, an den Iden des März, stehen Männer, die er begnadigt hat, mit Dolchen um ihn. |

## 4. The missions

Common to all: era Antiquity; locks as today's `antiquity` (eras after the second are closed, nothing else). Base techs ("Roman"): `bronze_weapons`,
`legions`, `horseback_riding`, `archery`, `tools`, `writing`, `mathematics`. A side with techs has a library. Food: with a
city the usual economy; without a city the start stock covers the army's upkeep up to the round limit (given below).

Mission ids: see section 7.

All timed movements (from round N, only in act 3, arrivals) are orders with `when` or a `Spawn`: a side's role never
starts later, and unarmed units move only by an order. Every defeat line also includes the round limit. The number of
fighters you start with is well above the defeat threshold, so losses alone do not end the mission early.

### 4.1 The Pirates (75 BC)

- **Station**: the student on the way to Rhodes is kidnapped; ransomed, he comes back.
- **Goal**: (1) "Collect ships in the two friendly harbours", (2) "Sink the pirate squadron", (3) "Take the pirates' tower".
- **Defeat**: your town is lost, your commander falls, or fewer than 3 fighters are left; the round limit passes.
- **Twist**: when the squadron is sunk, two raiders come home behind you.
- **Map**: your town on a coast at the left; two friendly harbour towns up and down the same coast, reachable on foot; a
  wide sea with two rock bars; the pirates' island at the right with one flat beach and a tower above it.
- **Troops**: you 1 commander, 4 soldier troops, 2 archers, 2 galleys; each harbour adds 1 galley (spawn when a unit
  arrives). Pirates: 3 galleys, 6 soldier troops, 2 archers, 1 tower; later 2 galleys.
- **Tech**: Roman plus `sawmilling`, `seafaring`. **Limit**: 60. **Food**: town with 2 farms.
- **Stars**: "Lose no galley"; "Win by round 25".
- **Briefing** en: "The pirates asked twenty talents for you. You told them to ask fifty. Now you have paid, you are free,
  and you have not forgotten their faces. Fetch ships from the two harbours and find their island." / de: "Die Piraten
  verlangten zwanzig Talente für dich. Du hast gesagt, sie sollen fünfzig verlangen. Nun ist gezahlt, du bist frei, und du
  hast ihre Gesichter nicht vergessen. Hol Schiffe aus den beiden Häfen und finde ihre Insel."
- **Hint** en: "A galley carries three. Sink their ships before you land." / de: "Eine Galeere trägt drei. Versenke ihre
  Schiffe, bevor du landest."
- **New blocks**: none.

### 4.2 Bibracte (58 BC)

- **Station**: first great field battle in Gaul.
- **Goal**: (1) "Hold the hill until the first attack is broken" (2) "Throw back the flank attack" (3) "Take the cart camp".
- **Defeat**: the hill camp is lost, your commander falls, or fewer than 8 fighters are left; the round limit passes.
- **Twist**: Boii and Tulingi strike the side of the hill while the player follows the beaten Helvetii.
- **Map**: a broad hill with a camp (fortress) on top, a road below from left to right, a wood on one side from which the
  flank attack comes, the Helvetian cart camp (walls, open at one side) at the far end of the road.
- **Troops**: you 12 legionaries, 4 soldier troops, 3 archers, 3 riders, 1 commander (23). Helvetii column 1: 18 soldier
  troops, 4 archers; flank: 10 soldier troops, 3 riders; cart camp: 6 soldier troops, 2 archers (43).
- **Tech**: Roman. **Limit**: 60. **Food**: 4000 (no city).
- **Stars**: "Lose at most 2 legions"; "Win by round 30".
- **Briefing** en: "A whole people is on the road with its carts. In Rome, Pompey hears every word about you. Stand on the
  hill, and do not run after them too early." / de: "Ein ganzes Volk ist mit seinen Karren unterwegs. In Rom hört
  Pompeius jedes Wort über dich. Bleib auf dem Hügel und lauf ihnen nicht zu früh nach."
- **Hint** en: "Watch the wood beside the hill." / de: "Behalte den Wald neben dem Hügel im Auge."
- **New blocks**: attack order for a section at a set round (S4).

### 4.3 The White Cliffs (55/54 BC)

- **Station**: across the Ocean, to an island Rome knows only from tales.
- **Goal**: (1) "Land at least 6 fighters" (2) "Hold the beach for 6 rounds" (3) "Take the Britons' hill fort".
- **Defeat**: your town is lost, no galley is left and no unit is ashore, or your commander falls; the round limit passes.
- **Twist**: chariots (riders) come around the beach and strike the ships' camp.
- **Map**: a strait with your harbour town at the bottom; a chalk coast (mountains) with two gaps; behind one gap a flat
  beach and, further inland, a walled fort on a ridge with a single way up.
- **Troops**: you 8 legionaries, 3 archers, 2 riders, 1 commander, 1 ram, 4 galleys (15 fighters). Britons: beach 6
  soldier troops, 3 archers; chariots 6 riders (from round 8); fort 6 soldier troops, 2 archers (23).
- **Tech**: Roman plus `sawmilling`, `seafaring`, `siege_engineering`. **Limit**: 70. **Food**: town with 3 farms.
- **Stars**: "Lose no galley"; "Win by round 30".
- **Briefing** en: "Nobody in Rome believes the island is real. A storm has already taken some of your ships. Land, hold
  the beach, and show them. A young chief in Gaul, they say, watches you closely." / de: "Niemand in Rom glaubt an die
  Insel. Ein Sturm hat schon Schiffe gekostet. Lande, halte den Strand und zeig es ihnen. In Gallien, heißt es, schaut ein
  junger Häuptling genau zu."
- **Hint** en: "Keep a guard by the ships." / de: "Lass eine Wache bei den Schiffen."
- **New blocks**: "hold for N rounds" exists (`Lasting`).

### 4.4 Gergovia (52 BC)

- **Station**: the first defeat he admits.
- The shipped mission `caesar_19` stays as it is: map, troops, goals ("Take the outwork", "Bring everyone down, at least 6
  fighters"), the Aedui turning against you, stars and limit. Only the briefing gets one added sentence.
- **Defeat**: your camp is lost, or fewer than 6 fighters are left (as the shipped mission); the round limit passes.
- **Briefing**: as today, plus en: "Vercingetorix waits on the heights. There is no shame in going back." / de:
  "Vercingetorix wartet auf den Höhen. Zurückzugehen ist keine Schande."
- **New blocks**: none.

### 4.5 Alesia (52 BC)

- **Station**: the great siege; Vercingetorix surrenders.
- **Goal**: (1) "Close the inner ring" (2) "Beat the relief army" (3) "Take Alesia".
- **Defeat**: the town of your inner ring is lost, or your commander falls; the round limit passes.
- **Twist**: a sally from the town hits the back while the relief attacks.
- **Map and troops**: built by the engine session's Alesia prototype; this chapter takes it over. Target size: you
  24 legionaries, 6 archers, 4 riders, 2 architects, 1 commander; allied German riders 6; relief 40 soldier troops, 8
  archers, 6 riders, 2 rams; town 10 soldier troops, 4 archers.
- **Limit**: 90. **Food**: town with farms, enough for the whole army.
- **Stars**: "Lose no wall"; "Win by round 40".
- **Briefing** en: "Vercingetorix is inside, and all Gaul is coming to free him. Close the ring, then look outward." / de:
  "Vercingetorix sitzt drinnen, und ganz Gallien kommt, um ihn zu befreien. Schließe den Ring, dann schau nach außen."
- **New blocks**: attack order per section, army breaks (S4).

### 4.6 The Rubicon (49 BC)

- **Station**: the line a general with an army may not cross.
- **Goal**: (1) "Take Ariminum" (2) "Take Corfinium" (3) "Reach Brundisium before Pompey sails".
- **Defeat**: your commander falls, or fewer than 6 fighters are left; the round limit passes.
- **Twist and decision**: Ariminum and the small towns open their gates when your troops arrive; Corfinium has a garrison.
  Storm it or cut it off (hold both bridges 4 rounds) and it surrenders. Pompey's ship leaves at round 24: if you are not
  there, the mission is still won by taking Corfinium, but the third goal is a star, not a must.
- **Map**: a long road from a river (the Rubicon, one ford) down the peninsula, five small towns on it, a branch road to
  Corfinium between two bridges, Brundisium with a harbour at the end.
- **Troops**: you 10 legionaries, 4 riders, 1 commander (15; speed matters). Pompeians: Corfinium 8 soldier troops, 3
  archers; 4 patrol groups of 2; Brundisium 4 soldier troops.
- **Tech**: Roman. **Limit**: 50. **Food**: 2600 (no city).
- **Stars**: "Lose no fighter before Corfinium falls"; "Reach Brundisium by round 24".
- **Briefing** en: "The Senate orders you to give up your army. Pompey stands behind it. You stand at a small river. Cross
  it, and there is no way back." / de: "Der Senat befiehlt dir, dein Heer abzugeben. Pompeius steht dahinter. Du stehst an
  einem kleinen Fluss. Gehst du hinüber, gibt es kein Zurück."
- **Hint** en: "Towns without a garrison open their gates." / de: "Städte ohne Besatzung öffnen ihre Tore."
- **New blocks**: an effect that hands a building to the player's side when his unit arrives (`HandOver`); alternatively an
  empty town is captured by walking in, which the game already does. Use the existing capture first.

### 4.7 Pharsalus (48 BC)

The first great battle of the finale pair, see the three acts in section 5 (structure shared with Munda). Caesar is
outnumbered; the answer is the hidden line.

- **Goal**: (1) "Set the fourth line behind your right wing" (area goal) (2) "Stop the enemy cavalry" (3) "Take Pompey's
  camp".
- **Defeat**: your commander falls, or fewer than 15 fighters are left; the round limit passes.
- **Twist**: Pompey's cavalry rides around the open wing; if the fourth line is there, it breaks and the enemy wing is open.
- **Map**: a flat plain, a river as one flank (nobody gets round it), Pompey's walled camp at the far end.
- **Troops**: you 24 legionaries, 6 soldier troops, 8 pikemen (the fourth line), 6 archers, 4 riders, 1 commander (49);
  allies: 6 riders. Enemy: 40 legionaries, 12 soldier troops, 8 archers, 20 riders (80).
- **Tech**: Roman plus `drill`, `pike_formations`. **Limit**: 80. **Food**: 11000 (no city).
- **Stars**: "Lose at most 6 legions"; "Win by round 30".
- **Briefing** en: "Pompey has twice your men and seven times your horse. He expects you to fear the horse. Put your best
  spears where he cannot see them." / de: "Pompeius hat doppelt so viele Männer und siebenmal so viele Reiter. Er rechnet
  damit, dass du die Reiter fürchtest. Stell deine besten Speere dorthin, wo er sie nicht sieht."
- **Hint** en: "Spears beat horse. Do not let the riders reach your back." / de: "Speere schlagen Reiter. Lass die Reiter
  nicht in deinen Rücken."
- **New blocks**: fog of war for the hidden line is not needed (scripted enemy attacks by plan); section orders and army
  break (S4).

### 4.8 Alexandria (48 to 47 BC)

- **Station**: in a foreign city, besieged between a queen and a king.
- **Goal**: (1) "Burn the enemy fleet" (sink the galleys) (2) "Take the lighthouse" (3) "Hold the palace until the relief
  arrives" and beat the attackers.
- **Defeat**: the palace is lost, or your commander falls; the round limit passes.
- **Twist**: the relief of Mithridates comes over the land at round 24 from the far side of the town.
- **Map**: a city grid of walls and lanes with the palace quarter at the water, a harbour, a small island with the
  lighthouse (tower) linked by a causeway, a canal with two bridges.
- **Troops**: you 10 legionaries, 3 archers, 1 commander, 3 galleys (14). Egyptians: 4 galleys, 24 soldier troops, 8
  archers in three waves; relief ally 8 legionaries, 6 riders.
- **Tech**: Roman plus `seafaring`, `masonry`. **Limit**: 70. **Food**: 3400 plus the city farm.
- **Stars**: "Lose no galley"; "No wall of the palace breached".
- **Briefing** en: "You came for Pompey and found him dead. Now a whole city wants you gone. Take the light over the
  harbour and wait for help." / de: "Du kamst wegen Pompeius und fandest ihn tot. Jetzt will eine ganze Stadt dich los
  sein. Nimm das Leuchtfeuer über dem Hafen und warte auf Hilfe."
- **New blocks**: section orders (S4); relief is an existing `Spawn`.

### 4.9 Thapsus (46 BC)

- **Station**: the last army of the Senate, with elephants.
- **Goal**: (1) "Take the causeway to the town" (2) "Beat the elephants" (3) "Take Scipio's camp".
- **Defeat**: your commander falls, or fewer than 10 fighters are left; the round limit passes.
- **Twist and decision**: if the causeway is not yours by round 14, King Juba's riders join the enemy.
- **Map**: a town on a spit between a salt lake and the sea, reached by two narrow strips of land; Scipio's camp on one,
  Juba's approach on the other.
- **Troops**: you 18 legionaries, 8 archers, 4 riders, 1 commander (31). Enemy 24 soldier troops, 6 archers, 8 war
  elephants; late 10 riders.
- **Tech**: Roman plus `composite_bows`. **Limit**: 60. **Food**: 5600 (no city).
- **Stars**: "Lose no commander and at most 4 legions"; "Win before Juba arrives".
- **Briefing** en: "They kept the old Republic alive in Africa, with elephants. Your veterans have never stood before
  elephants. Archers first." / de: "In Afrika haben sie die alte Republik am Leben gehalten, mit Elefanten. Deine Veteranen
  standen noch nie vor Elefanten. Erst die Bogenschützen."
- **Hint** en: "Archers thin out elephants; do not walk legions into them one by one." / de: "Bogenschützen dünnen die
  Elefanten aus. Schick die Legionen nicht einzeln hinein."
- **New blocks**: none beyond reinforcement on a condition (`Trigger` + `Spawn`).

### 4.10 Munda (45 BC): the last battle

See section 5.

- **Goal**: (1) "Cross the stream" (2) "Break the line on the heights" (3) "Destroy the Pompeian camp".
- **Defeat**: your commander falls, or fewer than 15 fighters are left; the round limit passes.
- **Twist**: Bogud's Moorish riders strike the Pompeian camp; the enemy pulls men back and his line opens.
- **Map**: a stream with two fords, a marshy flat, then a plateau edged with mountains with one broad and one narrow way up;
  the camp behind the line, the town at the far corner.
- **Troops**: you 36 legionaries, 8 archers, 8 riders, 1 commander (53); allies Bogud 8 riders (spawn at act 3). Enemy 60
  legionaries, 16 soldier troops, 8 archers, 6 riders (90).
- **Tech**: Roman plus `ironworking`, `drill`. **Limit**: 90. **Food**: 14500 (no city).
- **Stars**: "Lose no commander"; "Win by round 40".
- **Briefing** en: "You have fought for victory often. Here, you will say later, you fought for your life. Their sons hold
  the heights." / de: "Du hast oft um den Sieg gekämpft. Hier, wirst du später sagen, um dein Leben. Ihre Söhne halten die
  Höhen."
- **Hint** en: "Hold your line until Bogud strikes the camp; then push." / de: "Halte deine Linie, bis Bogud das Lager
  trifft; dann stoß vor."
- **New blocks**: all finale blocks (section orders, army break, decision).

## 5. The great battle in three acts (Pharsalus and Munda, Alesia alike)

| Act | Pharsalus | Munda | Alesia |
|---|---|---|---|
| 1 Set up | wings, centre, reserve; place the fourth line (area goal, no timer until round 4) | three columns at the stream; cavalry reserve behind | close the ring at two gaps |
| 2 Battle | the enemy attacks the centre at round 4, the cavalry rides round at round 6; the river wing holds, the open wing needs spears; allied riders cover the flank | the enemy holds the heights and counterattacks at round 8; left column takes the narrow way, centre holds, right wing draws the reserve | relief from outside and sally from inside at the same time |
| 3 Decision | the fourth line breaks the riders; the enemy army breaks when half is gone or Pompey's standard is taken | Bogud's riders hit the camp at round 14 (or when you reach the plateau); the enemy breaks when half is gone or the camp burns | the relief army breaks when half is gone |

The army-break rule (engine) ends a battle without hunting the last unit.

## 6. Variety and difficulty

| # | Kind of task | Land or sea | Pressure | Size (you : enemy) | Difficulty |
|---|---|---|---|---|---|
| 1 | collect, hunt, storm | sea | none | 10 : 13 | easy |
| 2 | hold, then advance | land | waves | 23 : 43 | easy-medium |
| 3 | landing and bridgehead | sea and land | timed raid | 15 : 23 | medium |
| 4 | take and get back | heights | betrayal | 12 : 4 + ally turns | medium |
| 5 | siege inside and outside | walls | two fronts | 43 : 70 | hard |
| 6 | march and seize | long road | clock | 15 : 25 | easy (breather) |
| 7 | great battle | plain | cavalry | 49 + 6 : 80 | hard |
| 8 | city defence and relief | city, sea | three waves | 14 + 14 : 36 | medium-hard |
| 9 | battle with elephants | causeways | reinforcement clock | 31 : 48 | hard |
| 10 | greatest battle | hill | entire army | 53 + 8 : 90 | hardest |

## 7. Ids and old saves

As decided in [the concept](../ConceptCampaignLives.md) (D-05 to D-07):

| # | Mission | Id | Today's mission |
|---|---|---|---|
| 1 | The Pirates | `caesar_01` | new |
| 2 | Bibracte | `caesar_02` | new |
| 3 | The White Cliffs | `caesar_03` | new (parts of `caesar_16`'s map) |
| 4 | Gergovia | `caesar_19` | kept: map, stage ids, trigger ids and tags unchanged; stars and saves stay |
| 5 | Alesia | `caesar_05` | rebuilt, takes over the stars of `caesar_20` |
| 6 to 10 | Rubicon, Pharsalus, Alexandria, Thapsus, Munda | `caesar_06` to `caesar_10` | new |

`caesar_04` is not used. `caesar_11` to `caesar_18` and `caesar_20` are removed; a save of a removed mission shows its own
message.

## 8. Building blocks used

Names as in `../building_blocks.md`. The concept plans: orders `Hold` and `Advance` with conditions (attack by section: 2, 7,
8, 10), army break with `Rout` (5, 7, 10), Today's blocks cover the rest (`Spawn`,
`Lasting`, `HeldPlace`, `ByRound`, `GroupBeaten`). The general's defeat is `LostAtMost` or `Units` of `commander`.
No new block is asked for. Checked against section 1 of the list: no goal relies on a terrain bonus (hills are only ways
and barriers), enemy landings are spawns on the coast, enemy ships only guard or sail, never carry troops.

## 9. Sources

- Caesar, *Commentarii de Bello Gallico* (books 1, 4, 5, 7); *Bellum Civile*; the Alexandrian, African and Spanish War
  (by others).
- Plutarch, *Caesar*; Suetonius, *Divus Iulius*.
- Web: [Plutarch on the pirates (Livius)](https://www.livius.org/sources/content/plutarch/plutarchs-caesar/caesar-and-the-pirates?level=1),
  [Battle of Thapsus](https://en.wikipedia.org/wiki/Battle_of_Thapsus),
  [Battle of Munda](https://en.wikipedia.org/wiki/Battle_of_Munda). Numbers differ between sources; the game uses none of
  them literally. Checked only through search summaries: exact figures and Bogud's role are to be confirmed by the history
  review.
