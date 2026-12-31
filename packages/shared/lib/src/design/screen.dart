import 'package:material_ui/material_ui.dart';

import 'tokens.dart';
import 'words.dart';

/// 태블릿처럼 넓은 화면에서도 읽기 좋은 너비.
const _maxWidth = 640.0;

Widget _centered(Widget child) => Center(
  heightFactor: 1,
  child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: _maxWidth),
    child: SizedBox(width: double.infinity, child: child),
  ),
);

/// 처음 화면까지 닫는다. 쓰던 내용이 있어 먼저 물어야 하는 화면이 있으면 그 앞에서 멈추고 false를 반환한다.
bool closeScreens(BuildContext context) {
  var closed = true;
  Navigator.of(context).popUntil((route) {
    if (route.isFirst) return true;
    closed = route.popDisposition != RoutePopDisposition.doNotPop;
    return !closed;
  });
  return closed;
}

/// 제목과 버튼이 위에 있고 아래를 스크롤하는 화면.
class Screen extends StatelessWidget {
  const Screen({
    super.key,
    required this.title,
    this.over,
    this.actions = const [],
    this.guide,
    this.bar,
    this.nav,
    this.scroll,
    required this.children,
  });

  final String title;

  /// 제목 위에 작게 적을 내용.
  final String? over;

  /// 제목 아래에 적을 안내.
  final String? guide;

  /// 제목보다 위에 놓을 줄.
  final Widget? bar;

  /// 아래 메뉴.
  final Widget? nav;
  final ScrollController? scroll;
  final List<Widget> actions;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    // 아래 메뉴가 있거나 글자가 크면 내용을 볼 자리가 좁으므로 제목도 함께 스크롤한다.
    final flowing =
        nav != null || MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final heading = Padding(
      padding: EdgeInsets.fromLTRB(20, bar == null ? 16 : 4, 20, 16),
      child: _heading(),
    );
    return Scaffold(
      backgroundColor: Palette.basement,
      bottomNavigationBar: nav,
      body: Column(
        children: [
          ColoredBox(
            color: Palette.layer,
            child: SafeArea(
              bottom: false,
              child: _centered(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (bar case final bar?)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                        child: bar,
                      ),
                    if (!flowing) heading,
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              controller: scroll,
              child: Column(
                children: [
                  if (flowing)
                    ColoredBox(color: Palette.layer, child: _centered(heading)),
                  SafeArea(
                    top: false,
                    child: _centered(
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 16,
                          children: children,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _heading() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 8,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (over case final over?) Text(over, style: Fonts.t4.muted),
              Semantics(
                header: true,
                child: Text(title, style: Fonts.screenTitle),
              ),
            ],
          ),
          if (actions.isNotEmpty)
            Wrap(spacing: 8, runSpacing: 8, children: actions),
        ],
      ),
      if (guide case final guide?) Words(guide, style: Fonts.t4.muted),
    ],
  );
}

/// 화면 안의 흰 묶음.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Palette.layer,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: children,
    ),
  );
}

/// 보여줄 것이 없을 때의 안내.
class EmptyText extends StatelessWidget {
  const EmptyText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 40),
    child: Words(text, style: Fonts.t5.muted, textAlign: TextAlign.center),
  );
}

/// 처음에 하나씩 정하는 화면. 버튼은 아래에 늘 보인다.
class Entrance extends StatelessWidget {
  const Entrance({
    super.key,
    required this.title,
    required this.description,
    required this.children,
    required this.buttons,
  });

  final String title;
  final String description;
  final List<Widget> children;
  final Widget buttons;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: _centered(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 20,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 8,
                          children: [
                            Text(
                              'Uranus School',
                              style: Fonts.t7Bold.tint(Palette.fgBrand),
                            ),
                            Semantics(
                              header: true,
                              child: Words(title, style: Fonts.screenTitle),
                            ),
                            Words(description, style: Fonts.article.muted),
                          ],
                        ),
                        ...children,
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 20),
                child: buttons,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
