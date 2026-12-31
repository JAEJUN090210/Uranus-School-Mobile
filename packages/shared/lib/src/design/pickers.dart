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
    final picked = await showSheet<String>(
      context,
      (context) => DialogBox(
        title: label,
        children: [
          const SizedBox(height: 12),
          for (final MapEntry(:key, value: name) in options.entries)
            Semantics(
              button: true,
              selected: key == value,
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => Navigator.pop(context, key),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: key == value ? Palette.brandWeak : null,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Words(
                    name,
                    style: key == value ? Fonts.t5Bold : Fonts.t5,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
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
