import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../app.dart';

/// 학교 코드를 입력한다. 이름이나 학번은 묻지 않는다.
class SchoolStep extends StatefulWidget {
  const SchoolStep({super.key});

  @override
  State<SchoolStep> createState() => _SchoolStepState();
}

class _SchoolStepState extends State<SchoolStep> {
  late final _code = TextEditingController(
    text: StudentScope.read(context).profile?.code,
  );
  String? _error;
  bool _pending = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_pending) return;
    final code = _code.text;
    if (code.isEmpty) {
      setState(() => _error = '학교 코드를 입력해 주세요.');
      return;
    }
    setState(() {
      _pending = true;
      _error = null;
    });
    final student = StudentScope.read(context);
    try {
      final school = await student.findSchool(code);
      if (!mounted) return;
      if (student.renewCode(code, school)) {
        showTimetable(context);
      } else {
        openClassStep(context, code, school).ignore();
      }
    } on Object catch (error) {
      if (mounted) setState(() => _error = messageOf(error));
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // 이미 보던 시간표가 있으면 돌아갈 수 있다.
    final cancellable = Navigator.of(context).canPop();
    return Entrance(
      title: '우리 학교 시간표',
      description: '선생님께 받은 학교 코드를 입력해 주세요.',
      buttons: ButtonRow([
        if (cancellable)
          AppButton(
            '취소',
            size: ButtonSize.large,
            onPressed: () => Navigator.of(context).pop(),
          ),
        AppButton(
          '다음',
          tone: ButtonTone.brand,
          size: ButtonSize.large,
          loading: _pending,
          onPressed: _submit,
        ),
      ]),
      children: [
        FormBox(
          label: '학교 코드',
          controller: _code,
          autofocus: true,
          maxLength: 8,
          capitalization: TextCapitalization.characters,
          formatters: [_CodeFormatter()],
          description: '이름이나 학번은 필요하지 않아요.',
          error: _error,
          onChanged: (_) => setState(() => _error = null),
          onSubmitted: _submit,
        ),
      ],
    );
  }
}

/// 학교 코드에 쓰는 영문 대문자와 숫자만 남긴다.
class _CodeFormatter extends TextInputFormatter {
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
