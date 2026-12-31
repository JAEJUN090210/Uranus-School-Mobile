import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../app.dart';
import '../data/models.dart';
import 'home_screen.dart';
import 'request_messages.dart';
import 'request_screen.dart';
import 'week_view.dart';

/// 교체, 대강, 보강의 요청. 관리자에게는 승인할 요청과 학교의 모든 요청도 보여준다.
class RequestsTab extends StatelessWidget {
  const RequestsTab({super.key, required this.frame});

  final Frame frame;

  @override
  Widget build(BuildContext context) {
    final session = TeacherScope.session(context);
    final admin = session.me.admin;
    return ListenableBuilder(
      listenable: session.changes,
      builder: (context, _) {
        final teacherId = session.directory.data?.teacherId;
        final mine = session.myItems;
        final every = session.allItems;
        final error = session.changesError;
        final loaded = mine != null && (!admin || every != null);
        Widget section(
          String title,
          String empty,
          List<ChangeItem>? items,
          bool Function(ChangeItem item) test,
        ) => _Section(
          title: title,
          empty: empty,
          items: (items ?? const []).where(test).toList(),
        );
        return Screen(
          bar: frame.bar,
          nav: frame.nav,
          title: '교체·신청',
          children: [
            if (error is Disconnection)
              Disconnected(
                what: '요청을',
                at: loaded ? session.swaps.receivedAt : null,
                now: clock.now(),
                retry: session.refreshChanges,
              )
            else if (error != null)
              Callout(
                messageOf(error, requestMessages),
                tone: CalloutTone.critical,
              ),
            if (!loaded && error == null) const Panel(children: [Loading()]),
            if (loaded) ...[
              if (admin)
                section(
                  '승인할 요청',
                  '승인할 요청이 없어요.',
                  every,
                  (item) => item.status == RequestStatus.adminPending,
                ),
              // 수업을 맡지 않은 관리자는 자신의 요청이 없다.
              if (teacherId != null) ...[
                section(
                  '받은 요청',
                  '받은 요청이 없어요.',
                  mine,
                  (item) => item.peer?.id == teacherId,
                ),
                section(
                  '보낸 요청',
                  '내 시간표에서 수업이나 빈칸을 누르면 교체, 대강, 보강을 신청할 수 있어요.',
                  mine,
                  (item) => item.requester.id == teacherId,
                ),
              ],
              if (admin)
                section(
                  '학교의 다른 요청',
                  '최근 4주 동안 다른 요청이 없어요.',
                  every,
                  (item) => item.status != RequestStatus.adminPending,
                ),
            ],
          ],
        );
      },
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.empty,
    required this.items,
  });

  final String title;
  final String empty;
  final List<ChangeItem> items;

  @override
  Widget build(BuildContext context) => Panel(
    children: [
      Semantics(header: true, child: Text(title, style: Fonts.t6Bold)),
      if (items.isEmpty) Words(empty, style: Fonts.t4.muted),
      if (items.isNotEmpty)
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, item) in items.indexed) ...[
              if (index > 0)
                const Divider(height: 1, color: Palette.strokeSubtle),
              _item(context, item),
            ],
          ],
        ),
    ],
  );

  Widget _item(BuildContext context, ChangeItem item) => Semantics(
    button: true,
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      highlightColor: Palette.neutralWeak,
      onTap: () =>
          openScreen<void>(context, RequestScreen(id: item.id)).ignore(),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(item.kind.label, style: Fonts.t4Bold),
                Mark(item.status.label, tone: item.status.tone),
              ],
            ),
            for (final (:title, :place) in item.sides)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Words(title, style: Fonts.t4Bold),
                  if (place != null) Words(place, style: Fonts.t3.muted),
                ],
              ),
          ],
        ),
      ),
    ),
  );
}
