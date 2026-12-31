import 'dart:async';

import 'push.dart';

/// 테스트에서 쓰는 푸시 서비스.
class FakePush implements PushSource {
  /// Firebase 설정이 있는지.
  bool usable = true;

  /// 허용할지 물었을 때의 답.
  bool answer = true;
  bool permitted = false;
  bool online = true;
  int asked = 0;
  bool registeredNow = false;
  PushMessage? first;

  final _addresses = StreamController<String>.broadcast();
  final _received = StreamController<PushMessage>.broadcast();
  final _opened = StreamController<PushMessage>.broadcast();

  void receive(PushMessage message) => _received.add(message);
  void open(PushMessage message) => _opened.add(message);

  @override
  Future<bool> start() async => usable;

  @override
  Future<bool> allowed() async => permitted;

  @override
  Future<bool> ask() async {
    asked++;
    return permitted = answer;
  }

  @override
  Stream<String> get addresses => _addresses.stream;

  @override
  Future<void> register() async {
    registeredNow = true;
    _addresses.add('device-1');
  }

  @override
  Future<void> unregister() async {
    if (!online) throw StateError('끊김');
    registeredNow = false;
  }

  @override
  Stream<PushMessage> get received => _received.stream;

  @override
  Stream<PushMessage> get opened => _opened.stream;

  @override
  Future<PushMessage?> launched() async => first;
}
