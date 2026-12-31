import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 이 휴대폰의 저장 공간.
abstract interface class Store {
  String? get(String key);
  void set(String key, String value);
  void remove(String key);
  Iterable<String> get keys;
}

/// 앱을 껐다 켜도 남는 저장 공간.
class DeviceStore implements Store {
  DeviceStore._(this._preferences);

  final SharedPreferencesWithCache _preferences;

  static Future<DeviceStore> open() async => DeviceStore._(
    await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(),
    ),
  );

  @override
  String? get(String key) => _preferences.getString(key);

  // 읽을 때는 메모리의 값을 쓰므로 저장이 끝나기를 기다리지 않는다.
  @override
  void set(String key, String value) =>
      _preferences.setString(key, value).ignore();

  @override
  void remove(String key) => _preferences.remove(key).ignore();

  @override
  Iterable<String> get keys => _preferences.keys;
}

/// 테스트에서 쓰는 저장 공간.
class MemoryStore implements Store {
  final Map<String, String> values = {};

  @override
  String? get(String key) => values[key];

  @override
  void set(String key, String value) => values[key] = value;

  @override
  void remove(String key) => values.remove(key);

  @override
  Iterable<String> get keys => values.keys;
}

/// 저장한 내용이 없거나 망가졌으면 null이다.
T? readJson<T>(Store store, String key, T Function(dynamic json) read) {
  final text = store.get(key);
  if (text == null) return null;
  try {
    return read(jsonDecode(text));
  } on Object {
    // 예전 버전이 다른 모양으로 저장했을 수 있다.
    return null;
  }
}

/// 마지막으로 받은 자료. at은 서버에서 받은 시각이다.
typedef Saved = ({DateTime at, Object? json});

/// 연결이 끊겨도 볼 수 있게 마지막으로 받은 자료를 저장한다.
/// 주마다 하나씩 쌓이므로 [max]개를 넘으면 오래된 것부터 지운다.
class SavedAnswers {
  const SavedAnswers(this._store, this._prefix, {this.max = 40});

  final Store _store;
  final String _prefix;
  final int max;

  List<String> get _keys =>
      _store.keys.where((key) => key.startsWith(_prefix)).toList();

  Saved? _read(String key) => readJson(
    _store,
    key,
    (json) => (
      at: DateTime.fromMillisecondsSinceEpoch((json as Map)['at'] as int),
      json: json['data'],
    ),
  );

  Saved? load(String name) => _read('$_prefix$name');

  void save(String name, Object? json) {
    final at = clock.now().millisecondsSinceEpoch;
    _store.set('$_prefix$name', jsonEncode({'at': at, 'data': json}));
    final keys = _keys;
    if (keys.length <= max) return;
    final times = {
      for (final key in keys) key: _read(key)?.at.millisecondsSinceEpoch ?? 0,
    };
    keys.sort((a, b) => times[b]!.compareTo(times[a]!));
    keys.skip(max).forEach(_store.remove);
  }

  void clear() => _keys.forEach(_store.remove);
}
