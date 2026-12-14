import 'package:flutter/material.dart';
import 'package:red_teso/core/theme/app_theme.dart';

/// Logotipo de ConectaTEC usado dentro de las pantallas.
class ConectaTecLogo extends StatelessWidget {
  final double size;
  final bool showBadgeBackground;
  final Color? primaryColor;
  final Color? secondaryColor;

  const ConectaTecLogo({
    super.key,
    this.size = 40,
    this.showBadgeBackground = false,
    this.primaryColor,
    this.secondaryColor,
  });

  @override
  Widget build(BuildContext context) {
    final logoCore = ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.25),
      child: Image.asset(
        'assets/images/branding/logo_ct.jpeg',
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _CtLogoPainter(
              primaryColor: primaryColor ?? AppTheme.guinda,
              secondaryColor: secondaryColor ?? AppTheme.guindaSecondary,
            ),
          ),
        ),
      ),
    );

    if (!showBadgeBackground) return logoCore;

    return Container(
      width: size * 1.3,
      height: size * 1.3,
      padding: EdgeInsets.all(size * 0.12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.35),
        border: Border.all(
          color: AppTheme.borderLight,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.guinda.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Center(child: logoCore),
    );
  }
}

/// CustomPainter que dibuja el monograma CT de ConectaTEC.
class _CtLogoPainter extends CustomPainter {
  final Color primaryColor;
  final Color secondaryColor;

  const _CtLogoPainter({
    required this.primaryColor,
    required this.secondaryColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final bounds = Offset.zero & size;
    final radius = Radius.circular(size.shortestSide * 0.27);
    final badge = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.04, h * 0.04, w * 0.92, h * 0.92),
      radius,
    );
    final background = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [secondaryColor, primaryColor, const Color(0xFF35101D)],
      ).createShader(bounds)
      ..isAntiAlias = true;
    canvas.drawRRect(badge, background);

    final rim = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.shortestSide * 0.018
      ..isAntiAlias = true;
    canvas.drawRRect(badge, rim);

    final cPath = Path()
      ..moveTo(w * 0.76, h * 0.24)
      ..cubicTo(w * 0.63, h * 0.11, w * 0.38, h * 0.12, w * 0.24, h * 0.28)
      ..cubicTo(w * 0.06, h * 0.49, w * 0.13, h * 0.77, w * 0.37, h * 0.84)
      ..cubicTo(w * 0.51, h * 0.88, w * 0.66, h * 0.82, w * 0.75, h * 0.70);
    final cPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.shortestSide * 0.105
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    canvas.drawPath(cPath, cPaint);

    final tPaint = Paint()
      ..color = AppTheme.dorado
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.shortestSide * 0.085
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    canvas.drawLine(Offset(w * 0.54, h * 0.39), Offset(w * 0.54, h * 0.68), tPaint);
    canvas.drawLine(Offset(w * 0.42, h * 0.39), Offset(w * 0.76, h * 0.39), tPaint);

    final nodePaint = Paint()
      ..color = AppTheme.dorado
      ..isAntiAlias = true;
    final nodeOutline = Paint()
      ..color = primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.shortestSide * 0.035
      ..isAntiAlias = true;
    for (final point in [
      Offset(w * 0.76, h * 0.24),
      Offset(w * 0.75, h * 0.70),
      Offset(w * 0.76, h * 0.39),
    ]) {
      canvas.drawCircle(point, size.shortestSide * 0.075, nodePaint);
      canvas.drawCircle(point, size.shortestSide * 0.075, nodeOutline);
    }
  }

  @override
  bool shouldRepaint(covariant _CtLogoPainter oldDelegate) =>
      oldDelegate.primaryColor != primaryColor ||
      oldDelegate.secondaryColor != secondaryColor;
}
