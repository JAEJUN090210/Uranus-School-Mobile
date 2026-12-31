import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../app.dart';
import '../data/models.dart';
import '../data/teacher.dart';
import '../leave_guard.dart';
import 'notices_tab.dart';

/// 공지를 쓰거나 고친다. notice가 없으면 새로 쓴다.
class NoticeFormScreen extends StatefulWidget {
  const NoticeFormScreen({super.key, this.notice});

  final Notice? notice;

  @override
  State<NoticeFormScreen> createState() => _NoticeFormScreenState();
}

class _NoticeFormScreenState extends State<NoticeFormScreen> {
  late final Session _session = TeacherScope.session(context);
  late final _title = TextEditingController(text: widget.notice?.title);
  late final _body = TextEditingController(text: widget.notice?.body);
  late bool _wholeSchool = widget.notice?.wholeSchool ?? false;
  late List<Target> _targets = widget.notice?.targets ?? const [];
  String? _error;
  bool _submitted = false;
  bool _pending = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  bool get _dirty =>
      _title.text != (widget.notice?.title ?? '') ||
      _body.text != (widget.notice?.body ?? '') ||
      _wholeSchool != (widget.notice?.wholeSchool ?? false) ||
      !setEquals(
        _targets.toSet(),
        (widget.notice?.targets ?? const <Target>[]).toSet(),
      );

  Future<void> _submit() async {
    if (_pending) return;
    setState(() => _submitted = true);
    final title = _title.text.trim();
    final body = _body.text.trim();
    if (title.isEmpty || body.isEmpty || (!_wholeSchool && _targets.isEmpty)) {
      return;
    }
    setState(() {
      _pending = true;
      _error = null;
    });
    final notice = widget.notice;
    try {
      await _session.act(
        notice == null ? 'POST' : 'PUT',
        notice == null ? '/teacher/notices' : '/teacher/notices/${notice.id}',
        {
          'title': title,
          'body': body,
          'wholeSchool': _wholeSchool,
          'targets': [
            if (!_wholeSchool)
              for (final (:grade, :number) in _targets)
                {'grade': grade, 'number': number},
          ],
        },
      );
      if (!mounted) return;
      showToast(context, notice == null ? '공지를 올렸어요' : '공지를 고쳤어요');
      Navigator.of(context).pop();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _pending = false;
        _error = messageOf(error, noticeMessages);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final writing = widget.notice == null;
    void update(String _) => setState(() => _error = null);
    return LeaveGuard(
      dirty: _dirty && !_pending,
      child: Screen(
        over: '공지',
        title: writing ? '공지 쓰기' : '공지 고치기',
        actions: [
          AppButton('취소', onPressed: () => Navigator.of(context).maybePop()),
        ],
        children: [
          Panel(
            children: [
              Words(
                '학교 코드를 아는 사람은 누구나 볼 수 있어요.\n학생의 이름이나 연락처 같은 개인정보는 쓰지 마세요.',
                style: Fonts.t4.muted,
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  Text('대상', style: Fonts.t5Medium),
                  if (_session.me.admin)
                    CheckRow(
                      label: '학교 전체',
                      checked: _wholeSchool,
                      onChanged: (value) =>
                          setState(() => _wholeSchool = value),
                    ),
                  if (!_wholeSchool)
                    ListenableBuilder(
                      listenable: _session.directory,
                      builder: (context, _) => _targetPills(),
                    ),
                  if (_submitted && !_wholeSchool && _targets.isEmpty)
                    Semantics(
                      liveRegion: true,
                      child: Words(
                        '공지를 볼 학년이나 반을 골라 주세요.',
                        style: Fonts.t4.tint(Palette.fgCritical),
                      ),
                    ),
                ],
              ),
              FormBox(
                label: '제목',
                controller: _title,
                maxLength: 100,
                prose: true,
                error: _submitted && _title.text.trim().isEmpty
                    ? '제목을 써 주세요.'
                    : null,
                onChanged: update,
              ),
              FormBox(
                label: '내용',
                controller: _body,
                maxLength: 2000,
                lines: 6,
                prose: true,
                error: _submitted && _body.text.trim().isEmpty
                    ? '내용을 써 주세요.'
                    : null,
                onChanged: update,
              ),
              if (_error case final error?)
                Callout(error, tone: CalloutTone.critical),
              AppButton(
                writing ? '올리기' : '저장하기',
                tone: ButtonTone.brand,
                size: ButtonSize.large,
                loading: _pending,
                onPressed: writing || _dirty ? _submit : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 학년 전체나 반을 여러 개 고른다.
  Widget _targetPills() {
    final classes = _session.directory.data?.classes ?? const [];
    final grades = {for (final item in classes) item.grade};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        for (final grade in grades)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Pill(
                label: '$grade학년 전체',
                selected: isWholeGrade(_targets, grade),
                onTap: () =>
                    setState(() => _targets = toggleGrade(_targets, grade)),
              ),
              for (final item in classes)
                if (item.grade == grade) _classPill(classes, item),
            ],
          ),
      ],
    );
  }

  Widget _classPill(
    List<({int grade, int number})> classes,
    ({int grade, int number}) item,
  ) {
    Target target(({int grade, int number}) value) =>
        (grade: value.grade, number: value.number);
    final members = [
      for (final other in classes)
        if (other.grade == item.grade) target(other),
    ];
    return Pill(
      label: '${item.grade}-${item.number}',
      selected:
          isWholeGrade(_targets, item.grade) || _targets.contains(target(item)),
      onTap: () => setState(
        () => _targets = toggleClass(_targets, members, target(item)),
      ),
    );
  }
}
