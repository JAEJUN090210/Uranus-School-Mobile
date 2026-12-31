import 'dart:async';

import 'package:flutter/widgets.dart';

import '../data/week.dart';
import '../design/buttons.dart';
import '../design/marks.dart';

/// 연결이 끊겼다고 알리고, 저절로 다시 연결해 본다.
class Disconnected extends StatefulWidget {
  const Disconnected({
    super.key,
    required this.what,
    required this.at,
    required this.now,
    required this.retry,
  });

  /// 보여주는 것. "시간표를"처럼 조사까지 적는다.
  final String what;

  /// 보여주는 것을 받은 시각. 받아 둔 것이 없으면 null이다.
  final DateTime? at;
  final DateTime now;
  final Future<void> Function() retry;

  @override
  State<Disconnected> createState() => _DisconnectedState();
}

class _DisconnectedState extends State<Disconnected> {
  late final Timer _timer;
  bool _trying = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => widget.retry());
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  Future<void> _retry() async {
    setState(() => _trying = true);
    await widget.retry();
    if (mounted) setState(() => _trying = false);
  }

  @override
  Widget build(BuildContext context) => Callout(
    switch (widget.at) {
      null => '연결이 끊겼어요. 연결되면 저절로 다시 불러와요.',
      final at =>
        '연결이 끊겨서 ${receivedAt(at, widget.now)}에 받은 ${widget.what} 보여 드려요. 그사이 바뀌었을 수 있어요.',
    },
    action: AppButton(
      '다시 연결하기',
      tone: ButtonTone.strong,
      loading: _trying,
      onPressed: _retry,
    ),
  );
}
