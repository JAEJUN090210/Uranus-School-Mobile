import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../app.dart';
import '../data/teacher.dart';
import 'home_screen.dart';
import 'notice_form_screen.dart';
import 'week_view.dart';

const noticeMessages = {
  'PIN_LIMIT': '공지는 3개까지 고정할 수 있어요. 다른 공지의 고정을 먼저 풀어 주세요.',
  'NO_TERM': '아직 학기가 없어서 공지를 쓸 수 없어요. 학교 관리자에게 알려 주세요.',
  'NOT_FOUND': '그사이 지워진 공지예요.',
  'FORBIDDEN': '이 일을 할 권한이 없어요.',
};

/// 이번 학기의 공지를 보고 쓴다.
class NoticesTab extends StatelessWidget {
  const NoticesTab({super.key, required this.frame});

  final Frame frame;

  @override
  Widget build(BuildContext context) {
    final session = TeacherScope.session(context);
    final query = session.notices;
    return ListenableBuilder(
      listenable: Listenable.merge([query, session.reads]),
      builder: (context, _) {
        final notices = query.data;
        return Screen(
          bar: frame.bar,
          nav: frame.nav,
          title: '공지',
          actions: [
            AppButton(
              '공지 쓰기',
              onPressed: query.error is Disconnection
                  ? null
                  : () => openScreen<void>(
                      context,
                      const NoticeFormScreen(),
                    ).ignore(),
            ),
          ],
          children: [
            ?_problem(query),
            if (notices == null && query.error == null)
              const Panel(children: [Loading()]),
            if (notices != null)
              Panel(
                children: [
                  if (notices.isEmpty)
                    const EmptyText('이번 학기에 쓴 공지가 없어요.')
                  else
                    NoticeList(
                      notices: notices,
                      isRead: session.reads.isRead,
                      now: clock.now(),
                      onPick: (notice) => openScreen<void>(
                        context,
                        NoticeScreen(id: notice.id),
                      ).ignore(),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}

Widget? _problem(LiveQuery<List<Notice>> query) => switch (query.error) {
  null => null,
  Disconnection() => Disconnected(
    what: '공지를',
    at: query.data == null ? null : query.receivedAt,
    now: clock.now(),
    retry: query.refresh,
  ),
  final error => Callout(
    messageOf(error, noticeMessages),
    tone: CalloutTone.critical,
  ),
};

/// 공지 하나. 쓴 사람은 고치고 지울 수 있고, 관리자는 고정하고 지울 수 있다.
class NoticeScreen extends StatefulWidget {
  const NoticeScreen({super.key, required this.id});

  final String id;

  @override
  State<NoticeScreen> createState() => _NoticeScreenState();
}

class _NoticeScreenState extends State<NoticeScreen> {
  late final Session _session = TeacherScope.session(context);
  bool _pinning = false;
  bool _deleting = false;

  Future<void> _pin(Notice notice) async {
    if (_pinning) return;
    setState(() => _pinning = true);
    String message;
    try {
      await _session.act('PUT', '/admin/notices/${notice.id}/pin', {
        'pinned': !notice.pinned,
      });
      message = notice.pinned ? '고정을 풀었어요' : '공지를 위에 고정했어요';
    } on Object catch (error) {
      message = messageOf(error, noticeMessages);
    }
    if (!mounted) return;
    setState(() => _pinning = false);
    showToast(context, message);
  }

  Future<void> _delete(Notice notice) async {
    final sure = await confirm(
      context,
      title: '공지를 삭제할까요?',
      text: '삭제하면 되돌릴 수 없어요.',
      yes: '삭제하기',
    );
    if (!sure || !mounted || _deleting) return;
    setState(() => _deleting = true);
    try {
      await _session.act('DELETE', '/teacher/notices/${notice.id}');
      if (!mounted) return;
      showToast(context, '공지를 삭제했어요');
      Navigator.of(context).pop();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _deleting = false);
      showToast(context, messageOf(error, noticeMessages));
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _session.notices;
    return ListenableBuilder(
      listenable: Listenable.merge([query, _session.reads]),
      builder: (context, _) {
        final notices = query.data ?? const <Notice>[];
        final notice = notices
            .where((item) => item.id == widget.id)
            .firstOrNull;
        if (notice != null && !_session.reads.isRead(notice)) {
          // 그리는 중에는 상태를 바꿀 수 없으므로 다 그린 뒤에 적는다.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _session.reads.markRead(notice, notices);
          });
        }
        return Screen(
          over: _session.me.school,
          title: '공지',
          actions: [
            AppButton('목록으로', onPressed: () => Navigator.of(context).pop()),
          ],
          children: [
            ?_problem(query),
            Panel(
              children: notice == null
                  ? [EmptyText(_deleting ? '삭제했어요.' : '지워진 공지예요.')]
                  : [
                      NoticeArticle(notice: notice, now: clock.now()),
                      if (query.error is! Disconnection) ?_actions(notice),
                    ],
            ),
          ],
        );
      },
    );
  }

  Widget? _actions(Notice notice) {
    final admin = _session.me.admin;
    if (!admin && !notice.mine) return null;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (admin)
          AppButton(
            notice.pinned ? '고정 풀기' : '위에 고정하기',
            loading: _pinning,
            onPressed: () => _pin(notice),
          ),
        if (notice.mine)
          AppButton(
            '고치기',
            onPressed: () => openScreen<void>(
              context,
              NoticeFormScreen(notice: notice),
            ).ignore(),
          ),
        AppButton('삭제', loading: _deleting, onPressed: () => _delete(notice)),
      ],
    );
  }
}
