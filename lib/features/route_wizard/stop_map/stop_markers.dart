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

/// The markers of design 05, drawn at the screen's pixel ratio [dpr] so they
/// stay sharp: a 26 dp `tile` ring for a stop; for the chosen stop a 30 dp
/// `signal` dot with a 4 dp asphalt ring and its name in a `signal` pill.
abstract final class StopMarkers {
  static const _ring = 26.0;
  static const _dot = 30.0;
  static const _gap = 4.0;
  static const _pillPadding = EdgeInsets.symmetric(horizontal: 9, vertical: 5);
  static const _maxNameWidth = 220.0;

  static Future<StopMarker> ring(double dpr) =>
      _draw(dpr, const Size.square(_ring), (canvas) {
        const c = Offset(_ring / 2, _ring / 2);
        canvas
          ..drawCircle(c, _ring / 2, Paint()..color = AppColors.surface)
          ..drawCircle(
            c,
            _ring / 2 - 1,
            Paint()
              ..color = AppColors.tile
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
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
    final size = Size(math.max(pill.width, _dot), pill.height + _gap + _dot);
    final dotCentre = Offset(size.width / 2, pill.height + _gap + _dot / 2);
    return _draw(dpr, size, (canvas) {
      final pillRect = Offset((size.width - pill.width) / 2, 0) & pill;
      canvas.drawRRect(
        RRect.fromRectAndRadius(pillRect, const Radius.circular(10)),
        Paint()..color = AppColors.signal,
      );
      text.paint(
        canvas,
        pillRect.topLeft + Offset(_pillPadding.left, _pillPadding.top),
      );
      canvas
        ..drawCircle(dotCentre, _dot / 2, Paint()..color = AppColors.signal)
        ..drawCircle(
          dotCentre,
          _dot / 2 - 2,
          Paint()
            ..color = AppColors.bg
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4,
        );
    }, math.Point(0.5, dotCentre.dy / size.height));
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
