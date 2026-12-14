import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/courses_theme.dart';
import 'nexus_motion.dart';

/// Bienvenida cinematografica para las experiencias de ConectaTEC.
///
/// Se muestra encima de [child] una sola vez por sesion y por experiencia:
/// 1. Aparece el logo de ConectaTEC y un anillo guinda lo rodea.
/// 2. "ConectaTEC" entra letra por letra y el nombre de la experiencia
///    (por ejemplo "APRENDE") se abre en espaciado.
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

  /// Nombre bajo "ConectaTEC" (APRENDE, IMPULSA...).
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

    final body = DecoratedBox(
      // Estilo ConectaTEC: fondo blanco limpio con un brillo guinda suave.
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.25),
          radius: 1.1,
          colors: [Color(0xFFFFFFFF), Color(0xFFFBF5F7), Color(0xFFF3E6EA)],
          stops: [0, 0.55, 1],
        ),
      ),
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
                    painter: _RingPainter(draw: draw, orbit: orbit),
                    child: Center(
                      child: Opacity(
                        opacity: _seg(0.08, 0.36),
                        child: Transform.scale(
                          scale: 0.7 +
                              0.3 * _seg(0.08, 0.42, Curves.easeOutBack),
                          child: Container(
                            width: markSize * 0.66,
                            height: markSize * 0.66,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius:
                                  BorderRadius.circular(markSize * 0.18),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF0C244A)
                                      .withValues(alpha: 0.12),
                                  blurRadius: 24,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            padding: EdgeInsets.all(markSize * 0.02),
                            child: Image.asset(
                              'assets/images/branding/logo_ct.jpeg',
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => Icon(
                                Icons.school_rounded,
                                size: markSize * 0.36,
                                color: CoursesColors.brand700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: markSize * 0.16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _StaggerWord(
                      text: 'ConectaTEC',
                      progress: title,
                      style: TextStyle(
                        color: CoursesColors.brand700,
                        fontSize: math.min(size.width * 0.11, 52),
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1,
                        height: 1,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Opacity(
                  opacity: sub,
                  child: Text(
                    widget.experience.toUpperCase(),
                    style: TextStyle(
                      color: CoursesColors.brand600,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2 + 8 * sub,
                    ),
                  ),
                ),
                if (widget.greeting != null) ...[
                  const SizedBox(height: 22),
                  Opacity(
                    opacity: _seg(0.55, 0.8),
                    child: Text(
                      widget.greeting!,
                      style: const TextStyle(
                        color: Color(0xFF6E6A6C),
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

    // Material transparente: sin el, Flutter subraya los textos en amarillo.
    final content = Material(type: MaterialType.transparency, child: body);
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

/// Anillo guinda que se traza alrededor del logo de ConectaTEC, con una
/// chispa de luz en la punta y una orbita azul (el color del logo).
class _RingPainter extends CustomPainter {
  _RingPainter({required this.draw, required this.orbit});

  final double draw;
  final double orbit;

  static const _blue = Color(0xFF1B3A7A);

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.47;
    final rect = Rect.fromCircle(center: c, radius: r);
    const start = -math.pi / 2;

    // Pista tenue.
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.012
        ..color = CoursesColors.brand300.withValues(alpha: 0.35 * draw),
    );

    if (draw > 0) {
      final sweep = math.pi * 2 * draw;
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = size.width * 0.03
          ..shader = ui.Gradient.sweep(
            c,
            const [
              CoursesColors.brand500,
              CoursesColors.brand700,
              CoursesColors.brand900,
            ],
            const [0, 0.6, 1],
            TileMode.clamp,
            start,
            start + math.pi * 2,
          ),
      );
      if (draw < 1) {
        final a = start + sweep;
        canvas.drawCircle(
          c + Offset(math.cos(a), math.sin(a)) * r,
          size.width * 0.045,
          Paint()
            ..color = CoursesColors.brand500.withValues(alpha: 0.6)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
      }
    }

    if (orbit > 0) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(-0.42);
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset.zero,
          width: size.width * 1.18,
          height: size.height * 0.4,
        ),
        math.pi * 0.15,
        math.pi * 2 * 0.5 * orbit,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = size.width * 0.016
          ..color = _blue.withValues(alpha: 0.55 * orbit),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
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
