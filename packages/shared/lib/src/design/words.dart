import 'package:flutter/widgets.dart';

import 'tokens.dart';

final _korean = RegExp('(?<=[가-힣A-Za-z0-9.,!?~])(?=[가-힣.,!?])');

/// 낱말 중간에서 줄을 바꾸지 않는 글. Flutter는 한글을 글자마다 끊으므로 낱말 안을 이어 붙인다.
class Words extends StatelessWidget {
  const Words(this.text, {super.key, this.style, this.textAlign});

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => Text(
    text.replaceAll(_korean, '\u2060'),
    semanticsLabel: text,
    style: style ?? Fonts.t5,
    textAlign: textAlign,
  );
}
