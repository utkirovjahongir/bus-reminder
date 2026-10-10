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
  clock('<circle cx="12" cy="13" r="8"/><path d="M12 9v4l2.5 2.5M9 2h6"/>'),
  bell('<path d="M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9M10 21h4"/>'),
  alarm(
    '<circle cx="12" cy="13" r="8"/><path d="M12 9v4l2 2M5 3L2 6M19 3l3 3"/>',
  ),
  pin(
    '<path d="M12 21s-7-6.2-7-11a7 7 0 0 1 14 0c0 4.8-7 11-7 11z"/>'
    '<circle cx="12" cy="10" r="2.5"/>',
  ),
  battery(
    '<rect x="3" y="7" width="16" height="10" rx="2.5"/>'
    '<path d="M22 11v2M7 10.5v3M11 10.5v3"/>',
  ),
  check('<path d="M5 12.5l4.5 4.5L19 7.5"/>'),
  close('<path d="M6 6l12 12M18 6L6 18"/>'),
  chevron('<path d="M9 5l7 7-7 7"/>'),
  locate(
    '<circle cx="12" cy="12" r="7"/><circle cx="12" cy="12" r="2"/>'
    '<path d="M12 2v3M12 19v3M2 12h3M19 12h3"/>',
  ),
  sun(
    '<circle cx="12" cy="12" r="4"/>'
    '<path d="M12 2v2M12 20v2M2 12h2M20 12h2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4'
    'M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/>',
  ),
  moon('<path d="M20 14.5A8 8 0 0 1 9.5 4a8 8 0 1 0 10.5 10.5z"/>'),
  play('<path d="M8 5.5v13l10.5-6.5z"/>');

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
