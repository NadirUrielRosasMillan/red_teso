import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/courses_theme.dart';
import 'nexus_motion.dart';

/// Bienvenida cinematografica para las experiencias de ConectaTEC.
///
/// Se muestra encima de [child] una sola vez por sesion y por experiencia:
/// 1. La "N" se traza con luz y una orbita la rodea.
/// 2. El nombre entra letra por letra y el nombre de la experiencia se abre.
/// 3. Un circulo se expande desde el centro y revela la pantalla real,
///    que ya estaba cargando debajo (no se pierde tiempo de carga).
/// Tocar la pantalla la salta. Con "reducir movimiento" no se muestra.
class NexusIntroSplash extends StatefulWidget {
  const NexusIntroSplash({
    super.key,
    required this.child,
    this.greeting,
    this.experience = 'APRENDE',
  });

  final Widget child;

  /// Texto pequeno bajo el logotipo (por ejemplo "Hola, Ana").
  final String? greeting;
  final String experience;

  static final Set<String> _shownExperiences = <String>{};

  @override
  State<NexusIntroSplash> createState() => _NexusIntroSplashState();
}

class _NexusIntroSplashState extends State<NexusIntroSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3000),
  );
  late bool _done;
  late final ValueNotifier<bool> _gate;

  @override
  void initState() {
    super.initState();
    _done = NexusIntroSplash._shownExperiences.contains(widget.experience);
    _gate = ValueNotifier(_done);
    _c.addListener(() {
      if (!_gate.value && _c.value >= 0.72) _gate.value = true;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_done) return;
    if (nexusReduceMotion(context)) {
      _finish();
      return;
    }
    if (!_c.isAnimating && _c.value == 0) {
      _c.forward().whenComplete(_finish);
    }
  }

  void _finish() {
    NexusIntroSplash._shownExperiences.add(widget.experience);
    _gate.value = true;
    if (mounted && !_done) setState(() => _done = true);
  }

  void _skip() {
    if (_c.value < 0.78) {
      _c.animateTo(1,
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeInCubic);
    }
  }

  @override
  void dispose() {
    _gate.dispose();
    _c.dispose();
    super.dispose();
  }

  // Intervalos de cada fase sobre el controlador (0..1).
  double _seg(double a, double b, [Curve curve = NexusCurves.out]) {
    final v = ((_c.value - a) / (b - a)).clamp(0.0, 1.0);
    return curve.transform(v);
  }

  @override
  Widget build(BuildContext context) {
    // La estructura del arbol es la misma antes y despues del splash para
    // que la pantalla de abajo no se vuelva a montar (conserva su estado).
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedBuilder(
          animation: _c,
          child: NexusRevealGate(open: _gate, child: widget.child),
          builder: (context, child) {
            final r = _done ? 1.0 : _seg(0.74, 1, NexusCurves.inOut);
            return Transform.scale(scale: 1.06 - 0.06 * r, child: child);
          },
        ),
        if (!_done)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _skip,
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) => _overlay(context),
              ),
            ),
          ),
      ],
    );
  }

  Widget _overlay(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final reveal = _seg(0.74, 1, NexusCurves.inOut);
    final draw = _seg(0.02, 0.42, Curves.easeInOutCubic);
    final orbit = _seg(0.18, 0.55);
    final title = _seg(0.34, 0.7);
    final sub = _seg(0.46, 0.78);
    final markSize = math.min(size.shortestSide * 0.34, 168.0);
    final maxR = math.sqrt(size.width * size.width + size.height * size.height);

    final content = NexusAurora(
      intensity: 1.2,
      child: Center(
        child: Transform.scale(
          scale: 1 + 0.12 * reveal,
          child: Opacity(
            opacity: 1 - reveal,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: markSize,
                  height: markSize,
                  child: CustomPaint(
                    painter: _MarkPainter(draw: draw, orbit: orbit),
                  ),
                ),
                SizedBox(height: markSize * 0.18),
                _StaggerWord(
                  text: 'CONECTATEC',
                  progress: title,
                  style: TextStyle(
                    color: CoursesColors.onBrand,
                    fontSize: math.min(size.width * 0.12, 54),
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1.5,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 8),
                Opacity(
                  opacity: sub,
                  child: Text(
                    widget.experience.toUpperCase(),
                    style: TextStyle(
                      color: CoursesColors.brand200,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2 + 10 * sub,
                    ),
                  ),
                ),
                if (widget.greeting != null) ...[
                  const SizedBox(height: 22),
                  Opacity(
                    opacity: _seg(0.55, 0.8),
                    child: Text(
                      widget.greeting!,
                      style: TextStyle(
                        color: CoursesColors.onBrand.withValues(alpha: 0.75),
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    if (reveal <= 0) return content;
    // Abre un hueco circular que crece desde el centro.
    return ClipPath(
      clipper: _HoleClipper(radius: maxR * 0.6 * reveal),
      child: content,
    );
  }
}

class _StaggerWord extends StatelessWidget {
  const _StaggerWord({
    required this.text,
    required this.progress,
    required this.style,
  });

  final String text;
  final double progress;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final n = text.length;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < n; i++)
          Builder(builder: (context) {
            final start = i / (n + 2);
            final v = ((progress - start) / (3 / (n + 2))).clamp(0.0, 1.0);
            final e = NexusCurves.out.transform(v);
            return Opacity(
              opacity: e,
              child: Transform.translate(
                offset: Offset(0, 28 * (1 - e)),
                child: Transform.rotate(
                  angle: 0.18 * (1 - e),
                  child: Text(text[i], style: style),
                ),
              ),
            );
          }),
      ],
    );
  }
}

/// Monograma "N" trazado con luz y una orbita elíptica.
class _MarkPainter extends CustomPainter {
  _MarkPainter({required this.draw, required this.orbit});

  final double draw;
  final double orbit;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Placa de fondo con brillo.
    final plate = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.06, h * 0.06, w * 0.88, h * 0.88),
      Radius.circular(w * 0.24),
    );
    final plateOpacity = (draw * 1.6).clamp(0.0, 1.0);
    canvas.drawRRect(
      plate.shift(Offset(0, h * 0.04)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.35 * plateOpacity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );
    canvas.drawRRect(
      plate,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, 0),
          Offset(w, h),
          [
            CoursesColors.brand600.withValues(alpha: plateOpacity),
            CoursesColors.brand900.withValues(alpha: plateOpacity),
          ],
        ),
    );
    canvas.drawRRect(
      plate,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = CoursesColors.onBrand.withValues(alpha: 0.18 * plateOpacity),
    );

    // Trazo de la N.
    final n = Path()
      ..moveTo(w * 0.32, h * 0.72)
      ..lineTo(w * 0.32, h * 0.28)
      ..lineTo(w * 0.68, h * 0.72)
      ..lineTo(w * 0.68, h * 0.28);
    final metric = n.computeMetrics().first;
    final part = metric.extractPath(0, metric.length * draw);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = w * 0.095;
    canvas.drawPath(
      part,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = w * 0.13
        ..color = CoursesColors.brand300.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawPath(
      part,
      stroke
        ..shader = ui.Gradient.linear(
          Offset(w * 0.3, h * 0.3),
          Offset(w * 0.7, h * 0.7),
          [CoursesColors.onBrand, CoursesColors.brand200],
        ),
    );

    // Punto de luz en la punta del trazo.
    if (draw > 0 && draw < 1) {
      final tip = metric.getTangentForOffset(metric.length * draw)!.position;
      canvas.drawCircle(
        tip,
        w * 0.07,
        Paint()
          ..color = CoursesColors.onBrand.withValues(alpha: 0.8)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }

    // Orbita.
    if (orbit > 0) {
      canvas.save();
      canvas.translate(w / 2, h / 2);
      canvas.rotate(-0.42);
      final oval = Rect.fromCenter(
        center: Offset.zero,
        width: w * 1.12,
        height: h * 0.42,
      );
      canvas.drawArc(
        oval,
        math.pi * 0.15,
        math.pi * 2 * 0.82 * orbit,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = w * 0.028
          ..shader = ui.Gradient.sweep(
            Offset.zero,
            [
              CoursesColors.onBrand.withValues(alpha: 0),
              CoursesColors.onBrand,
              CoursesColors.brand300,
            ],
            [0, 0.6, 1],
          ),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.draw != draw || old.orbit != orbit;
}

class _HoleClipper extends CustomClipper<Path> {
  _HoleClipper({required this.radius});

  final double radius;

  @override
  Path getClip(Size size) {
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addOval(Rect.fromCircle(
        center: Offset(size.width / 2, size.height / 2),
        radius: radius,
      ));
  }

  @override
  bool shouldReclip(_HoleClipper old) => old.radius != radius;
}
