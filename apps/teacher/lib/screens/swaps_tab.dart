import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../app.dart';
import '../data/models.dart';
import 'home_screen.dart';
import 'swap_messages.dart';
import 'swap_screen.dart';
import 'week_view.dart';

/// 받은 요청과 보낸 요청. 관리자에게는 승인할 요청과 학교의 모든 교체도 보여준다.
class SwapsTab extends StatelessWidget {
  const SwapsTab({super.key, required this.frame});

  final Frame frame;

  @override
  Widget build(BuildContext context) {
    final session = TeacherScope.session(context);
    final all = session.allSwaps;
    return ListenableBuilder(
      listenable: Listenable.merge([session.swaps, all, session.directory]),
      builder: (context, _) {
        final teacherId = session.directory.data?.teacherId;
        final mine = session.swaps.data;
        final every = all?.data;
        final error = session.swaps.error ?? all?.error;
        final loaded = mine != null && (all == null || every != null);
        List<Swap> only(List<Swap>? swaps, bool Function(Swap swap) test) =>
            (swaps ?? const []).where(test).toList();
        Widget section(String title, String empty, List<Swap> items) =>
            _Section(title: title, empty: empty, items: items);
        return Screen(
          bar: frame.bar,
          nav: frame.nav,
          title: '수업 교체',
          children: [
            if (error is Disconnection)
              Disconnected(
                what: '요청을',
                at: loaded ? session.swaps.receivedAt : null,
                now: clock.now(),
                retry: () async {
                  await session.swaps.refresh();
                  await all?.refresh();
                },
              )
            else if (error != null)
              Callout(
                messageOf(error, swapMessages),
                tone: CalloutTone.critical,
              ),
            if (!loaded && error == null) const Panel(children: [Loading()]),
            if (loaded) ...[
              if (all != null)
                section(
                  '승인할 요청',
                  '승인할 요청이 없어요.',
                  only(every, (swap) => swap.status == SwapStatus.adminPending),
                ),
              // 수업을 맡지 않은 관리자는 자신의 요청이 없다.
              if (teacherId != null) ...[
                section(
                  '받은 요청',
                  '받은 요청이 없어요.',
                  only(mine, (swap) => swap.peer.teacher.id == teacherId),
                ),
                section(
                  '보낸 요청',
                  '내 시간표에서 수업을 누르면 교체를 요청할 수 있어요.',
                  only(mine, (swap) => swap.requester.teacher.id == teacherId),
                ),
              ],
              if (all != null)
                section(
                  '학교의 다른 교체',
                  '최근 4주 동안 교체가 없어요.',
                  only(every, (swap) => swap.status != SwapStatus.adminPending),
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
  final List<Swap> items;

  @override
  Widget build(BuildContext context) => Panel(
    children: [
      Semantics(header: true, child: Text(title, style: Fonts.t6Bold)),
      if (items.isEmpty) Words(empty, style: Fonts.t4.muted),
      if (items.isNotEmpty)
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, swap) in items.indexed) ...[
              if (index > 0)
                const Divider(height: 1, color: Palette.strokeSubtle),
              _item(context, swap),
            ],
          ],
        ),
    ],
  );

  Widget _item(BuildContext context, Swap swap) => Semantics(
    button: true,
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      highlightColor: Palette.neutralWeak,
      onTap: () => openScreen<void>(context, SwapScreen(id: swap.id)).ignore(),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Mark(swap.status.label, tone: swap.status.tone),
            for (final side in [swap.requester, swap.peer])
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Words(
                    '${side.teacher.name} ${side.lesson}',
                    style: Fonts.t4Bold,
                  ),
                  Words(
                    '${side.classes} · ${side.place}',
                    style: Fonts.t3.muted,
                  ),
                ],
              ),
          ],
        ),
      ),
    ),
  );
}
