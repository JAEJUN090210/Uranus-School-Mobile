import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../app.dart';
import '../choices.dart';
import '../student.dart';

/// 학년과 반을 고른다. 이동수업이 있으면 다음에 과목을 고른다.
class ClassStep extends StatefulWidget {
  const ClassStep({super.key, required this.code, required this.school});

  final String code;
  final School school;

  @override
  State<ClassStep> createState() => _ClassStepState();
}

class _ClassStepState extends State<ClassStep> {
  /// 같은 학교에서 보던 반.
  late final Profile? _current = switch (StudentScope.read(context).profile) {
    final profile? when profile.school == widget.school.name => profile,
    _ => null,
  };
  late SchoolClass? _picked = _current?.schoolClass;
  String? _error;
  bool _pending = false;

  Future<void> _submit() async {
    final picked = _picked;
    if (picked == null || _pending) return;
    setState(() {
      _pending = true;
      _error = null;
    });
    final student = StudentScope.read(context);
    try {
      final monday = currentMonday(clock.now());
      final week = await student.peekWeek(widget.code, picked, monday);
      if (!mounted) return;
      final current = _current;
      student.pickClass(
        Profile(
          code: widget.code,
          school: widget.school.name,
          schoolClass: picked,
          choices: current?.schoolClass == picked ? current!.choices : const {},
        ),
      );
      final groups = groupsOf(week);
      showTimetable(context);
      if (groups.isNotEmpty) openChoiceStep(context, groups).ignore();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _pending = false;
        _error = messageOf(error, const {
          'NOT_FOUND': '이 반의 시간표가 없어요. 반을 다시 골라 주세요.',
        });
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final classes = widget.school.classes;
    final grades = {for (final item in classes) item.grade};
    return Entrance(
      title: '몇 학년 몇 반인가요?',
      description: '${widget.school.name}의 시간표를 보여 드릴게요.',
      buttons: ButtonRow([
        AppButton(
          '이전',
          size: ButtonSize.large,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          '다음',
          tone: ButtonTone.brand,
          size: ButtonSize.large,
          loading: _pending,
          onPressed: _picked == null ? null : _submit,
        ),
      ]),
      children: [
        if (_error case final error?)
          Callout(error, tone: CalloutTone.critical),
        if (classes.isEmpty)
          Words('아직 등록된 반이 없어요. 나중에 다시 확인해 주세요.', style: Fonts.t5.muted),
        for (final grade in grades)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Text('$grade학년', style: Fonts.t5Bold),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final item in classes.where((c) => c.grade == grade))
                    Pill(
                      label: '${item.number}반',
                      semanticLabel: classLabel(item),
                      selected: item == _picked,
                      onTap: () => setState(() => _picked = item),
                    ),
                ],
              ),
            ],
          ),
      ],
    );
  }
}
