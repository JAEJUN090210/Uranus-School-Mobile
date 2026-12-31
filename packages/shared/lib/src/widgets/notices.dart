import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/notice.dart';
import '../data/week.dart';
import '../design/marks.dart';
import '../design/tokens.dart';
import '../design/words.dart';

String _about(Notice notice, DateTime now) => [
  notice.targetLabel,
  ?notice.author,
  receivedAt(DateTime.parse(notice.createdAt), now),
].join(' · ');

/// 공지 제목들. 읽지 않은 공지는 굵게 적고 '새 글'을 붙인다.
class NoticeList extends StatelessWidget {
  const NoticeList({
    super.key,
    required this.notices,
    required this.isRead,
    required this.now,
    required this.onPick,
  });

  final List<Notice> notices;
  final bool Function(Notice notice) isRead;
  final DateTime now;
  final ValueChanged<Notice> onPick;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [for (final notice in notices) _item(notice)],
  );

  Widget _item(Notice notice) {
    final read = isRead(notice);
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        highlightColor: Palette.neutralWeak,
        onTap: () => onPick(notice),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (notice.pinned) const Mark('고정'),
                  if (!read) const Mark('새 글', tone: BadgeTone.brand),
                  Words(notice.title, style: read ? Fonts.t5 : Fonts.t5Bold),
                ],
              ),
              Words(_about(notice, now), style: Fonts.t3.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// 공지 하나. 글에 있는 주소를 누르면 브라우저로 연다.
class NoticeArticle extends StatefulWidget {
  const NoticeArticle({super.key, required this.notice, required this.now});

  final Notice notice;
  final DateTime now;

  @override
  State<NoticeArticle> createState() => _NoticeArticleState();
}

class _NoticeArticleState extends State<NoticeArticle> {
  final _taps = <String, TapGestureRecognizer>{};

  TapGestureRecognizer _open(String link) => _taps.putIfAbsent(
    link,
    () => TapGestureRecognizer()
      ..onTap = () => launchUrl(
        Uri.parse(link),
        mode: LaunchMode.externalApplication,
      ).ignore(),
  );

  @override
  void dispose() {
    for (final tap in _taps.values) {
      tap.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final NoticeArticle(:notice, :now) = widget;
    final edited = notice.editedAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Words(notice.title, style: Fonts.t7Bold),
        ),
        const SizedBox(height: 4),
        Words(
          [
            _about(notice, now),
            if (edited != null)
              '${receivedAt(DateTime.parse(edited), now)}에 수정됨',
          ].join(' · '),
          style: Fonts.t4.muted,
        ),
        const SizedBox(height: 20),
        SelectionArea(
          child: Text.rich(
            TextSpan(
              children: [
                for (final part in splitLinks(notice.body))
                  part.isLink
                      ? TextSpan(
                          text: part.text,
                          recognizer: _open(part.text),
                          style: const TextStyle(
                            color: Palette.fgBrandContrast,
                            decoration: TextDecoration.underline,
                          ),
                        )
                      : TextSpan(text: part.text),
              ],
            ),
            style: Fonts.article,
          ),
        ),
      ],
    );
  }
}
