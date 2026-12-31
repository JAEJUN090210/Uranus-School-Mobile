import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'notice.dart';
import 'store.dart';

/// 읽었는지는 서버에 보내지 않고 이 휴대폰에만 저장한다. 고친 공지는 다시 읽지 않은 것이 된다.
class ReadNotices extends ChangeNotifier {
  ReadNotices(this._store, this._key);

  final Store _store;
  final String _key;

  Map<String, String> get _marks =>
      readJson(
        _store,
        _key,
        (json) => (json as Map).cast<String, String>().map(MapEntry.new),
      ) ??
      {};

  bool isRead(Notice notice) =>
      notice.mine || _marks[notice.id] == notice.stamp;

  int unread(List<Notice>? notices) {
    final marks = _marks;
    return (notices ?? const [])
        .where((item) => !item.mine && marks[item.id] != item.stamp)
        .length;
  }

  void markRead(Notice notice, List<Notice> all) {
    if (isRead(notice)) return;
    final marks = _marks;
    // 지워진 공지의 기록이 쌓이지 않게 지금 있는 것만 남긴다.
    final kept = {
      for (final item in all) item.id: ?marks[item.id],
      notice.id: notice.stamp,
    };
    _store.set(_key, jsonEncode(kept));
    notifyListeners();
  }

  void clear() {
    _store.remove(_key);
    notifyListeners();
  }
}
