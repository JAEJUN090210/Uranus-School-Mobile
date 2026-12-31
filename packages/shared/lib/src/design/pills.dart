import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// 여러 개 중에서 고르는 둥근 버튼. detail은 이름 옆에 옅게 적는다.
class Pill extends StatelessWidget {
  const Pill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.detail,
    this.semanticLabel,
  }) : _tab = false;

  /// 요일처럼 보는 것을 바꾸는 버튼.
  const Pill.tab({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.semanticLabel,
  }) : detail = null,
       _tab = true;

  final String label;
  final String? detail;
  final bool selected;
  final VoidCallback onTap;
  final String? semanticLabel;
  final bool _tab;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Palette.white : Palette.fgNeutral;
    return Semantics(
      label: semanticLabel ?? [label, ?detail].join(' '),
      button: true,
      selected: selected,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected
            ? Palette.inverted
            : _tab
            ? Palette.tab
            : Palette.layer,
        shape: StadiumBorder(
          side: _tab || selected
              ? BorderSide.none
              : const BorderSide(color: Palette.strokeWeak),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(minHeight: _tab ? 36 : 40),
            padding: EdgeInsets.symmetric(
              horizontal: _tab ? 13 : 14,
              vertical: 6,
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text.rich(
                TextSpan(
                  text: label,
                  children: [
                    if (detail != null)
                      TextSpan(
                        text: '  $detail',
                        style: Fonts.t4.tint(color.withValues(alpha: 0.75)),
                      ),
                  ],
                ),
                style: Fonts.t4Medium.tint(color),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
