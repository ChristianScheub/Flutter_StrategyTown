/// What the missions of Frederick the Great's life share.
library;

import 'package:game_core/game_core.dart';

export '../army_kit.dart';
export '../powder_kit.dart';

/// Troops that hold a position do not let themselves be shot from it: once the trigger [struck] has fired, the group
/// [group] of the side [side] storms as long as a unit of the player stands near its [post], else it goes back there.
List<Order> sally(String side, String group, String struck, Area post) => [
      Order(side, const Assault(), groups: {group}, when: AllOf([
        Fired(struck),
        Units(area: Area(post.left - _near, post.top - _near, post.right + _near, post.bottom + _near)),
      ])),
      Order(side, Hold(post), groups: {group}, when: Fired(struck)),
    ];

/// How far from its post a group still goes after the player: further than any gun shoots.
const _near = 8;
