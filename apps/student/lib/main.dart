import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import 'app.dart';
import 'student.dart';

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
  final push = Push(store, const FirebasePush());
  final student = Student(store, StudentApi(_server, http.Client()), push);
  push.start().ignore();
  runApp(StudentApp(student: student));
}
