import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

enum ButtonTone {
  /// 화면에서 가장 중요한 일. 한 화면에 하나만 쓴다.
  brand(Palette.brand, Palette.brandPressed, Palette.fgOnBrand),
  strong(Palette.inverted, Color(0xFF1A1C20), Palette.white),
  weak(Palette.neutralWeak, Palette.neutralWeakPressed, Palette.fgNeutral),
  critical(Palette.critical, Color(0xFFE12720), Palette.white);

  const ButtonTone(this.color, this.pressed, this.text);

  final Color color;
  final Color pressed;
  final Color text;
}

enum ButtonSize {
  large(52, 20, 12),
  medium(40, 16, 8),
  small(36, 14, 8);

  const ButtonSize(this.height, this.padding, this.radius);

  final double height;
  final double padding;
  final double radius;
}

class AppButton extends StatelessWidget {
  const AppButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.tone = ButtonTone.weak,
    this.size = ButtonSize.medium,
    this.loading = false,
    this.count = 0,
    this.semanticLabel,
  });

  final String label;

  /// 없으면 누를 수 없다.
  final VoidCallback? onPressed;
  final ButtonTone tone;
  final ButtonSize size;
  final bool loading;

  /// 이름 옆에 적을 수. 0이면 적지 않는다.
  final int count;

  /// 화면 읽기 프로그램이 읽을 이름.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final color = enabled ? tone.text : Palette.fgDisabled;
    final style = (size == ButtonSize.large ? Fonts.t6Bold : Fonts.t4Bold);
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            label,
            style: style.tint(color),
            textAlign: TextAlign.center,
          ),
        ),
        if (count > 0) ...[const SizedBox(width: 12), CountBadge(count)],
      ],
    );
    return Semantics(
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      button: semanticLabel != null ? true : null,
      enabled: semanticLabel != null ? enabled : null,
      onTap: semanticLabel != null && !loading ? onPressed : null,
      child: TextButton(
        onPressed: enabled ? (loading ? () {} : onPressed) : null,
        style: ButtonStyle(
          minimumSize: WidgetStatePropertyAll(Size(0, size.height)),
          padding: WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: size.padding, vertical: 8),
          ),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.standard,
          overlayColor: const WidgetStatePropertyAll(Color(0x00000000)),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => switch (states) {
              _ when states.contains(WidgetState.disabled) =>
                Palette.neutralWeak,
              _ when states.contains(WidgetState.pressed) => tone.pressed,
              _ => tone.color,
            },
          ),
          side: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.focused)
                ? const BorderSide(color: Color(0xFF5E98FE), width: 2)
                : BorderSide.none,
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(size.radius),
            ),
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // 불러오는 동안에도 버튼의 크기가 바뀌지 않게 한다.
            Visibility(
              visible: !loading,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: content,
            ),
            if (loading)
              SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: color,
                  semanticsLabel: '$label 처리 중',
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 버튼이나 메뉴에 붙는 동그란 수.
class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key});

  final int count;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 20),
    padding: const EdgeInsets.symmetric(horizontal: 6),
    decoration: const ShapeDecoration(
      color: Palette.inverted,
      shape: StadiumBorder(),
    ),
    child: Text(
      '$count',
      style: Fonts.t3Bold.tint(Palette.white),
      textAlign: TextAlign.center,
    ),
  );
}

/// 같은 너비로 나란히 놓은 버튼들.
class ButtonRow extends StatelessWidget {
  const ButtonRow(this.children, {super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [for (final child in children) Expanded(child: child)],
  );
}
