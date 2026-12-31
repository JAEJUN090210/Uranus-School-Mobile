import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../app.dart';
import '../data/models.dart';
import '../data/teacher.dart';
import '../leave_guard.dart';
import 'request_messages.dart';
import 'week_view.dart';

/// 신청할 보강. schoolClass는 "1-2"이고, 정하지 않은 교실은 비어 있다.
typedef _Draft = ({
  String date,
  String? schoolClass,
  String? subject,
  String room,
  int first,
  int last,
});

/// 비어 있는 시간에 자신이 할 보강을 신청한다. 고른 반의 시간표를 보면서 시간을 정한다.
class MakeupRequestScreen extends StatefulWidget {
  const MakeupRequestScreen({
    super.key,
    required this.date,
    required this.period,
  });

  /// 누른 빈칸.
  final String date;
  final int period;

  @override
  State<MakeupRequestScreen> createState() => _MakeupRequestScreenState();
}

class _MakeupRequestScreenState extends State<MakeupRequestScreen> {
  late final Session _session = TeacherScope.session(context);
  late final _Draft _initial = (
    date: widget.date,
    schoolClass: null,
    subject: null,
    room: '',
    first: widget.period,
    last: widget.period,
  );
  late _Draft _draft = _initial;
  final _reason = TextEditingController();
  final _weeks = <Whose, ({String key, LiveQuery<Week> query})>{};
  String? _error;
  bool _submitted = false;
  bool _pending = false;

  String get _monday => currentMonday(DateTime.parse(_draft.date));

  @override
  void initState() {
    super.initState();
    _openWeeks();
  }

  @override
  void dispose() {
    for (final (key: _, :query) in _weeks.values) {
      _session.close(query);
    }
    _reason.dispose();
    super.dispose();
  }

  /// 고른 날짜, 반, 교실의 시간표만 열어 둔다.
  void _openWeeks() {
    void open(Whose whose, Map<String, String>? target) {
      final key = target == null ? null : '$target|$_monday';
      if (_weeks[whose]?.key == key) return;
      _session.close(_weeks.remove(whose)?.query);
      if (key == null) return;
      _weeks[whose] = (key: key, query: _session.openWeek(target!, _monday));
    }

    open(Whose.teacher, const {});
    open(Whose.schoolClass, switch (_draft.schoolClass?.split('-')) {
      [final grade, final number] => {'grade': grade, 'number': number},
      _ => null,
    });
    open(Whose.room, _draft.room.isEmpty ? null : {'roomId': _draft.room});
  }

  void _change(_Draft next) => setState(() {
    _draft = next;
    _error = null;
    _openWeeks();
  });

  void _set({
    String? date,
    String? schoolClass,
    String? subject,
    String? room,
    int? first,
    int? last,
  }) => _change((
    date: date ?? _draft.date,
    schoolClass: schoolClass ?? _draft.schoolClass,
    subject: subject ?? _draft.subject,
    room: room ?? _draft.room,
    first: first ?? _draft.first,
    last: last ?? _draft.last,
  ));

  bool _taken(Whose whose, int period) =>
      _weeks[whose]?.query.data?.days
          .where((day) => day.date == _draft.date)
          .any((day) => day.lessons.any((lesson) => lesson.covers(period))) ??
      false;

  String? _problemOf(int period, String startsAt, DateTime now) {
    if (hasStarted(_draft.date, startsAt, now)) return '지난 시간';
    if (_taken(Whose.schoolClass, period)) return '반 수업';
    if (_taken(Whose.teacher, period)) return '내 수업';
    if (_taken(Whose.room, period)) return '교실 사용';
    return null;
  }

  Future<void> _pickDate(DateTime now) async {
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.parse(_draft.date),
      firstDate: today,
      lastDate: DateTime(now.year + 1, now.month, now.day),
      selectableDayPredicate: (day) => day.weekday <= days.length,
    );
    if (picked != null && mounted) _set(date: dateOf(picked));
  }

  Future<void> _submit(bool clash) async {
    final reason = _reason.text.trim();
    final (:date, :schoolClass, :subject, :room, :first, :last) = _draft;
    setState(() => _submitted = true);
    if (schoolClass == null || subject == null || reason.isEmpty) return;
    if (clash || _pending) return;
    setState(() {
      _pending = true;
      _error = null;
    });
    final [grade, number] = schoolClass.split('-').map(int.parse).toList();
    try {
      await _session.act('POST', '/teacher/requests/makeup', {
        'date': date,
        'period': first,
        'length': last - first + 1,
        'grade': grade,
        'number': number,
        'subjectId': subject,
        'roomId': room.isEmpty ? null : room,
        'reason': reason,
      });
      if (!mounted) return;
      showToast(context, '보강을 신청했어요. 관리자가 승인하면 시간표에 반영돼요');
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
  Widget build(BuildContext context) => LeaveGuard(
    dirty: !_pending && (_draft != _initial || _reason.text.isNotEmpty),
    child: NowBuilder(
      builder: (context, now) => ListenableBuilder(
        listenable: Listenable.merge([
          _session.directory,
          for (final (key: _, :query) in _weeks.values) query,
        ]),
        builder: (context, _) => Screen(
          over: '내 시간표',
          title: '보강 신청',
          // 반을 먼저 골라야 시간표가 나오므로 입력 칸을 위에 둔다.
          children: [_form(now), _timetable(now)],
        ),
      ),
    ),
  );

  Widget _form(DateTime now) {
    final directory = _session.directory.data;
    // 교사의 시간표에서 가장 늦게 끝나는 날의 교시까지 신청할 수 있다.
    final periods = switch (_weeks[Whose.teacher]?.query.data) {
      final mine? => longestPeriods(mine),
      null => const <({String startsAt, String endsAt})>[],
    };
    final count = periods.length;
    // 고를 수 없는 교시와 그 이유.
    final problems = {
      for (final (index, times) in periods.indexed)
        index + 1: ?_problemOf(index + 1, times.startsAt, now),
    };
    final (:date, :schoolClass, :subject, :room, :first, :last) = _draft;
    // 날짜나 반을 바꾸면 골라 둔 교시에 다른 수업이 있을 수 있다.
    final clash = problems.keys.any(
      (period) => first <= period && period <= last,
    );
    // 이어서 하는 교시는 중간에 막힌 곳이 없어야 한다.
    final end = problems.keys.where((period) => period > first).firstOrNull;
    Map<String, String> names(List<Person>? items) => {
      for (final item in items ?? const <Person>[]) item.id: item.name,
    };
    return Panel(
      children: [
        PickField(
          label: '날짜',
          text: dateLabel(date),
          icon: Icons.calendar_today_outlined,
          onTap: () => _pickDate(now),
        ),
        _Pair(
          PickerField(
            label: '학급',
            options: {
              for (final (:grade, :number) in directory?.classes ?? const [])
                '$grade-$number': '$grade-$number',
            },
            value: schoolClass,
            onChanged: (value) => _set(schoolClass: value),
          ),
          PickerField(
            label: '과목',
            options: names(directory?.subjects),
            value: subject,
            onChanged: (value) => _set(subject: value),
          ),
        ),
        PickerField(
          label: '교실',
          options: {'': '정하지 않음', ...names(directory?.rooms)},
          value: room,
          onChanged: (value) => _set(room: value),
        ),
        _Pair(
          PickerField(
            label: '시작 교시',
            options: {
              for (var period = 1; period <= count; period++)
                '$period': '$period교시',
            },
            value: '$first',
            problems: {
              for (final MapEntry(key: period, value: problem)
                  in problems.entries)
                '$period': problem,
            },
            onChanged: (value) =>
                _set(first: int.parse(value), last: int.parse(value)),
          ),
          PickerField(
            label: '끝 교시',
            options: {
              for (
                var period = first;
                period <= count && (end == null || period < end);
                period++
              )
                '$period': '$period교시',
            },
            value: '$last',
            onChanged: (value) => _set(last: int.parse(value)),
          ),
        ),
        FormBox(
          label: '사유',
          controller: _reason,
          maxLength: 200,
          prose: true,
          description: '관리자에게만 보여요.',
          error: _submitted && _reason.text.trim().isEmpty
              ? '사유를 써 주세요.'
              : null,
          onChanged: (_) => setState(() => _error = null),
        ),
        if (clash)
          const Callout('고른 교시에 다른 수업이 있어요.', tone: CalloutTone.critical)
        else if (_submitted && (schoolClass == null || subject == null))
          const Callout('학급과 과목을 골라 주세요.', tone: CalloutTone.critical),
        if (_error case final error?)
          Callout(error, tone: CalloutTone.critical),
        ButtonRow([
          AppButton(
            '그만두기',
            size: ButtonSize.large,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          AppButton(
            '신청하기',
            tone: ButtonTone.brand,
            size: ButtonSize.large,
            loading: _pending,
            onPressed: () => _submit(clash),
          ),
        ]),
      ],
    );
  }

  Widget _timetable(DateTime now) {
    final query = _weeks[Whose.schoolClass]?.query;
    final week = query?.data;
    final reason = week == null ? null : emptyWeekReason(week);
    return Panel(
      children: [
        WeekTitle(
          monday: _monday,
          name: switch (_draft.schoolClass?.split('-')) {
            [final grade, final number] => '$grade학년 $number반',
            _ => '',
          },
        ),
        if (query?.error case final error?)
          Callout(
            messageOf(error, requestMessages),
            tone: CalloutTone.critical,
          ),
        if (query == null)
          const EmptyText('학급을 고르면 시간표를 보여 드려요.')
        else if (week == null)
          query.error == null
              ? const Loading()
              : const EmptyText('시간표를 불러오지 못했어요.')
        else if (reason != null)
          EmptyText('$reason.')
        else
          DayList(
            key: ValueKey(_draft.date),
            week: week,
            view: Whose.schoolClass,
            now: now,
            start: _draft.date,
          ),
      ],
    );
  }
}

/// 나란히 놓은 두 칸. 글자를 크게 쓰면 위아래로 놓는다.
class _Pair extends StatelessWidget {
  const _Pair(this.first, this.second);

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1) > 1.3
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [first, second],
        )
      : Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Expanded(child: first),
            Expanded(child: second),
          ],
        );
}
