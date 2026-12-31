import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../app.dart';
import '../data/models.dart';
import '../data/teacher.dart';
import 'request_messages.dart';
import 'swap_request_screen.dart';

/// 내 수업을 눌렀을 때 교체할지, 대강을 부탁할지 고른다. 대강은 여기에서 바로 신청한다.
class LessonActions extends StatefulWidget {
  const LessonActions({
    super.key,
    required this.screen,
    required this.day,
    required this.lesson,
  });

  /// 이 창을 띄운 화면. 창을 닫고 다른 화면을 열 때 쓴다.
  final BuildContext screen;
  final Day day;
  final Lesson lesson;

  @override
  State<LessonActions> createState() => _LessonActionsState();
}

class _LessonActionsState extends State<LessonActions> {
  late final Session _session = TeacherScope.session(context);
  final _reason = TextEditingController();
  String? _substitute;
  String? _error;
  bool _asking = false;
  bool _submitted = false;
  bool _pending = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _swap() {
    Navigator.of(context).pop();
    openScreen<void>(
      widget.screen,
      SwapRequestScreen(day: widget.day, lesson: widget.lesson),
    ).ignore();
  }

  Future<void> _submit() async {
    final substitute = _substitute;
    final reason = _reason.text.trim();
    setState(() => _submitted = true);
    if (substitute == null || reason.isEmpty || _pending) return;
    setState(() {
      _pending = true;
      _error = null;
    });
    try {
      final saved = await _session.act(
        'POST',
        '/teacher/requests/substitution',
        {
          'blockId': widget.lesson.id,
          'date': widget.lesson.movedFrom?.date ?? widget.day.date,
          'substituteId': substitute,
          'reason': reason,
        },
      );
      if (!mounted) return;
      final name = ChangeRequest.fromJson(saved! as Json).substitute?.name;
      showToast(context, '$name 선생님에게 대강을 부탁했어요');
      Navigator.of(context).pop();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _pending = false;
        _error = messageOf(error, requestMessages);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final lesson = widget.lesson;
    final place = placeOf(widget.day.date, lesson.period, lesson.length);
    return DialogBox(
      title: _asking ? '대강 신청' : '수업을 어떻게 바꿀까요?',
      children: [
        const SizedBox(height: 6),
        Words(
          '$place ${lesson.classes.join(', ')} ${textOf(lesson, Whose.teacher).title}',
          style: Fonts.t4.muted,
        ),
        const SizedBox(height: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: _asking ? 16 : 8,
          children: _asking ? _form() : _choices(),
        ),
      ],
    );
  }

  List<Widget> _choices() {
    final swappable = isSwappable(widget.day, widget.lesson, clock.now());
    return [
      AppButton(
        '다른 선생님과 교체',
        size: ButtonSize.large,
        onPressed: swappable ? _swap : null,
      ),
      AppButton(
        '다른 선생님에게 대강 부탁',
        size: ButtonSize.large,
        onPressed: () => setState(() => _asking = true),
      ),
      if (!swappable) Words('교체할 수 없는 수업이에요.', style: Fonts.t4.muted),
    ];
  }

  List<Widget> _form() {
    final directory = _session.directory.data;
    return [
      PickerField(
        label: '대신할 교사',
        options: {
          for (final teacher in directory?.teachers ?? const <Person>[])
            if (teacher.id != directory?.teacherId) teacher.id: teacher.name,
        },
        value: _substitute,
        onChanged: (id) => setState(() {
          _substitute = id;
          _error = null;
        }),
      ),
      FormBox(
        label: '사유',
        controller: _reason,
        maxLength: 200,
        prose: true,
        description: '대신할 선생님과 관리자에게만 보여요.',
        error: _submitted && _reason.text.trim().isEmpty ? '사유를 써 주세요.' : null,
        onChanged: (_) => setState(() => _error = null),
      ),
      if (_submitted && _substitute == null)
        const Callout('대신할 교사를 골라 주세요.', tone: CalloutTone.critical),
      if (_error case final error?) Callout(error, tone: CalloutTone.critical),
      ButtonRow([
        AppButton(
          '그만두기',
          onPressed: _pending ? null : () => Navigator.of(context).pop(),
        ),
        AppButton(
          '신청하기',
          tone: ButtonTone.brand,
          loading: _pending,
          onPressed: _submit,
        ),
      ]),
    ];
  }
}
