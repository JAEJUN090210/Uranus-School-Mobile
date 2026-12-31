import 'package:material_ui/material_ui.dart';

import 'tokens.dart';
import 'words.dart';

enum BadgeTone {
  neutral(Palette.neutralWeak, Palette.fgMuted),
  brand(Palette.brandWeak, Palette.fgBrandContrast),

  /// 교체나 보강으로 바뀐 수업.
  changed(Palette.fgBrand, Palette.white),
  warning(Palette.warningWeak, Palette.fgWarningContrast),
  informative(Palette.informativeWeak, Palette.fgInformativeContrast),
  positive(Palette.positiveWeak, Palette.fgPositiveContrast),
  critical(Palette.criticalWeak, Palette.fgCriticalContrast);

  const BadgeTone(this.background, this.text);

  final Color background;
  final Color text;
}

/// 작은 표시. 색만으로 알리지 않도록 늘 글자가 있다.
class Mark extends StatelessWidget {
  const Mark(this.label, {super.key, this.tone = BadgeTone.neutral});

  final String label;
  final BadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final style = tone == BadgeTone.changed ? Fonts.badgeBold : Fonts.badge;
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 2, 6, 3),
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(label, style: style.tint(tone.text)),
    );
  }
}

enum CalloutTone {
  warning(Palette.warningWeak, Palette.fgWarningContrast),
  critical(Palette.criticalWeak, Palette.fgCriticalContrast);

  const CalloutTone(this.background, this.text);

  final Color background;
  final Color text;
}

/// 화면 읽기 프로그램도 바로 읽어 주는 안내. action은 바로 할 수 있는 일이다.
class Callout extends StatelessWidget {
  const Callout(
    this.text, {
    super.key,
    this.tone = CalloutTone.warning,
    this.action,
  });

  final String text;
  final CalloutTone tone;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: tone.background,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Semantics(
          liveRegion: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Icon(Icons.error, size: 18, color: tone.text),
              Expanded(child: Words(text, style: Fonts.t4.tint(tone.text))),
            ],
          ),
        ),
        ?action,
      ],
    ),
  );
}
