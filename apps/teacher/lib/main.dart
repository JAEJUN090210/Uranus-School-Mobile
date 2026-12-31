import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import 'app.dart';
import 'data/teacher.dart';
import 'data/teacher_api.dart';
import 'data/token_store.dart';

/// 서버 주소. 배포용은 빌드할 때 반드시 정해야 한다.
/// 개발할 때는 에뮬레이터에서 이 컴퓨터의 서버를 쓴다.
const _server = String.fromEnvironment(
  'URANUS_API_URL',
  defaultValue: kReleaseMode ? '' : 'http://10.0.2.2:8080',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark);
  registerLicenses();
  final store = await DeviceStore.open();
  final api = TeacherApi(_server, http.Client(), const SecureTokenStore());
  final push = Push(store, const FirebasePush(), notices: false);
  final teacher = Teacher(store, api, push);
  await teacher.start();
  push.start().ignore();
  runApp(TeacherApp(teacher: teacher));
}
