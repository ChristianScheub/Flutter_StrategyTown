import 'dart:async';

import 'package:game_core/game_core.dart';

/// What one move of the map is asked for: the target of a jump of the engine ([jump]), a tile asked into free view
/// ([focus]), or neither (the selection); [newSelection] brings a figure into view from anywhere.
typedef RevealAsk = ({Position? jump, Position? focus, bool newSelection});

/// When a map moves by itself so that what is selected stands free of the panels (both maps share it; each works out its
/// own move in [_run]). A burst of asks moves the map once, after the panels have slid into place; the player's own move
/// drops what waits; while a finger rests on the map nothing moves.
class RevealQueue {
  RevealQueue(this._run);

  final void Function(RevealAsk ask) _run;

  /// The map is moved this long after the last ask: the panel of a selection slides in, and the HUD measures it in its
  /// place only then.
  static const Duration delay = Duration(milliseconds: 200);

  Timer? _timer;
  Position? _jump, _focus;
  bool _newSelection = false, _waits = false;
  final Set<int> _pointers = {};

  /// The target of a jump that waits for its panels (null: none).
  Position? get waitingJump => _jump;

  /// Something is newly selected.
  void selected() {
    _newSelection = true;
    ask();
  }

  /// A panel changed its size (or another reason to look again).
  void ask() {
    if (_disposed) return;
    _timer?.cancel();
    _timer = Timer(delay, _fire);
  }

  /// A jump of the engine to [p].
  void show(Position p) {
    _jump = p;
    ask();
  }

  /// "Next unit" and the like: [p] is brought into free view, the selection may or may not change.
  void reveal(Position p) {
    _focus = p;
    selected();
  }

  /// The view is sent to [p] by the screen. True when a jump to the same place waits (that one flies there); a jump to
  /// another place replaces what waits.
  bool waitsFor(Position p) {
    if (p != _focus) _focus = null;
    if (_jump == null) return false;
    if (p == _jump) return true;
    playerMoved();
    return false;
  }

  /// The player moves the map (drag, pinch, keys, wheel, mini map): what waited to move it is dropped.
  void playerMoved() {
    _timer?.cancel();
    _waits = false;
    _newSelection = false;
    _jump = null;
    _focus = null;
  }

  void pointerDown(int pointer) => _pointers.add(pointer);

  void pointerGone(int pointer) {
    _pointers.remove(pointer);
    if (_pointers.isEmpty && _waits) {
      _waits = false;
      ask();
    }
  }

  void _fire() {
    if (_pointers.isNotEmpty) {
      _waits = true;
      return;
    }
    final asked = (jump: _jump, focus: _focus, newSelection: _newSelection);
    _jump = null;
    _focus = null;
    _newSelection = false;
    _run(asked);
  }

  bool _disposed = false;

  void dispose() {
    _disposed = true;
    _timer?.cancel();
  }
}
