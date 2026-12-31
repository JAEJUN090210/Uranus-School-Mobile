import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../app.dart';
import '../data/teacher.dart';
import 'account_dialog.dart';
import 'my_timetable.dart';
import 'notices_tab.dart';
import 'school_timetable.dart';
import 'requests_tab.dart';

enum _Menu {
  mine('내 시간표', Icons.calendar_today_outlined),
  school('학교 시간표', Icons.apartment),
  request('교체·신청', Icons.swap_horiz),
  notice('공지', Icons.campaign_outlined);

  const _Menu(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// 메뉴마다 화면이 함께 쓰는 위 줄과 아래 메뉴.
typedef Frame = ({Widget bar, Widget nav});

/// 로그인한 뒤의 첫 화면. 아래 메뉴로 옮겨 다닌다.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final Session _session = TeacherScope.session(context);
  _Menu? _picked;

  /// 알림에서 연 날. 같은 날을 다시 열어도 화면을 새로 만들도록 몇 번째인지도 센다.
  ({String date, int visit})? _start;
  int _visits = 0;
  late final Push _push = TeacherScope.of(context).push;
  late final StreamSubscription<PushMessage> _received;

  @override
  void initState() {
    super.initState();
    _received = _push.received.listen((message) => _tell(message).ignore());
    _push.addListener(_follow);
    // 앱을 켠 알림이 있으면 첫 화면을 그린 뒤에 연다.
    WidgetsBinding.instance.addPostFrameCallback((_) => _follow());
  }

  @override
  void dispose() {
    _push.removeListener(_follow);
    _received.cancel().ignore();
    super.dispose();
  }

  /// 앱을 보고 있을 때 온 알림. 화면을 새로 고치고 제목만 알린다.
  Future<void> _tell(PushMessage message) async {
    await _session.refreshAll();
    if (mounted) showToast(context, message.title);
  }

  /// 누른 알림의 화면을 연다. 쓰던 내용이 있으면 옮기지 않는다.
  void _follow() {
    if (!mounted) return;
    final message = _push.take();
    if (message == null) return;
    if (!closeScreens(context)) return showToast(context, message.title);
    final date = message.date;
    final asking = message.place == PushPlace.requests;
    if (!asking && date != null) {
      setState(() => _start = (date: date, visit: ++_visits));
    }
    _open(asking ? _Menu.request : _Menu.mine);
  }

  void _open(_Menu menu) {
    // 다시 열 때마다 바뀐 것이 있는지 확인한다.
    switch (menu) {
      case _Menu.request:
        _session.refreshChanges().ignore();
      case _Menu.notice:
        _session.notices.refresh().ignore();
      case _Menu.mine || _Menu.school:
    }
    setState(() => _picked = menu);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      _session.changes,
      _session.notices,
      _session.reads,
    ]),
    builder: (context, _) {
      final admin = _session.me.admin;
      final teaching = !admin || _session.directory.data?.teacherId != null;
      // 수업을 맡지 않은 관리자는 자신의 시간표가 없다.
      final menus = [
        for (final menu in _Menu.values)
          if (menu != _Menu.mine || teaching) menu,
      ];
      final wanted = _picked ?? (admin ? _Menu.school : _Menu.mine);
      final menu = menus.contains(wanted) ? wanted : _Menu.school;
      final frame = (
        bar: _TopBar(session: _session),
        nav: NavBar(
          items: [
            for (final item in menus)
              (
                label: item.label,
                icon: item.icon,
                count: switch (item) {
                  _Menu.request => _session.awaiting,
                  _Menu.notice => _session.reads.unread(_session.notices.data),
                  _ => 0,
                },
                unit: item == _Menu.request ? '답할 요청' : '읽지 않은 공지',
              ),
          ],
          current: menus.indexOf(menu),
          onPick: (index) {
            _start = null;
            _open(menus[index]);
          },
        ),
      );
      return switch (menu) {
        _Menu.mine => MyTimetable(
          key: ValueKey(_start),
          frame: frame,
          start: _start?.date,
        ),
        _Menu.school => SchoolTimetable(
          key: ValueKey(_start),
          frame: frame,
          start: _start?.date,
        ),
        _Menu.request => RequestsTab(frame: frame),
        _Menu.notice => NoticesTab(frame: frame),
      };
    },
  );
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 12,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Uranus School', style: Fonts.t7Bold),
            Text(
              session.me.school,
              style: Fonts.t3.muted,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
      AppButton(
        session.me.name,
        size: ButtonSize.small,
        semanticLabel: '${session.me.name}, 내 계정',
        onPressed: () => showSheet<void>(context, (_) => const AccountDialog()),
      ),
    ],
  );
}
