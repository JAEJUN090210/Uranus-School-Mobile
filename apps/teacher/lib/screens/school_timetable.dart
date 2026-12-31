import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../app.dart';
import '../data/models.dart';
import '../data/teacher.dart';
import 'home_screen.dart';
import 'week_view.dart';

const _views = {Whose.schoolClass: '학급', Whose.teacher: '교사', Whose.room: '교실'};

/// 값과 이름. 학급의 값은 "1-2", 교사와 교실의 값은 id이다.
Map<String, String> _optionsOf(Directory directory, Whose whose) =>
    switch (whose) {
      Whose.schoolClass || Whose.student => {
        for (final (:grade, :number) in directory.classes)
          '$grade-$number': '$grade학년 $number반',
      },
      Whose.teacher => {
        for (final teacher in directory.teachers) teacher.id: teacher.name,
      },
      Whose.room => {for (final room in directory.rooms) room.id: room.name},
    };

Map<String, String> _targetOf(Whose whose, String value) {
  switch (whose) {
    case Whose.teacher:
      return {'teacherId': value};
    case Whose.room:
      return {'roomId': value};
    case Whose.schoolClass || Whose.student:
      final [grade, number] = value.split('-');
      return {'grade': grade, 'number': number};
  }
}

/// 같은 학교의 학급, 교사, 교실 시간표. 마지막에 본 것을 다음에도 보여준다.
class SchoolTimetable extends StatefulWidget {
  const SchoolTimetable({super.key, required this.frame, this.start});

  final Frame frame;

  /// 처음에 보여줄 날.
  final String? start;

  @override
  State<SchoolTimetable> createState() => _SchoolTimetableState();
}

class _SchoolTimetableState extends State<SchoolTimetable> {
  late final Session _session = TeacherScope.session(context);
  late Whose _whose;
  String? _value;

  @override
  void initState() {
    super.initState();
    final [name, ...rest] = (_session.viewTarget ?? '').split('|');
    _whose = Whose.values.asNameMap()[name] ?? Whose.schoolClass;
    _value = rest.firstOrNull;
  }

  void _change(Whose whose, String? value) {
    _session.viewTarget = '${whose.name}|${value ?? ''}';
    setState(() {
      _whose = whose;
      _value = value;
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _session.directory,
    builder: (context, _) {
      final directory = _session.directory.data;
      final error = _session.directory.error;
      final options = directory == null
          ? const <String, String>{}
          : _optionsOf(directory, _whose);
      final value = options.containsKey(_value)
          ? _value
          : options.keys.firstOrNull;
      final name = options[value] ?? '';
      return WeekView(
        frame: widget.frame,
        heading: '학교 시간표',
        guide: _session.me.admin
            ? '시간표 편성, 대강, 학교 설정은 PC의 교사용 앱에서 할 수 있어요.'
            : null,
        name: _whose == Whose.teacher && name.isNotEmpty ? '$name 선생님' : name,
        whose: _whose,
        target: value == null ? null : _targetOf(_whose, value),
        start: widget.start,
        tools: [
          Segments(
            options: _views,
            value: _whose,
            onChanged: (whose) => _change(whose, null),
          ),
          if (value != null)
            PickerBox(
              label: '${_views[_whose]} 고르기',
              options: options,
              value: value,
              onChanged: (next) => _change(_whose, next),
            ),
        ],
        empty: directory == null && error != null
            ? Callout(messageOf(error), tone: CalloutTone.critical)
            : directory != null && options.isEmpty
            ? const EmptyText('아직 볼 수 있는 시간표가 없어요.')
            : null,
      );
    },
  );
}
