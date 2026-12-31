import 'package:material_ui/material_ui.dart';

import 'dialogs.dart';
import 'tokens.dart';
import 'words.dart';

/// 몇 개 중 하나를 고르는, 이어 붙은 버튼.
class Segments<T> extends StatelessWidget {
  const Segments({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: const ShapeDecoration(
      color: Palette.neutralWeak,
      shape: StadiumBorder(),
    ),
    child: Row(
      children: [
        for (final MapEntry(key: option, value: label) in options.entries)
          Expanded(
            child: Semantics(
              label: label,
              button: true,
              selected: option == value,
              excludeSemantics: true,
              onTap: () => onChanged(option),
              child: Material(
                color: option == value ? Palette.layer : Palette.neutralWeak,
                shape: const StadiumBorder(),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => onChanged(option),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: option == value
                          ? Fonts.t4Bold
                          : Fonts.t4Medium.muted,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// 많은 것 중 하나를 고르는 칸. 누르면 목록이 뜬다.
class PickerBox extends StatelessWidget {
  const PickerBox({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  /// 무엇을 고르는지.
  final String label;

  /// 값과 이름.
  final Map<String, String> options;
  final String value;
  final ValueChanged<String> onChanged;

  Future<void> _pick(BuildContext context) async {
    final picked = await _pickFrom(context, label, options, value);
    if (picked != null && picked != value) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$label, ${options[value]}',
    button: true,
    excludeSemantics: true,
    onTap: () => _pick(context),
    child: Material(
      color: Palette.layer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: Palette.strokeWeak),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _pick(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          child: Row(
            children: [
              Expanded(child: Text(options[value] ?? '', style: Fonts.t4)),
              const Icon(Icons.keyboard_arrow_down, size: 20),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 이름표가 있는, 눌러서 고르는 칸. 입력칸과 나란히 놓는다.
class PickField extends StatelessWidget {
  const PickField({
    super.key,
    required this.label,
    required this.text,
    required this.onTap,
    this.icon = Icons.keyboard_arrow_down,
  });

  final String label;

  /// 고른 것의 이름. 비어 있으면 골라 달라고 적는다.
  final String text;
  final VoidCallback onTap;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final shown = text.isEmpty ? '골라 주세요' : text;
    final radius = BorderRadius.circular(12);
    return Semantics(
      label: '$label, $shown',
      button: true,
      excludeSemantics: true,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(label, style: Fonts.t5Medium),
          ),
          Material(
            color: Palette.layer,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: const BorderSide(color: Palette.strokeWeak),
            ),
            child: InkWell(
              borderRadius: radius,
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(15, 13, 12, 13),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        shown,
                        style: text.isEmpty ? Fonts.t5.muted : Fonts.t5,
                      ),
                    ),
                    Icon(icon, size: 20),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 이름표가 있는, 목록에서 하나를 고르는 칸.
class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.problems = const {},
  });

  final String label;

  /// 값과 이름.
  final Map<String, String> options;
  final String? value;
  final ValueChanged<String> onChanged;

  /// 고를 수 없는 값과 그 이유.
  final Map<String, String> problems;

  @override
  Widget build(BuildContext context) => PickField(
    label: label,
    text: options[value] ?? '',
    onTap: () async {
      final picked = await _pickFrom(context, label, options, value, problems);
      if (picked != null && picked != value) onChanged(picked);
    },
  );
}

/// 목록을 띄워 하나를 고르게 한다. 고르지 않고 닫으면 null이다.
Future<String?> _pickFrom(
  BuildContext context,
  String title,
  Map<String, String> options,
  String? value, [
  Map<String, String> problems = const {},
]) => showSheet<String>(
  context,
  (context) => DialogBox(
    title: title,
    children: [
      const SizedBox(height: 12),
      for (final MapEntry(:key, value: name) in options.entries)
        MergeSemantics(
          child: Semantics(
            button: true,
            enabled: !problems.containsKey(key),
            selected: key == value,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: problems.containsKey(key)
                  ? null
                  : () => Navigator.pop(context, key),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: key == value ? Palette.brandWeak : null,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Words(
                      name,
                      style: problems.containsKey(key)
                          ? Fonts.t5.muted
                          : key == value
                          ? Fonts.t5Bold
                          : Fonts.t5,
                    ),
                    if (problems[key] case final problem?)
                      Words(problem, style: Fonts.t4.muted),
                  ],
                ),
              ),
            ),
          ),
        ),
    ],
  ),
);
