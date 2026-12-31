import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../app.dart';
import '../choices.dart';
import '../student.dart';

/// 학교, 반, 이동수업 과목 중 바꿀 것을 고른다.
class ChangeDialog extends StatefulWidget {
  const ChangeDialog({super.key, required this.screen, required this.groups});

  /// 이 창을 연 화면. 창을 닫은 뒤에 다음 화면을 연다.
  final BuildContext screen;

  /// 지금 보고 있는 주의 이동수업.
  final List<Group> groups;

  @override
  State<ChangeDialog> createState() => _ChangeDialogState();
}

class _ChangeDialogState extends State<ChangeDialog> {
  String? _error;
  bool _pending = false;

  void _leave(void Function(BuildContext screen) next) {
    Navigator.of(context).pop();
    if (widget.screen.mounted) next(widget.screen);
  }

  Future<void> _changeClass(Profile profile) async {
    setState(() {
      _pending = true;
      _error = null;
    });
    try {
      final school = await StudentScope.read(context).findSchool(profile.code);
      if (!mounted) return;
      _leave((screen) => openClassStep(screen, profile.code, school).ignore());
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _pending = false;
        _error = messageOf(error);
      });
    }
  }

  static Future<void> _forget(BuildContext screen) async {
    final sure = await confirm(
      screen,
      title: '저장한 내용을 지울까요?',
      text: '다시 보려면 학교 코드를 입력하고 반과 과목을 골라야 해요.',
      yes: '지우기',
    );
    if (!sure || !screen.mounted) return;
    showStart(screen);
    StudentScope.read(screen).forget();
  }

  @override
  Widget build(BuildContext context) {
    final profile = StudentScope.of(context).profile;
    if (profile == null) return const SizedBox.shrink();
    final groups = widget.groups;
    return DialogBox(
      title: '무엇을 바꿀까요?',
      children: [
        const SizedBox(height: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            if (_error case final error?)
              Callout(error, tone: CalloutTone.critical),
            _Row(
              label: '반',
              value: classLabel(profile.schoolClass),
              loading: _pending,
              onPressed: () => _changeClass(profile),
            ),
            if (groups.isNotEmpty)
              _Row(
                label: '이동수업 과목',
                value: groups
                    .map(
                      (group) =>
                          profile.choices[group.lessonId]?.label ?? group.name,
                    )
                    .join(', '),
                onPressed: () =>
                    _leave((screen) => openChoiceStep(screen, groups).ignore()),
              ),
            _Row(
              label: '학교',
              value: profile.school,
              onPressed: () =>
                  _leave((screen) => openSchoolStep(screen).ignore()),
            ),
            PushChoices(StudentScope.read(context).push),
            const Divider(height: 1, color: Palette.strokeWeak),
            ListenableBuilder(
              listenable: StudentScope.read(context).push,
              builder: (context, _) {
                final (:timetable, :notice) = StudentScope.read(context)
                    .push
                    .wanted;
                return Words(
                  [
                    '학교 코드와 고른 과목, 받아 둔 시간표와 공지는 이 휴대폰에만 있어요.',
                    if (timetable || notice) '알림을 받는 동안에는 학년과 반을 서버에 저장해요.',
                  ].join('\n'),
                  style: Fonts.t4.muted,
                );
              },
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                AppButton(
                  '저장한 내용 지우기',
                  size: ButtonSize.small,
                  onPressed: () => _leave((screen) => _forget(screen).ignore()),
                ),
                AppButton(
                  '라이선스',
                  size: ButtonSize.small,
                  onPressed: () => _leave(
                    (screen) => showLicensePage(
                      context: screen,
                      applicationName: 'Uranus School 학생용',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        AppButton('닫기', onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.value,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final String value;
  final VoidCallback onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 12,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Fonts.t3.muted),
            Words(value, style: Fonts.t5Bold),
          ],
        ),
      ),
      AppButton(
        '바꾸기',
        semanticLabel: '$label 바꾸기',
        size: ButtonSize.small,
        loading: loading,
        onPressed: onPressed,
      ),
    ],
  );
}
