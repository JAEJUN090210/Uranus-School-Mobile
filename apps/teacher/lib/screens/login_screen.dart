import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../app.dart';

/// 이 화면에서만 다르게 적을 문장.
const _messages = {
  'INVALID_CREDENTIALS': '학교 코드, 아이디, 비밀번호를 다시 확인해 주세요.',
  'ACCOUNT_LOCKED':
      '여러 번 틀려서 30분 동안 로그인할 수 없어요. 급하면 학교 관리자에게 비밀번호 초기화를 요청해 주세요.',
};

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.notice});

  /// 로그아웃된 이유처럼 화면을 열 때 보여줄 안내.
  final String? notice;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late final _code = TextEditingController(
    text: TeacherScope.of(context).schoolCode,
  );
  final _id = TextEditingController();
  final _password = TextEditingController();
  late String? _error = widget.notice;
  bool _pending = false;

  /// 비어 있는 칸은 로그인을 누른 뒤에만 알려준다.
  bool _checked = false;

  @override
  void dispose() {
    _code.dispose();
    _id.dispose();
    _password.dispose();
    super.dispose();
  }

  String? _missing(TextEditingController field, String message) =>
      _checked && field.text.trim().isEmpty ? message : null;

  Future<void> _submit() async {
    if (_pending) return;
    final code = _code.text.trim();
    final id = _id.text.trim();
    setState(() => _checked = true);
    if (code.isEmpty || id.isEmpty || _password.text.isEmpty) return;
    setState(() {
      _pending = true;
      _error = null;
    });
    try {
      await TeacherScope.of(context).login(code, id, _password.text);
      TextInput.finishAutofillContext();
    } on Object catch (error) {
      if (!mounted) return;
      _password.clear();
      setState(() {
        _pending = false;
        _checked = false;
        _error = messageOf(error, _messages);
      });
    }
  }

  @override
  Widget build(BuildContext context) => Entrance(
    title: '선생님, 안녕하세요',
    description: '학교에서 받은 정보로 로그인해 주세요.',
    buttons: AppButton(
      '로그인',
      tone: ButtonTone.brand,
      size: ButtonSize.large,
      loading: _pending,
      onPressed: _submit,
    ),
    children: [
      if (_error case final error?) Callout(error, tone: CalloutTone.critical),
      AutofillGroup(
        child: Column(
          spacing: 20,
          children: [
            FormBox(
              label: '학교 코드',
              controller: _code,
              maxLength: 20,
              capitalization: TextCapitalization.characters,
              formatters: [CodeFormatter()],
              error: _missing(_code, '학교 코드를 입력해 주세요.'),
              onChanged: (_) => setState(() {}),
            ),
            FormBox(
              label: '아이디',
              controller: _id,
              maxLength: 50,
              autofill: AutofillHints.username,
              error: _missing(_id, '아이디를 입력해 주세요.'),
              onChanged: (_) => setState(() {}),
            ),
            FormBox(
              label: '비밀번호',
              controller: _password,
              maxLength: 200,
              secret: true,
              autofill: AutofillHints.password,
              error: _missing(_password, '비밀번호를 입력해 주세요.'),
              onChanged: (_) => setState(() {}),
              onSubmitted: _submit,
            ),
          ],
        ),
      ),
      Words('비밀번호를 잊었다면 학교 관리자에게 초기화를 요청해 주세요.', style: Fonts.t4.muted),
    ],
  );
}
