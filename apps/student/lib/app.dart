import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import 'choices.dart';
import 'screens/choice_step.dart';
import 'screens/class_step.dart';
import 'screens/school_step.dart';
import 'screens/timetable_screen.dart';
import 'student.dart';

/// 처음에는 학교 코드, 반, 이동수업을 차례로 정하고, 그다음부터는 바로 시간표를 보여준다.
class StudentApp extends StatelessWidget {
  const StudentApp({super.key, required this.student});

  final Student student;

  @override
  Widget build(BuildContext context) => StudentScope(
    student: student,
    child: MaterialApp(
      title: 'Uranus School',
      debugShowCheckedModeBanner: false,
      theme: uranusTheme(),
      locale: const Locale('ko'),
      supportedLocales: const [Locale('ko')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: student.profile == null
          ? const SchoolStep()
          : const TimetableScreen(),
    ),
  );
}

/// 화면들이 함께 쓰는 상태.
class StudentScope extends InheritedNotifier<Student> {
  const StudentScope({
    super.key,
    required Student student,
    required super.child,
  }) : super(notifier: student);

  static Student of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StudentScope>()!.notifier!;

  /// 바뀌어도 다시 그릴 필요가 없는 곳에서 쓴다.
  static Student read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<StudentScope>()!.notifier!;
}

/// 다른 화면을 연다. 보던 알림이 새 화면의 버튼을 가리지 않게 닫는다.
Future<void> openScreen(BuildContext context, Widget screen) {
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  return Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => screen));
}

/// 정하던 것을 끝내고 시간표를 보여준다. 뒤로 가기로 정하던 화면에 돌아가지 않는다.
void showTimetable(BuildContext context) => Navigator.of(context)
    .pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const TimetableScreen()),
      (_) => false,
    );

/// 저장한 것을 지웠으므로 처음부터 다시 정한다.
void showStart(BuildContext context) => Navigator.of(context)
    .pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const SchoolStep()),
      (_) => false,
    );

Future<void> openSchoolStep(BuildContext context) =>
    openScreen(context, const SchoolStep());

Future<void> openClassStep(BuildContext context, String code, School school) =>
    openScreen(context, ClassStep(code: code, school: school));

Future<void> openChoiceStep(BuildContext context, List<Group> groups) =>
    openScreen(context, ChoiceStep(groups: groups));
