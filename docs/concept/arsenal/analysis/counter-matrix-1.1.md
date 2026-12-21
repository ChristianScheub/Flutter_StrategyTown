> **Interim report of PR 1.1** (`dart run tool/counter_matrix.dart --pass all`, Dart 3.14.3, the code of this pull request). It fights the 18 armed unit types
> that exist before the units of PRs 1.2 and 1.3 against each other with the **table of 6.3**. The verdict is `FAIL` on purpose and says what the table
> meets: (a) the one counter that fails is `cavalry x1.4 against ranged` (the rider, a 6/2/50 scout, keeps nothing against archers and musketeers, the
> dragoon against the musketeer is even); (b) the knight, soldier troop, archer, mercenary, musketeer, dragoon and tank each beat more than half of the
> others on raw stats, which no table value can change (stage 1 changes no existing stat). The pikeman and the machine-gun team (cavalry), the anti-tank
> gun, the tank destroyer and the attack helicopter (armour) arrive in PRs 1.2 and 1.3; the report that the stage accepts is made on the head of PR 1.4.

# counter_matrix report

18 armed unit types, stacks of equal cost (budget 6000, the sum of the prices of the trainer), alternating strikes, both starting orders averaged; a cell is the share of its starting health that the row keeps minus the one the column keeps, in points (a strike is the attack less 5 % per defence point times the matchup of the counter table, no research, no rank).

Stack sizes: knight 34, soldierTroop 46, archer 43, rider 57, mercenary 43, ram 27, musketeer 35, dragoon 32, cannon 18, tank 17, warship 19, cruiser 14, galleon 12, flakCruiser 14, fighter 16, bomber 13, patrolBomber 14, paratrooper 26.

## engagement

```
          knight soldier  archer   rider mercena     ram muskete dragoon  cannon    tank warship cruiser galleon flakCru fighter  bomber patrolB paratro
knight         .      62      79      83      52      94      76      75      98      41      87      92      83      94    -100    -100    -100      89
soldier      -62       .     -38      59     -31      85     -53      45      93     -73      81      88      75      90    -100    -100    -100      82
archer       -79      38       .      46      -1      80      -4     -42      92     -79      79      88      74      90    -100    -100    -100      85
rider        -83     -59     -46       .     -78      81     -50     -59      91     -83      43      77     -13      81    -100    -100    -100      70
mercena      -52      31       1      78       .      86     -30      60      94     -72      83      91      78      92    -100    -100    -100      84
ram          -94     -85     -80     -81     -86       .     -81     -86      74     -92      27      63     -50      71    -100    -100    -100     -42
muskete      -76      53       4      50      30      81       .      -3      92     -74      81      88      76      91    -100    -100    -100      87
dragoon      -75     -45      42      59     -60      86       3       .      94     -64      66      83      62      84    -100    -100    -100      76
cannon       -98     -93     -92     -91     -94     -74     -92     -94       .     -96     -73     -53     -79     -34    -100    -100    -100     -77
tank         -41      73      79      83      72      92      74      64      96       .      85      89      79      93    -100    -100    -100      92
warship      -87     -81     -79     -43     -83     -27     -81     -66      73     -85       .      64     -46      67    -100    -100    -100      12
cruiser      -92     -88     -88     -77     -91     -63     -88     -83      53     -89     -64       .     -70      22    -100    -100    -100     -53
galleon      -83     -75     -74      13     -78      50     -76     -62      79     -79      46      70       .      79    -100    -100    -100      48
flakCru      -94     -90     -90     -81     -92     -71     -91     -84      34     -93     -67     -22     -79       .      79      82      62     -66
fighter      100     100     100     100     100     100     100     100     100     100     100     100     100     -79       .     100     100     100
bomber       100     100     100     100     100     100     100     100     100     100     100     100     100     -82    -100       .             100
patrolB      100     100     100     100     100     100     100     100     100     100     100     100     100     -62    -100               .     100
paratro      -89     -82     -85     -70     -84      42     -87     -76      77     -92     -12      53     -48      66    -100    -100    -100       .
```

### Check (a): the counter side (a factor of 1.3 or more; a milder entry is a tilt, listed and not gated) keeps at least 60 % of its force on average

- ok   footman x1.3 against antiArmour: no pair of unit types that exist
- ok   footman x1.3 against siege: 6 pairs, 5 win with at least 60 % left, the counter side keeps 80 % on average, least 42 % (paratrooper against ram)
- ok   pikeman x1.6 against cavalry: no pair of unit types that exist
- tilt ranged x1.2 against footman: 6 pairs, 2 win with at least 60 % left, the counter side keeps 52 % on average, least 15 % (archer against mercenary)
- ok   ranged x1.3 against pikeman: no pair of unit types that exist
- ok   machineGun x1.4 against footman: no pair of unit types that exist
- ok   machineGun x1.3 against pikeman: no pair of unit types that exist
- ok   machineGun x1.3 against ranged: no pair of unit types that exist
- ok   machineGun x1.3 against antiArmour: no pair of unit types that exist
- ok   machineGun x1.4 against cavalry: no pair of unit types that exist
- ok   antiArmour x1.8 against armour: no pair of unit types that exist
- tilt cavalry x1.1 against footman: 9 pairs, 4 win with at least 60 % left, the counter side keeps 39 % on average, least 0 % (rider against soldierTroop)
- FAIL cavalry x1.4 against ranged: 6 pairs, 2 win with at least 60 % left, the counter side keeps 36 % on average, least 0 % (rider against archer)
- ok   cavalry x1.5 against siege: 6 pairs, 6 win with at least 60 % left, the counter side keeps 91 % on average
- tilt siege x1.2 against pikeman: no pair of unit types that exist
- ok   siege x1.3 against machineGun: no pair of unit types that exist
- ok   armour x1.3 against footman: 3 pairs, 3 win with at least 60 % left, the counter side keeps 79 % on average
- ok   armour x1.3 against ranged: 2 pairs, 2 win with at least 60 % left, the counter side keeps 76 % on average
- ok   armour x1.3 against machineGun: no pair of unit types that exist
- tilt armour x1.2 against siege: 2 pairs, 2 win with at least 60 % left, the counter side keeps 94 % on average
- tilt helicopter x1.2 against footman: no pair of unit types that exist
- tilt helicopter x1.2 against machineGun: no pair of unit types that exist
- ok   helicopter x1.6 against armour: no pair of unit types that exist
- ok   fighter x1.4 against helicopter: no pair of unit types that exist
- ok   fighter x1.5 against bomber: 2 pairs, 2 win with at least 60 % left, the counter side keeps 100 % on average
- ok   fighter x1.3 against drone: no pair of unit types that exist
- ok   drone x1.3 against footman: no pair of unit types that exist
- tilt drone x1.2 against ranged: no pair of unit types that exist
- tilt warship x1.1 against escort: no pair of unit types that exist
- ok   escort x1.8 against submarine: no pair of unit types that exist
- ok   submarine x1.6 against warship: no pair of unit types that exist

### Check (b): no unit type beats more than half of the other armed types (a win is 25 points or more)

- FAIL knight beats 14 of 17: soldierTroop, archer, rider, mercenary, ram, musketeer, dragoon, cannon, tank, warship, cruiser, galleon, flakCruiser, paratrooper
- FAIL soldierTroop beats 9 of 17: rider, ram, dragoon, cannon, warship, cruiser, galleon, flakCruiser, paratrooper
- FAIL archer beats 9 of 17: soldierTroop, rider, ram, cannon, warship, cruiser, galleon, flakCruiser, paratrooper
- ok   rider beats 6 of 17: ram, cannon, warship, cruiser, flakCruiser, paratrooper
- FAIL mercenary beats 10 of 17: soldierTroop, rider, ram, dragoon, cannon, warship, cruiser, galleon, flakCruiser, paratrooper
- ok   ram beats 4 of 17: cannon, warship, cruiser, flakCruiser
- FAIL musketeer beats 10 of 17: soldierTroop, rider, mercenary, ram, cannon, warship, cruiser, galleon, flakCruiser, paratrooper
- FAIL dragoon beats 9 of 17: archer, rider, ram, cannon, warship, cruiser, galleon, flakCruiser, paratrooper
- ok   cannon beats 0 of 17
- FAIL tank beats 13 of 17: soldierTroop, archer, rider, mercenary, ram, musketeer, dragoon, cannon, warship, cruiser, galleon, flakCruiser, paratrooper
- ok   warship beats 3 of 17: cannon, cruiser, flakCruiser
- ok   cruiser beats 1 of 17: cannon
- ok   galleon beats 6 of 17: ram, cannon, warship, cruiser, flakCruiser, paratrooper
- ok   flakCruiser beats 4 of 17: cannon, fighter, bomber, patrolBomber
- ok   fighter beats 0 of 17
- ok   bomber beats 0 of 17
- ok   patrolBomber beats 0 of 17
- ok   paratrooper beats 4 of 17: ram, cannon, cruiser, flakCruiser

## reach stride 1

```
          knight soldier  archer   rider mercena     ram muskete dragoon  cannon    tank warship cruiser galleon flakCru fighter  bomber patrolB paratro
knight         .      62      79      83      52      94      76      75      96      41      87      92      83      94    -100    -100    -100      89
soldier      -62       .     -59      59     -31      85     -53      45      87     -73      74      88      67      88    -100    -100    -100      82
archer       -79      59       .      46      43      85      -4     -42      92     -79      79      88      74      90    -100    -100    -100      85
rider        -83     -59     -46       .     -78      81     -50     -59      91     -83      43      77     -13      81    -100    -100    -100      70
mercena      -52      31     -43      78       .      86     -30      60      89     -72      77      91      72      89    -100    -100    -100      84
ram          -94     -85     -85     -81     -86       .     -81     -86      64     -92     -10      63     -59      67    -100    -100    -100     -42
muskete      -76      53       4      50      30      81       .      -3      87     -74      81      88      76      91    -100    -100    -100      87
dragoon      -75     -45      42      59     -60      86       3       .      92     -64      66      83      62      84    -100    -100    -100      76
cannon       -96     -87     -92     -91     -89     -64     -87     -92       .     -95     -73     -53     -79     -34    -100    -100    -100     -71
tank         -41      73      79      83      72      92      74      64      95       .      85      89      79      93    -100    -100    -100      92
warship      -87     -74     -79     -43     -77      10     -81     -66      73     -85       .      64     -46      67    -100    -100    -100      12
cruiser      -92     -88     -88     -77     -91     -63     -88     -83      53     -89     -64       .     -70      22    -100    -100    -100     -53
galleon      -83     -67     -74      13     -72      59     -76     -62      79     -79      46      70       .      79    -100    -100    -100      48
flakCru      -94     -88     -90     -81     -89     -67     -91     -84      34     -93     -67     -22     -79       .      79      82      62     -66
fighter      100     100     100     100     100     100     100     100     100     100     100     100     100     -79       .     100     100     100
bomber       100     100     100     100     100     100     100     100     100     100     100     100     100     -82    -100       .             100
patrolB      100     100     100     100     100     100     100     100     100     100     100     100     100     -62    -100               .     100
paratro      -89     -82     -85     -70     -84      42     -87     -76      71     -92     -12      53     -48      66    -100    -100    -100       .
```

### Check (a): the counter side (a factor of 1.3 or more; a milder entry is a tilt, listed and not gated) keeps at least 60 % of its force on average

- ok   footman x1.3 against antiArmour: no pair of unit types that exist
- ok   footman x1.3 against siege: 6 pairs, 5 win with at least 60 % left, the counter side keeps 77 % on average, least 42 % (paratrooper against ram)
- ok   pikeman x1.6 against cavalry: no pair of unit types that exist
- tilt ranged x1.2 against footman: 6 pairs, 2 win with at least 60 % left, the counter side keeps 60 % on average, least 30 % (musketeer against mercenary)
- ok   ranged x1.3 against pikeman: no pair of unit types that exist
- ok   machineGun x1.4 against footman: no pair of unit types that exist
- ok   machineGun x1.3 against pikeman: no pair of unit types that exist
- ok   machineGun x1.3 against ranged: no pair of unit types that exist
- ok   machineGun x1.3 against antiArmour: no pair of unit types that exist
- ok   machineGun x1.4 against cavalry: no pair of unit types that exist
- ok   antiArmour x1.8 against armour: no pair of unit types that exist
- tilt cavalry x1.1 against footman: 9 pairs, 4 win with at least 60 % left, the counter side keeps 39 % on average, least 0 % (rider against soldierTroop)
- FAIL cavalry x1.4 against ranged: 6 pairs, 2 win with at least 60 % left, the counter side keeps 36 % on average, least 0 % (rider against archer)
- ok   cavalry x1.5 against siege: 6 pairs, 6 win with at least 60 % left, the counter side keeps 90 % on average
- tilt siege x1.2 against pikeman: no pair of unit types that exist
- ok   siege x1.3 against machineGun: no pair of unit types that exist
- ok   armour x1.3 against footman: 3 pairs, 3 win with at least 60 % left, the counter side keeps 79 % on average
- ok   armour x1.3 against ranged: 2 pairs, 2 win with at least 60 % left, the counter side keeps 76 % on average
- ok   armour x1.3 against machineGun: no pair of unit types that exist
- tilt armour x1.2 against siege: 2 pairs, 2 win with at least 60 % left, the counter side keeps 93 % on average
- tilt helicopter x1.2 against footman: no pair of unit types that exist
- tilt helicopter x1.2 against machineGun: no pair of unit types that exist
- ok   helicopter x1.6 against armour: no pair of unit types that exist
- ok   fighter x1.4 against helicopter: no pair of unit types that exist
- ok   fighter x1.5 against bomber: 2 pairs, 2 win with at least 60 % left, the counter side keeps 100 % on average
- ok   fighter x1.3 against drone: no pair of unit types that exist
- ok   drone x1.3 against footman: no pair of unit types that exist
- tilt drone x1.2 against ranged: no pair of unit types that exist
- tilt warship x1.1 against escort: no pair of unit types that exist
- ok   escort x1.8 against submarine: no pair of unit types that exist
- ok   submarine x1.6 against warship: no pair of unit types that exist

### Check (b): no unit type beats more than half of the other armed types (a win is 25 points or more)

- FAIL knight beats 14 of 17: soldierTroop, archer, rider, mercenary, ram, musketeer, dragoon, cannon, tank, warship, cruiser, galleon, flakCruiser, paratrooper
- FAIL soldierTroop beats 9 of 17: rider, ram, dragoon, cannon, warship, cruiser, galleon, flakCruiser, paratrooper
- FAIL archer beats 10 of 17: soldierTroop, rider, mercenary, ram, cannon, warship, cruiser, galleon, flakCruiser, paratrooper
- ok   rider beats 6 of 17: ram, cannon, warship, cruiser, flakCruiser, paratrooper
- FAIL mercenary beats 10 of 17: soldierTroop, rider, ram, dragoon, cannon, warship, cruiser, galleon, flakCruiser, paratrooper
- ok   ram beats 3 of 17: cannon, cruiser, flakCruiser
- FAIL musketeer beats 10 of 17: soldierTroop, rider, mercenary, ram, cannon, warship, cruiser, galleon, flakCruiser, paratrooper
- FAIL dragoon beats 9 of 17: archer, rider, ram, cannon, warship, cruiser, galleon, flakCruiser, paratrooper
- ok   cannon beats 0 of 17
- FAIL tank beats 13 of 17: soldierTroop, archer, rider, mercenary, ram, musketeer, dragoon, cannon, warship, cruiser, galleon, flakCruiser, paratrooper
- ok   warship beats 3 of 17: cannon, cruiser, flakCruiser
- ok   cruiser beats 1 of 17: cannon
- ok   galleon beats 6 of 17: ram, cannon, warship, cruiser, flakCruiser, paratrooper
- ok   flakCruiser beats 4 of 17: cannon, fighter, bomber, patrolBomber
- ok   fighter beats 0 of 17
- ok   bomber beats 0 of 17
- ok   patrolBomber beats 0 of 17
- ok   paratrooper beats 4 of 17: ram, cannon, cruiser, flakCruiser

## reach stride 2

```
          knight soldier  archer   rider mercena     ram muskete dragoon  cannon    tank warship cruiser galleon flakCru fighter  bomber patrolB paratro
knight         .      62      79      83      52      94      76      75      98      41      87      92      83      94    -100    -100    -100      89
soldier      -62       .     -38      59     -31      85     -53      45      93     -73      81      88      75      90    -100    -100    -100      82
archer       -79      38       .      46      -1      80      -4     -42      92     -79      79      88      74      90    -100    -100    -100      85
rider        -83     -59     -46       .     -78      81     -50     -59      91     -83      43      77     -13      81    -100    -100    -100      70
mercena      -52      31       1      78       .      86     -30      60      94     -72      83      91      78      92    -100    -100    -100      84
ram          -94     -85     -80     -81     -86       .     -81     -86      74     -92      27      63     -50      71    -100    -100    -100     -42
muskete      -76      53       4      50      30      81       .      -3      92     -74      81      88      76      91    -100    -100    -100      87
dragoon      -75     -45      42      59     -60      86       3       .      94     -64      66      83      62      84    -100    -100    -100      76
cannon       -98     -93     -92     -91     -94     -74     -92     -94       .     -96     -73     -53     -79     -34    -100    -100    -100     -77
tank         -41      73      79      83      72      92      74      64      96       .      85      89      79      93    -100    -100    -100      92
warship      -87     -81     -79     -43     -83     -27     -81     -66      73     -85       .      64     -46      67    -100    -100    -100      12
cruiser      -92     -88     -88     -77     -91     -63     -88     -83      53     -89     -64       .     -70      22    -100    -100    -100     -53
galleon      -83     -75     -74      13     -78      50     -76     -62      79     -79      46      70       .      79    -100    -100    -100      48
flakCru      -94     -90     -90     -81     -92     -71     -91     -84      34     -93     -67     -22     -79       .      79      82      62     -66
fighter      100     100     100     100     100     100     100     100     100     100     100     100     100     -79       .     100     100     100
bomber       100     100     100     100     100     100     100     100     100     100     100     100     100     -82    -100       .             100
patrolB      100     100     100     100     100     100     100     100     100     100     100     100     100     -62    -100               .     100
paratro      -89     -82     -85     -70     -84      42     -87     -76      77     -92     -12      53     -48      66    -100    -100    -100       .
```

### Check (a): the counter side (a factor of 1.3 or more; a milder entry is a tilt, listed and not gated) keeps at least 60 % of its force on average

- ok   footman x1.3 against antiArmour: no pair of unit types that exist
- ok   footman x1.3 against siege: 6 pairs, 5 win with at least 60 % left, the counter side keeps 80 % on average, least 42 % (paratrooper against ram)
- ok   pikeman x1.6 against cavalry: no pair of unit types that exist
- tilt ranged x1.2 against footman: 6 pairs, 2 win with at least 60 % left, the counter side keeps 52 % on average, least 15 % (archer against mercenary)
- ok   ranged x1.3 against pikeman: no pair of unit types that exist
- ok   machineGun x1.4 against footman: no pair of unit types that exist
- ok   machineGun x1.3 against pikeman: no pair of unit types that exist
- ok   machineGun x1.3 against ranged: no pair of unit types that exist
- ok   machineGun x1.3 against antiArmour: no pair of unit types that exist
- ok   machineGun x1.4 against cavalry: no pair of unit types that exist
- ok   antiArmour x1.8 against armour: no pair of unit types that exist
- tilt cavalry x1.1 against footman: 9 pairs, 4 win with at least 60 % left, the counter side keeps 39 % on average, least 0 % (rider against soldierTroop)
- FAIL cavalry x1.4 against ranged: 6 pairs, 2 win with at least 60 % left, the counter side keeps 36 % on average, least 0 % (rider against archer)
- ok   cavalry x1.5 against siege: 6 pairs, 6 win with at least 60 % left, the counter side keeps 91 % on average
- tilt siege x1.2 against pikeman: no pair of unit types that exist
- ok   siege x1.3 against machineGun: no pair of unit types that exist
- ok   armour x1.3 against footman: 3 pairs, 3 win with at least 60 % left, the counter side keeps 79 % on average
- ok   armour x1.3 against ranged: 2 pairs, 2 win with at least 60 % left, the counter side keeps 76 % on average
- ok   armour x1.3 against machineGun: no pair of unit types that exist
- tilt armour x1.2 against siege: 2 pairs, 2 win with at least 60 % left, the counter side keeps 94 % on average
- tilt helicopter x1.2 against footman: no pair of unit types that exist
- tilt helicopter x1.2 against machineGun: no pair of unit types that exist
- ok   helicopter x1.6 against armour: no pair of unit types that exist
- ok   fighter x1.4 against helicopter: no pair of unit types that exist
- ok   fighter x1.5 against bomber: 2 pairs, 2 win with at least 60 % left, the counter side keeps 100 % on average
- ok   fighter x1.3 against drone: no pair of unit types that exist
- ok   drone x1.3 against footman: no pair of unit types that exist
- tilt drone x1.2 against ranged: no pair of unit types that exist
- tilt warship x1.1 against escort: no pair of unit types that exist
- ok   escort x1.8 against submarine: no pair of unit types that exist
- ok   submarine x1.6 against warship: no pair of unit types that exist

### Check (b): no unit type beats more than half of the other armed types (a win is 25 points or more)

- FAIL knight beats 14 of 17: soldierTroop, archer, rider, mercenary, ram, musketeer, dragoon, cannon, tank, warship, cruiser, galleon, flakCruiser, paratrooper
- FAIL soldierTroop beats 9 of 17: rider, ram, dragoon, cannon, warship, cruiser, galleon, flakCruiser, paratrooper
- FAIL archer beats 9 of 17: soldierTroop, rider, ram, cannon, warship, cruiser, galleon, flakCruiser, paratrooper
- ok   rider beats 6 of 17: ram, cannon, warship, cruiser, flakCruiser, paratrooper
- FAIL mercenary beats 10 of 17: soldierTroop, rider, ram, dragoon, cannon, warship, cruiser, galleon, flakCruiser, paratrooper
- ok   ram beats 4 of 17: cannon, warship, cruiser, flakCruiser
- FAIL musketeer beats 10 of 17: soldierTroop, rider, mercenary, ram, cannon, warship, cruiser, galleon, flakCruiser, paratrooper
- FAIL dragoon beats 9 of 17: archer, rider, ram, cannon, warship, cruiser, galleon, flakCruiser, paratrooper
- ok   cannon beats 0 of 17
- FAIL tank beats 13 of 17: soldierTroop, archer, rider, mercenary, ram, musketeer, dragoon, cannon, warship, cruiser, galleon, flakCruiser, paratrooper
- ok   warship beats 3 of 17: cannon, cruiser, flakCruiser
- ok   cruiser beats 1 of 17: cannon
- ok   galleon beats 6 of 17: ram, cannon, warship, cruiser, flakCruiser, paratrooper
- ok   flakCruiser beats 4 of 17: cannon, fighter, bomber, patrolBomber
- ok   fighter beats 0 of 17
- ok   bomber beats 0 of 17
- ok   patrolBomber beats 0 of 17
- ok   paratrooper beats 4 of 17: ram, cannon, cruiser, flakCruiser

## One-sided pairs (no engagement)

A pair in which only one side can hit is no fight (check (b) counts engagements): fighter hits knight; fighter hits soldierTroop; fighter hits archer; fighter hits rider; fighter hits mercenary; fighter hits ram; fighter hits musketeer; fighter hits dragoon; fighter hits cannon; fighter hits tank; fighter hits warship; fighter hits cruiser; fighter hits galleon; fighter hits bomber; fighter hits patrolBomber; fighter hits paratrooper; bomber hits knight; bomber hits soldierTroop; bomber hits archer; bomber hits rider; bomber hits mercenary; bomber hits ram; bomber hits musketeer; bomber hits dragoon; bomber hits cannon; bomber hits tank; bomber hits warship; bomber hits cruiser; bomber hits galleon; bomber hits paratrooper; patrolBomber hits knight; patrolBomber hits soldierTroop; patrolBomber hits archer; patrolBomber hits rider; patrolBomber hits mercenary; patrolBomber hits ram; patrolBomber hits musketeer; patrolBomber hits dragoon; patrolBomber hits cannon; patrolBomber hits tank; patrolBomber hits warship; patrolBomber hits cruiser; patrolBomber hits galleon; patrolBomber hits paratrooper.

## Verdict

- engagement: (a) FAILS, (b) FAILS
- reach stride 1: (a) FAILS, (b) FAILS
- reach stride 2: (a) FAILS, (b) FAILS

RESULT FAIL

