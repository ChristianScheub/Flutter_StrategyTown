# Chapter 4: Caesar

Design of the fourth campaign chapter: one life, ten missions, a great battle at the end. It replaces the ten missions of
"Caesar in Gaul". Status: proposal. All numbers are proposals and are tuned with the test player.

## 1. Life and story arc

Gaius Julius Caesar (100 to 44 BC). The chapter tells one question in ten steps: **what does a man do who does not accept
being held back?** He is taken by pirates and names his own ransom (1), wins his first great war (2), goes where no Roman army
has been (3), learns that he can lose (4), wins against two armies at once (5), crosses the line he may not cross (6),
beats the man he once allied with (7), gets caught in a foreign quarrel (8), fights what is left of the Republic (9, 10).

Tone: told from his side and not glorifying. Briefings are short, in the second person. Enemies have names and reasons.
The epilogue says what the victories cost.

The thread inside the chapter: **Pompey**, first mentioned in mission 2 as the other great man in Rome, named as the
rival in 6, beaten in 7, and his son Gnaeus is the enemy of 10. In Gaul (2 to 5) the face of the enemy is Vercingetorix
(rumoured in 3, faced in 4 and 5).

## 2. History and simplifications

| Documented | Simplified for the game |
|---|---|
| Captured by Cilician pirates about 75 BC, ransom 50 talents, returned with ships and had them crucified (Plutarch, Suetonius; the year is debated) | the fleet is collected in two harbour towns; "brought to justice"; the crucifixion is not shown |
| 58 BC, near Bibracte: Caesar on a hill, the Helvetii attack, Boii and Tulingi strike the flank | two waves and a flank attack; the carts are a camp |
| 55 and 54 BC: two crossings to Britain, storm and spring tide after the landing | one landing; the storm is told in the briefing of the mission |
| 52 BC Gergovia: a repulse; the Aedui wavered | the Aedui change sides on a set round |
| 52 BC Alesia: siege with an inner and outer line, relief army | walls stand ready; the player closes two gaps |
| 49 BC: Rubicon, towns of Italy open their gates, Corfinium is surrounded and gives up after about a week without a storm, Caesar reaches Brundisium but Pompey still gets away | empty towns are taken by walking in; Corfinium is attacked until its garrison gives up |
| 48 BC Pharsalus: Caesar outnumbered; six cohorts of legionaries with the pilum, held back, stop Pompey's cavalry | eight legionaries behind the right wing; no spearmen, Romans had none there |
| 48 to 47 BC Alexandria: besieged in the palace quarter, fight for the Pharos, relief by Mithridates of Pergamum, ended by a battle on the Nile | one city, one island, one relief column; the Nile battle is left out |
| 46 BC Thapsus: Caesar besieges the town and Scipio comes to relieve it; Juba's elephants; Juba had joined Scipio weeks before | 8 elephants; the player holds the siege lines; Juba's arrival in round 14 is a game device |
| 45 BC Munda: uphill against Gnaeus Pompeius and Labienus; Bogud's Moorish cavalry raids the camp and the line breaks | the "hill" is a plateau with a narrow way up |

Numbers are game-sized: one unit stands for several hundred men. Legions are `legionary`, auxiliaries `soldierTroop`.

## 3. Chapter card and epilogue

| | en | de |
|---|---|---|
| title | Caesar | Caesar |
| card | A young Roman, taken by pirates, laughs at the ransom they ask. It is too low. | Ein junger Römer, von Piraten entführt, lacht über das Lösegeld. Es ist ihm zu niedrig. |
| epilogue | Rome is his. A year later, on the Ides of March, friends and pardoned enemies stand around him with daggers. | Rom gehört ihm. Ein Jahr später, an den Iden des März, stehen Freunde und begnadigte Feinde mit Dolchen um ihn herum. |

## 4. The missions

Common to all: era Antiquity; locks as today's `antiquity` (eras after the second are closed, nothing else). Base techs ("Roman"): `bronze_weapons`,
`legions`, `horseback_riding`, `archery`, `tools`, `writing`, `mathematics`. A side with techs has a library. Food: with a
city the usual economy; without a city the start stock covers the army's upkeep up to the round limit (given below).

Mission ids: see section 7.

Text limits of the UX expert (characters, en and de): briefing 240 / 280, goal 55, star 50, hint 120, card 110, epilogue 140,
title 22. The main way to lose belongs in the briefing until the new briefing screen shows "How to win".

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

### 4.1 The Pirates (75 BC)

- **Station**: the student on the way to Rhodes is kidnapped; ransomed, he comes back.
- **Goal**: (1) "Collect ships in the two friendly harbours" (2) "Sink the pirate squadron" (3) "Take the pirates' tower".
- **Defeat**: your town is lost, your commander falls, or fewer than 3 fighters are left; the round limit passes.
- **Town**: your harbour town.
- **Twist**: when the squadron is sunk, two raiders come home behind you.
- **Map**: your town on a coast at the left; two friendly harbour towns up and down the same coast, reachable on foot; a
  wide sea with two rock bars; the pirates' island at the right with one flat beach and a tower above it.
- **Troops**: you 1 commander, 4 soldier troops, 2 archers, 2 galleys; each harbour adds 1 galley (spawn when a unit
  arrives). Pirates: 3 galleys, 6 soldier troops, 2 archers, 1 tower; later 2 galleys.
- **Tech**: Roman plus `sawmilling`, `seafaring`. **Limit**: 75. **Food**: town with 2 farms.
- **Stars**: see Texts.
- **Briefing** en: "The pirates asked twenty talents for you; you told them to ask fifty. Now you are free. Fetch ships from two harbours and find their island. If your town falls, it is over." / de: „Die Piraten wollten zwanzig Talente; du sagtest, sie sollten fünfzig verlangen. Nun bist du frei. Hol Schiffe aus zwei Häfen und finde ihre Insel. Fällt deine Stadt, ist alles verloren.“
- **Hint** en: "A galley carries three. Sink their ships before you land." / de: „Eine Galeere trägt drei. Versenke ihre Schiffe, bevor du landest.“
- **New blocks**: none.
- **Texts**: Ziele de: (1) „Hole Schiffe aus den zwei Häfen“ (2) „Versenke das Geschwader der Piraten“ (3) „Nimm den Turm der Piraten“. Sterne en: "Lose no galley"; "Win by round 25". Sterne de: „Verliere keine Galeere“; „Siege bis Runde 25“.

### 4.2 Bibracte (58 BC)

- **Station**: first great field battle in Gaul.
- **Goal**: (1) "Hold the hill until the first attack breaks" (2) "Throw back the flank attack" (3) "Take the cart camp".
- **Defeat**: the hill camp is lost, your commander falls, or fewer than 8 fighters are left; the round limit passes.
- **Twist**: Boii and Tulingi strike the side of the hill while the player follows the beaten Helvetii.
- **Map**: a broad hill with a camp (fortress) on top, a road below from left to right, a wood on one side; the flank attack
  comes from the east edge, announced while the column still fights, the Helvetian cart camp (walls, open at one side) at the far end of the road.
- **Troops**: you 12 legionaries, 4 soldier troops, 3 archers, 3 riders, 1 commander (23). Helvetii column 1: 18 soldier
  troops, 4 archers; flank: 10 soldier troops, 3 riders; cart camp: 6 soldier troops, 2 archers (43).
- **Tech**: Roman. **Limit**: 60. **Food**: 4000 (no city).
- **Stars**: see Texts.
- **Briefing** en: "A whole people is on the road with its carts. In Rome Pompey, your ally and son-in-law, watches. Hold the hill camp; Labienus stands with you. If the camp falls, it is over." / de: „Ein ganzes Volk zieht mit seinen Karren. In Rom sieht Pompeius zu, dein Verbündeter und Schwiegersohn. Halte das Lager auf dem Hügel; Labienus steht bei dir. Fällt das Lager, ist alles verloren.“
- **Hint** en: "Keep a guard back for your flank: a second force is coming." / de: „Halte eine Wache für die Flanke zurück: Ein zweiter Trupp kommt.“
- **New blocks**: attack order for a section at a set round (S4).
- **Texts**: Ziele de: (1) „Halte den Hügel, bis der erste Angriff bricht“ (2) „Wirf den Flankenangriff zurück“ (3) „Nimm das Wagenlager“. Sterne en: "Lose at most 2 legionaries"; "Win by round 30". Sterne de: „Verliere höchstens 2 Legionäre“; „Siege bis Runde 30“.

### 4.3 The White Cliffs (55/54 BC)

- **Station**: across the Ocean, to an island Rome knows only from tales.
- **Goal**: (1) "Land at least 6 fighters" (2) "Hold the beach for 6 rounds" (3) "Take the Britons' hill fort".
- **Defeat**: your town is lost, no galley is left and no unit is ashore, or your commander falls; the round limit passes.
- **Town**: your harbour town.
- **Twist**: chariots (riders) come around the beach and strike the ships' camp.
- **Map**: a strait with your harbour town at the bottom; a chalk coast (mountains) with two gaps; behind one gap a flat
  beach and, further inland, a walled fort on a ridge with a single way up.
- **Troops**: you 8 legionaries, 3 archers, 2 riders, 1 commander, 1 ram, 4 galleys (15 fighters). Britons: beach 6
  soldier troops, 3 archers; chariots 6 riders (from round 8); fort 6 soldier troops, 2 archers (23).
- **Tech**: Roman plus `sawmilling`, `seafaring`, `siege_engineering`. **Limit**: 70. **Food**: town with 3 farms.
- **Stars**: see Texts.
- **Briefing** en: "Some in Rome say the island does not exist. Land on the flat beach and hold it. The sea here is not like ours: watch your ships. Keep your town safe." / de: „Manche in Rom sagen, die Insel gebe es nicht. Lande am flachen Strand und halte ihn. Das Meer hier ist nicht wie unseres: Gib auf deine Schiffe acht. Halte deine Stadt sicher.“
- **Hint** en: "Keep a guard by the ships." / de: „Lass eine Wache bei den Schiffen.“
- **New blocks**: "hold for N rounds" exists (`Lasting`).
- **Texts**: Ziele de: (1) „Lande mindestens 6 Kämpfer“ (2) „Halte den Strand 6 Runden“ (3) „Nimm die Hügelfestung der Briten“. Sterne en: "Lose no galley"; "Win by round 30". Sterne de: „Verliere keine Galeere“; „Siege bis Runde 30“.

### 4.4 Gergovia (52 BC)

- **Station**: the first defeat he admits.
- The shipped mission `caesar_19` stays as it is: map, troops, goals ("Take the outwork", "Bring everyone down, at least 6
  fighters"), the Aedui turning against you, stars and limit. Only the briefing gets one added sentence.
- **Defeat**: your camp is lost, or fewer than 6 fighters are left (as the shipped mission); the round limit passes.
- **Briefing**: as today, plus en: "Vercingetorix waits on the heights. There is no shame in going back." / de:
  „Vercingetorix wartet auf den Höhen. Zurückzugehen ist keine Schande.“
- **New blocks**: none.
- **Town**: your town (as shipped).

### 4.5 Alesia (52 BC)

- **Station**: the great siege; Vercingetorix surrenders.
- **Goal**: (1) "Close the inner ring" (2) "Beat the relief army" (3) "Take Alesia".
- **Defeat**: the town of your inner ring is lost, or your commander falls; the round limit passes.
- **Town**: the town of your inner ring.
- **Twist**: a sally from the town hits the back while the relief attacks.
- **Map and troops**: built by the engine session's Alesia prototype; this chapter takes it over. Target size: you
  24 legionaries, 6 archers, 4 riders, 2 architects, 1 commander; allied German riders 6; relief 46 soldier troops (6 of them
  the general's guard), 8 archers, 6 riders, 2 rams; town 10 soldier troops, 4 archers and two towers. The relief breaks when
  its general falls or with fewer than 31 of its 62 fighters (half of them). The general stays at the back with his guard, where his army was drawn up; the wings and
  the sally come one round after the alarm.
- **Last act**: when the relief has fled, Vercingetorix comes out with 10 more soldier troops and 2 riders, the whole town
  attacks, and the German riders follow into its back.
- **Limit**: 90. **Food**: town with farms, enough for the whole army.
- **Stars**: see Texts.
- **Briefing** en: "Vercingetorix is inside, and all Gaul is coming to free him. Close the ring, then look outward. If your ring town falls, it is over." / de: „Vercingetorix sitzt drinnen, und ganz Gallien kommt, um ihn zu befreien. Schließ den Ring, dann schau nach außen. Fällt deine Stadt im Ring, ist alles verloren.“
- **New blocks**: attack order per section, army breaks (S4).
- **Texts**: Ziele de: (1) „Schließ den inneren Ring“ (2) „Schlage das Entsatzheer“ (3) „Nimm Alesia“. Sterne en: "Lose at most 5 walls"; "Win by round 40". Sterne de: „Verliere höchstens 5 Mauern“; „Siege bis Runde 40“.
- **Hint** en: "The relief comes from outside the ring, the sally from inside." / de: „Der Entsatz kommt von außen, der Ausfall von innen.“

### 4.6 The Rubicon (49 BC)

- **Station**: the line a general with an army may not cross.
- **Goal**: (1) "Take Ariminum" (2) "Take Corfinium" (3) "Reach Brundisium".
- **Defeat**: your commander falls, or fewer than 6 fighters are left; the round limit passes.
- **Twist and decision**: Ariminum and the small towns have no garrison and no town centre: each is a group of houses, which your troops
  take by walking in. Corfinium is a town centre with a garrison: attack it until it is breached, then a legion takes it.
  Beat enough of its soldiers and the rest gives up (army break).
- **Map**: a long road from a river (the Rubicon, one ford) down the peninsula, five small towns drawn as houses (housing),
  a branch road to Corfinium (town centre), Brundisium with a harbour at the end.
- **Troops**: you 10 legionaries, 4 riders, 1 commander (15; speed matters). Pompeians: Corfinium 8 soldier troops, 3
  archers; 4 patrol groups of 2; Brundisium 4 soldier troops.
- **Tech**: Roman. **Limit**: 50. **Food**: 2600 (no city).
- **Stars**: see Texts.
- **Briefing** en: "The Senate orders you to give up your army; Pompey stands behind it. Cross the small river, take Ariminum and Corfinium, then reach the harbour of Brundisium." / de: „Der Senat befiehlt dir, dein Heer abzugeben; Pompeius steht dahinter. Geh über den kleinen Fluss, nimm Ariminum und Corfinium und erreiche den Hafen von Brundisium.“
- **Hint** en: "Walk into the open towns. Corfinium you have to attack." / de: „Zieh in die offenen Städte ein. Corfinium musst du angreifen.“
- **New blocks**: army break (S4); empty towns are captured by walking in, which the game already does.
- **Texts**: Ziele de: (1) „Nimm Ariminum“ (2) „Nimm Corfinium“ (3) „Erreiche Brundisium“. Sterne en: "No fighter lost before Corfinium falls"; "Reach Brundisium by round 24". Sterne de: „Kein Verlust, bevor Corfinium fällt“; „Brundisium bis Runde 24 erreichen“.

### 4.7 Pharsalus (48 BC)

The first great battle of the finale pair, see the three acts in section 5 (structure shared with Munda). Caesar is
outnumbered; the answer is the hidden line.

- **Goal**: (1) "Bring 8 legionaries to the watch tower" (2) "Stop the enemy cavalry" (3) "Take Pompey's camp".
- **Defeat**: your commander falls, or fewer than 15 fighters are left; the round limit passes.
- **Twist**: Pompey's foot stands and waits; only his horse rides, around your open wing. The cohorts behind it break the riders.
- **Map**: a flat plain, a river as one flank (nobody gets round it), Pompey's walled camp at the far end.
- **Troops**: you 30 legionaries (eight of them the held-back cohorts), 6 soldier troops, 8 archers, 4 riders, 1 commander (49);
  allies: 6 riders. Enemy: 40 legionaries, 12 soldier troops, 8 archers, 20 riders (80).
- Built with 2 more archers beside the guard of Pompey's camp: garrisons react, and a guard on foot alone is worn down by archers who step back.
- **Tech**: Roman plus `drill`. **Limit**: 80. **Food**: 11000 (no city).
- **Stars**: see Texts.
- **Briefing** en: "Pompey has far more men and horse, and his riders will go round your open wing. Bring 8 legionaries to the watch tower on your right, then advance." / de: „Pompeius hat weit mehr Männer und Reiter, und seine Reiter werden um deinen offenen Flügel reiten. Bring 8 Legionäre an den Wachturm rechts, dann rück vor.“
- **Hint** en: "Keep the men at the watch tower until the riders come." / de: „Lass die Männer am Wachturm, bis die Reiter kommen.“
- **New blocks**: fog of war for the hidden line is not needed (scripted enemy attacks by plan); section orders and army
  break (S4).
- **Texts**: Ziele de: (1) „Bring 8 Legionäre zum alten Wachturm“ (2) „Halte die feindliche Reiterei auf“ (3) „Nimm das Lager des Pompeius“. Sterne en: "Lose at most 6 legionaries"; "Win by round 30". Sterne de: „Verliere höchstens 6 Legionäre“; „Siege bis Runde 30“.

### 4.8 Alexandria (48 to 47 BC)

- **Station**: in a foreign city, besieged between a queen and a king.
- **Goal**: (1) "Sink the enemy fleet" (2) "Take the lighthouse" (3) "Hold the palace until the relief arrives".
- **Defeat**: the palace is lost, or your commander falls; the round limit passes.
- **Twist**: the relief of Mithridates comes over the land at round 24 from the far side of the town.
- **Map**: a city grid of walls and lanes with the palace quarter at the water, a harbour, a small island with the lighthouse
  (tower) linked by a strip of land, a canal with two crossings.
- **Troops**: you 10 legionaries, 3 archers, 1 commander, 3 galleys (14). Egyptians: 4 galleys, 24 soldier troops, 8
  archers in three waves; relief ally 8 legionaries, 6 riders.
- **Tech**: Roman plus `seafaring`, `masonry`. **Limit**: 70. **Food**: 3400 plus the city farm.
- **Stars**: see Texts.
- **Briefing** en: "You came for Pompey and found him dead. King Ptolemy's army wants you gone, as you back his sister Cleopatra. Take the lighthouse and hold the palace until help comes." / de: „Du kamst wegen Pompeius und fandest ihn tot. Das Heer von König Ptolemaios will dich loswerden, weil du zu seiner Schwester Kleopatra hältst. Nimm den Leuchtturm und halte den Palast, bis Hilfe kommt.“
- **New blocks**: section orders (S4); relief is an existing `Spawn`.
- **Texts**: Ziele de: (1) „Versenke die feindliche Flotte“ (2) „Nimm den Leuchtturm“ (3) „Halte den Palast, bis der Entsatz kommt“. Sterne en: "Lose no galley"; "No palace wall breached". Sterne de: „Verliere keine Galeere“; „Keine Palastmauer durchbrochen“.
- **Hint** en: "Sink the galleys first; then the island is yours." / de: „Versenke zuerst die Galeeren; dann gehört die Insel dir.“

### 4.9 Thapsus (46 BC)

- **Station**: a great army of the Senate in Africa, with elephants.
- **Goal**: (1) "Beat the elephants" (2) "Take Scipio's camp".
- **Defeat**: one of your two forts is lost, your commander falls, or fewer than 10 fighters are left; the round limit passes.
- **Twist and decision**: if Scipio's camp is not yours by round 20, King Juba's riders join him. Storm early, or wait and
  meet more.
- **Map**: the town of Thapsus on a spit between a salt lake and the sea, your two forts across the strips of land that lead
  to it, Scipio's camp outside them.
- **Troops**: you 18 legionaries, 8 archers, 4 riders, 1 commander (31). Enemy 24 soldier troops, 6 archers, 8 war
  elephants; late 10 riders.
- **Tech**: Roman plus `composite_bows`. **Limit**: 60. **Food**: 5600 (no city).
- **Stars**: see Texts.
- **Briefing** en: "Scipio comes to free Thapsus, with elephants. Keep both your forts and take his camp before round 20, or King Juba joins him. Archers first." / de: „Scipio kommt, um Thapsus zu entsetzen, mit Elefanten. Halte beide Festungen und nimm sein Lager vor Runde 20, sonst stößt König Juba zu ihm. Erst die Bogenschützen.“
- **Hint** en: "Archers thin out elephants; do not go at them one by one." / de: „Bogenschützen dünnen Elefanten aus. Schick die Legionäre nicht einzeln gegen sie.“
- **New blocks**: none beyond reinforcement on a condition (`Trigger` + `Spawn`).
- **Texts**: Ziele de: (1) „Schlage die Elefanten“ (2) „Nimm Scipios Lager“. Sterne en: "Lose at most 4 legionaries"; "Win before round 20, when Juba comes". Sterne de: „Verliere höchstens 4 Legionäre“; „Siege vor Runde 20, bevor Juba kommt“.

### 4.10 Munda (45 BC): the last battle

See section 5.

- **Goal**: (1) "Cross the stream" (2) "Break the line on the heights" (3) "Take the Pompeian camp".
- **Defeat**: your commander falls, or fewer than 15 fighters are left; the round limit passes.
- **Town**: your camp town behind your line (city, library, farms).
- **Twist**: Bogud's Moorish riders strike the Pompeian camp; the enemy pulls men back and his line opens.
- **Map**: a stream with two fords, a marshy flat, then a plateau edged with mountains with one broad and one narrow way up;
  the camp behind the line, the town at the far corner.
- **Troops**: you 36 legionaries, 8 archers, 8 riders, 1 commander (53); allies Bogud 8 riders (spawn at act 3). Enemy 60
  legionaries, 16 soldier troops, 8 archers, 6 riders (90). (The design; what is built is in section 10.)
- Built with 2 more archers beside the guard of the camp, for the same reason as at Pharsalus.
- **Tech**: Roman plus `ironworking`, `drill`. **Limit**: 90. **Food**: 14500 (start stock; the camp town adds farms).
- **Stars**: see Texts.
- **Briefing** en: "Cross the stream and climb to their line. Gnaeus, son of Pompey, holds the heights, and Labienus, once your best man, is with him. Here you fight for your life." / de: „Überquere den Bach und steig zu ihrer Linie. Gnaeus, Sohn des Pompeius, hält die Höhe, und Labienus, einst dein bester Mann, ist bei ihm. Hier kämpfst du um dein Leben.“
- **Hint** en: "Hold your line until Bogud attacks the camp; then push." / de: „Halte deine Linie, bis Bogud das Lager angreift; dann stoß vor.“
- **New blocks**: all finale blocks (section orders, army break, decision).
- **Texts**: Ziele de: (1) „Überquere den Bach“ (2) „Brich die Linie auf der Höhe“ (3) „Nimm das Lager der Pompejaner“. Sterne en: "Lose at most 8 legionaries"; "Win by round 40". Sterne de: „Verliere höchstens 8 Legionäre“; „Siege bis Runde 40“.

## 5. The great battle in three acts (Pharsalus and Munda, Alesia alike)

| Act | Pharsalus | Munda | Alesia |
|---|---|---|---|
| 1 Set up | wings, centre, reserve; place the held-back cohorts (area goal at the watch tower) | three columns at the stream; cavalry reserve behind | close the ring at two gaps |
| 2 Battle | you advance, Pompey's foot waits (`Hold`); only his cavalry attacks (order `Assault` from round 6); the river wing holds, allied riders cover the flank | the enemy holds the heights and counterattacks at round 8; left column takes the narrow way, centre holds, right wing draws the reserve | relief from outside and sally from inside at the same time |
| 3 Decision | the held-back cohorts break the riders; the enemy army breaks when half is gone or Pompey's standard is taken | Bogud's riders hit the camp at round 14 (or when you reach the plateau); the enemy breaks when half is gone or the camp burns | the relief army breaks when half is gone |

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

## 10. As built: what differs from the design above

Tuned with the test player (`packages/game_scenarios/test/caesar_life_test.dart`). The numbers in
`packages/game_scenarios/lib/src/campaign/caesar/c*.dart` count.

| Mission | Difference |
|---|---|
| 1 | pirates on the island: 4 soldier troops and 1 archer (not 6 and 2) |
| 2 | the Helvetii stand and march by order from round 3; their column counts as broken below 6 |
| 3 | beach guards 4 soldier troops and 2 archers; the whole gap counts as landed |
| 6 | Corfinium's garrison gives up below 5 men |
| 7 | Pompey's riders storm from round 5; the army breaks below 30 of Pompey's foot and horse |
| 8 | waves in rounds 5, 12 and 19, relief in round 24; the palace must still hold in round 26 |
| 9 | Juba comes in round 20 if the camp still stands; the elephants storm from round 3 |
| 10 | you 42 legionaries, the Pompeians 48; Bogud comes in round 10 and stays at the rear; since D-122 their line has 6 more soldier troops, 3 at each end, and breaks below 60 |

## 11. Simplifications named after the history review

- Alesia: the town is "taken" (Vercingetorix surrendered), one relief general instead of several, Commius is left out.
- Corfinium surrendered after about a week of siege, without a storm; in the game its garrison gives up when beaten.
- Thapsus: Juba was with Scipio weeks before the battle; soldiers who surrendered were massacred. Neither is shown.
- The cost is not shown in play: the Helvetii who were sent home, the people of Alesia caught between the lines. It
  belongs in the chapter's epilogue, which the game does not show yet.

### Pharsalus and Munda as great battles

Both are built like Alesia: three acts, an act panel, the enemy general with a crown. Their army flees when the general
falls or fewer than half are left (41 of 82 at Pharsalus, 43 of 86 at Munda). Pompey and Gnaeus stand behind their camp
in a corner walled by mountains, the way in next to the camp and held by eight men, two of them archers. Flight is not the win: the camp must
still be taken. Whoever rushes at their line early is attacked by all of it (at Pharsalus while the flank is not yet
won, at Munda before Bogud's riders are due). Pompey's foot also attacks once his riders are beaten, and at Munda the
line rises against anyone inside its camp. Pompey's side is trained like Romans, Gnaeus's also drilled and armed with
iron. Plain attacking loses, and no ride round wins with the army as good as untouched (`caesar_battles_test.dart`).
