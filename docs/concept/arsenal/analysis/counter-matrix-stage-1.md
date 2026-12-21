# counter_matrix report

24 armed unit types, stacks of equal cost (budget 6000, the sum of the prices of the trainer), alternating strikes, both starting orders averaged; a cell is the share of its starting health that the row keeps minus the one the column keeps, in points (a strike is the attack less 5 % per defence point times the matchup of the counter table, no research, no rank).

Stack sizes: knight 34, soldierTroop 46, archer 43, rider 57, mercenary 43, ram 27, musketeer 35, dragoon 32, cannon 18, tank 17, warship 19, cruiser 14, galleon 12, flakCruiser 14, fighter 16, bomber 13, patrolBomber 14, paratrooper 26, pikeman 43, machineGunTeam 29, antiTankGun 19, tankDestroyer 19, mobileFlak 15, attackHelicopter 16.

## engagement

```
          knight soldier  archer   rider mercena     ram muskete dragoon  cannon    tank warship cruiser galleon flakCru fighter  bomber patrolB paratro pikeman machine antiTan tankDes mobileF attackH
knight         .      62      79      83      52      94      76      75      98      41      87      92      83      94    -100    -100    -100      89     -54       4      90      59      97    -100
soldier      -62       .     -38      59     -31      85     -53      45      93     -73      81      88      75      90    -100    -100    -100      82      41      11      90      64      90    -100
archer       -79      38       .      46      -1      80      -4     -42      92     -79      79      88      74      90    -100    -100    -100      85      61      57      85      -3      93    -100
rider        -83     -59     -46       .     -78      81     -50     -59      91     -83      43      77     -13      81    -100    -100    -100      70     -87     -76      64     -68      92    -100
mercena      -52      31       1      78       .      86     -30      60      94     -72      83      91      78      92    -100    -100    -100      84      57      28      92      69      92    -100
ram          -94     -85     -80     -81     -86       .     -81     -86      74     -92      27      63     -50      71    -100    -100    -100     -42     -68     -10      39     -77      77    -100
muskete      -76      53       4      50      30      81       .      -3      92     -74      81      88      76      91    -100    -100    -100      87      62      65      85      -1      93    -100
dragoon      -75     -45      42      59     -60      86       3       .      94     -64      66      83      62      84    -100    -100    -100      76     -79     -68      77     -54      93    -100
cannon       -98     -93     -92     -91     -94     -74     -92     -94       .     -96     -73     -53     -79     -34    -100    -100    -100     -77     -84     -76     -65     -91      33    -100
tank         -41      73      79      83      72      92      74      64      96       .      85      89      79      93    -100    -100    -100      92      85      90      63     -71      97    -100
warship      -87     -81     -79     -43     -83     -27     -81     -66      73     -85       .      64     -46      67    -100    -100    -100      12     -74     -56      37     -80      76    -100
cruiser      -92     -88     -88     -77     -91     -63     -88     -83      53     -89     -64       .     -70      22    -100    -100    -100     -53     -87     -76     -49     -89      57    -100
galleon      -83     -75     -74      13     -78      50     -76     -62      79     -79      46      70       .      79    -100    -100    -100      48     -61     -23      59     -72      84    -100
flakCru      -94     -90     -90     -81     -92     -71     -91     -84      34     -93     -67     -22     -79       .      79      82      62     -66     -90     -81     -62     -89      38      68
fighter      100     100     100     100     100     100     100     100     100     100     100     100     100     -79       .     100     100     100     100     100     100     100     -69     100
bomber       100     100     100     100     100     100     100     100     100     100     100     100     100     -82    -100       .             100     100     100     100     100     -85        
patrolB      100     100     100     100     100     100     100     100     100     100     100     100     100     -62    -100               .     100     100     100     100     100     -90        
paratro      -89     -82     -85     -70     -84      42     -87     -76      77     -92     -12      53     -48      66    -100    -100    -100       .     -77     -81      65     -65      67    -100
pikeman       54     -41     -61      87     -57      68     -62      79      84     -85      74      87      61      90    -100    -100    -100      77       .      42      81     -23      90    -100
machine       -4     -11     -57      76     -28      10     -65      68      76     -90      56      76      23      81    -100    -100    -100      81     -42       .      80     -32      88    -100
antiTan      -90     -90     -85     -64     -92     -39     -85     -77      65     -63     -37      49     -59      62    -100    -100    -100     -65     -81     -80       .     -83      73    -100
tankDes      -59     -64       3      68     -69      77       1      54      91      71      80      89      72      89    -100    -100    -100      65      23      32      83       .      92    -100
mobileF      -97     -90     -93     -92     -92     -77     -93     -93     -33     -97     -76     -57     -84     -38      69      85      90     -67     -90     -88     -73     -92       .      61
attackH      100     100     100     100     100     100     100     100     100     100     100     100     100     -68    -100                     100     100     100     100     100     -61       .
```

### Check (a): the best counter of a hard counter (a factor of 1.6 or more; soft counters from 1.3 and tilts are listed, not gated) keeps at least 60 % of its force on average over the target types

- soft footman x1.3 against antiArmour: 2 target types, the best counter wins with at least 60 % left against 2, keeps 80 % on average
- soft footman x1.3 against siege: 2 target types, the best counter wins with at least 60 % left against 2, keeps 90 % on average
- ok   pikeman x1.6 against cavalry: 3 target types, the best counter wins with at least 60 % left against 2, keeps 73 % on average, least 54 % (pikeman against knight)
- tilt ranged x1.2 against footman: 3 target types, the best counter wins with at least 60 % left against 1, keeps 57 % on average, least 30 % (musketeer against mercenary)
- soft ranged x1.3 against pikeman: 1 target types, the best counter wins with at least 60 % left against 1, keeps 62 % on average
- soft machineGun x1.4 against footman: 3 target types, the best counter wins with at least 60 % left against 1, keeps 30 % on average, least 0 % (machineGunTeam against mercenary)
- tilt machineGun x1.2 against pikeman: 1 target types, the best counter wins with at least 60 % left against 0, keeps 0 % on average, least 0 % (machineGunTeam against pikeman)
- soft machineGun x1.3 against ranged: 3 target types, the best counter wins with at least 60 % left against 1, keeps 29 % on average, least 0 % (machineGunTeam against archer)
- soft machineGun x1.3 against antiArmour: 2 target types, the best counter wins with at least 60 % left against 1, keeps 40 % on average, least 0 % (machineGunTeam against tankDestroyer)
- soft machineGun x1.4 against cavalry: 3 target types, the best counter wins with at least 60 % left against 2, keeps 52 % on average, least 12 % (machineGunTeam against knight)
- ok   antiArmour x1.8 against armour: 1 target types, the best counter wins with at least 60 % left against 1, keeps 71 % on average
- tilt cavalry x1.1 against footman: 3 target types, the best counter wins with at least 60 % left against 2, keeps 68 % on average, least 52 % (knight against mercenary)
- soft cavalry x1.4 against ranged: 3 target types, the best counter wins with at least 60 % left against 3, keeps 84 % on average
- soft cavalry x1.5 against siege: 2 target types, the best counter wins with at least 60 % left against 2, keeps 96 % on average
- tilt siege x1.2 against pikeman: 1 target types, the best counter wins with at least 60 % left against 0, keeps 0 % on average, least 0 % (ram against pikeman)
- soft siege x1.3 against machineGun: 1 target types, the best counter wins with at least 60 % left against 0, keeps 9 % on average, least 9 % (ram against machineGunTeam)
- soft armour x1.3 against footman: 3 target types, the best counter wins with at least 60 % left against 3, keeps 79 % on average
- soft armour x1.3 against ranged: 3 target types, the best counter wins with at least 60 % left against 3, keeps 83 % on average
- soft armour x1.3 against machineGun: 1 target types, the best counter wins with at least 60 % left against 1, keeps 90 % on average
- tilt armour x1.2 against siege: 2 target types, the best counter wins with at least 60 % left against 2, keeps 94 % on average
- tilt helicopter x1.2 against footman: 3 target types, the best counter wins with at least 60 % left against 3, keeps 100 % on average
- tilt helicopter x1.2 against machineGun: 1 target types, the best counter wins with at least 60 % left against 1, keeps 100 % on average
- ok   helicopter x1.6 against armour: 1 target types, the best counter wins with at least 60 % left against 1, keeps 100 % on average
- soft fighter x1.4 against helicopter: 1 target types, the best counter wins with at least 60 % left against 1, keeps 100 % on average
- soft fighter x1.5 against bomber: 2 target types, the best counter wins with at least 60 % left against 2, keeps 100 % on average
- soft fighter x1.3 against drone: no pair of unit types that exist
- soft drone x1.3 against footman: no pair of unit types that exist
- tilt drone x1.2 against ranged: no pair of unit types that exist
- tilt warship x1.1 against escort: no pair of unit types that exist
- ok   escort x1.8 against submarine: no pair of unit types that exist
- ok   submarine x1.6 against warship: no pair of unit types that exist

### Check (b): no unit type of the stage beats more than 75 % of the other armed types of its domain (a win is 25 points or more; the others are printed as info)

- info knight beats 13 of 15 land types: soldierTroop, archer, rider, mercenary, ram, musketeer, dragoon, cannon, tank, paratrooper, antiTankGun, tankDestroyer, mobileFlak
- info soldierTroop beats 9 of 15 land types: rider, ram, dragoon, cannon, paratrooper, pikeman, antiTankGun, tankDestroyer, mobileFlak
- info archer beats 9 of 15 land types: soldierTroop, rider, ram, cannon, paratrooper, pikeman, machineGunTeam, antiTankGun, mobileFlak
- info rider beats 5 of 15 land types: ram, cannon, paratrooper, antiTankGun, mobileFlak
- info mercenary beats 11 of 15 land types: soldierTroop, rider, ram, dragoon, cannon, paratrooper, pikeman, machineGunTeam, antiTankGun, tankDestroyer, mobileFlak
- info ram beats 3 of 15 land types: cannon, antiTankGun, mobileFlak
- info musketeer beats 10 of 15 land types: soldierTroop, rider, mercenary, ram, cannon, paratrooper, pikeman, machineGunTeam, antiTankGun, mobileFlak
- info dragoon beats 7 of 15 land types: archer, rider, ram, cannon, paratrooper, antiTankGun, mobileFlak
- info cannon beats 1 of 15 land types: mobileFlak
- info tank beats 13 of 15 land types: soldierTroop, archer, rider, mercenary, ram, musketeer, dragoon, cannon, paratrooper, pikeman, machineGunTeam, antiTankGun, mobileFlak
- info warship beats 2 of 3 water types: cruiser, flakCruiser
- info cruiser beats 0 of 3 water types
- info galleon beats 3 of 3 water types: warship, cruiser, flakCruiser
- info flakCruiser beats 0 of 3 water types
- info fighter beats 0 of 3 air types
- info bomber beats 0 of 3 air types
- info patrolBomber beats 0 of 3 air types
- info paratrooper beats 4 of 15 land types: ram, cannon, antiTankGun, mobileFlak
- ok   pikeman beats 9 of 15 land types: knight, rider, ram, dragoon, cannon, paratrooper, machineGunTeam, antiTankGun, mobileFlak
- ok   machineGunTeam beats 6 of 15 land types: rider, dragoon, cannon, paratrooper, antiTankGun, mobileFlak
- ok   antiTankGun beats 2 of 15 land types: cannon, mobileFlak
- ok   tankDestroyer beats 9 of 15 land types: rider, ram, dragoon, cannon, tank, paratrooper, machineGunTeam, antiTankGun, mobileFlak
- ok   mobileFlak beats 0 of 15 land types
- ok   attackHelicopter beats 0 of 3 air types

## reach stride 1

```
          knight soldier  archer   rider mercena     ram muskete dragoon  cannon    tank warship cruiser galleon flakCru fighter  bomber patrolB paratro pikeman machine antiTan tankDes mobileF attackH
knight         .      62      79      83      52      94      76      75      96      41      87      92      83      94    -100    -100    -100      89     -54       4      90      59      97    -100
soldier      -62       .     -59      59     -31      85     -53      45      87     -73      74      88      67      88    -100    -100    -100      82      41     -34      83      64      87    -100
archer       -79      59       .      46      43      85      -4     -42      92     -79      79      88      74      90    -100    -100    -100      85      61      57      85      -3      93    -100
rider        -83     -59     -46       .     -78      81     -50     -59      91     -83      43      77     -13      81    -100    -100    -100      70     -87     -76      64     -68      92    -100
mercena      -52      31     -43      78       .      86     -30      60      89     -72      77      91      72      89    -100    -100    -100      84      57     -14      87      69      89    -100
ram          -94     -85     -85     -81     -86       .     -81     -86      64     -92     -10      63     -59      67    -100    -100    -100     -42     -68     -46      -3     -77      72    -100
muskete      -76      53       4      50      30      81       .      -3      87     -74      81      88      76      91    -100    -100    -100      87      62      65      85      -1      93    -100
dragoon      -75     -45      42      59     -60      86       3       .      92     -64      66      83      62      84    -100    -100    -100      76     -79     -68      77     -54      93    -100
cannon       -96     -87     -92     -91     -89     -64     -87     -92       .     -95     -73     -53     -79     -34    -100    -100    -100     -71     -82     -76     -65     -91      33    -100
tank         -41      73      79      83      72      92      74      64      95       .      85      89      79      93    -100    -100    -100      92      85      90      63     -71      97    -100
warship      -87     -74     -79     -43     -77      10     -81     -66      73     -85       .      64     -46      67    -100    -100    -100      12     -74     -56      37     -80      76    -100
cruiser      -92     -88     -88     -77     -91     -63     -88     -83      53     -89     -64       .     -70      22    -100    -100    -100     -53     -87     -76     -49     -89      57    -100
galleon      -83     -67     -74      13     -72      59     -76     -62      79     -79      46      70       .      79    -100    -100    -100      48     -61     -23      59     -72      84    -100
flakCru      -94     -88     -90     -81     -89     -67     -91     -84      34     -93     -67     -22     -79       .      79      82      62     -66     -90     -81     -62     -89      38      68
fighter      100     100     100     100     100     100     100     100     100     100     100     100     100     -79       .     100     100     100     100     100     100     100     -69     100
bomber       100     100     100     100     100     100     100     100     100     100     100     100     100     -82    -100       .             100     100     100     100     100     -85        
patrolB      100     100     100     100     100     100     100     100     100     100     100     100     100     -62    -100               .     100     100     100     100     100     -90        
paratro      -89     -82     -85     -70     -84      42     -87     -76      71     -92     -12      53     -48      66    -100    -100    -100       .     -77     -81      65     -65      67    -100
pikeman       54     -41     -61      87     -57      68     -62      79      82     -85      74      87      61      90    -100    -100    -100      77       .      42      81     -23      90    -100
machine       -4      34     -57      76      14      46     -65      68      76     -90      56      76      23      81    -100    -100    -100      81     -42       .      80     -32      88    -100
antiTan      -90     -83     -85     -64     -87       3     -85     -77      65     -63     -37      49     -59      62    -100    -100    -100     -65     -81     -80       .     -83      73    -100
tankDes      -59     -64       3      68     -69      77       1      54      91      71      80      89      72      89    -100    -100    -100      65      23      32      83       .      92    -100
mobileF      -97     -87     -93     -92     -89     -72     -93     -93     -33     -97     -76     -57     -84     -38      69      85      90     -67     -90     -88     -73     -92       .      61
attackH      100     100     100     100     100     100     100     100     100     100     100     100     100     -68    -100                     100     100     100     100     100     -61       .
```

### Check (a): the best counter of a hard counter (a factor of 1.6 or more; soft counters from 1.3 and tilts are listed, not gated) keeps at least 60 % of its force on average over the target types

- soft footman x1.3 against antiArmour: 2 target types, the best counter wins with at least 60 % left against 2, keeps 78 % on average
- soft footman x1.3 against siege: 2 target types, the best counter wins with at least 60 % left against 2, keeps 87 % on average
- ok   pikeman x1.6 against cavalry: 3 target types, the best counter wins with at least 60 % left against 2, keeps 73 % on average, least 54 % (pikeman against knight)
- tilt ranged x1.2 against footman: 3 target types, the best counter wins with at least 60 % left against 1, keeps 63 % on average, least 43 % (archer against mercenary)
- soft ranged x1.3 against pikeman: 1 target types, the best counter wins with at least 60 % left against 1, keeps 62 % on average
- soft machineGun x1.4 against footman: 3 target types, the best counter wins with at least 60 % left against 1, keeps 45 % on average, least 20 % (machineGunTeam against mercenary)
- tilt machineGun x1.2 against pikeman: 1 target types, the best counter wins with at least 60 % left against 0, keeps 0 % on average, least 0 % (machineGunTeam against pikeman)
- soft machineGun x1.3 against ranged: 3 target types, the best counter wins with at least 60 % left against 1, keeps 29 % on average, least 0 % (machineGunTeam against archer)
- soft machineGun x1.3 against antiArmour: 2 target types, the best counter wins with at least 60 % left against 1, keeps 40 % on average, least 0 % (machineGunTeam against tankDestroyer)
- soft machineGun x1.4 against cavalry: 3 target types, the best counter wins with at least 60 % left against 2, keeps 52 % on average, least 12 % (machineGunTeam against knight)
- ok   antiArmour x1.8 against armour: 1 target types, the best counter wins with at least 60 % left against 1, keeps 71 % on average
- tilt cavalry x1.1 against footman: 3 target types, the best counter wins with at least 60 % left against 2, keeps 68 % on average, least 52 % (knight against mercenary)
- soft cavalry x1.4 against ranged: 3 target types, the best counter wins with at least 60 % left against 3, keeps 84 % on average
- soft cavalry x1.5 against siege: 2 target types, the best counter wins with at least 60 % left against 2, keeps 95 % on average
- tilt siege x1.2 against pikeman: 1 target types, the best counter wins with at least 60 % left against 0, keeps 0 % on average, least 0 % (ram against pikeman)
- soft siege x1.3 against machineGun: 1 target types, the best counter wins with at least 60 % left against 0, keeps 0 % on average, least 0 % (ram against machineGunTeam)
- soft armour x1.3 against footman: 3 target types, the best counter wins with at least 60 % left against 3, keeps 79 % on average
- soft armour x1.3 against ranged: 3 target types, the best counter wins with at least 60 % left against 3, keeps 83 % on average
- soft armour x1.3 against machineGun: 1 target types, the best counter wins with at least 60 % left against 1, keeps 90 % on average
- tilt armour x1.2 against siege: 2 target types, the best counter wins with at least 60 % left against 2, keeps 93 % on average
- tilt helicopter x1.2 against footman: 3 target types, the best counter wins with at least 60 % left against 3, keeps 100 % on average
- tilt helicopter x1.2 against machineGun: 1 target types, the best counter wins with at least 60 % left against 1, keeps 100 % on average
- ok   helicopter x1.6 against armour: 1 target types, the best counter wins with at least 60 % left against 1, keeps 100 % on average
- soft fighter x1.4 against helicopter: 1 target types, the best counter wins with at least 60 % left against 1, keeps 100 % on average
- soft fighter x1.5 against bomber: 2 target types, the best counter wins with at least 60 % left against 2, keeps 100 % on average
- soft fighter x1.3 against drone: no pair of unit types that exist
- soft drone x1.3 against footman: no pair of unit types that exist
- tilt drone x1.2 against ranged: no pair of unit types that exist
- tilt warship x1.1 against escort: no pair of unit types that exist
- ok   escort x1.8 against submarine: no pair of unit types that exist
- ok   submarine x1.6 against warship: no pair of unit types that exist

### Check (b): no unit type of the stage beats more than 75 % of the other armed types of its domain (a win is 25 points or more; the others are printed as info)

- info knight beats 13 of 15 land types: soldierTroop, archer, rider, mercenary, ram, musketeer, dragoon, cannon, tank, paratrooper, antiTankGun, tankDestroyer, mobileFlak
- info soldierTroop beats 9 of 15 land types: rider, ram, dragoon, cannon, paratrooper, pikeman, antiTankGun, tankDestroyer, mobileFlak
- info archer beats 10 of 15 land types: soldierTroop, rider, mercenary, ram, cannon, paratrooper, pikeman, machineGunTeam, antiTankGun, mobileFlak
- info rider beats 5 of 15 land types: ram, cannon, paratrooper, antiTankGun, mobileFlak
- info mercenary beats 10 of 15 land types: soldierTroop, rider, ram, dragoon, cannon, paratrooper, pikeman, antiTankGun, tankDestroyer, mobileFlak
- info ram beats 2 of 15 land types: cannon, mobileFlak
- info musketeer beats 10 of 15 land types: soldierTroop, rider, mercenary, ram, cannon, paratrooper, pikeman, machineGunTeam, antiTankGun, mobileFlak
- info dragoon beats 7 of 15 land types: archer, rider, ram, cannon, paratrooper, antiTankGun, mobileFlak
- info cannon beats 1 of 15 land types: mobileFlak
- info tank beats 13 of 15 land types: soldierTroop, archer, rider, mercenary, ram, musketeer, dragoon, cannon, paratrooper, pikeman, machineGunTeam, antiTankGun, mobileFlak
- info warship beats 2 of 3 water types: cruiser, flakCruiser
- info cruiser beats 0 of 3 water types
- info galleon beats 3 of 3 water types: warship, cruiser, flakCruiser
- info flakCruiser beats 0 of 3 water types
- info fighter beats 0 of 3 air types
- info bomber beats 0 of 3 air types
- info patrolBomber beats 0 of 3 air types
- info paratrooper beats 4 of 15 land types: ram, cannon, antiTankGun, mobileFlak
- ok   pikeman beats 9 of 15 land types: knight, rider, ram, dragoon, cannon, paratrooper, machineGunTeam, antiTankGun, mobileFlak
- ok   machineGunTeam beats 8 of 15 land types: soldierTroop, rider, ram, dragoon, cannon, paratrooper, antiTankGun, mobileFlak
- ok   antiTankGun beats 2 of 15 land types: cannon, mobileFlak
- ok   tankDestroyer beats 9 of 15 land types: rider, ram, dragoon, cannon, tank, paratrooper, machineGunTeam, antiTankGun, mobileFlak
- ok   mobileFlak beats 0 of 15 land types
- ok   attackHelicopter beats 0 of 3 air types

## reach stride 2

```
          knight soldier  archer   rider mercena     ram muskete dragoon  cannon    tank warship cruiser galleon flakCru fighter  bomber patrolB paratro pikeman machine antiTan tankDes mobileF attackH
knight         .      62      79      83      52      94      76      75      98      41      87      92      83      94    -100    -100    -100      89     -54       4      90      59      97    -100
soldier      -62       .     -38      59     -31      85     -53      45      93     -73      81      88      75      90    -100    -100    -100      82      41      11      90      64      90    -100
archer       -79      38       .      46      -1      80      -4     -42      92     -79      79      88      74      90    -100    -100    -100      85      61      57      85      -3      93    -100
rider        -83     -59     -46       .     -78      81     -50     -59      91     -83      43      77     -13      81    -100    -100    -100      70     -87     -76      64     -68      92    -100
mercena      -52      31       1      78       .      86     -30      60      94     -72      83      91      78      92    -100    -100    -100      84      57      28      92      69      92    -100
ram          -94     -85     -80     -81     -86       .     -81     -86      74     -92      27      63     -50      71    -100    -100    -100     -42     -68     -10      39     -77      77    -100
muskete      -76      53       4      50      30      81       .      -3      92     -74      81      88      76      91    -100    -100    -100      87      62      65      85      -1      93    -100
dragoon      -75     -45      42      59     -60      86       3       .      94     -64      66      83      62      84    -100    -100    -100      76     -79     -68      77     -54      93    -100
cannon       -98     -93     -92     -91     -94     -74     -92     -94       .     -96     -73     -53     -79     -34    -100    -100    -100     -77     -84     -76     -65     -91      33    -100
tank         -41      73      79      83      72      92      74      64      96       .      85      89      79      93    -100    -100    -100      92      85      90      63     -71      97    -100
warship      -87     -81     -79     -43     -83     -27     -81     -66      73     -85       .      64     -46      67    -100    -100    -100      12     -74     -56      37     -80      76    -100
cruiser      -92     -88     -88     -77     -91     -63     -88     -83      53     -89     -64       .     -70      22    -100    -100    -100     -53     -87     -76     -49     -89      57    -100
galleon      -83     -75     -74      13     -78      50     -76     -62      79     -79      46      70       .      79    -100    -100    -100      48     -61     -23      59     -72      84    -100
flakCru      -94     -90     -90     -81     -92     -71     -91     -84      34     -93     -67     -22     -79       .      79      82      62     -66     -90     -81     -62     -89      38      68
fighter      100     100     100     100     100     100     100     100     100     100     100     100     100     -79       .     100     100     100     100     100     100     100     -69     100
bomber       100     100     100     100     100     100     100     100     100     100     100     100     100     -82    -100       .             100     100     100     100     100     -85        
patrolB      100     100     100     100     100     100     100     100     100     100     100     100     100     -62    -100               .     100     100     100     100     100     -90        
paratro      -89     -82     -85     -70     -84      42     -87     -76      77     -92     -12      53     -48      66    -100    -100    -100       .     -77     -81      65     -65      67    -100
pikeman       54     -41     -61      87     -57      68     -62      79      84     -85      74      87      61      90    -100    -100    -100      77       .      42      81     -23      90    -100
machine       -4     -11     -57      76     -28      10     -65      68      76     -90      56      76      23      81    -100    -100    -100      81     -42       .      80     -32      88    -100
antiTan      -90     -90     -85     -64     -92     -39     -85     -77      65     -63     -37      49     -59      62    -100    -100    -100     -65     -81     -80       .     -83      73    -100
tankDes      -59     -64       3      68     -69      77       1      54      91      71      80      89      72      89    -100    -100    -100      65      23      32      83       .      92    -100
mobileF      -97     -90     -93     -92     -92     -77     -93     -93     -33     -97     -76     -57     -84     -38      69      85      90     -67     -90     -88     -73     -92       .      61
attackH      100     100     100     100     100     100     100     100     100     100     100     100     100     -68    -100                     100     100     100     100     100     -61       .
```

### Check (a): the best counter of a hard counter (a factor of 1.6 or more; soft counters from 1.3 and tilts are listed, not gated) keeps at least 60 % of its force on average over the target types

- soft footman x1.3 against antiArmour: 2 target types, the best counter wins with at least 60 % left against 2, keeps 80 % on average
- soft footman x1.3 against siege: 2 target types, the best counter wins with at least 60 % left against 2, keeps 90 % on average
- ok   pikeman x1.6 against cavalry: 3 target types, the best counter wins with at least 60 % left against 2, keeps 73 % on average, least 54 % (pikeman against knight)
- tilt ranged x1.2 against footman: 3 target types, the best counter wins with at least 60 % left against 1, keeps 57 % on average, least 30 % (musketeer against mercenary)
- soft ranged x1.3 against pikeman: 1 target types, the best counter wins with at least 60 % left against 1, keeps 62 % on average
- soft machineGun x1.4 against footman: 3 target types, the best counter wins with at least 60 % left against 1, keeps 30 % on average, least 0 % (machineGunTeam against mercenary)
- tilt machineGun x1.2 against pikeman: 1 target types, the best counter wins with at least 60 % left against 0, keeps 0 % on average, least 0 % (machineGunTeam against pikeman)
- soft machineGun x1.3 against ranged: 3 target types, the best counter wins with at least 60 % left against 1, keeps 29 % on average, least 0 % (machineGunTeam against archer)
- soft machineGun x1.3 against antiArmour: 2 target types, the best counter wins with at least 60 % left against 1, keeps 40 % on average, least 0 % (machineGunTeam against tankDestroyer)
- soft machineGun x1.4 against cavalry: 3 target types, the best counter wins with at least 60 % left against 2, keeps 52 % on average, least 12 % (machineGunTeam against knight)
- ok   antiArmour x1.8 against armour: 1 target types, the best counter wins with at least 60 % left against 1, keeps 71 % on average
- tilt cavalry x1.1 against footman: 3 target types, the best counter wins with at least 60 % left against 2, keeps 68 % on average, least 52 % (knight against mercenary)
- soft cavalry x1.4 against ranged: 3 target types, the best counter wins with at least 60 % left against 3, keeps 84 % on average
- soft cavalry x1.5 against siege: 2 target types, the best counter wins with at least 60 % left against 2, keeps 96 % on average
- tilt siege x1.2 against pikeman: 1 target types, the best counter wins with at least 60 % left against 0, keeps 0 % on average, least 0 % (ram against pikeman)
- soft siege x1.3 against machineGun: 1 target types, the best counter wins with at least 60 % left against 0, keeps 9 % on average, least 9 % (ram against machineGunTeam)
- soft armour x1.3 against footman: 3 target types, the best counter wins with at least 60 % left against 3, keeps 79 % on average
- soft armour x1.3 against ranged: 3 target types, the best counter wins with at least 60 % left against 3, keeps 83 % on average
- soft armour x1.3 against machineGun: 1 target types, the best counter wins with at least 60 % left against 1, keeps 90 % on average
- tilt armour x1.2 against siege: 2 target types, the best counter wins with at least 60 % left against 2, keeps 94 % on average
- tilt helicopter x1.2 against footman: 3 target types, the best counter wins with at least 60 % left against 3, keeps 100 % on average
- tilt helicopter x1.2 against machineGun: 1 target types, the best counter wins with at least 60 % left against 1, keeps 100 % on average
- ok   helicopter x1.6 against armour: 1 target types, the best counter wins with at least 60 % left against 1, keeps 100 % on average
- soft fighter x1.4 against helicopter: 1 target types, the best counter wins with at least 60 % left against 1, keeps 100 % on average
- soft fighter x1.5 against bomber: 2 target types, the best counter wins with at least 60 % left against 2, keeps 100 % on average
- soft fighter x1.3 against drone: no pair of unit types that exist
- soft drone x1.3 against footman: no pair of unit types that exist
- tilt drone x1.2 against ranged: no pair of unit types that exist
- tilt warship x1.1 against escort: no pair of unit types that exist
- ok   escort x1.8 against submarine: no pair of unit types that exist
- ok   submarine x1.6 against warship: no pair of unit types that exist

### Check (b): no unit type of the stage beats more than 75 % of the other armed types of its domain (a win is 25 points or more; the others are printed as info)

- info knight beats 13 of 15 land types: soldierTroop, archer, rider, mercenary, ram, musketeer, dragoon, cannon, tank, paratrooper, antiTankGun, tankDestroyer, mobileFlak
- info soldierTroop beats 9 of 15 land types: rider, ram, dragoon, cannon, paratrooper, pikeman, antiTankGun, tankDestroyer, mobileFlak
- info archer beats 9 of 15 land types: soldierTroop, rider, ram, cannon, paratrooper, pikeman, machineGunTeam, antiTankGun, mobileFlak
- info rider beats 5 of 15 land types: ram, cannon, paratrooper, antiTankGun, mobileFlak
- info mercenary beats 11 of 15 land types: soldierTroop, rider, ram, dragoon, cannon, paratrooper, pikeman, machineGunTeam, antiTankGun, tankDestroyer, mobileFlak
- info ram beats 3 of 15 land types: cannon, antiTankGun, mobileFlak
- info musketeer beats 10 of 15 land types: soldierTroop, rider, mercenary, ram, cannon, paratrooper, pikeman, machineGunTeam, antiTankGun, mobileFlak
- info dragoon beats 7 of 15 land types: archer, rider, ram, cannon, paratrooper, antiTankGun, mobileFlak
- info cannon beats 1 of 15 land types: mobileFlak
- info tank beats 13 of 15 land types: soldierTroop, archer, rider, mercenary, ram, musketeer, dragoon, cannon, paratrooper, pikeman, machineGunTeam, antiTankGun, mobileFlak
- info warship beats 2 of 3 water types: cruiser, flakCruiser
- info cruiser beats 0 of 3 water types
- info galleon beats 3 of 3 water types: warship, cruiser, flakCruiser
- info flakCruiser beats 0 of 3 water types
- info fighter beats 0 of 3 air types
- info bomber beats 0 of 3 air types
- info patrolBomber beats 0 of 3 air types
- info paratrooper beats 4 of 15 land types: ram, cannon, antiTankGun, mobileFlak
- ok   pikeman beats 9 of 15 land types: knight, rider, ram, dragoon, cannon, paratrooper, machineGunTeam, antiTankGun, mobileFlak
- ok   machineGunTeam beats 6 of 15 land types: rider, dragoon, cannon, paratrooper, antiTankGun, mobileFlak
- ok   antiTankGun beats 2 of 15 land types: cannon, mobileFlak
- ok   tankDestroyer beats 9 of 15 land types: rider, ram, dragoon, cannon, tank, paratrooper, machineGunTeam, antiTankGun, mobileFlak
- ok   mobileFlak beats 0 of 15 land types
- ok   attackHelicopter beats 0 of 3 air types

## One-sided pairs (no engagement)

A pair in which only one side can hit is no fight (check (b) counts engagements): fighter hits knight; fighter hits soldierTroop; fighter hits archer; fighter hits rider; fighter hits mercenary; fighter hits ram; fighter hits musketeer; fighter hits dragoon; fighter hits cannon; fighter hits tank; fighter hits warship; fighter hits cruiser; fighter hits galleon; fighter hits bomber; fighter hits patrolBomber; fighter hits paratrooper; fighter hits pikeman; fighter hits machineGunTeam; fighter hits antiTankGun; fighter hits tankDestroyer; fighter hits attackHelicopter; bomber hits knight; bomber hits soldierTroop; bomber hits archer; bomber hits rider; bomber hits mercenary; bomber hits ram; bomber hits musketeer; bomber hits dragoon; bomber hits cannon; bomber hits tank; bomber hits warship; bomber hits cruiser; bomber hits galleon; bomber hits paratrooper; bomber hits pikeman; bomber hits machineGunTeam; bomber hits antiTankGun; bomber hits tankDestroyer; patrolBomber hits knight; patrolBomber hits soldierTroop; patrolBomber hits archer; patrolBomber hits rider; patrolBomber hits mercenary; patrolBomber hits ram; patrolBomber hits musketeer; patrolBomber hits dragoon; patrolBomber hits cannon; patrolBomber hits tank; patrolBomber hits warship; patrolBomber hits cruiser; patrolBomber hits galleon; patrolBomber hits paratrooper; patrolBomber hits pikeman; patrolBomber hits machineGunTeam; patrolBomber hits antiTankGun; patrolBomber hits tankDestroyer; attackHelicopter hits knight; attackHelicopter hits soldierTroop; attackHelicopter hits archer; attackHelicopter hits rider; attackHelicopter hits mercenary; attackHelicopter hits ram; attackHelicopter hits musketeer; attackHelicopter hits dragoon; attackHelicopter hits cannon; attackHelicopter hits tank; attackHelicopter hits warship; attackHelicopter hits cruiser; attackHelicopter hits galleon; attackHelicopter hits paratrooper; attackHelicopter hits pikeman; attackHelicopter hits machineGunTeam; attackHelicopter hits antiTankGun; attackHelicopter hits tankDestroyer.

## Verdict

- engagement: (a) holds, (b) holds
- reach stride 1: (a) holds, (b) holds
- reach stride 2: (a) holds, (b) holds

RESULT PASS

