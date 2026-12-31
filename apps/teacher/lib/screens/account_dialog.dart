import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../app.dart';

/// 로그인한 사람과 로그아웃.
class AccountDialog extends StatelessWidget {
  const AccountDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final me = TeacherScope.session(context).me;
    final push = TeacherScope.of(context).push;
    return DialogBox(
      title: me.name,
      children: [
        const SizedBox(height: 4),
        Words(
          '${me.school} ${me.admin ? '학교 관리자' : '교사'} · ${me.loginId}',
          style: Fonts.t4.muted,
        ),
        if (push.available) const SizedBox(height: 16),
        PushChoices(push),
        const SizedBox(height: 16),
        Words('로그아웃하면 이 휴대폰에 받아 둔 시간표와 공지를 지워요.', style: Fonts.t4.muted),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            AppButton(
              '로그아웃',
              size: ButtonSize.small,
              onPressed: TeacherScope.of(context).logout,
            ),
            AppButton(
              '라이선스',
              size: ButtonSize.small,
              onPressed: () => showLicensePage(
                context: context,
                applicationName: 'Uranus School 교사용',
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        AppButton('닫기', onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }
}
