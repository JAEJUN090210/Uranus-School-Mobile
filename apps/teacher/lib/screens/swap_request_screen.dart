import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../app.dart';
import '../data/models.dart';
import '../data/teacher.dart';
import '../leave_guard.dart';
import 'request_messages.dart';
import 'week_view.dart';

/// 우리 반 시간표에서 바꿀 수업을 고르고, 사유를 적어 상대 교사에게 요청한다.
class SwapRequestScreen extends StatefulWidget {
  const SwapRequestScreen({super.key, required this.day, required this.lesson});

  /// 바꾸려는 내 수업.
  final Day day;
  final Lesson lesson;

  @override
  State<SwapRequestScreen> createState() => _SwapRequestScreenState();
}

class _SwapRequestScreenState extends State<SwapRequestScreen> {
  late final Session _session = TeacherScope.session(context);
  late final _options = _session.openOptions(widget.lesson, widget.day.date);
  late String _monday = currentMonday(DateTime.parse(widget.day.date));
  late LiveQuery<Week> _week = _openWeek();
  final _reason = TextEditingController();
  final _form = GlobalKey();
  SwapOption? _picked;
  String? _error;
  bool _submitted = false;
  bool _pending = false;

  String get _class => widget.lesson.classes.single;

  LiveQuery<Week> _openWeek() {
    final [grade, number] = _class.split('-');
    return _session.openWeek({'grade': grade, 'number': number}, _monday);
  }

  @override
  void dispose() {
    _session
      ..close(_options)
      ..close(_week);
    _reason.dispose();
    super.dispose();
  }

  void _go(int weeks) {
    _session.close(_week);
    setState(() {
      _monday = moveWeek(_monday, weeks);
      _week = _openWeek();
    });
  }

  void _pick(SwapOption option) {
    setState(() {
      _picked = option;
      _error = null;
    });
    // 사유 칸이 시간표 아래에 있으므로 그리로 옮겨 준다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final form = _form.currentContext;
      if (form == null || !form.mounted) return;
      Scrollable.ensureVisible(
        form,
        duration: const Duration(milliseconds: 300),
      ).ignore();
    });
  }

  Future<void> _submit() async {
    final picked = _picked;
    final reason = _reason.text.trim();
    setState(() => _submitted = true);
    if (picked == null || reason.isEmpty || _pending) return;
    setState(() {
      _pending = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    try {
      await _session.act('POST', '/teacher/swaps', {
        'blockId': widget.lesson.id,
        'date': widget.day.date,
        'peerBlockId': picked.blockId,
        'peerDate': picked.date,
        'reason': reason,
      });
      if (!mounted) return;
      showToast(context, '${picked.teacher.name} 선생님에게 교체를 요청했어요');
      navigator.pop();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _pending = false;
        _error = messageOf(error, requestMessages);
      });
    }
  }

  LessonMark _mark(Day day, Lesson lesson) {
    if (lesson.id == widget.lesson.id && day.date == widget.day.date) {
      return const LessonMark(note: '바꿀 내 수업');
    }
    final options = _options.data;
    final option = options
        ?.where((item) => item.blockId == lesson.id && item.date == day.date)
        .firstOrNull;
    if (option == null) {
      return LessonMark(
        selectable: false,
        note: options == null
            ? null
            : whyNot(day, lesson, widget.lesson, clock.now()),
      );
    }
    if (option.problem case final problem?) {
      return LessonMark(selectable: false, note: problem);
    }
    final chosen =
        _picked?.blockId == option.blockId && _picked?.date == option.date;
    return LessonMark(
      selectable: true,
      picked: chosen,
      note: chosen ? '고른 수업' : '바꿀 수 있어요',
      action: '고르기',
      onPick: () => _pick(option),
    );
  }

  @override
  Widget build(BuildContext context) => LeaveGuard(
    dirty: !_pending && (_picked != null || _reason.text.isNotEmpty),
    child: NowBuilder(
      builder: (context, now) => ListenableBuilder(
        listenable: Listenable.merge([_options, _week]),
        builder: (context, _) => _screen(now),
      ),
    ),
  );

  Widget _screen(DateTime now) {
    final thisWeek = currentMonday(now);
    final week = _week.data;
    final options = _options.data;
    final reason = week == null ? null : emptyWeekReason(week);
    final error = _options.error ?? _week.error;
    final [grade, number] = _class.split('-');
    return Screen(
      over: '내 시간표',
      title: '수업 교체 요청',
      actions: [
        AppButton(
          '이전 주',
          onPressed: _monday.compareTo(thisWeek) <= 0 ? null : () => _go(-1),
        ),
        AppButton(
          '다음 주',
          onPressed: _monday.compareTo(moveWeek(thisWeek, swapWeeks)) >= 0
              ? null
              : () => _go(1),
        ),
      ],
      children: [
        Panel(
          children: [
            WeekTitle(
              monday: _monday,
              name: '$grade학년 $number반',
              hint: options != null && reason == null
                  ? countLabel(options, _monday)
                  : null,
            ),
            if (error != null)
              Callout(
                messageOf(error, requestMessages),
                tone: CalloutTone.critical,
              ),
            if (week == null)
              error == null
                  ? const Loading()
                  : const EmptyText('시간표를 불러오지 못했어요.')
            else if (reason != null)
              EmptyText('$reason.')
            else
              DayList(
                key: ValueKey(_monday),
                week: week,
                view: Whose.schoolClass,
                now: now,
                start: widget.day.date,
                markOf: _mark,
              ),
          ],
        ),
        KeyedSubtree(key: _form, child: _request()),
      ],
    );
  }

  Widget _request() {
    final picked = _picked;
    final place = placeOf(
      widget.day.date,
      widget.lesson.period,
      widget.lesson.length,
    );
    return Panel(
      children: [
        Semantics(header: true, child: Text('교체 요청', style: Fonts.t6Bold)),
        Details({
          '내 수업': '$place ${textOf(widget.lesson, Whose.teacher).title}',
          '바꿀 수업': picked == null
              ? '시간표에서 골라 주세요'
              : '${picked.place} ${picked.lesson} (${picked.teacher.name})',
        }),
        if (_submitted && picked == null)
          const Callout('바꿀 수업을 골라 주세요.', tone: CalloutTone.critical),
        FormBox(
          label: '사유',
          controller: _reason,
          maxLength: 200,
          prose: true,
          description: '상대 선생님과 관리자에게만 보여요.',
          error: _submitted && _reason.text.trim().isEmpty
              ? '사유를 써 주세요.'
              : null,
          onChanged: (_) => setState(() => _error = null),
        ),
        if (_error case final error?)
          Callout(error, tone: CalloutTone.critical),
        ButtonRow([
          AppButton(
            '그만두기',
            size: ButtonSize.large,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          AppButton(
            '요청하기',
            tone: ButtonTone.brand,
            size: ButtonSize.large,
            loading: _pending,
            onPressed: _submit,
          ),
        ]),
      ],
    );
  }
}
