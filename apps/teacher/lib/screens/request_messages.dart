import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

/// 교체와 신청 화면에서만 쓰는 문장.
const requestMessages = {
  'NOT_SWAPPABLE': '그사이 시간표가 바뀌어서 교체할 수 없어요. 다시 확인해 주세요.',
  'SWAP_CLOSED': '이미 처리됐거나 기한이 지난 요청이에요.',
  'REQUEST_CLOSED': '이미 처리됐거나 기한이 지난 요청이에요.',
  'REQUEST_IN_PROGRESS': '이미 신청하고 답을 기다리는 수업이에요.',
  'NO_ACCOUNT': '로그인 계정이 없는 선생님이에요. 다른 선생님을 골라 주세요.',
  'ALREADY_SUBSTITUTED': '이미 대강을 배정한 수업이에요.',
  'TEACHER_BUSY': '같은 시간에 다른 수업이 있는 교사예요. 다른 교사를 골라 주세요.',
  'TEACHER_UNAVAILABLE': '그 시간에 수업할 수 없는 교사예요. 다른 교사를 골라 주세요.',
  'CLASS_BUSY': '같은 시간에 수업이 있는 반이에요. 다른 시간을 골라 주세요.',
  'ROOM_BUSY': '같은 시간에 다른 수업이 쓰는 교실이에요. 다른 교실을 골라 주세요.',
  'LESSON_STARTED': '이미 시작한 수업이라 바꿀 수 없어요.',
  'NOT_FOUND': '그사이 없어진 수업이에요. 시간표를 다시 확인해 주세요.',
  'FORBIDDEN': '이 일을 할 권한이 없어요.',
};

/// 이름과 내용을 나란히 적은 목록.
class Details extends StatelessWidget {
  const Details(this.items, {super.key});

  final Map<String, String> items;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      for (final MapEntry(key: label, value: text) in items.entries)
        MergeSemantics(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              SizedBox(
                width: MediaQuery.textScalerOf(context).scale(70),
                child: Words(label, style: Fonts.t4.muted),
              ),
              Expanded(child: Words(text, style: Fonts.t4)),
            ],
          ),
        ),
    ],
  );
}
