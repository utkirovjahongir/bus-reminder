import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';

/// A marker picture and the point of it that sits on the stop.
final class StopMarker {
  const StopMarker(this.image, this.anchor);

  final ui.Image image;

  /// Normalised: (0.5, 0.5) is the centre of the picture.
  final math.Point<double> anchor;
}

/// The map's markers (docs/SPEC.md §7), drawn at the screen's pixel ratio
/// [dpr] so they stay sharp. A stop is a bus-stop sign: a `tile` rounded
/// square with the bus glyph of `AppIcons.bus`; the chosen stop is the same
/// sign, larger and in `signal`, under its name.
abstract final class StopMarkers {
  static const _sign = 22.0;
  static const _chosenSign = 30.0;
  static const _user = 20.0;
  static const _gap = 4.0;
  static const _pillPadding = EdgeInsets.symmetric(horizontal: 9, vertical: 5);
  static const _maxNameWidth = 220.0;

  static Future<StopMarker> stop(double dpr) => _draw(
    dpr,
    const Size.square(_sign),
    (canvas) => _paintSign(canvas, Offset.zero, _sign, AppColors.tile),
    const math.Point(0.5, 0.5),
  );

  /// The user (design 05): a 14 dp `text` dot inside a 3 dp `tile` ring.
  static Future<StopMarker> user(double dpr) =>
      _draw(dpr, const Size.square(_user), (canvas) {
        const c = Offset(_user / 2, _user / 2);
        canvas
          ..drawCircle(c, _user / 2, Paint()..color = AppColors.tile)
          ..drawCircle(c, _user / 2 - 3, Paint()..color = AppColors.text);
      }, const math.Point(0.5, 0.5));

  static Future<StopMarker> chosen(String name, double dpr) {
    final text = TextPainter(
      text: TextSpan(
        text: name,
        style: const TextStyle(
          fontFamily: AppText.body,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppColors.onLight,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: _maxNameWidth);
    final pill = Size(
      text.width + _pillPadding.horizontal,
      text.height + _pillPadding.vertical,
    );
    final size = Size(
      math.max(pill.width, _chosenSign),
      pill.height + _gap + _chosenSign,
    );
    final signTop = pill.height + _gap;
    return _draw(
      dpr,
      size,
      (canvas) {
        final pillRect = Offset((size.width - pill.width) / 2, 0) & pill;
        canvas.drawRRect(
          RRect.fromRectAndRadius(pillRect, const Radius.circular(10)),
          Paint()..color = AppColors.signal,
        );
        text.paint(
          canvas,
          pillRect.topLeft + Offset(_pillPadding.left, _pillPadding.top),
        );
        _paintSign(
          canvas,
          Offset((size.width - _chosenSign) / 2, signTop),
          _chosenSign,
          AppColors.signal,
        );
      },
      math.Point(0.5, (signTop + _chosenSign / 2) / size.height),
    );
  }

  /// A rounded square with an asphalt edge (readable on day and night maps)
  /// and the bus of `AppIcons.bus`, drawn from its 24-unit SVG.
  static void _paintSign(Canvas canvas, Offset at, double side, Color fill) {
    final edge = side * 0.07;
    final outer = RRect.fromRectAndRadius(
      at & Size.square(side),
      Radius.circular(side * 0.28),
    );
    canvas
      ..drawRRect(outer, Paint()..color = AppColors.bg)
      ..drawRRect(outer.deflate(edge), Paint()..color = fill);

    // The glyph fills 70 % of the sign; units are the SVG's 24.
    final glyph = side * 0.7;
    final u = glyph / 24;
    final o = at + Offset((side - glyph) / 2, (side - glyph) / 2);
    Offset p(double x, double y) => o + Offset(x * u, y * u);
    final stroke = Paint()
      ..color = AppColors.onLight
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2 * u
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromPoints(p(4, 3), p(20, 17)),
          Radius.circular(3 * u),
        ),
        stroke,
      )
      ..drawLine(p(4, 11), p(20, 11), stroke)
      ..drawLine(p(8, 21), p(8, 17), stroke)
      ..drawLine(p(16, 21), p(16, 17), stroke)
      ..drawCircle(p(8, 14), 1.2 * u, Paint()..color = AppColors.onLight)
      ..drawCircle(p(16, 14), 1.2 * u, Paint()..color = AppColors.onLight);
  }

  static Future<StopMarker> _draw(
    double dpr,
    Size size,
    void Function(Canvas canvas) paint,
    math.Point<double> anchor,
  ) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(dpr);
    paint(canvas);
    final image = await recorder.endRecording().toImage(
      (size.width * dpr).ceil(),
      (size.height * dpr).ceil(),
    );
    return StopMarker(image, anchor);
  }
}
