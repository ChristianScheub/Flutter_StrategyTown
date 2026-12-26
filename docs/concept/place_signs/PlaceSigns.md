# Name signs for campaign missions

Format: `mission | stage (goal or hint id) | kind | place id | de | en | x,y | fog | note`. x = column, y = row, 0-based (checked: `Sketch` and `SketchWorld` read `rows[y][x]`).
kind `existing` = already in `n10.dart` `places` and translations; nothing to add.

foundations_03 | hold/hold (hint pass) | sign | pass | Pass | Pass | 15,7 | no | gap between the two mountain masses, on the raiders' way to the town
foundations_03 | hold/hold (hint south) | sign | south_path | Schmaler Pfad | Narrow path | 16,11 | no | second wave comes this way (spawn 13-15,11-12)

foundations_04 | first/riders | sign | riders_camp | Reiterlager | Rider camp | 8,7 | no | group 'riders' on 8,7 and 8,8
foundations_04 | second/archers | sign | archers_camp | Schützenlager | Archer camp | 15,4 | no | group on 15,4 and 16,4; German goal says 'Bogenschützenlager' (19 chars, also fits)
foundations_04 | third/pikes | sign | pikes_camp | Pikenierlager | Pikemen camp | 22,9 | no | group on 22,9 and 22,10

foundations_05 | learn/research (hint north) | sign | north_pass | Anderer Pass | Other pass | 11,3 | no | northern pass (raid2 spawns 10,1 and 12,1)
foundations_05 | learn/research (hint north) | sign | valley_entrance | Taleingang | Valley entrance | 20,7 | no | eastern way in (raid1 spawns 22,7)

foundations_06 | storm/keep | sign | robber_tower | Räuberturm | Robbers' tower | 19,7 | no | HeldPlace 19,7

foundations_08 | search/ruin | sign | ruin | Ruine | Ruin | 26,6 | no | RuinFound 26,6
foundations_08 | search/ruin, settle/colony | sign | far_island | Ferne Insel | Far island | 23,8 | no | middle of counted area 19,1-28,14

foundations_10 | war/varnheim | cityName | varnheim | Varnheim | Varnheim | 26,11 | no | city Everdale

alexander_01 | band/band | sign | stone_fort | Steinfort | Stone fort | 27,5 | no | enemy fortress; the Sacred Band stands around it

alexander_02 | cross/cross (hint ford) | sign | ford_north | Furt | Ford | 14,5 | no | gap in the river at y 5-6
alexander_02 | cross/cross (hint ford) | sign | ford_middle | Furt | Ford | 14,10 | no | gap at y 10-11
alexander_02 | cross/cross (hint ford) | sign | ford_south | Furt | Ford | 14,15 | no | gap at y 15-16
alexander_02 | cross/cross | sign | far_bank | Anderes Ufer | Far bank | 17,10 | no | counted area 16,1-32,20; optional beside the middle ford
alexander_02 | camp/camp | sign | persian_camp | Perserlager | Persian camp | 30,11 | no | HeldPlace 30,11; text says 'their camp'

alexander_03 | narrows/narrows (hint narrow) | sign | narrows | Enge | Narrows | 18,9 | no | at the upper gap of the stream, between sea and mountains
alexander_03 | tent/tent | sign | royal_tent | Königszelt | Royal tent | 31,9 | no | HeldPlace 31,9

alexander_04 | city/city | sign | island_city | Inselstadt | Island city | 28,12 | no | city tile (Dunmore); only sign on it

alexander_05 | path/path | sign | behind_gate | Hinter dem Tor | Behind the gate | 23,4 | yes | middle of counted area 19,1-27,8
alexander_05 | path/path (hint path) | sign | shepherd_path | Hirtenpfad | Shepherd's path | 16,5 | yes | the gap north of the wall; this is what the player should find
alexander_05 | gate/gate | sign | gate_tower | Torturm | Gate tower | 19,10 | no | HeldPlace 19,10
alexander_05 | persepolis/persepolis | cityName | persepolis | Persepolis | Persepolis | 31,10 | no | city Fairhaven

alexander_06 | through/king, tent/tent | sign | royal_tent | Königszelt | Royal tent | 36,13 | no | HeldPlace 36,13, inside the 'king' area 32,9-39,17

alexander_07 | guns/guns | sign | river_bank | Flussufer | River bank | 13,10 | no | counted area 12,4-14,17
alexander_07 | bank/bank | sign | other_bank | Anderes Ufer | Other bank | 18,10 | no | where the riders stand

alexander_08 | hold/villages | sign | village_north | Dorf | Village | 14,4 | no | HeldPlace (village tower)
alexander_08 | hold/villages | sign | village_middle | Dorf | Village | 14,12 | no | HeldPlace
alexander_08 | hold/villages | sign | village_south | Dorf | Village | 14,21 | no | HeldPlace
alexander_08 | catch/catch | sign | spitamenes_camp | Spitamenes' Lager | Spitamenes' camp | 33,12 | no | house of his camp

alexander_09 | forts/forts | sign | fort_north | Bergfestung | Hill fort | 20,5 | no | HeldPlace
alexander_09 | forts/forts | sign | fort_south | Bergfestung | Hill fort | 20,16 | no | HeldPlace
alexander_09 | camp/camp | sign | hydaspes_camp | Lager am Hydaspes | Hydaspes camp | 36,11 | no | middle of 34,7-38,14, between the camp houses

alexander_10 | cross/cross | sign | upper_ford | Hinter der Furt | Beyond the ford | 23,5 | no | counted far bank 22,1-26,9; the ford itself is x 18-20, y 3-6 (battle mark 19,4)

hannibal_01 | villages/near | sign | near_village | Nahes Dorf | Near village | 12,5 | no | HeldPlace
hannibal_01 | villages/far | sign | far_village | Fernes Dorf | Far village | 27,14 | no | HeldPlace
hannibal_01 | villages/near, villages/far (hint ford) | sign | ford | Furt | Ford | 18,9 | no | hint marker

hannibal_02 | gate/gate | sign | outer_wall | Äußere Mauer | Outer wall | 26,11 | no | HeldPlace (any of x 26, y 7-15)
hannibal_02 | citadel/citadel | sign | citadel | Burg | Citadel | 35,11 | no | HeldPlace

hannibal_03 | passage/tribe | sign | hostile_tribe | Stamm am Weg | Tribe in the way | 24,4 | no | house of the upper valley tribe
hannibal_03 | river/rhone | sign | rhone | Rhône-Ufer | Rhône bank | 34,11 | no | middle of 32,1-36,20
hannibal_03 | passage/tribe, river/rhone (hint chief) | sign | chief | Häuptling | Chief | 22,17 | no | chief's house (hint marker)

hannibal_04 | across/elephants, across/volcae | sign | far_bank | Anderes Ufer | Far bank | 20,14 | no | end of the lower ford, inside 20,1-34,22
hannibal_04 | across (hint ford) | sign | upper_ford | Obere Furt | Upper ford | 16,3 | no | hint marker

hannibal_05 | pass/pass | sign | pass | Pass | Pass | 24,11 | no | counted area 22,10-27,13
hannibal_05 | italy/italy | sign | italy | Italien | Italy | 40,12 | no | counted area 36,7-44,18
hannibal_05 | pass/pass (hint way) | sign | long_way | Langer Weg | Long way | 8,8 | no | hint marker

hannibal_06 | draw/draw | sign | stones | Steine | Stones | 14,10 | no | stone line, inside 1,1-15,18
hannibal_06 | ford/ford | sign | crossing | Übergang | Crossing | 25,9 | no | counted area 24,8-28,11

hannibal_08 | posts/posts | sign | tower_west | Turm | Tower | 12,7 | no | HeldPlace; fog mission, but the towers are given targets
hannibal_08 | posts/posts | sign | tower_middle | Turm | Tower | 22,7 | no | HeldPlace
hannibal_08 | posts/posts | sign | tower_east | Turm | Tower | 32,7 | no | HeldPlace
hannibal_08 | close/road | sign | road_block | Straßensperre | Roadblock | 5,12 | no | counted area 1,9-10,15 ('close the road behind them')

hannibal_09 | out/out | sign | beyond_pass | Hinter dem Pass | Beyond the pass | 34,11 | no | counted area 31,3-38,18
hannibal_09 | out/out (hint oxen) | sign | pass | Pass | Pass | 27,6 | no | the guarded near pass
hannibal_09 | out/out (hint oxen) | sign | oxen_way | Weg der Ochsen | Oxen's way | 21,16 | no | hint marker

hannibal_10 | hold/hold | sign | stones | Steine | Stones | 12,13 | no | stone line, battle mark
hannibal_10 | ring/ring (hint close) | sign | rocks | Felsen | Rocks | 40,13 | no | rocks behind the Romans, inside 34,7-42,19

caesar_01 | ships/harbours | sign | harbour_north | Hafen | Harbour | 13,4 | no | friendly harbour building, inside 10,3-13,6
caesar_01 | ships/harbours | sign | harbour_south | Hafen | Harbour | 13,20 | no | inside 10,18-13,21
caesar_01 | haven/tower | sign | pirate_tower | Piratenturm | Pirates' tower | 32,12 | no | HeldPlace

caesar_02 | hold/column | sign | hill_camp | Hügellager | Hill camp | 16,10 | no | player's fortress (defeat line); not a city
caesar_02 | camp/camp | sign | cart_camp | Wagenlager | Cart camp | 36,9 | no | HeldPlace

caesar_03 | land/land, beach/hold | sign | beach | Strand | Beach | 12,12 | no | inside both counted areas
caesar_03 | fort/fort | sign | hill_fort | Hügelfestung | Hill fort | 24,3 | no | HeldPlace

caesar_19 | outwork/take | sign | outwork | Vorwerk | Outwork | 22,10 | no | HeldPlace
caesar_19 | back/home (hint ways) | sign | second_way | Zweiter Weg | Second way | 25,18 | no | only other way off the heights (south gap, then row 20)

caesar_05 | ring/ring | sign | gap_north | Lücke im Ring | Gap in the ring | 29,11 | no | HeldPlace
caesar_05 | ring/ring | sign | gap_south | Lücke im Ring | Gap in the ring | 29,18 | no | HeldPlace
caesar_05 | town/take | cityName | alesia | Alesia | Alesia | 36,14 | no | city Foxley

caesar_06 | ariminum/ariminum | sign | ariminum | Ariminum | Ariminum | 14,10 | no | HeldPlace; a house, no city centre
caesar_06 | corfinium/corfinium | cityName | corfinium | Corfinium | Corfinium | 26,13 | no | city Whitby
caesar_06 | brundisium/brundisium | sign | brundisium | Brundisium | Brundisium | 39,10 | no | counted area 37,8-40,12, beside the harbour (40,10)

caesar_07 | wing/wing (hint wait) | sign | watch_tower | Alter Wachturm | Watch tower | 10,19 | no | own tower, inside 7,19-13,22
caesar_07 | camp/camp | sign | pompey_camp | Lager des Pompeius | Pompey's camp | 35,12 | no | HeldPlace

caesar_08 | light/light | sign | lighthouse | Leuchtturm | Lighthouse | 22,4 | no | HeldPlace
caesar_08 | wait/palace | sign | palace | Palast | Palace | 10,13 | no | city tile (Fairhaven); common word, only sign on it

caesar_09 | camp/camp | sign | scipio_camp | Scipios Lager | Scipio's camp | 33,12 | no | HeldPlace
caesar_09 | elephants/elephants (lose 1) | sign | fort_north | Festung | Fort | 12,7 | no | own fort, defeat line
caesar_09 | elephants/elephants (lose 1) | sign | fort_south | Festung | Fort | 12,17 | no | own fort, defeat line

caesar_10 | stream/stream | sign | across_stream | Jenseits des Bachs | Across the stream | 18,10 | no | counted area 17,1-25,28; marks at the fords 16,9 and 16,20
caesar_10 | line/line | sign | heights | Höhe | Heights | 27,15 | no | battle mark
caesar_10 | camp/camp (hint bogud) | sign | pompeian_camp | Lager der Pompejaner | Pompeian camp | 40,15 | no | HeldPlace

genghis_01 | camp/camp (hint camp) | sign | merkit_camp | Merkitenlager | Merkit camp | 26,3 | no | camp house
genghis_01 | home/cart | sign | your_tents | Deine Zelte | Your tents | 2,16 | no | player's tents, inside 1,13-7,20 (no city)

genghis_02 | retreat/through (hint gorge) | sign | gorge_exit | Schluchtausgang | Gorge exit | 35,9 | no | first counted column, behind the main gap

genghis_03 | tents/tents | sign | tatar_camp | Tatarenlager | Tatar camp | 36,10 | no | HeldPlace

genghis_04 | tent/guard | sign | toghrul_camp | Toghruls Lager | Toghrul's camp | 36,8 | no | house of the guard's camp
genghis_04 | tent/guard (hint camps) | sign | camp_a | Lager | Camp | 14,12 | no | outer camp
genghis_04 | tent/guard (hint camps) | sign | camp_b | Lager | Camp | 21,6 | no | outer camp
genghis_04 | tent/guard (hint camps) | sign | camp_c | Lager | Camp | 27,12 | no | outer camp

genghis_06 | fort/fort | sign | xia_fort | Festung der Xia | Xia fortress | 33,10 | no | HeldPlace

genghis_08 | starve (lose 1) | sign | city_gate | Stadttor | City gate | 20,14 | no | counted area 18,14-20,14, before the gap in the wall

genghis_09 | city/city | sign | samarkand | Samarkand | Samarkand | 35,11 | no | HeldPlace; a fortress, no city centre

genghis_10 | lineup/tree (hint lineup) | sign | lone_tree | Einzelner Baum | Lone tree | 15,9 | no | forest tile, battle mark
genghis_10 | lineup/rocks (hint lineup) | sign | rocks | Felsen | Rocks | 15,23 | no | stone tile, battle mark
genghis_10 | charge/charge (hint charge) | sign | mountain_path | Bergpfad | Mountain path | 12,5 | no | foot of the path over the mountain

frederick_02 | village/village (lose 1) | cityName | chotusitz | Chotusitz | Chotusitz | 8,9 | no | city Eastmarsh

frederick_03 | saxons/saxons (hint saxons) | sign | saxon_camp | Sachsenlager | Saxon camp | 24,4 | no | houses 24,4 and 25,4

frederick_04 | guns/guns (hint guns) | sign | battery | Batterie | Battery | 20,6 | no | static enemy battery

frederick_05 | camp/camp (lose 1; also relief) | sign | saxon_camp | Sachsenlager | Saxon camp | 3,8 | no | their fortress, inside 1,4-7,13

frederick_06 | wing/wing (hint ponds) | sign | passage_north | Durchgang | Passage | 18,6 | no | dam between the ponds
frederick_06 | wing/wing (hint ponds) | sign | passage_middle | Durchgang | Passage | 18,12 | no | 
frederick_06 | wing/wing (hint ponds) | sign | passage_south | Durchgang | Passage | 18,19 | no | 

frederick_07 | try/try | sign | first_battery | Erste Batterie | First battery | 22,10 | no | static enemy battery
frederick_07 | home/home | sign | home_bank | Hinter dem Bach | Over the stream | 3,12 | no | counted area 1,1-5,22
frederick_07 | home/home (hint home) | sign | ford | Furt | Ford | 6,12 | no | 

frederick_08 | column/column (lose 1) | sign | farm | Gutshof | Farm | 51,15 | no | inside 46,12-52,20

frederick_09 | bakery/bakery (hint bakery) | sign | neumarkt | Bäckerei Neumarkt | Neumarkt bakery | 21,11 | no | HeldPlace; a house, no city
frederick_09 | march/march | sign | watchtower | Wachturm | Watchtower | 36,11 | no | inside 32,7-38,15

frederick_10 | feint/feint (hint feint) | sign | before_nippern | Vor Nippern | Before Nippern | 29,5 | no | counted area 27,1-31,10; village and battle mark at 36,5
frederick_10 | march/march (hint march) | sign | at_sagschuetz | Bei Sagschütz | At Sagschütz | 29,29 | no | counted area 27,25-31,32; village at 36,29
frederick_10 | village/village | sign | leuthen | Leuthen | Leuthen | 36,17 | no | HeldPlace; a house, no city

napoleon_01 | fort/fort, guns/guns (hint fort) | sign | hill_fort | Fort auf dem Hügel | Fort on the hill | 19,5 | no | HeldPlace; inside the guns area 16,4-22,7

napoleon_02 | cross/cross (hint guns) | sign | bridge_end | Brückenende | Bridge end | 19,9 | no | first counted tile past the bridge
napoleon_02 | guns/guns | sign | guns | Geschütze | Guns | 22,9 | no | static gun line (also guns at 22,5 and 22,14)
napoleon_02 | guns/ford | sign | ford_end | Ende der Furt | End of the ford | 21,17 | no | goal marker

napoleon_03 | road/road (hint train, lose 1) | sign | nile_road | Weg zum Nil | Road to the Nile | 4,12 | no | goal marker

napoleon_04 | back/back (hint back) | sign | woods_end | Waldende | End of the woods | 12,10 | no | counted area 10,1-17,20

napoleon_05 | leave/leave (hint leave) | sign | behind_stream | Hinter dem Bach | Behind the stream | 12,13 | no | battle mark
napoleon_05 | leave/leave, heights/heights | sign | pratzen | Pratzenhöhe | Pratzen heights | 23,13 | no | battle mark, area 20,8-27,18

napoleon_06 | first/camp | sign | your_camp | Dein Lager | Your camp | 3,9 | no | goal marker

napoleon_07 | fleches/fleches (hint redoubts) | sign | redoubt_north | Kleine Schanze | Small redoubt | 24,8 | no | HeldPlace
napoleon_07 | fleches/fleches (hint redoubts) | sign | redoubt_south | Kleine Schanze | Small redoubt | 24,17 | no | HeldPlace
napoleon_07 | redoubt/redoubt | sign | great_redoubt | Große Schanze | Great Redoubt | 31,12 | no | HeldPlace
napoleon_07 | redoubt/camp (lose 1) | sign | your_camp | Dein Lager | Your camp | 4,13 | no | goal marker; defeat tile 3,12 is next to it

napoleon_08 | carts/carts | sign | past_river | Jenseits des Flusses | Past the river | 28,7 | no | counted area 26,1-38,22

napoleon_09 | storm/storm (hint gates) | sign | gate_west | Tor | Gate | 12,13 | no | own gate tower
napoleon_09 | storm/storm (hint gates) | sign | gate_north | Tor | Gate | 19,7 | no | 
napoleon_09 | storm/storm (hint gates) | sign | gate_east | Tor | Gate | 27,13 | no | 
napoleon_09 | storm/storm (lose 1) | cityName | leipzig | Leipzig | Leipzig | 19,13 | no | city Elmstead
napoleon_09 | out/out (hint gates) | sign | bridge_exit | Hinter der Brücke | Over the bridge | 19,25 | no | counted area 1,25-38,28; bridge at x 19-20

napoleon_10 | farms/farms | existing | hougoumont | Hougoumont | Hougoumont | 28,6 | no | already in n10.dart places
napoleon_10 | centre/centre | existing | lahaye | La Haye Sainte | La Haye Sainte | 33,17 | no | already there
napoleon_10 | centre/centre (lose 2) | existing | plancenoit | Plancenoit | Plancenoit | 14,25 | no | already there; city tile (Oldcastle), see doubts
napoleon_10 | home/home (hint home) | existing | inn | Gasthof | Inn | 3,16 | no | already there
napoleon_10 | home (hint grouchy) | existing | mill | Mühle | Mill | 45,17 | no | already there

foch_01 | guns/guns | sign | mg_wall | MG-Trupps | Machine guns | 31,10 | no | machine-gun teams at x 31, y 8-15
foch_01 | out/out | sign | over_crossing | Hinter der Furt | Over the crossing | 6,11 | no | counted area 1,1-7,22

foch_02 | assault/assault (lose 1) | cityName | nancy | Nancy | Nancy | 5,12 | no | city Moorfield

foch_03 | village/village | sign | marsh_village | Dorf | Village | 33,12 | no | HeldPlace
foch_03 | guard/guard (hint reserve) | sign | middle_causeway | Mittlerer Damm | Middle causeway | 20,12 | no | 

foch_04 | water/water | sign | sluice_house | Schleusenhaus | Sluice house | 10,3 | no | inside 9,2-12,5
foch_04 | out/out | sign | howitzers | Haubitzen | Howitzers | 33,18 | no | static dike battery at x 31-37

foch_05 | guns/guns | sign | battery | Batterie | Battery | 34,14 | yes | the airship is meant to show it
foch_05 | line/line | sign | pillbox_north | Bunker | Pillbox | 29,6 | no | HeldPlace
foch_05 | line/line | sign | pillbox_middle | Bunker | Pillbox | 29,12 | no | HeldPlace
foch_05 | line/line | sign | pillbox_south | Bunker | Pillbox | 29,18 | no | HeldPlace
foch_05 | guns/guns (hint airship) | sign | airfield | Flugplatz | Airfield | 12,18 | no | own airfield

foch_06 | reach/reach | sign | british | Briten | British | 24,13 | no | their house, inside 21,10-27,16

foch_07 | villages/villages (hint villages) | sign | village_north | Dorf | Village | 22,7 | no | HeldPlace
foch_07 | villages/villages | sign | village_south | Dorf | Village | 22,19 | no | HeldPlace
foch_07 | villages, wave (lose 1) | cityName | amiens | Amiens | Amiens | 6,13 | no | city Westmere

foch_08 | back/back | sign | across_river | Hinter dem Fluss | Across the river | 12,8 | no | end of the north ford, inside 1,1-13,24

foch_09 | flank/flank | sign | airfield | Flugplatz | Airfield | 36,7 | no | HeldPlace
foch_09 | cut/cut | sign | crossing | Furt | Crossing | 30,14 | no | inside 27,12-31,16

foch_10 | deploy/deploy | sign | start_line | Sturmlinie | Start line | 13,15 | no | battle mark
foch_10 | battle/pillboxes | sign | pillbox_1 | Bunker | Pillbox | 21,7 | no | HeldPlace
foch_10 | battle/pillboxes | sign | pillbox_2 | Bunker | Pillbox | 21,12 | no | HeldPlace
foch_10 | battle/pillboxes | sign | pillbox_3 | Bunker | Pillbox | 21,18 | no | HeldPlace
foch_10 | battle/pillboxes | sign | pillbox_4 | Bunker | Pillbox | 21,23 | no | HeldPlace
foch_10 | deploy/deploy, battle/pillboxes | cityName | amiens | Amiens | Amiens | 5,15 | no | city Elmstead
foch_10 | battle/argonne | sign | argonne | Argonnen | Argonne | 30,4 | no | battle mark
foch_10 | decision/line | sign | hindenburg | Hindenburglinie | Hindenburg Line | 41,15 | no | HeldPlace (the fortress)
foch_10 | deploy.. (hint headquarters) | sign | british_hq | Britisches HQ | British HQ | 8,3 | no | hint marker
foch_10 | deploy.. (hint pershing) | sign | american_hq | Amerikanisches HQ | American HQ | 8,27 | no | hint marker

ike_01 | harbour/harbour (hint fleet) | sign | fort | Fort | Fort | 20,12 | no | HeldPlace

ike_02 | airfield/airfield | sign | their_airfield | Ihr Flugplatz | Their airfield | 38,12 | no | HeldPlace
ike_02 | airfield/airfield (hint home) | sign | pass | Pass | Pass | 25,12 | no | gap in the mountains

ike_03 | back/back | sign | ridge | Kamm | Ridge | 15,12 | no | inside 1,1-16,24, just before the ridge
ike_03 | back/back (hint ridge) | sign | gap_north | Lücke im Kamm | Gap in the ridge | 16,7 | no | 
ike_03 | back/back (hint ridge) | sign | gap_south | Lücke im Kamm | Gap in the ridge | 16,18 | no | 

ike_04 | hills/hills | sign | fort_north | Festung | Fort | 27,8 | no | HeldPlace
ike_04 | hills/hills | sign | fort_south | Festung | Fort | 27,18 | no | HeldPlace

ike_05 | town/town | sign | town | Stadt | Town | 30,12 | no | HeldPlace; a house, no city

ike_06 | first, second (lose 1) | sign | beach_library | Bibliothek am Strand | Beach library | 7,14 | no | own library, defeat tile

ike_07 | fields/fields (hint fighters) | sign | airfield_north | Ihr Flugplatz | Their airfield | 15,10 | no | HeldPlace
ike_07 | fields/fields | sign | airfield_south | Ihr Flugplatz | Their airfield | 15,14 | no | HeldPlace
ike_07 | battery/battery | sign | coast_battery | Küstenbatterie | Coastal battery | 17,12 | no | static howitzers 17-18,11-14
ike_07 | fields, battery (lose 1) | sign | your_harbour | Dein Hafen | Your harbour | 9,16 | no | defeat tile
ike_07 | fields, battery (lose 2) | sign | your_airfield | Dein Flugplatz | Your airfield | 7,12 | no | defeat tile

ike_08 | order/order (hint tower) | sign | signal_tower | Signalturm | Signal tower | 5,12 | no | inside 3,9-6,14
ike_08 | lane/lane | sign | lane | Fahrrinne | Lane | 21,12 | no | water tile in the channel; no counted tile
ike_08 | lane/coast | sign | coast_battery | Küstenbatterie | Coast battery | 35,12 | no | HeldPlace

ike_09 | take/take, relief/relief | sign | tower_north | Turm an der Furt | Crossing tower | 19,9 | no | HeldPlace
ike_09 | take/take, relief/relief | sign | tower_south | Turm an der Furt | Crossing tower | 19,15 | no | HeldPlace

ike_10 | beaches/beaches (hint ships) | sign | bunker_1 | Bunker | Bunker | 14,4 | no | HeldPlace
ike_10 | beaches/beaches | sign | bunker_2 | Bunker | Bunker | 14,7 | no | HeldPlace
ike_10 | beaches/beaches | sign | bunker_3 | Bunker | Bunker | 14,14 | no | HeldPlace
ike_10 | beaches/beaches | sign | bunker_4 | Bunker | Bunker | 14,17 | no | HeldPlace
ike_10 | beaches/beaches | sign | bunker_5 | Bunker | Bunker | 14,24 | no | HeldPlace
ike_10 | beaches/beaches | sign | bunker_6 | Bunker | Bunker | 14,27 | no | HeldPlace
ike_10 | port/port | sign | cherbourg | Cherbourg | Cherbourg | 26,4 | no | HeldPlace; a fortress, no city
ike_10 | pocket/pocket | sign | falaise_gap | Lücke von Falaise | Falaise gap | 38,23 | no | battle mark, area 37,20-40,26

varga_01 | boats, sub (lose 1) | sign | radar_tower | Radarturm | Radar tower | 8,10 | no | own tower, defeat tile

varga_02 | radar/radar | sign | radar_station | Radarstation | Radar station | 28,11 | no | HeldPlace

varga_05 | check/check (hint town) | sign | market_town | Marktflecken | Market town | 16,11 | no | middle of 14,9-18,13

varga_06 | relay/relay | sign | relay_tower | Sendemast | Relay tower | 20,6 | no | HeldPlace; fog mission, see doubts
varga_06 | post/post | sign | jamming_post | Störposten | Jamming post | 34,11 | yes | static post, unseen without drones

varga_07 | batteries/batteries | sign | battery_north | Küstenbatterie | Coastal battery | 14,2 | no | static
varga_07 | batteries/batteries | sign | battery_south | Küstenbatterie | Coastal battery | 17,20 | no | static
varga_07 | ships/ships | sign | strait_exit | Ende der Meerenge | Strait exit | 32,11 | no | water, inside 31,4-34,19 (for ships)

varga_08 | compound/compound | sign | tower | Turm | Tower | 28,11 | no | HeldPlace
varga_08 | out/out | sign | your_coast | Deine Küste | Your coast | 4,12 | no | inside 1,1-6,22

varga_09 | strike/strike | sign | their_harbour | Ihr Hafen | Their harbour | 25,12 | no | HeldPlace

varga_10 | blind/blind | sign | radar_north | Radarstation | Radar station | 19,5 | no | static (battle mark at 20,5)
varga_10 | blind/blind | sign | radar_middle | Radarstation | Radar station | 19,13 | no | 
varga_10 | blind/blind | sign | radar_south | Radarstation | Radar station | 19,22 | no | 
varga_10 | corridor/corridor | sign | safety | Sicherheit | Safety | 11,3 | no | battle mark, area 8,1-14,6 (water)
varga_10 | port/port | sign | launchers | Raketenwerfer | Rocket launchers | 38,4 | no | static rocket battery 38,3-5
varga_10 | port/port | sign | allies | Verbündete | Allies | 38,12 | no | port house, inside 33,9-39,16
## Left out (a text names a location or something like one)
- foundations_01, _02: no place beyond "your city".
- foundations_07: Millers, Traders, Wolves are factions reached through the Diplomacy screen, not places (their cities are Riverford 5,5, Everdale 28,5, Greywood 8,19 if signs or names are wanted).
- foundations_08 hint boat: "your harbour" (own). foundations_09: own three cities, own land.
- foundations_03 / hannibal_01 (silver "home") / hannibal_07 ("your camp") / caesar_19 "bring everyone down" / genghis_06 "behind your town": the player's own city.
- alexander_01 "Greek wing"; alexander_06 "far out to the side", "centre"; alexander_10 elephants, Porus: armies.
- caesar_01 squadron; caesar_02 flank; caesar_03 ships; caesar_05 relief army: moving.
- frederick_01, _03 (armies), _05 "the river" (relief hint), _06 wing/army: armies, or no single place.
- frederick_10 march hint "go round the hills": terrain, the Sagschütz sign covers it.
- genghis_05 Tayang Khan: a general (brief: "on the hill"; his guard later advances). genghis_07: Jin general and army (the pass is only in brief and title). genghis_08 grain columns: moving. genghis_01 "Börte's cart": a cart.
- hannibal_07 "over the river": the whole river, which runs across the map. hannibal_08 "stay on the hills": no hill tile to point to.
- foch_02 howitzers: they advance (order without a group). foch_03 guard division; foch_05 reserves; foch_08 gas guns; foch_09 spearhead, relief: moving.
- foch_04 hint "along the coast": a long stretch.
- ike_01 relief column; ike_04 evacuation ships; ike_05 "beach" and "near the shore" (brief/loose); ike_06 thrusts.
- varga_03, varga_04: only moving targets and the own city. varga_05 launchers: searched for (fog). varga_10 siege army: moving.
- Stars (bonus goals) and briefs were not used as sources, except to confirm names.

## Summary
212 lines in 90 of 100 missions: 198 sign, 9 cityName, 5 existing (napoleon_10). fog=yes: 4 (alexander_05 behind_gate and shepherd_path, foch_05 battery, varga_06 jamming_post). The 10 missions without a line: foundations_01, 02, 07, 09; frederick_01; genghis_05, 07; hannibal_07; varga_03, 04.

## Doubtful / to decide
1. `NamedPlace` has no stage field and `PlaceSigns.of` returns every place for the whole mission, whatever the fog. So the stage column is information only unless that changes; the four fog=yes signs would show from round 1. Busy maps: ike_10 (8), foch_10 (12).
2. alexander_10: the text says "upper ford", but the rule counts the far bank (22,1-26,9). The sign is "Hinter der Furt" at 23,5; the alternative is "Obere Furt" on the ford at 19,4 (not counted).
3. frederick_10: "Vor Nippern" / "Bei Sagschütz" stand in the counted areas; the villages (36,5 and 36,29) are 7 columns east and get no sign.
4. napoleon_10 Plancenoit: a proper name on a city tile, so by the rule it could be a cityName; it exists as a place sign, which already hides the engine's city name.
5. Water tiles (ships only, no passable land applies): ike_08 lane, varga_07 strait_exit, varga_10 safety. ike_08 "lane" has no counted tile at all and could be dropped.
6. varga_06 relay_tower: fog=no because it is a given objective, but the player has no drones; set yes if it should be found first. hannibal_08 towers likewise fog=no.
7. genghis_02: the gorge has a second gap at y=17; the exit sign stands behind the main one (y=9).
8. caesar_19 second way: derived from the map (south gap x24-26, y18-19, then row 20); no rule counts it.
9. Static units treated as places: foundations_04 camps, genghis_04 camps, frederick_04/07 batteries, napoleon_02 guns, foch_01, foch_04 howitzers, ike_07, varga_07, varga_10 radars/launchers. Some may sally out when shot at; the sign then stays on the old spot.
10. Optional ones that can go if the map gets crowded: alexander_02 far_bank, foundations_05 valley_entrance, own places (ike_07 harbour/airfield, foch_05 airfield, varga_01 radar tower).
11. cityName is one string for all languages; all 9 used are spelled the same in de and en.
