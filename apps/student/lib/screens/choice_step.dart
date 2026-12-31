import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../app.dart';
import '../choices.dart';

/// 이동수업마다 듣는 과목을 고른다. 고른 과목은 이 휴대폰에만 저장한다.
class ChoiceStep extends StatefulWidget {
  const ChoiceStep({super.key, required this.groups});

  final List<Group> groups;

  @override
  State<ChoiceStep> createState() => _ChoiceStepState();
}

class _ChoiceStepState extends State<ChoiceStep> {
  /// 없어진 과목은 고르지 않은 것으로 시작한다.
  late final Choices _choices = () {
    final saved = StudentScope.read(context).profile?.choices ?? const {};
    return {
      for (final group in widget.groups)
        if (saved[group.lessonId] case final choice?
            when group.sections.any((item) => item.key == choice.key))
          group.lessonId: choice,
    };
  }();

  void _done() {
    StudentScope.read(context).choose(_choices);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => Entrance(
    title: '어떤 과목을 듣나요?',
    description: '이동수업에서 듣는 과목을 고르면 내 시간표에 맞춰 보여 드려요.',
    buttons: ButtonRow([
      AppButton(
        '나중에 고르기',
        size: ButtonSize.large,
        onPressed: () => Navigator.of(context).pop(),
      ),
      AppButton(
        '시간표 보기',
        tone: ButtonTone.brand,
        size: ButtonSize.large,
        onPressed: _choices.isEmpty ? null : _done,
      ),
    ]),
    children: [
      for (final group in widget.groups)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Words(group.name, style: Fonts.t5Bold),
            for (final (:key, :section) in group.sections)
              _pill(group, key, section),
          ],
        ),
    ],
  );

  Widget _pill(Group group, String key, Section section) {
    final detail = [
      if (section.teachers.isNotEmpty) section.teachers.join(', '),
      ?section.room,
    ].join(' · ');
    return Pill(
      label: section.subject,
      detail: detail.isEmpty ? null : detail,
      semanticLabel: [
        group.name,
        section.subject,
        if (detail.isNotEmpty) detail,
      ].join(' '),
      selected: _choices[group.lessonId]?.key == key,
      onTap: () => setState(
        () => _choices[group.lessonId] = (key: key, label: section.subject),
      ),
    );
  }
}
