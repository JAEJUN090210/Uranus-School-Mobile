import 'package:flutter/widgets.dart';
import 'package:shared/shared.dart';

/// 쓰던 내용이 있을 때 뒤로 가면 먼저 묻는다.
class LeaveGuard extends StatelessWidget {
  const LeaveGuard({super.key, required this.dirty, required this.child});

  final bool dirty;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: !dirty,
    onPopInvokedWithResult: (popped, _) async {
      if (popped) return;
      final sure = await confirm(
        context,
        title: '저장하지 않은 내용이 있어요',
        text: '나가면 입력한 내용이 사라져요.',
        no: '계속 입력하기',
        yes: '나가기',
      );
      if (sure && context.mounted) Navigator.of(context).pop();
    },
    child: child,
  );
}
