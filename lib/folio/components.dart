part of 'home.dart';

Widget tap(VoidCallback fn, Widget child) =>
    GestureDetector(behavior: HitTestBehavior.opaque, onTap: fn, child: child);
Widget txt(
  String s, [
  double size = 16,
  bool italic = false,
  Color color = ink,
]) => Text(
  // Keep the printed arrow in text presentation even on emoji-first systems.
  s.replaceAll('↗', '↗\uFE0E'),
  locale: WidgetsBinding.instance.platformDispatcher.locale,
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
  style: TextStyle(
    fontFamily: 'serif',
    fontSize: size,
    fontStyle: italic ? FontStyle.italic : FontStyle.normal,
    color: color,
    height: 1.18,
  ),
);
Widget line() => const Divider(height: 1, color: Color(0xffc9d2ce));
Widget gap(double h) => SizedBox(height: h);
Widget row(List<Widget> children) =>
    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: children);
Widget action(String label, VoidCallback fn) =>
    tap(fn, SizedBox(height: 42, child: Center(child: txt(label, 16, true))));
Widget title(String label, [double size = 46]) => Row(
  children: [
    txt(label, size),
    Transform.translate(
      offset: Offset(8, -size * .3),
      child: Transform.rotate(
        angle: -.5,
        child: Container(
          width: 13,
          height: 7,
          decoration: const BoxDecoration(
            color: Color(0xffd48492),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(12),
              bottomRight: Radius.circular(12),
            ),
          ),
        ),
      ),
    ),
  ],
);
