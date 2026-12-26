import 'dart:async';

// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'music_device.dart';
import 'music_director.dart';

/// Around the whole app: gives the music its time, pauses it in the background and notes the first touch.
class MusicHost extends ConsumerStatefulWidget {
  const MusicHost({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<MusicHost> createState() => _MusicHostState();
}

class _MusicHostState extends ConsumerState<MusicHost> with WidgetsBindingObserver {
  static const _step = Duration(milliseconds: 100);

  late final MusicDirector _music = ref.read(musicProvider);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (ref.read(musicDeviceProvider) is SilentMusicDevice) return;
    WidgetsBinding.instance.addObserver(this);
    _music.load().then((_) {
      if (mounted) _timer = Timer.periodic(_step, (_) => _music.tick(_step));
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _music.setForeground(state == AppLifecycleState.resumed);

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(onPointerDown: (_) => _music.unlock(), child: widget.child);
}
