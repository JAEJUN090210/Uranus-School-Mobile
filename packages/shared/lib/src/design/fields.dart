import 'package:material_ui/material_ui.dart';

import 'package:flutter/services.dart';

import 'tokens.dart';
import 'words.dart';

/// 이름표, 입력칸, 설명, 오류를 한 묶음으로 보여준다.
class FormBox extends StatelessWidget {
  const FormBox({
    super.key,
    required this.label,
    required this.controller,
    this.description,
    this.error,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.maxLength,
    this.formatters = const [],
    this.capitalization = TextCapitalization.none,
  });

  final String label;
  final TextEditingController controller;
  final String? description;
  final String? error;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmitted;
  final bool autofocus;
  final int? maxLength;
  final List<TextInputFormatter> formatters;
  final TextCapitalization capitalization;

  OutlineInputBorder _border(Color color, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: color, width: width),
  );

  @override
  Widget build(BuildContext context) {
    final failed = error != null;
    final note = error ?? description;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(label, style: Fonts.t5Medium),
          ),
        ),
        Semantics(
          label: label,
          child: TextField(
            controller: controller,
            onChanged: onChanged,
            onSubmitted: (_) => onSubmitted?.call(),
            autofocus: autofocus,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: capitalization,
            inputFormatters: [
              ...formatters,
              if (maxLength != null)
                LengthLimitingTextInputFormatter(maxLength),
            ],
            style: Fonts.t5,
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.all(15),
              enabledBorder: _border(
                failed ? Palette.critical : Palette.strokeWeak,
                failed ? 2 : 1,
              ),
              focusedBorder: _border(
                failed ? Palette.critical : Palette.fgNeutral,
                2,
              ),
            ),
          ),
        ),
        if (note != null)
          Semantics(
            liveRegion: failed,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Words(
                note,
                style: Fonts.t4.tint(
                  failed ? Palette.fgCritical : Palette.fgSubtle,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
