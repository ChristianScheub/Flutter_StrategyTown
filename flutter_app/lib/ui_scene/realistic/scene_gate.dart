import 'package:flutter/widgets.dart';

import 'scene_support.dart';

/// Shows [builder] once the 3D engine runs, and [fallback] if it cannot start.
/// [onFallback] is called once with the reason. While the engine starts it shows
/// [loading] (a dark box by default), never the fallback, so the classic map
/// does not flash up first.
class SceneGate extends StatefulWidget {
  final WidgetBuilder builder;
  final WidgetBuilder fallback;
  final void Function(Object reason)? onFallback;
  final Widget loading;

  const SceneGate({
    super.key,
    required this.builder,
    required this.fallback,
    this.onFallback,
    this.loading = const ColoredBox(color: Color(0xFF0B1016), child: SizedBox.expand()),
  });

  @override
  State<SceneGate> createState() => _SceneGateState();
}

class _SceneGateState extends State<SceneGate> {
  bool _ready = false;
  Object? _failure;

  @override
  void initState() {
    super.initState();
    SceneSupport.ensure().then((_) {
      if (mounted) setState(() => _ready = true);
    }, onError: (Object e) {
      if (!mounted) return;
      setState(() => _failure = e);
      widget.onFallback?.call(e);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_failure != null) return widget.fallback(context);
    if (!_ready) return widget.loading;
    return widget.builder(context);
  }
}
