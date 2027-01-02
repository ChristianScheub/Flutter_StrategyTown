# Chapter 3: Hannibal

One life, ten missions, a great battle at the end. Status: proposal; numbers are tuned with the test player.

## 1. Life and story arc

Hannibal Barca (247 to about 183 BC). The question: **can one man beat a city that will not give up?** A boy swears
enmity to Rome (1), takes a city to start the war (2), marches an army through Gaul and over the Alps (3 to 5), beats Rome
again and again (6 to 8), gets out of a trap (9) and wins against everything Rome can raise (10). His defeat at Zama comes in the epilogue: the chapter ends on the height of his life, and says what followed.

The missions run strictly in time, so Cannae (216 BC, the owner's finale) is last.

Thread: **Rome** as a whole is the opponent; one Roman name per stage (Sempronius, Flaminius, Fabius, Paullus and Varro).
The voice is his, sparing, with the men around him: Maharbal the cavalry commander ("you know how to win, but not how to
use the victory").

## 2. History and simplifications

| Documented | Simplified for the game |
|---|---|
| Oath at about nine, in Carthage, 237 BC (Polybius 3.11) | told in the briefing; the first mission is in Iberia, 229 BC |
| Saguntum besieged about eight months (219 BC) | siege with catapults and rams |
| Ticinus 218 BC: Scipio withdrew over a pontoon bridge | a ford stands for the crossing |
| Rhone crossing 218 BC: elephants on rafts, a detachment crosses upstream to strike the Gauls in the back | two fords and a flank signal |
| Alps 218 BC: heavy losses, ambushes by mountain tribes, snow; route disputed | a mountain path with ambushes, snow only in the text; losses are real, a few survivors count |
| Trebia December 218: ambush by Mago's men in a stream bed | hidden force in a wood |
| Trasimene 217: ambush in fog between hills and lake | fog of war, a lake, an attack at a set round |
| Ager Falernus 217: oxen with burning torches fool Fabius | decoy units, a set round |
| Cannae 216: double envelopment, centre gives way, Roman army destroyed | crescent, riders close the ring; numbers are game-sized (Rome about 80,000 vs about 50,000 in sources) |
| Zama 202: defeat | epilogue only |

Most elephants crossed the Alps; the losses came in the winter after the Trebia. The player keeps them as long as he
protects them.

Corrections from the history review, built in the missions:

| Documented | In the game |
|---|---|
| Ticinus: Scipio crossed by a pontoon bridge that was broken behind him | a ford stands for the bridge; the consul gets away over it once his riders are gone |
| Ticinus: Scipio was wounded and saved by his son | not told |
| Cannae: the centre gave way slowly | a line of stones marks how far it may give way; practised at the Ticinus (first goal: draw their riders back to the line) |
| Cannae: the ring closed at the right moment | a hint appears once the legions have pushed deep |
| Cannae: Gauls and Spaniards paid for the victory in the centre | a line in the mission's text |
| Maharbal's saying is only in Livy | not quoted |

## 3. Card and epilogue

| | en | de |
|---|---|---|
| title | Hannibal | Hannibal |
| card | A nine-year-old swears an oath against Rome. Twenty years later he stands in front of the Alps with elephants. | Ein Neunjähriger schwört Rom Feindschaft. Zwanzig Jahre später steht er mit Elefanten vor den Alpen. |
| epilogue | Rome did not give up. Fourteen years later, at Zama in Africa, Hannibal lost. He died in exile; the Romans say he never stopped being their enemy. | Rom gab nicht auf. Vierzehn Jahre später verlor Hannibal bei Zama in Afrika. Er starb im Exil; die Römer sagen, er habe nie aufgehört, ihr Feind zu sein. |

## 4. The missions

Ids: `hannibal_01` to `hannibal_10`.

Common: Antiquity; locks as today's `antiquity` (eras after the second are closed). Base techs ("Carthage"): `bronze_weapons`, `horseback_riding`, `archery`,
`war_elephants`, `drill`, `tools`, `writing`, `mathematics`. Enemy Rome uses legionaries. Missions without a city carry
food up to the limit.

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

### 4.1 The Oath (Iberia, 229 BC)

- **Goal**: (1) "Win the two hill villages" (2) "Bring the silver home".
- **Defeat**: your town is lost, or your commander falls; the round limit passes.
- **Town**: your Iberian town.
- **Twist**: the second village only yields after a fight at the river ford.
- **Map**: your town, two villages on two hills, a mine at the far side, a river.
- **Troops**: you 8 soldier troops, 3 riders, 2 archers, 1 commander (14). Iberians 6 + 8 soldier troops (14).
- **Limit**: 50. **Food**: town with 3 farms. **Stars**: "Lose at most 3 units"; "Win by round 25".
- **Briefing** en: "As a child you swore at the altar in Carthage never to be a friend of Rome. Now your father shows you in Iberia how an army is paid: win the two villages and bring the silver home." / de: „Als Kind hast du in Karthago am Altar geschworen, Rom niemals Freund zu sein. Nun zeigt dir dein Vater in Iberien, wie man ein Heer bezahlt: gewinne die zwei Dörfer und bring das Silber heim.“
- **Texts**: Ziele de: (1) „Gewinne die zwei Hügeldörfer“ (2) „Bring das Silber heim“. Sterne de: „Verliere höchstens 3 Einheiten“; „Siege bis Runde 25“. Hinweis en: "Cross the river at the ford." / de: „Überquere den Fluss an der Furt.“

### 4.2 Saguntum (219 BC)

- **Goal**: (1) "Take the outer gate" (2) "Take the citadel".
- **Defeat**: your camp is lost, or fewer than 8 fighters are left; the round limit passes.
- **Town**: your camp town below the plateau.
- **Twist**: the garrison sallies twice and tries to burn your engines.
- **Map**: a fortified town on a plateau, a single broad approach and a steep side path; your camp below.
- **Troops**: you 12 soldier troops, 4 archers, 2 rams, 2 catapults, 2 riders, 1 commander (23). Saguntum 14 soldier troops,
  8 archers, walls, 3 towers.
- **Tech**: plus `siege_engineering`, `siege_crews`. **Limit**: 80. **Food**: 4800. **Stars**: "Lose no catapult"; "Win by
  round 45".
- **Briefing** en: "The town is allied with Rome. When it falls, there is war: that is why you are here. Take the gate first, then the citadel." / de: „Die Stadt ist mit Rom verbündet. Fällt sie, gibt es Krieg: darum bist du hier. Nimm zuerst das Tor, dann die Burg.“
- **Texts**: Ziele de: (1) „Nimm das äußere Tor“ (2) „Nimm die Burg“. Sterne de: „Verliere kein Katapult“; „Siege bis Runde 45“. Hinweis en: "Guard your engines against sallies." / de: „Schütze deine Geräte vor Ausfällen.“

### 4.3 Through Gaul (218 BC)

- **Goal**: (1) "Win the passage" (beat the hostile tribe) (2) "Reach the Rhone with 10 fighters".
- **Defeat**: your commander falls, or fewer than 10 fighters are left; the round limit passes.
- **Twist and decision**: the first tribe is at war and guards its valley. The second is at peace and stays in its village: when
  your commander stands before its chief's house, it becomes your ally.
- **Map**: forested hills, two valleys, a village in each.
- **Troops**: you 8 soldier troops, 4 riders, 3 archers, 2 elephants, 1 commander (18). Tribes 2 x 8 soldier troops (16).
- **Limit**: 60. **Food**: 3800. **Stars**: "Make a tribe your ally"; "Lose no elephant".
- **Briefing** en: "An army on the march does not fight everyone on the way. Some you can talk to. Get through to the Rhône." / de: „Ein Heer auf dem Marsch kämpft nicht mit jedem am Weg. Mit manchen kann man reden. Komm bis zur Rhône durch.“
- **Texts**: Ziele de: (1) „Erkämpfe den Durchgang“ (2) „Erreiche die Rhone mit 10 Kämpfern“. Sterne de: „Mach einen Stamm zum Verbündeten“; „Verliere keinen Elefanten“. Hinweis en: "Lead your commander to the chief of the second valley." / de: „Führe deinen Feldherrn zum Häuptling im zweiten Tal.“

### 4.4 The Rhone (218 BC)

- **Goal**: (1) "Get the elephants across" (2) "Beat the Volcae on the far bank".
- **Defeat**: your commander falls, or no elephant is left; the round limit passes.
- **Twist**: first Hanno's detachment goes round upstream; then you attack; then the elephants cross on rafts.
- **Map**: a broad river with one upstream ford and one crossing point (the raft crossing is a narrow ford).
- **Troops**: you 8 soldier troops, 4 riders, 3 archers, 4 elephants, 1 commander (20). Volcae 20 soldier troops, 4
  archers (24).
- **Bank guard**: the spearmen at the ford stand and strike who reaches them; their 4 archers, two at each end, go
  along the water's edge to shoot back and never cross.
- **Limit**: 60. **Food**: 4600. **Stars**: "Lose no elephant"; "Win by round 25".
- **Briefing** en: "The Gauls wait across the Rhône, and elephants do not like rafts. Send Hanno upstream first, then strike, then bring the elephants over." / de: „Die Gallier warten jenseits der Rhône, und Elefanten mögen keine Flöße. Schick zuerst Hanno flussaufwärts, greif dann an und hol zuletzt die Elefanten.“
- **Texts**: Ziele de: (1) „Bring die Elefanten hinüber“ (2) „Schlage die Volcae am anderen Ufer“. Sterne de: „Verliere keinen Elefanten“; „Siege bis Runde 25“. Hinweis en: "Send men up to the upper ford first." / de: „Schick zuerst Männer zur oberen Furt.“

### 4.5 The Alps (218 BC)

- **Goal**: (1) "Reach the pass" (2) "Get down into Italy with 10 fighters" (area: a town below, visible).
- **Defeat**: your commander falls, or fewer than 10 fighters are left; the round limit passes.
- **Twist**: four ambushes (in place from the start; they move once the march reaches them or they are hit); snow is told in the briefing, not as a game event.
- **Map**: a long winding path between mountains, two forks (short and dangerous, long and safe), a village at the pass,
  the plain below.
- **Troops**: you 12 soldier troops, 4 riders, 3 archers, 4 elephants, 1 commander, 2 farmers (26). Tribes 3 x 6 (18).
- **Limit**: 70. **Food**: 5200. **Stars**: "Bring 2 elephants to Italy"; "Win by round 40".
- **Briefing** en: "The mountain guides say no army crosses at this time of year. There is snow above. You do not need the whole army; you need the part that arrives. Get over the pass and down into Italy." / de: „Die Bergführer sagen, in dieser Jahreszeit zieht kein Heer hinüber. Oben liegt Schnee. Du brauchst nicht das ganze Heer, du brauchst den Teil, der ankommt. Über den Pass und hinunter nach Italien.“
- **Texts**: Ziele de: (1) „Erreiche den Pass“ (2) „Komm mit 10 Kämpfern nach Italien hinunter“. Sterne de: „Bring 2 Elefanten nach Italien“; „Siege bis Runde 40“. Hinweis en: "The long way is safer than the short one." / de: „Der lange Weg ist sicherer als der kurze.“

### 4.6 Ticinus (218 BC)

- **Goal**: (1) "Beat the Roman riders" (2) "Take the ford and drive the consul back over it".
- **Defeat**: your commander falls, or fewer than 8 fighters are left; the round limit passes.
- **Twist**: the Numidian riders close in from the side.
- **Map**: a plain by a river with one ford, a watch tower beside it.
- **Troops**: you 12 riders, 4 soldier troops, 2 archers, 1 commander (19). Rome 8 riders, 6 archers, 4 legionaries (18).
- **Limit**: 40. **Food**: 2400. **Stars**: "Lose at most 2 riders"; "Win by round 20".
- **Briefing** en: "Consul Scipio comes to meet you and expects a tired army. Show him your riders: beat his horse and take the ford." / de: „Konsul Scipio kommt dir entgegen und erwartet ein müdes Heer. Zeig ihm deine Reiter: schlag seine Reiterei und nimm die Furt.“
- **Texts**: Ziele de: (1) „Schlage die römischen Reiter“ (2) „Nimm die Furt und dränge den Konsul zurück“. Sterne de: „Verliere höchstens 2 Reiter“; „Siege bis Runde 20“. Hinweis en: "Close in from the side." / de: „Schließ von der Seite her ein.“

### 4.7 Trebia (218 BC): first great ambush

- **Goal**: (1) "Lure the Romans over the river" (a small force stands at the camp fort on your side) (2) "Destroy the army".
- **Defeat**: your commander falls, your camp is lost, or fewer than 12 fighters are left; the round limit passes.
- **Twist and decision**: Mago's men appear from the gully (`Spawn` for your side) once the Romans are over the river.
- **Map**: a cold river, a low wood with a gully, a camp on a hill.
- **Troops**: you 12 soldier troops, 6 riders, 4 archers, 4 elephants, 1 commander, plus the ambush 6 soldier troops, 4 riders
  (37). Rome 24 legionaries, 8 archers, 6 riders (38).
- **Tech**: as base. **Limit**: 60. **Food**: 6500. **Stars**: "Lose no elephant"; "Win by round 30".
- **Briefing** en: "Sempronius wants a battle before his term ends. Give it to him on ground of your choosing. Your brother Mago already lies in ambush: lure the Romans over the river." / de: „Sempronius will eine Schlacht, bevor sein Amtsjahr endet. Gib sie ihm auf einem Gelände deiner Wahl. Dein Bruder Mago liegt schon im Hinterhalt: lock die Römer über den Fluss.“
- **Texts**: Ziele de: (1) „Lock die Römer über den Fluss“ (2) „Vernichte das Heer“. Sterne de: „Verliere keinen Elefanten“; „Siege bis Runde 30“. Hinweis en: "Pull back to your camp when they cross." / de: „Zieh dich zum Lager zurück, wenn sie übersetzen.“

### 4.8 Lake Trasimene (217 BC)

- **Goal**: (1) "Take the three hill positions" (watch towers in the woods) (2) "Close the road behind them" (3) "Destroy the column".
- **Defeat**: your commander falls, or fewer than 12 fighters are left; the round limit passes.
- **Twist**: fog covers your attack all the way; the column marches on (`Advance`) and only turns to fight once your men stand
  on the road.
- **Map**: a road between a lake and hills; three wooded positions above it. **Fog**: on.
- **Troops**: you 18 soldier troops, 8 riders, 6 archers, 1 commander (33). Flaminius: 24 legionaries, 12 soldier troops, 4
  riders in a marching column (40).
- **Limit**: 60. **Food**: 5200. **Stars**: "Lose at most 6 units"; "No Roman escapes over the far end".
- **Briefing** en: "The consul marches in a hurry through the fog and looks only ahead. Let him march. Take the three towers above the road, then close it behind him." / de: „Der Konsul marschiert in Eile durch den Nebel und schaut nur nach vorn. Lass ihn marschieren. Nimm die drei Türme über der Straße und sperr sie dann hinter ihm.“
- **Texts**: Ziele de: (1) „Nimm die drei Stellungen auf den Hügeln“ (2) „Sperr die Straße hinter ihnen“ (3) „Vernichte die Kolonne“. Sterne de: „Verliere höchstens 6 Einheiten“; „Kein Römer entkommt am Ende der Straße“. Hinweis en: "Wait at the towers until the column has passed." / de: „Warte bei den Türmen, bis die Kolonne vorbei ist.“

### 4.9 Fabius and the Oxen (217 BC)

- **Goal**: (1) "Break out of the Falernian valley": 16 fighters reach the village beyond the pass.
- **Defeat**: your commander falls, or fewer than 16 fighters are left; the round limit passes.
- **Twist and decision**: send the decoy herd (farmers) up the other ridge at night: the guards on the pass leave their post
  to follow. Or storm the pass and pay for it.
- **Map**: a fertile plain closed by mountains with two passes, the Romans hold the near one.
- **Troops**: you 16 soldier troops, 8 riders, 4 archers, 4 farmers with the cattle (decoys), 1 commander (29 fighters). Fabius: 14
  legionaries at the pass, 6 at the second (20).
- **Limit**: 50. **Food**: 4400. **Stars**: "Lose at most 3 fighters"; "Win by round 25".
- **Briefing** en: "Fabius will not fight. Your army lives off his land, and his men hold the pass. Send the oxen with torches up the other ridge and make them look the wrong way." / de: „Fabius kämpft nicht. Dein Heer lebt von seinem Land, und seine Männer halten den Pass. Schick die Ochsen mit Fackeln auf den anderen Kamm und lass sie in die falsche Richtung schauen.“
- **Texts**: Ziele de: (1) „Brich aus dem Falerner Tal aus: 16 Kämpfer erreichen das Dorf hinter dem Pass“. Sterne de: „Verliere höchstens 3 Kämpfer“; „Siege bis Runde 25“. Hinweis en: "Send your farmers with the cattle up the other ridge." / de: „Schick deine Bauern mit den Ochsen auf den anderen Kamm.“

### 4.10 Cannae (216 BC): the last battle

See section 5.

- **Goal**: (1) "Close the ring with the cavalry while at least 8 soldier troops are alive" (area at the old watch tower behind
  the Romans) (2) "Destroy the Roman army".
- **Defeat**: your commander falls, or fewer than 8 soldier troops are left before the ring closes; the round limit passes.
- **Town**: the depot of Cannae, which you have seized (city, library, farms).
- **Twist**: the centre must yield slowly; the soldier troops are the centre, the legion-like Africans are the wings.
- **Map**: a flat field between a river (one flank closed) and low hills, a long Roman front.
- **Troops**: you centre 16 soldier troops (Gauls and Spaniards), wings 14 legionaries (Africans), 12
  riders left, 10 riders right, 6 archers, 1 commander (59); allies Numidian riders 8. Rome 70 legionaries, 8 riders, 10
  archers (88).
- **Limit**: 90. **Food**: 14500. **Stars**: "Close the ring before Rome flees"; "Keep 10 soldier troops alive".
- **Briefing** en: "They have brought more men than you have ever seen, and they press straight ahead. Let your centre step back and keep your wings still: then your riders can close the ring behind them." / de: „Sie haben mehr Männer gebracht, als du je gesehen hast, und sie drängen geradeaus. Lass deine Mitte zurückweichen und halte die Flügel still: dann schließen deine Reiter den Ring hinter ihnen.“
- **Hint** en: "Do not attack with the wings early. The ring closes from behind." / de: "Greif nicht zu früh mit den
  Flügeln an. Der Ring schließt sich von hinten."
- **Texts**: Ziele de: (1) „Schließ den Ring mit der Reiterei, solange mindestens 8 Kriegertrupps leben“ (2) „Vernichte das römische Heer“. Sterne de: „Schließ den Ring, ehe Rom flieht“; „Halte 10 Soldatentrupps am Leben“.

## 5. The great battle in three acts (Cannae)

| Act | Content |
|---|---|
| 1 Set up | centre (the crescent), two wings of Africans, cavalry on both sides; river closes one flank |
| 2 Battle | the legions push the centre from round 4; the riders drive off the Roman horse; centre goal: at least 8 of the 16 soldier troops alive (they may fall back) |
| 3 Decision | riders reach the rear (area goal); the wings turn in; the Roman army breaks when surrounded or half is gone |

## 6. Variety and difficulty

| # | Task | Terrain | Size (you : enemy) | Difficulty |
|---|---|---|---|---|
| 1 | two villages | hills | 14 : 14 | easy |
| 2 | siege | town | 23 : 22 + walls | medium |
| 3 | march, ally or fight | forest | 18 : 16 | easy |
| 4 | river crossing | river | 20 : 24 | medium |
| 5 | mountain march with ambushes | alps | 26 : 18 | medium |
| 6 | cavalry fight | plain | 19 : 18 | easy (breather) |
| 7 | ambush | river, wood | 37 : 38 | medium-hard |
| 8 | hidden attack | lake, fog | 33 : 40 | medium-hard |
| 9 | break out | valley | 29 : 20 | medium |
| 10 | greatest battle | field | 59 + 8 : 88 | hardest |

## 7. Building blocks used

Names as in `../building_blocks.md`: conditional orders (7, 8, and the guards who leave their post in 9), `GroupLeft` for
the centre at Cannae, `GroupIn` for arrivals, orders by section and army break (10). The oxen are farmers as decoys and
existing triggers; the snow in mission 5 is only told in the briefing. No new block is asked for. No goal
relies on a terrain bonus; enemy sides never carry troops by ship.

## 8. Sources

- Polybius, books 3; Livy, books 21 and 22.
- Web: [Hannibal crossing the Alps](https://en.wikipedia.org/wiki/Hannibal%27s_crossing_of_the_Alps),
  [Battle of the Rhône Crossing](https://en.wikipedia.org/wiki/Battle_of_Rhone_Crossing),
  [Hannibal in the Alps (Livius)](https://www.livius.org/articles/person/hannibal-3-barca/hannibal-in-the-alps).
  Numbers differ between sources; game numbers are not literal. To be confirmed by the history review.
