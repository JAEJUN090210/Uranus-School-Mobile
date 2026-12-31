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
    this.secret = false,
    this.lines = 1,
    this.autofill,
    this.prose = false,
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

  /// 비밀번호처럼 가려서 보여준다.
  final bool secret;

  /// 여러 줄을 쓰면 쓴 글자 수를 함께 보여준다.
  final int lines;

  /// 비밀번호 관리 앱이 채울 내용.
  final String? autofill;

  /// 글을 쓰는 칸이라 맞춤법과 추천 단어를 쓴다.
  final bool prose;

  OutlineInputBorder _border(Color color, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: color, width: width),
  );

  @override
  Widget build(BuildContext context) {
    final failed = error != null;
    final limit = maxLength;
    final note =
        error ??
        (lines > 1 && limit != null
            ? '${controller.text.length} / $limit자'
            : description);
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
            autocorrect: prose,
            enableSuggestions: prose,
            obscureText: secret,
            autofillHints: autofill == null ? null : [autofill!],
            minLines: lines > 1 ? lines : null,
            maxLines: lines > 1 ? lines * 2 : 1,
            keyboardType: lines > 1
                ? TextInputType.multiline
                : prose
                ? TextInputType.text
                : TextInputType.visiblePassword,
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

/// 켜고 끄는 칸.
class CheckRow extends StatelessWidget {
  const CheckRow({
    super.key,
    required this.label,
    required this.checked,
    required this.onChanged,
  });

  final String label;
  final bool checked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    checked: checked,
    excludeSemantics: true,
    onTap: () => onChanged(!checked),
    child: InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: () => onChanged(!checked),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          spacing: 8,
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: checked ? Palette.inverted : Palette.layer,
                borderRadius: BorderRadius.circular(4),
                border: checked ? null : Border.all(color: Palette.fgDisabled),
              ),
              child: checked
                  ? const Icon(Icons.check, size: 16, color: Palette.white)
                  : null,
            ),
            Expanded(child: Words(label, style: Fonts.t4)),
          ],
        ),
      ),
    ),
  );
}

/// 학교 코드에 쓰는 영문 대문자와 숫자만 남긴다.
class CodeFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text
        .replaceAll(RegExp('[^A-Za-z0-9]'), '')
        .toUpperCase();
    if (text == newValue.text) return newValue;
    // 지운 글자만큼 커서를 앞으로 옮긴다.
    final offset =
        (newValue.selection.end - (newValue.text.length - text.length)).clamp(
          0,
          text.length,
        );
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}
