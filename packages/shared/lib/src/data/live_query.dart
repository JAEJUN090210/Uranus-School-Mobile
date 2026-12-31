import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import 'store.dart';

const _checkEvery = Duration(minutes: 5);

/// 저장해 둔 내용을 먼저 보여주고, 앱으로 돌아올 때와 5분마다 바뀌었는지 확인한다.
/// 받을 때마다 다시 저장하므로 연결이 끊겨도 마지막 내용을 볼 수 있다. [saved]가 없으면 열려 있는 동안만 기억한다.
class LiveQuery<T> extends ChangeNotifier {
  LiveQuery({
    required this.name,
    this.saved,
    required this.fetch,
    required this.read,
    this.isFinal,
    this.onChanged,
  }) {
    final last = saved?.load(name);
    if (last != null) {
      try {
        _keep(last.json, last.at);
      } on Object {
        // 예전 버전이 저장한 내용이면 새로 받는다.
      }
    }
    _timer = Timer.periodic(_checkEvery, (_) => _check());
    _lifecycle = AppLifecycleListener(onResume: _check);
    refresh();
  }

  /// 저장할 때 쓰는 이름.
  final String name;
  final SavedAnswers? saved;
  final Future<Object?> Function() fetch;
  final T Function(Object? json) read;

  /// 다시 물어도 소용없는 오류인지. 그러면 저절로 확인하지 않는다.
  final bool Function(Object error)? isFinal;

  /// 보여주던 내용과 다른 내용을 받았을 때 부른다.
  final void Function()? onChanged;

  late final Timer _timer;
  late final AppLifecycleListener _lifecycle;
  Future<void>? _running;
  bool _disposed = false;
  String? _text;

  T? data;

  /// data를 서버에서 받은 시각.
  DateTime? receivedAt;
  Object? error;

  void _keep(Object? json, DateTime at) {
    data = read(json);
    _text = jsonEncode(json);
    receivedAt = at;
  }

  void _check() {
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != null && state != AppLifecycleState.resumed) return;
    final reason = error;
    if (reason != null && (isFinal?.call(reason) ?? false)) return;
    refresh();
  }

  /// 이미 확인하고 있으면 그 결과를 함께 기다린다.
  Future<void> refresh() =>
      _running ??= _load().whenComplete(() => _running = null);

  Future<void> _load() async {
    try {
      final json = await fetch();
      if (_disposed) return;
      final before = _text;
      _keep(json, clock.now());
      error = null;
      saved?.save(name, json);
      if (before != null && before != _text) onChanged?.call();
    } on Object catch (reason) {
      if (_disposed) return;
      error = reason;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer.cancel();
    _lifecycle.dispose();
    super.dispose();
  }
}
