import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../app.dart';

const _policy = '영문, 숫자, 특수문자를 모두 넣어 8자 이상으로 정해 주세요.';

const _messages = {
  'CURRENT_PASSWORD_MISMATCH': '지금 비밀번호가 맞지 않아요.',
  'PASSWORD_POLICY': _policy,
  'PASSWORD_TOO_LONG': '비밀번호가 너무 길어요.',
  'PASSWORD_UNCHANGED': '지금 비밀번호와 다른 비밀번호로 정해 주세요.',
};

/// 서버와 같은 조건을 먼저 확인해 바로 알려준다.
bool isStrong(String password) =>
    password.length >= 8 &&
    password.contains(RegExp('[A-Za-z]')) &&
    password.contains(RegExp('[0-9]')) &&
    password.contains(RegExp(r'[^\p{L}\p{N}\s]', unicode: true));

/// 임시 비밀번호로 로그인하면 다른 화면보다 먼저 나온다.
class PasswordScreen extends StatefulWidget {
  const PasswordScreen({super.key});

  @override
  State<PasswordScreen> createState() => _PasswordScreenState();
}

class _PasswordScreenState extends State<PasswordScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();
  String? _error;
  bool _pending = false;
  bool _checked = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_pending) return;
    setState(() => _checked = true);
    if (_current.text.isEmpty ||
        !isStrong(_next.text) ||
        _next.text != _again.text) {
      return;
    }
    setState(() {
      _pending = true;
      _error = null;
    });
    try {
      await TeacherScope.of(context).changePassword(_current.text, _next.text);
      TextInput.finishAutofillContext();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _pending = false;
        _error = messageOf(error, _messages);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    void update(String _) => setState(() {});
    return Entrance(
      title: '새 비밀번호를 정해 주세요',
      description: '받은 임시 비밀번호는 한 번만 쓸 수 있어요.',
      buttons: ButtonRow([
        AppButton(
          '로그아웃',
          size: ButtonSize.large,
          onPressed: _pending ? null : TeacherScope.of(context).logout,
        ),
        AppButton(
          '바꾸기',
          tone: ButtonTone.brand,
          size: ButtonSize.large,
          loading: _pending,
          onPressed: _submit,
        ),
      ]),
      children: [
        if (_error case final error?)
          Callout(error, tone: CalloutTone.critical),
        AutofillGroup(
          child: Column(
            spacing: 20,
            children: [
              FormBox(
                label: '지금 비밀번호',
                controller: _current,
                secret: true,
                maxLength: 200,
                autofill: AutofillHints.password,
                error: _checked && _current.text.isEmpty
                    ? '지금 비밀번호를 입력해 주세요.'
                    : null,
                onChanged: update,
              ),
              FormBox(
                label: '새 비밀번호',
                controller: _next,
                secret: true,
                maxLength: 72,
                autofill: AutofillHints.newPassword,
                description: _policy,
                error: _checked && !isStrong(_next.text) ? _policy : null,
                onChanged: update,
              ),
              FormBox(
                label: '새 비밀번호 한 번 더',
                controller: _again,
                secret: true,
                maxLength: 72,
                autofill: AutofillHints.newPassword,
                error: _checked && _next.text != _again.text
                    ? '새 비밀번호와 똑같이 입력해 주세요.'
                    : null,
                onChanged: update,
                onSubmitted: _submit,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
