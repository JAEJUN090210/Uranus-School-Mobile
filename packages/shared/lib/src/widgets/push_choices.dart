import 'package:material_ui/material_ui.dart';

import '../design/fields.dart';
import '../design/tokens.dart';
import '../design/words.dart';
import '../push/push.dart';

/// 받을 알림을 켜고 끈다. 푸시 알림을 쓸 수 없는 앱에서는 보여주지 않는다.
class PushChoices extends StatelessWidget {
  const PushChoices(this.push, {super.key});

  final Push push;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: push,
    builder: (context, _) {
      if (!push.available) return const SizedBox.shrink();
      final (:timetable, :notice) = push.wanted;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('알림', style: Fonts.t3.muted),
          CheckRow(
            label: push.notices ? '시간표 변경' : '시간표 변경과 교체·신청',
            checked: timetable,
            onChanged: (value) =>
                push.change((timetable: value, notice: notice)).ignore(),
          ),
          if (push.notices)
            CheckRow(
              label: '공지',
              checked: notice,
              onChanged: (value) =>
                  push.change((timetable: timetable, notice: value)).ignore(),
            ),
          if (push.blocked)
            Semantics(
              liveRegion: true,
              child: Words(
                '휴대폰의 설정에서 이 앱의 알림을 허용해 주세요.',
                style: Fonts.t4.tint(Palette.fgCritical),
              ),
            ),
        ],
      );
    },
  );
}
