import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared/shared.dart';

import 'models.dart';
import 'teacher_api.dart';

/// 지금 보여줄 단계. 바뀌면 화면을 처음부터 다시 연다.
sealed class Phase {
  const Phase();
}

/// 로그인을 확인하고 있다.
class Checking extends Phase {
  const Checking();
}

/// notice는 로그아웃된 이유이다.
class SignedOut extends Phase {
  const SignedOut([this.notice]);

  final String? notice;
}

/// 임시 비밀번호로 로그인해서 새 비밀번호를 정해야 한다.
class PasswordNeeded extends Phase {
  const PasswordNeeded();
}

/// 로그인했지만 누구인지 받지 못했다.
class Stuck extends Phase {
  const Stuck(this.message);

  final String message;
}

class SignedIn extends Phase {
  SignedIn(this.session);

  final Session session;
}

const _me = 'teacher-me';
const _code = 'teacher-school-code';
const _answers = 'teacher-answer:';

/// 교사용 앱의 상태.
class Teacher extends ChangeNotifier {
  Teacher(this._store, this._api, this.push);

  final Store _store;
  final TeacherApi _api;
  final Push push;
  Phase _phase = const Checking();

  Phase get phase => _phase;

  /// 마지막으로 로그인한 학교 코드.
  String get schoolCode => _store.get(_code) ?? '';

  void _show(Phase next) {
    if (_phase case SignedIn(:final session)) session.dispose();
    _phase = next;
    // 로그인이 끝나면 서버는 등록을 지우지만, 연결이 끊겼을 수 있으므로 휴대폰에서도 없앤다.
    switch (next) {
      case SignedIn(:final session):
        push.connect(session.saveDevice);
      case SignedOut():
        push.disconnect().ignore();
      case Checking() || PasswordNeeded() || Stuck():
    }
    notifyListeners();
  }

  void _clear() {
    _store.keys
        .where(
          (key) =>
              key == _me ||
              key.startsWith(_answers) ||
              key.startsWith(_viewTarget),
        )
        .toList()
        .forEach(_store.remove);
  }

  /// 저장된 로그인을 이어 간다. 누구인지 저장해 두었으면 연결을 기다리지 않고 바로 보여준다.
  Future<void> start() async {
    final me = readJson(_store, _me, (json) => Me.fromJson(json as Json));
    if (!await _api.hasLogin()) {
      _clear();
      return _show(const SignedOut());
    }
    if (me == null) return enter();
    _open(me);
    unawaited(_recheck(me));
  }

  void _open(Me me) => _show(SignedIn(Session._(me, _store, _api, _fail)));

  /// 이름이나 역할이 바뀌었으면 새로 연다.
  Future<void> _recheck(Me before) async {
    try {
      final json = await _api.request('GET', '/auth/me');
      final me = _remember(json);
      final phase = _phase;
      if (phase is SignedIn &&
          phase.session.me.id == before.id &&
          (me.name != before.name ||
              me.admin != before.admin ||
              me.school != before.school)) {
        _open(me);
      }
    } on Object catch (error) {
      if (error is SessionExpired) _fail(error);
    }
  }

  Me _remember(Object? json) {
    _store.set(_me, jsonEncode(json));
    final me = Me.fromJson(json! as Json);
    // 학교 코드가 다시 발급됐으면 새 코드로 바꿔 둔다.
    _store.set(_code, me.schoolCode);
    return me;
  }

  /// 로그인한 사람을 확인하고 첫 화면을 연다.
  Future<void> enter() async {
    _show(const Checking());
    try {
      final json = await _api.request('GET', '/auth/me');
      if ((json! as Json)['mustChangePassword'] as bool) {
        return _show(const PasswordNeeded());
      }
      _open(_remember(json));
    } on SessionExpired catch (error) {
      _fail(error);
    } on Object catch (error) {
      _show(Stuck(messageOf(error)));
    }
  }

  Future<void> login(String code, String loginId, String password) async {
    final mustChange = await _api.login(code, loginId, password);
    _store.set(_code, code);
    if (mustChange) return _show(const PasswordNeeded());
    await enter();
  }

  Future<void> changePassword(String current, String next) async {
    try {
      await _api.changePassword(current, next);
    } on SessionExpired catch (error) {
      return _fail(error);
    }
    await enter();
  }

  void _fail(SessionExpired error) {
    if (_phase is SignedOut) return;
    _clear();
    _show(SignedOut(messageOf(error)));
  }

  Future<void> logout() async {
    _clear();
    _show(const Checking());
    await _api.logout();
    _show(const SignedOut());
  }

  @override
  void dispose() {
    if (_phase case SignedIn(:final session)) session.dispose();
    push.dispose();
    super.dispose();
  }
}

const _viewTarget = 'view-target:';

/// 로그인한 동안의 자료.
class Session {
  Session._(this.me, this._store, this._api, this._expired)
    : _saved = SavedAnswers(_store, '$_answers${me.id}:'),
      reads = ReadNotices(_store, 'notices-read:${me.id}');

  final Me me;
  final Store _store;
  final TeacherApi _api;
  final void Function(SessionExpired error) _expired;
  final SavedAnswers _saved;
  final ReadNotices reads;
  final _open = <LiveQuery<Object?>>{};

  Future<Object?> _guard(Future<Object?> sending) async {
    try {
      return await sending;
    } on SessionExpired catch (error) {
      _expired(error);
      rethrow;
    }
  }

  /// 바꾸는 요청. 끝나면 열려 있는 자료를 모두 새로 받는다.
  Future<Object?> act(String method, String path, [Object? body]) async {
    try {
      return await _guard(_api.request(method, path, body: body));
    } finally {
      // 거절됐으면 그사이 바뀐 것이 있을 수 있으므로 그때도 새로 받는다.
      await refreshAll();
    }
  }

  /// 이 로그인으로 푸시 알림을 받는다. 로그아웃하면 서버가 등록을 지운다.
  Future<void> saveDevice(String address, PushWanted wanted) => _guard(
    _api.request(
      'PUT',
      '/teacher/device',
      body: {'address': address, 'timetable': wanted.timetable},
    ),
  );

  /// 열려 있는 자료를 모두 새로 받는다.
  Future<void> refreshAll() =>
      Future.wait([for (final query in _open.toList()) query.refresh()]);

  Future<Object?> _get(String path, Map<String, String> query) =>
      _guard(_api.request('GET', path, query: query));

  LiveQuery<T> _query<T>(
    String path,
    T Function(Object? json) read, {
    Map<String, String> query = const {},
    bool save = true,
    VoidCallback? onChanged,
  }) {
    final opened = LiveQuery<T>(
      name: '$path?${Uri(queryParameters: query.isEmpty ? null : query).query}',
      saved: save ? _saved : null,
      fetch: () => _get(path, query),
      read: read,
      onChanged: onChanged,
    );
    _open.add(opened);
    return opened;
  }

  /// 화면을 닫을 때 부른다.
  void close(LiveQuery<Object?>? query) {
    if (query == null || !_open.remove(query)) return;
    query.dispose();
  }

  late final directory = _query(
    '/teacher/directory',
    (json) => Directory.fromJson(json! as Json),
  );

  /// 이번 학기의 모든 공지.
  late final notices = _query(
    '/teacher/notices',
    (json) => [for (final item in json! as List) Notice.fromJson(item as Json)],
  );

  static List<Swap> _swaps(Object? json) => [
    for (final item in json! as List) Swap.fromJson(item as Json),
  ];

  /// 내가 요청했거나 받은 교체. 지난 내용으로 답하지 않도록 저장하지 않는다.
  late final swaps = _query('/teacher/swaps', _swaps, save: false);

  /// 학교의 모든 교체. 관리자에게만 있다.
  late final allSwaps = me.admin
      ? _query('/admin/swaps', _swaps, save: false)
      : null;

  static List<ChangeRequest> _requests(Object? json) => [
    for (final item in json! as List) ChangeRequest.fromJson(item as Json),
  ];

  /// 내가 신청했거나 부탁받은 대강과 보강.
  late final requests = _query('/teacher/requests', _requests, save: false);

  /// 학교의 모든 대강과 보강의 신청. 관리자에게만 있다.
  late final allRequests = me.admin
      ? _query('/admin/requests', _requests, save: false)
      : null;

  /// 교체와 신청의 목록에 필요한 자료.
  late final _changes = [swaps, requests, ?allSwaps, ?allRequests];
  late final Listenable changes = Listenable.merge([..._changes, directory]);

  Object? get changesError =>
      _changes.map((query) => query.error).nonNulls.firstOrNull;

  Future<void> refreshChanges() =>
      Future.wait([for (final query in _changes) query.refresh()]);

  /// 최근에 요청한 것부터 섞는다. 아직 다 받지 못했으면 null이다.
  static List<ChangeItem>? _merge(
    List<Swap>? swaps,
    List<ChangeRequest>? requests,
  ) => swaps == null || requests == null
      ? null
      : ([
          ...swaps.map(ChangeItem.ofSwap),
          ...requests.map(ChangeItem.ofRequest),
        ]..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

  /// 내가 요청했거나 받은 교체와 신청.
  List<ChangeItem>? get myItems => _merge(swaps.data, requests.data);

  /// 학교의 모든 교체와 신청. 관리자에게만 있다.
  List<ChangeItem>? get allItems => _merge(allSwaps?.data, allRequests?.data);

  /// target은 누구의 시간표인지 정한다. 비어 있으면 본인이다.
  LiveQuery<Week> openWeek(
    Map<String, String> target,
    String monday, {
    VoidCallback? onChanged,
  }) => _query(
    '/teacher/timetable',
    (json) => Week.fromJson(json! as Json),
    query: {...target, 'date': monday},
    onChanged: onChanged,
  );

  /// 로그인한 교사가 빠지거나 대신하는 그 주의 대강.
  LiveQuery<List<Substitution>> openSubstitutions(String monday) => _query(
    '/teacher/substitutions',
    (json) => [
      for (final item in json! as List) Substitution.fromJson(item as Json),
    ],
    query: {'from': monday, 'to': addDays(monday, 4)},
  );

  /// 로그인한 교사가 그 주에 하는 보강.
  LiveQuery<List<Makeup>> openMakeups(String monday) => _query(
    '/teacher/makeups',
    (json) => [for (final item in json! as List) Makeup.fromJson(item as Json)],
    query: {'from': monday, 'to': addDays(monday, 4)},
  );

  /// 내 수업과 바꿀 수 있는 수업들.
  LiveQuery<List<SwapOption>> openOptions(Lesson lesson, String date) => _query(
    '/teacher/swaps/options',
    (json) => [
      for (final item in json! as List) SwapOption.fromJson(item as Json),
    ],
    query: {'blockId': lesson.id, 'date': date},
    save: false,
  );

  /// 내가 답해야 하는 요청의 수. 관리자는 승인할 요청도 센다.
  int get awaiting {
    final teacherId = directory.data?.teacherId;
    final received = (myItems ?? const []).where(
      (item) =>
          item.status == RequestStatus.peerPending &&
          item.peer?.id == teacherId,
    );
    final approving = (allItems ?? const []).where(
      (item) => item.status == RequestStatus.adminPending,
    );
    return received.length + approving.length;
  }

  /// 마지막에 본 학교 시간표. "teacher|id"처럼 적는다.
  String? get viewTarget => _store.get('$_viewTarget${me.id}');
  set viewTarget(String? value) =>
      _store.set('$_viewTarget${me.id}', value ?? '');

  void dispose() {
    for (final query in _open.toList()) {
      query.dispose();
    }
    _open.clear();
    reads.dispose();
  }
}
