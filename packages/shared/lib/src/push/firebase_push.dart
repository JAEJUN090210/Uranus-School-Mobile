import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'push.dart';

/// Firebase로 받는 푸시 알림. 기기의 주소는 Firebase 설치 ID이다.
class FirebasePush implements PushSource {
  const FirebasePush();

  static FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  /// Firebase 설정 파일이 없거나 Google Play 서비스가 없는 휴대폰이면 쓰지 않는다.
  @override
  Future<bool> start() async {
    try {
      await Firebase.initializeApp();
      return await _messaging.isSupported();
    } on Object {
      return false;
    }
  }

  static bool _isAllowed(NotificationSettings settings) =>
      switch (settings.authorizationStatus) {
        AuthorizationStatus.authorized ||
        AuthorizationStatus.provisional => true,
        _ => false,
      };

  @override
  Future<bool> allowed() async =>
      _isAllowed(await _messaging.getNotificationSettings());

  @override
  Future<bool> ask() async => _isAllowed(await _messaging.requestPermission());

  @override
  Stream<String> get addresses => _messaging.onRegistered;

  @override
  Future<void> register() => _messaging.register();

  @override
  Future<void> unregister() => _messaging.unregister();

  static PushMessage _read(RemoteMessage message) =>
      PushMessage.fromData(message.notification?.title ?? '', message.data);

  @override
  Stream<PushMessage> get received => FirebaseMessaging.onMessage.map(_read);

  @override
  Stream<PushMessage> get opened =>
      FirebaseMessaging.onMessageOpenedApp.map(_read);

  @override
  Future<PushMessage?> launched() async =>
      switch (await _messaging.getInitialMessage()) {
        final message? => _read(message),
        null => null,
      };
}
