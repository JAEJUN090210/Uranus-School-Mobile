import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../app.dart';
import '../data/models.dart';
import '../data/teacher.dart';
import 'swap_messages.dart';

/// 요청에 할 수 있는 일. ask가 있으면 이유를 물은 뒤에 한다.
enum _Action {
  accept('수락하기', '/teacher', 'acceptance'),
  reject(
    '거절하기',
    '/teacher',
    'rejection',
    done: '요청을 거절했어요',
    ask: (title: '요청을 거절할까요?', text: '요청한 선생님이 이유를 볼 수 있어요.'),
  ),
  withdraw('요청 취소', '/teacher', 'withdrawal', done: '요청을 취소했어요'),
  approve('승인하기', '/admin', 'approval'),
  giveBack(
    '반려하기',
    '/admin',
    'return',
    done: '요청을 반려했어요',
    ask: (title: '요청을 반려할까요?', text: '두 선생님이 이유를 볼 수 있어요.'),
  ),
  undo(
    '되돌리기',
    '/admin',
    'cancellation',
    done: '교체를 되돌렸어요',
    ask: (title: '교체를 되돌릴까요?', text: '두 수업이 원래 시간으로 돌아가요.'),
  );

  const _Action(this.label, this.base, this.path, {this.done, this.ask});

  final String label;
  final String base;
  final String path;
  final String? done;
  final ({String title, String text})? ask;
}

/// 요청 하나의 내용과 지금 할 수 있는 일.
class SwapScreen extends StatefulWidget {
  const SwapScreen({super.key, required this.id});

  final String id;

  @override
  State<SwapScreen> createState() => _SwapScreenState();
}

class _SwapScreenState extends State<SwapScreen> {
  late final Session _session = TeacherScope.session(context);
  _Action? _running;
  String? _error;

  Swap? _find() => [
    ...?_session.swaps.data,
    ...?_session.allSwaps?.data,
  ].where((swap) => swap.id == widget.id).firstOrNull;

  /// 먼저 적은 것일수록 덜 중요한 일이다.
  List<_Action> _actions(Swap swap, DateTime now) {
    final teacherId = _session.directory.data?.teacherId;
    final admin = _session.me.admin;
    final sent = swap.requester.teacher.id == teacherId;
    if (swap.peer.teacher.id == teacherId &&
        swap.status == SwapStatus.peerPending) {
      return const [_Action.reject, _Action.accept];
    }
    if (admin && swap.status == SwapStatus.adminPending) {
      // 요청한 관리자가 직접 승인할 수도, 취소할 수도 있다.
      return [if (sent) _Action.withdraw, _Action.giveBack, _Action.approve];
    }
    if (sent && swap.status.pending) return const [_Action.withdraw];
    if (admin &&
        swap.status == SwapStatus.applied &&
        swap.expiresAt.isAfter(now)) {
      return const [_Action.undo];
    }
    return const [];
  }

  Future<void> _start(_Action action) async {
    if (_running != null) return;
    if (action.ask case final ask?) {
      await showSheet<void>(
        context,
        (_) => _NoteDialog(
          title: ask.title,
          text: ask.text,
          confirm: action.label,
          onConfirm: (note) => _run(action, note),
        ),
      );
      return;
    }
    setState(() {
      _running = action;
      _error = null;
    });
    final error = await _run(action);
    if (!mounted) return;
    setState(() {
      _running = null;
      _error = error;
    });
  }

  /// 하지 못했으면 이유를 돌려준다.
  Future<String?> _run(_Action action, [String? note]) async {
    try {
      final saved = Swap.fromJson(
        await _session.act(
          'POST',
          '${action.base}/swaps/${widget.id}/${action.path}',
          note == null ? null : {'note': note},
        ) as Json,
      );
      if (!mounted) return null;
      showToast(
        context,
        action.done ??
            // 수락하거나 승인했는데 그사이 시간표가 바뀌었으면 서버가 취소한다.
            switch (saved.status) {
              SwapStatus.cancelled => '그사이 시간표가 바뀌어서 교체하지 못했어요',
              SwapStatus.applied => '교체를 시간표에 반영했어요',
              _ => '수락했어요. 관리자가 승인하면 시간표에 반영돼요',
            },
      );
      return null;
    } on Object catch (error) {
      return messageOf(error, {
        ...swapMessages,
        // 되돌릴 때는 원래 시간에 새로 맡은 수업이 있어서 안 될 수 있다.
        if (action == _Action.undo)
          'NOT_SWAPPABLE': '원래 시간에 새로 맡은 수업이 있어서 되돌릴 수 없어요.',
      });
    }
  }

  @override
  Widget build(BuildContext context) => NowBuilder(
    builder: (context, now) => ListenableBuilder(
      listenable: Listenable.merge([
        _session.swaps,
        _session.allSwaps,
        _session.directory,
      ]),
      builder: (context, _) {
        final swap = _find();
        return Screen(
          over: _session.me.school,
          title: '수업 교체',
          actions: [
            AppButton('목록으로', onPressed: () => Navigator.of(context).pop()),
          ],
          children: [
            Panel(
              children: swap == null
                  ? const [EmptyText('이제 볼 수 없는 요청이에요.')]
                  : _content(swap, _actions(swap, now)),
            ),
          ],
        );
      },
    ),
  );

  List<Widget> _content(Swap swap, List<_Action> actions) {
    String describe(Side side, Side other) =>
        '${side.teacher.name} · ${side.classes} ${side.lesson}\n${side.place} → ${other.place}';
    return [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        children: [
          Semantics(header: true, child: Text('교체 내용', style: Fonts.t6Bold)),
          Mark(swap.status.label, tone: swap.status.tone),
        ],
      ),
      Details({
        '요청한 교사': describe(swap.requester, swap.peer),
        '상대 교사': describe(swap.peer, swap.requester),
        '사유': swap.reason,
        if (swap.note case final note? when note.isNotEmpty)
          (swap.status == SwapStatus.cancelled ? '취소 이유' : '이유'): note,
      }),
      if (_error case final error?) Callout(error, tone: CalloutTone.critical),
      if (actions.isNotEmpty)
        ButtonRow([
          for (final (index, action) in actions.indexed)
            AppButton(
              action.label,
              size: actions.length > 2 ? ButtonSize.medium : ButtonSize.large,
              tone: index > 0 && index == actions.length - 1
                  ? ButtonTone.brand
                  : ButtonTone.weak,
              loading: _running == action,
              onPressed: () => _start(action),
            ),
        ]),
    ];
  }
}

/// 이유를 적고 하는 일의 창. 하지 못하면 이유를 보여주고 닫지 않는다.
class _NoteDialog extends StatefulWidget {
  const _NoteDialog({
    required this.title,
    required this.text,
    required this.confirm,
    required this.onConfirm,
  });

  final String title;
  final String text;
  final String confirm;
  final Future<String?> Function(String note) onConfirm;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  final _note = TextEditingController();
  String? _error;
  bool _pending = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_pending) return;
    setState(() {
      _pending = true;
      _error = null;
    });
    final error = await widget.onConfirm(_note.text.trim());
    if (!mounted) return;
    if (error == null) return Navigator.of(context).pop();
    setState(() {
      _pending = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) => DialogBox(
    title: widget.title,
    children: [
      const SizedBox(height: 6),
      Words(widget.text),
      const SizedBox(height: 16),
      FormBox(
        label: '이유',
        controller: _note,
        maxLength: 200,
        prose: true,
        description: '쓰지 않아도 돼요.',
        error: _error,
      ),
      const SizedBox(height: 16),
      ButtonRow([
        AppButton(
          '그만두기',
          onPressed: _pending ? null : () => Navigator.of(context).pop(),
        ),
        AppButton(
          widget.confirm,
          tone: ButtonTone.strong,
          loading: _pending,
          onPressed: _submit,
        ),
      ]),
    ],
  );
}
