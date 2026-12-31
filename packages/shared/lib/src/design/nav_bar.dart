import 'package:material_ui/material_ui.dart';

import 'buttons.dart';
import 'tokens.dart';

/// 메뉴 하나. count는 메뉴에 붙일 수이고 unit은 그 뜻이다. 예: "답할 요청"
typedef NavItem = ({String label, IconData icon, int count, String unit});

/// 화면 아래에 늘 있는 메뉴.
class NavBar extends StatelessWidget {
  const NavBar({
    super.key,
    required this.items,
    required this.current,
    required this.onPick,
  });

  final List<NavItem> items;
  final int current;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Palette.layer,
      border: Border(top: BorderSide(color: Palette.strokeSubtle)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (index, item) in items.indexed)
              Expanded(child: _item(index, item)),
          ],
        ),
      ),
    ),
  );

  Widget _item(int index, NavItem item) {
    final selected = index == current;
    final color = selected ? Palette.fgBrandContrast : Palette.fgMuted;
    return Semantics(
      label: item.count > 0
          ? '${item.label}, ${item.unit} ${item.count}건'
          : item.label,
      button: true,
      selected: selected,
      excludeSemantics: true,
      onTap: () => onPick(index),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => onPick(index),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 2,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(item.icon, size: 24, color: color),
                  if (item.count > 0)
                    Positioned(
                      left: 14,
                      top: -6,
                      // 글자를 크게 써도 아이콘을 다 가리지 않게 한다.
                      child: MediaQuery.withNoTextScaling(
                        child: CountBadge(item.count),
                      ),
                    ),
                ],
              ),
              Text(
                item.label,
                textAlign: TextAlign.center,
                style: (selected ? Fonts.t3Bold : Fonts.t3)
                    .copyWith(fontSize: 12)
                    .tint(color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
