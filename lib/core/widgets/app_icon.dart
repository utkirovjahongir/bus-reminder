import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Thin line icons, drawn from the same SVG paths as `design/screens/`.
/// They take the colour of [AppIcon.color] (the SVG uses `currentColor`).
enum AppIcons {
  home('<path d="M3 11l9-7 9 7v9a1 1 0 0 1-1 1h-5v-6H9v6H4a1 1 0 0 1-1-1z"/>'),
  routes(
    '<circle cx="6" cy="18" r="2.5"/><circle cx="18" cy="6" r="2.5"/>'
    '<path d="M8.5 18H15a3 3 0 0 0 0-6H9a3 3 0 0 1 0-6h6.5"/>',
  ),
  settings(
    '<path d="M4 7h10M18 7h2M4 17h4M12 17h8"/>'
    '<circle cx="16" cy="7" r="2"/><circle cx="10" cy="17" r="2"/>',
  ),
  plus('<path d="M12 5v14M5 12h14"/>'),
  back('<path d="M15 5l-7 7 7 7"/>'),
  bus(
    '<rect x="4" y="3" width="16" height="14" rx="3"/>'
    '<path d="M4 11h16M8 21v-4M16 21v-4"/>'
    '<circle cx="8" cy="14" r="0.6"/><circle cx="16" cy="14" r="0.6"/>',
  ),
  clock('<circle cx="12" cy="13" r="8"/><path d="M12 9v4l2.5 2.5M9 2h6"/>');

  const AppIcons(this.body);

  /// SVG elements inside a 24×24 view box.
  final String body;
}

class AppIcon extends StatelessWidget {
  const AppIcon(
    this.icon, {
    super.key,
    this.size = 24,
    this.strokeWidth = 2,
    required this.color,
  });

  final AppIcons icon;
  final double size;
  final double strokeWidth;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" '
      'stroke="currentColor" stroke-width="$strokeWidth" '
      'stroke-linecap="round" stroke-linejoin="round">${icon.body}</svg>',
      width: size,
      height: size,
      theme: SvgTheme(currentColor: color),
    );
  }
}
