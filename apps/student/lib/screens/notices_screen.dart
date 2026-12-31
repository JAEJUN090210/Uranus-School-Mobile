import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../app.dart';
import '../student.dart';

/// 우리 반이 볼 공지의 목록.
class NoticesScreen extends StatefulWidget {
  const NoticesScreen({super.key});

  @override
  State<NoticesScreen> createState() => _NoticesScreenState();
}

class _NoticesScreenState extends State<NoticesScreen> {
  @override
  void initState() {
    super.initState();
    StudentScope.read(context).notices?.refresh().ignore();
  }

  @override
  Widget build(BuildContext context) => _NoticesFrame(
    back: '시간표로',
    builder: (context, student, query, now) {
      final notices = query.data;
      return [
        if (notices == null && query.error == null)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(40),
              child: CircularProgressIndicator(semanticsLabel: '불러오는 중'),
            ),
          ),
        if (notices != null)
          Panel(
            children: [
              if (notices.isEmpty)
                const EmptyText('아직 공지가 없어요.')
              else
                NoticeList(
                  notices: notices,
                  isRead: student.reads.isRead,
                  now: now,
                  onPick: (notice) =>
                      openScreen(context, NoticeScreen(id: notice.id)),
                ),
            ],
          ),
      ];
    },
  );
}

/// 공지 하나.
class NoticeScreen extends StatelessWidget {
  const NoticeScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) => _NoticesFrame(
    back: '목록으로',
    builder: (context, student, query, now) {
      final notices = query.data ?? const <Notice>[];
      final notice = notices.where((item) => item.id == id).firstOrNull;
      if (notice == null) {
        return const [
          Panel(children: [EmptyText('지워진 공지예요.')]),
        ];
      }
      if (!student.reads.isRead(notice)) {
        // 그리는 중에는 상태를 바꿀 수 없으므로 다 그린 뒤에 적는다.
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => student.reads.markRead(notice, notices),
        );
      }
      return [
        Panel(
          children: [NoticeArticle(notice: notice, now: now)],
        ),
      ];
    },
  );
}

typedef _Builder = List<Widget> Function(
  BuildContext context,
  Student student,
  LiveQuery<List<Notice>> query,
  DateTime now,
);

/// 공지 화면의 틀. 연결이 끊겼거나 학교 코드가 바뀌었으면 알려준다.
class _NoticesFrame extends StatelessWidget {
  const _NoticesFrame({required this.back, required this.builder});

  final String back;
  final _Builder builder;

  @override
  Widget build(BuildContext context) {
    final student = StudentScope.of(context);
    final profile = student.profile;
    final query = student.notices;
    if (profile == null || query == null) return const Scaffold();
    return NowBuilder(
      builder: (context, now) => ListenableBuilder(
        listenable: Listenable.merge([query, student.reads]),
        builder: (context, _) {
          final error = query.error;
          return Screen(
            over: '${profile.school} ${classLabel(profile.schoolClass)}',
            title: '공지',
            actions: [
              AppButton(back, onPressed: () => Navigator.of(context).pop()),
            ],
            children: [
              if (error is Disconnection)
                Disconnected(
                  what: '공지를',
                  at: query.data == null ? null : query.receivedAt,
                  now: now,
                  retry: query.refresh,
                )
              else if (error != null)
                Callout(
                  isCodeRejected(error)
                      ? '학교 코드가 바뀌었어요. 시간표 화면에서 새 코드를 입력해 주세요.'
                      : messageOf(error),
                ),
              ...builder(context, student, query, now),
            ],
          );
        },
      ),
    );
  }
}
