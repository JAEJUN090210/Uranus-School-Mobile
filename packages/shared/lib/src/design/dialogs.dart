import 'package:material_ui/material_ui.dart';

import 'buttons.dart';
import 'tokens.dart';
import 'words.dart';

/// 화면 위에 뜨는 창.
Future<T?> showSheet<T>(BuildContext context, WidgetBuilder builder) =>
    showDialog<T>(
      context: context,
      barrierColor: Palette.overlay,
      builder: builder,
    );

class DialogBox extends StatelessWidget {
  const DialogBox({
    super.key,
    required this.title,
    required this.children,
    this.width = 400,
    this.padding = 24,
  });

  final String title;
  final List<Widget> children;
  final double width;
  final double padding;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Palette.layer,
    elevation: 0,
    insetPadding: const EdgeInsets.all(24),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: SingleChildScrollView(
        padding: EdgeInsets.all(padding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Words(
                title,
                style: width < 300 ? Fonts.t7Bold : Fonts.t8Bold,
              ),
            ),
            ...children,
          ],
        ),
      ),
    ),
  );
}

/// 되돌릴 수 없는 일을 하기 전에 묻는다. 하겠다고 하면 true이다.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String text,
  required String yes,
  String no = '취소',
}) async =>
    await showSheet<bool>(
      context,
      (context) => DialogBox(
        title: title,
        width: 272,
        padding: 20,
        children: [
          const SizedBox(height: 6),
          Words(text),
          const SizedBox(height: 16),
          ButtonRow([
            AppButton(no, onPressed: () => Navigator.pop(context, false)),
            AppButton(
              yes,
              tone: ButtonTone.critical,
              onPressed: () => Navigator.pop(context, true),
            ),
          ]),
        ],
      ),
    ) ??
    false;
