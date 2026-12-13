import 'package:flutter/material.dart';
import 'package:red_teso/core/theme/app_theme.dart';

/// Isotipo / Logotipo oficial de ConectaTEC.
/// Displaying logo_ct.jpeg with optional badge framing.
class ConectaTecLogo extends StatelessWidget {
  final double size;
  final bool showBadgeBackground;
  final bool useImageAsset;
  final Color? primaryColor;
  final Color? secondaryColor;

  const ConectaTecLogo({
    super.key,
    this.size = 40,
    this.showBadgeBackground = false,
    this.useImageAsset = true,
    this.primaryColor,
    this.secondaryColor,
  });

  @override
  Widget build(BuildContext context) {
    Widget logoCore;

    if (useImageAsset) {
      logoCore = ClipRRect(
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
    } else {
      logoCore = SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _CtLogoPainter(
            primaryColor: primaryColor ?? AppTheme.guinda,
            secondaryColor: secondaryColor ?? AppTheme.guindaSecondary,
          ),
        ),
      );
    }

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

/// CustomPainter that renders the stylized 'CT' ribbon monogram logo.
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

    final bounds = Rect.fromLTWH(0, 0, w, h);

    final gradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        secondaryColor,
        primaryColor,
        const Color(0xFF4A0F22),
      ],
    );

    final paint = Paint()
      ..shader = gradient.createShader(bounds)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // --- Path for 'C' loop ---
    final cPath = Path();
    cPath.moveTo(w * 0.72, h * 0.22);
    cPath.cubicTo(w * 0.52, h * 0.06, w * 0.22, h * 0.12, w * 0.10, h * 0.38);
    cPath.cubicTo(w * -0.02, h * 0.62, w * 0.08, h * 0.88, w * 0.34, h * 0.95);
    cPath.cubicTo(w * 0.60, h * 1.02, w * 0.82, h * 0.82, w * 0.76, h * 0.60);
    cPath.cubicTo(w * 0.72, h * 0.48, w * 0.60, h * 0.42, w * 0.46, h * 0.44);
    cPath.cubicTo(w * 0.34, h * 0.46, w * 0.26, h * 0.56, w * 0.28, h * 0.68);
    cPath.cubicTo(w * 0.30, h * 0.78, w * 0.42, h * 0.84, w * 0.52, h * 0.78);
    cPath.cubicTo(w * 0.62, h * 0.72, w * 0.64, h * 0.62, w * 0.62, h * 0.58);
    cPath.cubicTo(w * 0.76, h * 0.58, w * 0.86, h * 0.44, w * 0.72, h * 0.22);
    cPath.close();

    canvas.drawPath(cPath, paint);

    final tPath = Path();
    tPath.moveTo(w * 0.38, h * 0.60);
    tPath.cubicTo(w * 0.48, h * 0.42, w * 0.62, h * 0.28, w * 0.86, h * 0.26);
    tPath.cubicTo(w * 0.98, h * 0.25, w * 1.0, h * 0.18, w * 0.88, h * 0.12);
    tPath.cubicTo(w * 0.70, h * 0.04, w * 0.48, h * 0.14, w * 0.36, h * 0.32);
    tPath.cubicTo(w * 0.28, h * 0.44, w * 0.26, h * 0.56, w * 0.30, h * 0.66);
    tPath.cubicTo(w * 0.33, h * 0.64, w * 0.35, h * 0.62, w * 0.38, h * 0.60);
    tPath.close();

    final goldGradient = LinearGradient(
      begin: Alignment.topRight,
      end: Alignment.bottomLeft,
      colors: [
        AppTheme.dorado,
        secondaryColor,
      ],
    );

    final tPaint = Paint()
      ..shader = goldGradient.createShader(bounds)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    canvas.drawPath(tPath, tPaint);
  }

  @override
  bool shouldRepaint(covariant _CtLogoPainter oldDelegate) =>
      oldDelegate.primaryColor != primaryColor ||
      oldDelegate.secondaryColor != secondaryColor;
}
