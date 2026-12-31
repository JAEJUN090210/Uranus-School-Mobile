import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import 'data/teacher.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/password_screen.dart';

/// 교사와 학교 관리자의 앱. 시간표와 공지를 보고, 공지를 쓰고, 수업을 교체한다.
class TeacherApp extends StatelessWidget {
  const TeacherApp({super.key, required this.teacher});

  final Teacher teacher;

  @override
  Widget build(BuildContext context) => TeacherScope(
    teacher: teacher,
    child: ListenableBuilder(
      listenable: teacher,
      builder: (context, _) => MaterialApp(
        // 단계가 바뀌면 열어 둔 화면을 모두 닫고 새로 시작한다.
        key: ObjectKey(teacher.phase),
        title: 'Uranus School',
        debugShowCheckedModeBanner: false,
        theme: uranusTheme(),
        locale: const Locale('ko'),
        supportedLocales: const [Locale('ko')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: switch (teacher.phase) {
          Checking() => const _Checking(),
          SignedOut(:final notice) => LoginScreen(notice: notice),
          PasswordNeeded() => const PasswordScreen(),
          Stuck(:final message) => _Stuck(message),
          SignedIn() => const HomeScreen(),
        },
      ),
    ),
  );
}

class TeacherScope extends InheritedWidget {
  const TeacherScope({super.key, required this.teacher, required super.child});

  final Teacher teacher;

  static Teacher of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<TeacherScope>()!.teacher;

  /// 로그인한 화면에서만 쓴다.
  static Session session(BuildContext context) =>
      (of(context).phase as SignedIn).session;

  @override
  bool updateShouldNotify(TeacherScope oldWidget) =>
      teacher != oldWidget.teacher;
}

/// 다른 화면을 연다. 보던 알림이 새 화면의 버튼을 가리지 않게 닫는다.
Future<T?> openScreen<T>(BuildContext context, Widget screen) {
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  return Navigator.of(context)
      .push(MaterialPageRoute<T>(builder: (_) => screen));
}

class _Checking extends StatelessWidget {
  const _Checking();

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(child: CircularProgressIndicator(semanticsLabel: '불러오는 중')),
  );
}

/// 로그인은 했지만 서버에 연결하지 못했다.
class _Stuck extends StatelessWidget {
  const _Stuck(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Entrance(
    title: '연결하지 못했어요',
    description: message,
    buttons: AppButton(
      '다시 연결하기',
      tone: ButtonTone.brand,
      size: ButtonSize.large,
      onPressed: TeacherScope.of(context).enter,
    ),
    children: const [],
  );
}
