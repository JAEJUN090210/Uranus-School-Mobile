import 'dart:async';

import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../app.dart';
import '../choices.dart';
import '../student.dart';
import 'change_dialog.dart';
import 'notices_screen.dart';

/// 고른 반의 이번 주 시간표를 하루씩 보여준다.
class TimetableScreen extends StatefulWidget {
  const TimetableScreen({super.key});

  @override
  State<TimetableScreen> createState() => _TimetableScreenState();
}

class _TimetableScreenState extends State<TimetableScreen> {
  /// 고르지 않았으면 날짜가 바뀔 때 저절로 다음 주로 넘어간다.
  String? _picked;
  LiveQuery<Week>? _week;
  String? _opened;

  /// 알림에서 연 날. 요일이나 주를 옮기면 잊는다.
  String? _start;
  late final Push _push = StudentScope.read(context).push;
  late final StreamSubscription<PushMessage> _received;

  @override
  void initState() {
    super.initState();
    _received = _push.received.listen((message) => _tell(message).ignore());
    _push.addListener(_follow);
    // 앱을 켠 알림이 있으면 첫 화면을 그린 뒤에 연다.
    WidgetsBinding.instance.addPostFrameCallback((_) => _follow());
  }

  /// 앱을 보고 있을 때 온 알림. 화면을 새로 고치고 제목만 알린다.
  Future<void> _tell(PushMessage message) async {
    final notices = StudentScope.read(context).notices;
    await Future.wait([?_week?.refresh(), ?notices?.refresh()]);
    if (mounted) showToast(context, message.title);
  }

  /// 누른 알림의 화면을 연다.
  void _follow() {
    if (!mounted) return;
    final message = _push.take();
    if (message == null) return;
    closeScreens(context);
    if (message.place == PushPlace.notice) {
      _openNotice(message.noticeId).ignore();
      return;
    }
    final date = message.date;
    if (date == null) return;
    _go(currentMonday(DateTime.parse(date)), date);
    _week?.refresh().ignore();
  }

  Future<void> _openNotice(String? id) async {
    openScreen(context, const NoticesScreen()).ignore();
    await StudentScope.read(context).notices?.refresh();
    if (mounted && id != null) await openScreen(context, NoticeScreen(id: id));
  }

  /// 보는 주나 반, 학교 코드가 바뀌었으면 새로 연다.
  LiveQuery<Week> _open(Profile profile, String monday) {
    final key = '${profile.code}|${classLabel(profile.schoolClass)}|$monday';
    if (_opened != key) {
      _week?.dispose();
      _opened = key;
      _week = StudentScope.read(context).openWeek(
        profile,
        monday,
        onChanged: () {
          if (mounted) showToast(context, '시간표가 바뀌었어요');
        },
      );
    }
    return _week!;
  }

  @override
  void dispose() {
    _push.removeListener(_follow);
    _received.cancel().ignore();
    _week?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final student = StudentScope.of(context);
    final profile = student.profile;
    final notices = student.notices;
    // 저장한 것을 지우고 첫 화면으로 넘어가는 동안이다.
    if (profile == null || notices == null) return const Scaffold();
    return NowBuilder(
      builder: (context, now) {
        final thisWeek = currentMonday(now);
        final monday = _picked ?? thisWeek;
        final query = _open(profile, monday);
        return ListenableBuilder(
          listenable: Listenable.merge([query, notices, student.reads]),
          builder: (context, _) =>
              _screen(student, profile, query, monday, thisWeek, now),
        );
      },
    );
  }

  Widget _screen(
    Student student,
    Profile profile,
    LiveQuery<Week> query,
    String monday,
    String thisWeek,
    DateTime now,
  ) {
    final week = query.data;
    final mine = week == null ? null : applyChoices(week, profile.choices);
    final groups = week == null ? const <Group>[] : groupsOf(week);
    final (:missing, :lost) = checkChoices(groups, profile.choices);
    final unread = student.reads.unread(student.notices?.data);
    final error = query.error;
    final reason = mine == null ? null : emptyWeekReason(mine);
    return Screen(
      over: profile.school,
      title: classLabel(profile.schoolClass),
      actions: [
        AppButton(
          '공지',
          count: unread,
          semanticLabel: unread > 0 ? '공지, 읽지 않은 공지 $unread건' : null,
          onPressed: () => openScreen(context, const NoticesScreen()),
        ),
        AppButton(
          '바꾸기',
          onPressed: () => showSheet<void>(
            context,
            (_) => ChangeDialog(screen: context, groups: groups),
          ),
        ),
      ],
      children: [
        if (isCodeRejected(error))
          Callout(
            [
              '학교 코드가 바뀌었어요. 선생님께 새 코드를 받아 입력해 주세요.',
              if (query.receivedAt case final at? when mine != null)
                '지금은 ${receivedAt(at, now)}에 받은 시간표예요.',
            ].join(' '),
            action: AppButton(
              '새 코드 입력하기',
              tone: ButtonTone.strong,
              onPressed: () => openSchoolStep(context),
            ),
          ),
        if (error is Disconnection)
          Disconnected(
            what: '시간표를',
            at: mine == null ? null : query.receivedAt,
            now: now,
            retry: query.refresh,
          ),
        if (lost.isNotEmpty)
          Callout(
            '${lost.map((group) => '${group.name}의 ${profile.choices[group.lessonId]?.label}').join(', ')} 수업이 새 시간표에 없어요. 과목을 다시 골라 주세요.',
            action: AppButton(
              '다시 고르기',
              tone: ButtonTone.strong,
              onPressed: () => openChoiceStep(context, lost),
            ),
          )
        else if (missing.isNotEmpty)
          Callout(
            '${missing.map((group) => group.name).join(', ')}에서 듣는 과목을 아직 고르지 않았어요.',
            action: AppButton(
              '고르기',
              tone: ButtonTone.strong,
              onPressed: () => openChoiceStep(context, missing),
            ),
          ),
        Panel(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Semantics(
                  header: true,
                  child: Text(weekLabel(monday), style: Fonts.t6Bold),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    AppButton(
                      '이전 주',
                      size: ButtonSize.small,
                      onPressed: () => _go(moveWeek(monday, -1)),
                    ),
                    AppButton(
                      '이번 주',
                      size: ButtonSize.small,
                      onPressed: monday == thisWeek ? null : () => _go(null),
                    ),
                    AppButton(
                      '다음 주',
                      size: ButtonSize.small,
                      onPressed: () => _go(moveWeek(monday, 1)),
                    ),
                  ],
                ),
              ],
            ),
            if (error != null &&
                error is! Disconnection &&
                !isCodeRejected(error))
              Callout(
                messageOf(error, const {
                  'NOT_FOUND': '이 반의 시간표가 없어요. 반을 다시 골라 주세요.',
                }),
                tone: CalloutTone.critical,
              ),
            if (mine == null)
              error == null
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(
                        child: CircularProgressIndicator(
                          semanticsLabel: '불러오는 중',
                        ),
                      ),
                    )
                  : const EmptyText('이 주의 시간표는 받아 둔 적이 없어서 보여 드릴 수 없어요.')
            else if (reason != null)
              EmptyText('$reason.')
            else
              DayList(
                key: ValueKey('$monday|$_start'),
                week: mine,
                view: Whose.student,
                now: now,
                start: _start,
              ),
          ],
        ),
      ],
    );
  }

  void _go(String? monday, [String? start]) => setState(() {
    _picked = monday == currentMonday(clock.now()) ? null : monday;
    _start = start;
  });
}
