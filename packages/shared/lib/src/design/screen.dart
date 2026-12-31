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

/// 제목과 버튼이 위에 있고 아래를 스크롤하는 화면.
class Screen extends StatelessWidget {
  const Screen({
    super.key,
    required this.title,
    required this.over,
    required this.actions,
    required this.children,
  });

  final String title;

  /// 제목 위에 작게 적을 내용.
  final String over;
  final List<Widget> actions;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Palette.basement,
    body: Column(
      children: [
        ColoredBox(
          color: Palette.layer,
          child: SafeArea(
            bottom: false,
            child: _centered(
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(over, style: Fonts.t4.muted),
                        Semantics(
                          header: true,
                          child: Text(title, style: Fonts.screenTitle),
                        ),
                      ],
                    ),
                    Wrap(spacing: 8, runSpacing: 8, children: actions),
                  ],
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            child: SafeArea(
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
          ),
        ),
      ],
    ),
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
