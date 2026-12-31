import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../data/store.dart';

/// 알림을 누르면 열 곳. 이름은 서버가 정한 값과 같다.
enum PushPlace {
  /// date가 있는 주의 시간표.
  week('WEEK'),

  /// 교체와 신청의 목록.
  requests('REQUESTS'),
  notice('NOTICE');

  const PushPlace(this.code);

  final String code;
}

class PushMessage {
  const PushMessage({
    required this.title,
    required this.place,
    this.date,
    this.noticeId,
  });

  /// 모르는 곳이면 시간표를 연다.
  PushMessage.fromData(this.title, Map<String, dynamic> data)
    : place = PushPlace.values.firstWhere(
        (place) => place.code == data['open'],
        orElse: () => PushPlace.week,
      ),
      date = data['date'] as String?,
      noticeId = data['noticeId'] as String?;

  final String title;
  final PushPlace place;
  final String? date;
  final String? noticeId;
}

/// 푸시 알림을 주고받는 서비스.
abstract interface class PushSource {
  /// 이 앱과 휴대폰에서 쓸 수 있는지.
  Future<bool> start();

  /// 휴대폰이 이 앱의 알림을 허용하는지.
  Future<bool> allowed();

  /// 허용할지 묻는다. 이미 답했으면 묻지 않고 그 답을 돌려준다.
  Future<bool> ask();

  /// 이 기기의 주소. register를 부를 때마다, 그리고 주소가 바뀔 때 온다.
  Stream<String> get addresses;
  Future<void> register();
  Future<void> unregister();

  /// 앱을 보고 있을 때 온 알림. 휴대폰은 따로 표시하지 않는다.
  Stream<PushMessage> get received;

  /// 누른 알림.
  Stream<PushMessage> get opened;

  /// 앱을 켠 알림.
  Future<PushMessage?> launched();
}

/// 받을 알림.
typedef PushWanted = ({bool timetable, bool notice});

typedef PushSend = Future<void> Function(String address, PushWanted wanted);

const _settings = 'push-settings';
const _asked = 'push-asked';
const _registered = 'push-registered';

/// 이 휴대폰의 푸시 알림. 받을 사람이 정해지고 허용했을 때만 기기를 등록한다.
class Push extends ChangeNotifier {
  Push(this._store, this._source, {this.notices = true});

  final Store _store;
  final PushSource _source;

  /// 공지 알림이 있는 앱인지.
  final bool notices;

  final _received = StreamController<PushMessage>.broadcast();
  AppLifecycleListener? _lifecycle;
  Future<void> _last = Future.value();
  bool _ready = false;
  bool _allowed = false;
  bool _blocked = false;
  PushSend? _send;
  String? _address;
  PushMessage? _opened;
  (PushSend, String, PushWanted)? _sent;
  DateTime? _sentAt;

  /// 쓸 수 없으면 설정을 보여주지 않는다.
  bool get available => _ready;

  /// 켜려고 했지만 휴대폰이 막고 있는지.
  bool get blocked => _blocked;

  Stream<PushMessage> get received => _received.stream;

  /// 실제로 받고 있는 알림.
  PushWanted get wanted {
    if (!_allowed) return (timetable: false, notice: false);
    final saved = readJson(_store, _settings, (json) => json as Map);
    return (
      timetable: saved?['timetable'] as bool? ?? true,
      notice: notices && (saved?['notice'] as bool? ?? true),
    );
  }

  bool get _none => !wanted.timetable && !wanted.notice;

  Future<void> start() async {
    if (!await _source.start()) return;
    _ready = true;
    _source.addresses.listen((address) {
      _address = address;
      _register().ignore();
    }, onError: (_) {});
    _source.received.listen(_received.add);
    _source.opened.listen(_open);
    _lifecycle = AppLifecycleListener(onResume: () => _sync().ignore());
    final launched = await _source.launched();
    if (launched != null) _open(launched);
    await _sync();
  }

  void _open(PushMessage message) {
    _opened = message;
    notifyListeners();
  }

  /// 누른 알림을 한 번만 꺼낸다.
  PushMessage? take() {
    final message = _opened;
    _opened = null;
    return message;
  }

  /// 받을 사람이 정해졌거나 바뀌었다. send는 그 사람의 기기로 서버에 등록한다.
  void connect(PushSend send) {
    _send = send;
    _sync().ignore();
  }

  /// 받을 사람이 없어졌다. remove는 서버에서 등록을 지운다.
  Future<void> disconnect([
    Future<void> Function(String address)? remove,
  ]) async {
    _send = null;
    _sent = null;
    final address = _address;
    if (remove != null && address != null) {
      try {
        await remove(address);
      } on Object {
        // 아래에서 기기의 등록을 없애면 서버도 다음에 보낼 때 지운다.
      }
    }
    await _sync();
  }

  /// 알림을 켜거나 끈다.
  Future<void> change(PushWanted next) async {
    _store.set(
      _settings,
      jsonEncode({'timetable': next.timetable, 'notice': next.notice}),
    );
    final any = next.timetable || next.notice;
    if (any && !_allowed) _allowed = await _source.ask();
    _blocked = any && !_allowed;
    notifyListeners();
    await _sync();
  }

  /// 고른 것을 모두 잊는다.
  void forget() {
    _store
      ..remove(_settings)
      ..remove(_asked);
    _blocked = false;
  }

  /// 한 번에 하나씩 맞춘다.
  Future<void> _sync() =>
      _last = _last.then((_) => _match()).catchError((Object _) {});

  /// 기기의 등록을 지금 상태에 맞춘다. 하지 못했으면 앱으로 돌아올 때 다시 한다.
  Future<void> _match() async {
    if (!_ready) return;
    if (_send == null) return _leave();
    if (_store.get(_asked) == null) {
      _store.set(_asked, '1');
      _allowed = await _source.ask();
    } else {
      _allowed = await _source.allowed();
    }
    if (_allowed) _blocked = false;
    notifyListeners();
    if (_none) {
      final address = _address;
      if (address != null) await _send?.call(address, wanted);
      return _leave();
    }
    if (_address == null) return _source.register();
    await _register();
  }

  Future<void> _register() async {
    final send = _send;
    final address = _address;
    if (send == null || address == null || _none) return;
    final now = clock.now();
    final next = (send, address, wanted);
    final last = _sentAt;
    // 앱을 켜 둔 채 쓰면 하루에 한 번만 다시 등록한다.
    if (_sent == next &&
        last != null &&
        now.difference(last) < const Duration(days: 1)) {
      return;
    }
    _sent = next;
    _sentAt = now;
    _store.set(_registered, '1');
    try {
      await send(address, wanted);
    } on Object {
      _sent = null;
    }
  }

  /// 연결이 끊겨 없애지 못했으면 앱을 다시 켤 때 없앤다.
  Future<void> _leave() async {
    _sent = null;
    if (_store.get(_registered) == null) return;
    await _source.unregister();
    _address = null;
    _store.remove(_registered);
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    _received.close().ignore();
    super.dispose();
  }
}
