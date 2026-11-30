
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class IsometricClinicIllustration extends StatefulWidget {
  final double width;
  final double height;
  final bool compact;

  const IsometricClinicIllustration({
    super.key,
    this.width = 240,
    this.height = 160,
    this.compact = false,
  });

  @override
  State<IsometricClinicIllustration> createState() => _IsometricClinicIllustrationState();
}

class _IsometricClinicIllustrationState extends State<IsometricClinicIllustration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _floatAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );

    _floatAnimation = Tween<double>(begin: -3.0, end: 3.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );

    bool isTest = false;
    assert(() {
      if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
        isTest = true;
      }
      return true;
    }());

    if (!isTest) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final dy = reduceMotion ? 0.0 : _floatAnimation.value;
          return Transform.translate(
            offset: Offset(0, dy),
            child: SizedBox(
              width: widget.width,
              height: widget.height,
              child: CustomPaint(
                painter: _IsometricClinicPainter(compact: widget.compact),
                size: Size(widget.width, widget.height),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _IsometricClinicPainter extends CustomPainter {
  final bool compact;

  _IsometricClinicPainter({this.compact = false});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height * 0.58;
    final scale = (size.width / (compact ? 220 : 280)).clamp(0.6, 1.2);

    final shadowPaint = Paint()
      ..color = AppColors.inkBlue.withValues(alpha: 0.07)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);

    // 1. Soft Isometric Ground Shadow
    final shadowPath = Path()
      ..moveTo(cx - 85 * scale, cy + 20 * scale)
      ..lineTo(cx + 8 * scale, cy - 25 * scale)
      ..lineTo(cx + 95 * scale, cy + 22 * scale)
      ..lineTo(cx + 5 * scale, cy + 65 * scale)
      ..close();
    canvas.drawPath(shadowPath, shadowPaint);

    // Coordinate Transform helper for 3D Isometric projection
    // Iso angles: 30 degrees (cos 30 = 0.866, sin 30 = 0.5)
    Offset toScreen(double x, double y, double z) {
      final sx = cx + (x - y) * 0.866 * scale;
      final sy = cy + (x + y) * 0.5 * scale - z * scale;
      return Offset(sx, sy);
    }

    void drawIsoPolygon(List<List<double>> pts, Color color, [Color? strokeColor]) {
      final path = Path();
      final p0 = toScreen(pts[0][0], pts[0][1], pts[0][2]);
      path.moveTo(p0.dx, p0.dy);
      for (int i = 1; i < pts.length; i++) {
        final p = toScreen(pts[i][0], pts[i][1], pts[i][2]);
        path.lineTo(p.dx, p.dy);
      }
      path.close();

      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.fill;
      canvas.drawPath(path, paint);

      if (strokeColor != null) {
        final stroke = Paint()
          ..color = strokeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0;
        canvas.drawPath(path, stroke);
      }
    }

    // 2. Base Foundation Slab
    drawIsoPolygon([
      [-52, -42, 0],
      [52, -42, 0],
      [52, 42, 0],
      [-52, 42, 0],
    ], const Color(0xFFE2E8F0));

    // 3. Main Clinic Building Body (Length: 90, Width: 70, Height: 65)
    // Left Wall (shade: cooler, shadow-facing)
    drawIsoPolygon([
      [-45, -35, 0],
      [-45, 35, 0],
      [-45, 35, 65],
      [-45, -35, 65],
    ], const Color(0xFFEDF2F7));

    // Right Wall (shade: lighter, direct light)
    drawIsoPolygon([
      [-45, 35, 0],
      [45, 35, 0],
      [45, 35, 65],
      [-45, 35, 65],
    ], const Color(0xFFF7FAFC));

    // 4. Tinted Glass Ribbon Windows on Right Wall
    // Floor 1 Windows
    drawIsoPolygon([
      [-35, 35.5, 12],
      [-5, 35.5, 12],
      [-5, 35.5, 30],
      [-35, 35.5, 30],
    ], const Color(0xFF81E6D9).withValues(alpha: 0.85));

    // Floor 2 Windows
    drawIsoPolygon([
      [-35, 35.5, 38],
      [35, 35.5, 38],
      [35, 35.5, 56],
      [-35, 35.5, 56],
    ], const Color(0xFFB2F5EA).withValues(alpha: 0.9));

    // Glass Window Mullions / Divider accents
    drawIsoPolygon([
      [-20, 35.6, 38],
      [-19, 35.6, 38],
      [-19, 35.6, 56],
      [-20, 35.6, 56],
    ], const Color(0xFF006B63));

    drawIsoPolygon([
      [5, 35.6, 38],
      [6, 35.6, 38],
      [6, 35.6, 56],
      [5, 35.6, 56],
    ], const Color(0xFF006B63));

    // 5. Automatic Glass Entrance (Floor 1 Right)
    drawIsoPolygon([
      [5, 35.5, 0],
      [35, 35.5, 0],
      [35, 35.5, 30],
      [5, 35.5, 30],
    ], const Color(0xFF006B63));

    // Entrance Glass Door Panels
    drawIsoPolygon([
      [8, 35.6, 2],
      [18, 35.6, 2],
      [18, 35.6, 28],
      [8, 35.6, 28],
    ], const Color(0xFFE6FFFA));

    drawIsoPolygon([
      [22, 35.6, 2],
      [32, 35.6, 2],
      [32, 35.6, 28],
      [22, 35.6, 28],
    ], const Color(0xFFE6FFFA));

    // Entrance Canopy Overhang
    drawIsoPolygon([
      [3, 35, 31],
      [37, 35, 31],
      [37, 47, 31],
      [3, 47, 31],
    ], const Color(0xFF006B63));

    // Canopy Left Edge
    drawIsoPolygon([
      [3, 35, 31],
      [3, 47, 31],
      [3, 47, 29],
      [3, 35, 29],
    ], const Color(0xFF00524C));

    // 6. Layered Clinic Roof (Teal parapet + White deck)
    // Parapet trim
    drawIsoPolygon([
      [-47, -37, 65],
      [47, -37, 65],
      [47, 37, 65],
      [-47, 37, 65],
    ], const Color(0xFF006B63));

    // Inner Roof Deck
    drawIsoPolygon([
      [-42, -32, 66],
      [42, -32, 66],
      [42, 32, 66],
      [-42, 32, 66],
    ], const Color(0xFFE2E8F0));

    // 7. Rooftop HVAC / Clean Medical Tower
    drawIsoPolygon([
      [-20, -18, 66],
      [10, -18, 66],
      [10, 10, 66],
      [-20, 10, 66],
    ], const Color(0xFFCBD5E1));

    drawIsoPolygon([
      [-20, 10, 66],
      [10, 10, 66],
      [10, 10, 78],
      [-20, 10, 78],
    ], const Color(0xFFE2E8F0));

    drawIsoPolygon([
      [-20, -18, 78],
      [10, -18, 78],
      [10, 10, 78],
      [-20, 10, 78],
    ], const Color(0xFFF1F5F9));

    // 8. Iconic 3D Medical Cross (+)
    // Draw Cross on front parapet tower
    // Vertical Bar of Cross
    drawIsoPolygon([
      [-8, 10.2, 69],
      [-2, 10.2, 69],
      [-2, 10.2, 85],
      [-8, 10.2, 85],
    ], const Color(0xFF006B63));

    // Horizontal Bar of Cross
    drawIsoPolygon([
      [-14, 10.2, 74],
      [4, 10.2, 74],
      [4, 10.2, 80],
      [-14, 10.2, 80],
    ], const Color(0xFF006B63));

    // White Cross Accent on top face
    drawIsoPolygon([
      [-6, 10.3, 71],
      [-4, 10.3, 71],
      [-4, 10.3, 83],
      [-6, 10.3, 83],
    ], Colors.white);

    drawIsoPolygon([
      [-12, 10.3, 75.5],
      [2, 10.3, 75.5],
      [2, 10.3, 78.5],
      [-12, 10.3, 78.5],
    ], Colors.white);

    // 9. Welcoming Clinic Pathway with soft green lawn accent
    drawIsoPolygon([
      [-58, 45, 0],
      [-25, 45, 0],
      [-25, 75, 0],
      [-58, 75, 0],
    ], const Color(0xFFD1FAE5)); // Soft green garden bed

    drawIsoPolygon([
      [10, 36, 0.5],
      [30, 36, 0.5],
      [30, 68, 0.5],
      [10, 68, 0.5],
    ], const Color(0xFFF1F5F9)); // Walkway to entrance

    // 10. Recessed Entrance Cavity & Shadow
    drawIsoPolygon([
      [8, 32, 0.2],
      [32, 32, 0.2],
      [32, 35.4, 0.2],
      [8, 35.4, 0.2],
    ], const Color(0xFFCBD5E1)); // Recessed floor porch

    drawIsoPolygon([
      [8, 32, 0],
      [8, 35.4, 0],
      [8, 35.4, 30],
      [8, 32, 30],
    ], const Color(0xFF94A3B8)); // Left inner alcove wall shadow

    // 11. Custom 3D Isometric Tree (Trunk + Foliage blocks)
    // Tree Trunk on garden bed (-42, 58)
    drawIsoPolygon([
      [-44, 56, 0],
      [-40, 56, 0],
      [-40, 60, 0],
      [-44, 60, 0],
    ], const Color(0xFF78350F)); // Brown trunk base

    drawIsoPolygon([
      [-44, 56, 0],
      [-44, 60, 0],
      [-44, 60, 14],
      [-44, 56, 14],
    ], const Color(0xFF92400E)); // Trunk left shade

    drawIsoPolygon([
      [-44, 60, 0],
      [-40, 60, 0],
      [-40, 60, 14],
      [-44, 60, 14],
    ], const Color(0xFFB45309)); // Trunk right highlight

    // Lower Tree Foliage Cube
    drawIsoPolygon([
      [-50, 50, 14],
      [-34, 50, 14],
      [-34, 66, 14],
      [-50, 66, 14],
    ], const Color(0xFF047857)); // Under foliage shade

    drawIsoPolygon([
      [-50, 50, 14],
      [-50, 66, 14],
      [-50, 66, 32],
      [-50, 50, 32],
    ], const Color(0xFF059669)); // Foliage left face

    drawIsoPolygon([
      [-50, 66, 14],
      [-34, 66, 14],
      [-34, 66, 32],
      [-50, 66, 32],
    ], const Color(0xFF10B981)); // Foliage right face (sunlight)

    drawIsoPolygon([
      [-50, 50, 32],
      [-34, 50, 32],
      [-34, 66, 32],
      [-50, 66, 32],
    ], const Color(0xFF34D399)); // Foliage top face

    // Upper Canopy Taper
    drawIsoPolygon([
      [-47, 53, 32],
      [-37, 53, 32],
      [-37, 63, 32],
      [-47, 63, 32],
    ], const Color(0xFF059669));

    drawIsoPolygon([
      [-47, 53, 32],
      [-47, 63, 32],
      [-47, 63, 44],
      [-47, 53, 44],
    ], const Color(0xFF10B981));

    drawIsoPolygon([
      [-47, 63, 32],
      [-37, 63, 32],
      [-37, 63, 44],
      [-47, 63, 44],
    ], const Color(0xFF34D399));

    drawIsoPolygon([
      [-47, 53, 44],
      [-37, 53, 44],
      [-37, 63, 44],
      [-47, 63, 44],
    ], const Color(0xFF6EE7B7)); // Canopy summit highlight
  }

  @override
  bool shouldRepaint(covariant _IsometricClinicPainter oldDelegate) {
    return oldDelegate.compact != compact;
  }
}
