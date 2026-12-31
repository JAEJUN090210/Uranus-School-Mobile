import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

/// 오늘과 진행 중인 교시를 보여주기 위해 시각을 다시 읽는다.
class NowBuilder extends StatefulWidget {
  const NowBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  State<NowBuilder> createState() => _NowBuilderState();
}

class _NowBuilderState extends State<NowBuilder> {
  late final Timer _timer;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    void update() => setState(() {});
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => update());
    // 꺼 두었던 앱을 다시 열면 바로 고친다.
    _lifecycle = AppLifecycleListener(onResume: update);
  }

  @override
  void dispose() {
    _timer.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, clock.now());
}
