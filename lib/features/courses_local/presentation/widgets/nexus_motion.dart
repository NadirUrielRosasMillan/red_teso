import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/local_course_store.dart';
import '../../data/nexus_prefs.dart';
import '../theme/courses_theme.dart';

/// Kit de movimiento de ConectaTEC Aprende.
///
/// Todo respeta "reducir movimiento" del sistema (MediaQuery.disableAnimations):
/// cuando esta activo las animaciones se acortan a cero y el contenido
/// aparece directo. Cada efecto usa un solo AnimationController o un
/// TweenAnimationBuilder y se aisla con RepaintBoundary donde repinta seguido.

/// Curvas de la marca: salidas rapidas y asentamiento suave.
class NexusCurves {
  NexusCurves._();

  /// Ease-out fuerte para entradas (sensacion de respuesta inmediata).
  static const Curve out = Cubic(0.23, 1, 0.32, 1);

  /// Ease-in-out para movimientos que cambian de lugar en pantalla.
  static const Curve inOut = Cubic(0.77, 0, 0.175, 1);

  /// Resorte corto para microinteracciones.
  static const Curve spring = Cubic(0.34, 1.36, 0.64, 1);
}

bool nexusReduceMotion(BuildContext context) =>
    NexusPrefs.instance.reduceMotion ||
    (MediaQuery.maybeDisableAnimationsOf(context) ?? false);

/// Escuchar esto reconstruye la pantalla cuando cambian los datos de los
/// cursos o las preferencias visuales (modo oscuro, favoritos...).
final Listenable kNexusUi =
    Listenable.merge([LocalCourseStore.instance, NexusPrefs.instance]);

/// Compuerta de entradas: mientras su valor es false, las animaciones de
/// entrada (NexusReveal, NexusShineText) que estan debajo esperan. El splash
/// la abre justo cuando empieza a revelar la pantalla, para que el contenido
/// entre en cascada en ese momento y no escondido detras del splash.
class NexusRevealGate extends InheritedNotifier<ValueNotifier<bool>> {
  const NexusRevealGate({
    super.key,
    required ValueNotifier<bool> open,
    required super.child,
  }) : super(notifier: open);

  static ValueNotifier<bool>? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<NexusRevealGate>()?.notifier;
}

/// Ejecuta [start] cuando la compuerta (si existe) este abierta.
/// Devuelve una funcion para cancelar la espera.
VoidCallback nexusWhenGateOpen(BuildContext context, VoidCallback start) {
  final gate = NexusRevealGate.maybeOf(context);
  if (gate == null || gate.value) {
    start();
    return () {};
  }
  void listener() {
    if (gate.value) {
      gate.removeListener(listener);
      start();
    }
  }

  gate.addListener(listener);
  return () => gate.removeListener(listener);
}

// ===================================================================
// Transicion entre pantallas
// ===================================================================

/// Ruta con transicion cinematografica: la pantalla nueva entra con
/// escala, desplazamiento y fundido; la anterior retrocede y se oscurece.
/// Es un NexusPageRoute, asi que se usa igual y conserva resultados,
/// fullscreenDialog y el boton atras.
class NexusPageRoute<T> extends MaterialPageRoute<T> {
  NexusPageRoute({
    required super.builder,
    super.settings,
    super.maintainState,
    super.fullscreenDialog,
  });

  @override
  Duration get transitionDuration => const Duration(milliseconds: 520);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 360);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (nexusReduceMotion(context)) {
      return FadeTransition(opacity: animation, child: child);
    }
    return NexusPageTransition(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      child: child,
    );
  }
}

class NexusPageTransition extends StatelessWidget {
  const NexusPageTransition({
    super.key,
    required this.animation,
    required this.secondaryAnimation,
    required this.child,
  });

  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final enter = CurvedAnimation(
      parent: animation,
      curve: NexusCurves.out,
      reverseCurve: Curves.easeInCubic,
    );
    final exit = CurvedAnimation(
      parent: secondaryAnimation,
      curve: NexusCurves.out,
      reverseCurve: Curves.easeOutCubic,
    );
    return AnimatedBuilder(
      animation: Listenable.merge([enter, exit]),
      child: child,
      builder: (context, child) {
        final e = enter.value;
        final x = exit.value;
        // Entrada: sube 6% y escala de 0.94 a 1.
        final scaleIn = lerpDouble(0.94, 1, e)!;
        final dy = (1 - e) * 0.06;
        // Salida (cuando otra pantalla la cubre): retrocede a 0.95.
        final scaleOut = lerpDouble(1, 0.95, x)!;
        final radius = 28 * (1 - e) + 22 * x;
        return Stack(
          fit: StackFit.passthrough,
          children: [
            FractionalTranslation(
              translation: Offset(0, dy),
              child: Transform.scale(
                scale: scaleIn * scaleOut,
                child: Opacity(
                  opacity: Curves.easeOut.transform(e.clamp(0.0, 1.0)),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(radius),
                    clipBehavior: radius > 0.5 ? Clip.antiAlias : Clip.none,
                    child: child,
                  ),
                ),
              ),
            ),
            if (x > 0.001)
              IgnorePointer(
                child: ColoredBox(
                  color: CoursesColors.ink.withValues(alpha: 0.28 * x),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ===================================================================
// Microinteracciones
// ===================================================================

/// Encoge el hijo al presionar y lo regresa con un rebote corto.
/// No captura el toque: el InkWell o boton interno sigue funcionando.
class NexusPressable extends StatefulWidget {
  const NexusPressable({
    super.key,
    required this.child,
    this.scale = 0.97,
    this.haptic = false,
  });

  final Widget child;
  final double scale;
  final bool haptic;

  @override
  State<NexusPressable> createState() => _NexusPressableState();
}

class _NexusPressableState extends State<NexusPressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down == v) return;
    if (v && widget.haptic) HapticFeedback.selectionClick();
    setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = nexusReduceMotion(context);
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down && !reduce ? widget.scale : 1,
        duration: Duration(milliseconds: _down ? 110 : 420),
        curve: _down ? Curves.easeOut : NexusCurves.spring,
        child: widget.child,
      ),
    );
  }
}

/// Tarjeta con profundidad: al pasar el puntero se eleva, se inclina en
/// 3D hacia el cursor y su sombra crece. En tactil se hunde al presionar.
class NexusTiltCard extends StatefulWidget {
  const NexusTiltCard({
    super.key,
    required this.child,
    this.borderRadius = 22,
    this.maxTilt = 0.06,
    this.lift = 6,
  });

  final Widget child;
  final double borderRadius;
  final double maxTilt;
  final double lift;

  @override
  State<NexusTiltCard> createState() => _NexusTiltCardState();
}

class _NexusTiltCardState extends State<NexusTiltCard> {
  bool _hover = false;
  bool _down = false;
  Offset _tilt = Offset.zero;

  void _onHover(PointerEvent e, Size size) {
    if (size.isEmpty) return;
    final dx = (e.localPosition.dx / size.width) * 2 - 1;
    final dy = (e.localPosition.dy / size.height) * 2 - 1;
    setState(() {
      _hover = true;
      _tilt = Offset(dx.clamp(-1.0, 1.0), dy.clamp(-1.0, 1.0));
    });
  }

  @override
  Widget build(BuildContext context) {
    if (nexusReduceMotion(context)) {
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.borderRadius),
          boxShadow: CoursesColors.depth(0.2),
        ),
        child: widget.child,
      );
    }
    return LayoutBuilder(builder: (context, box) {
      final size = Size(
        box.maxWidth.isFinite ? box.maxWidth : 0,
        box.maxHeight.isFinite ? box.maxHeight : 0,
      );
      return MouseRegion(
        onHover: (e) => _onHover(e, context.size ?? size),
        onExit: (_) => setState(() {
          _hover = false;
          _tilt = Offset.zero;
        }),
        child: Listener(
          onPointerDown: (e) {
            if (e.kind == PointerDeviceKind.mouse) return;
            setState(() => _down = true);
          },
          onPointerUp: (_) => setState(() => _down = false),
          onPointerCancel: (_) => setState(() => _down = false),
          child: TweenAnimationBuilder<Offset>(
            tween: Tween(end: _tilt),
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            builder: (context, tilt, child) {
              return TweenAnimationBuilder<double>(
                tween: Tween(end: _hover ? 1 : (_down ? -0.6 : 0)),
                duration: Duration(milliseconds: _down ? 120 : 420),
                curve: _down ? Curves.easeOut : NexusCurves.out,
                builder: (context, t, child) {
                  final lift = t.clamp(0.0, 1.0);
                  final press = (-t).clamp(0.0, 1.0);
                  final k = 1 - 0.025 * press;
                  final m = Matrix4.identity()
                    ..setEntry(3, 2, 0.0012)
                    ..multiply(
                        Matrix4.translationValues(0, -widget.lift * lift, 0))
                    ..rotateX(-tilt.dy * widget.maxTilt * lift)
                    ..rotateY(tilt.dx * widget.maxTilt * lift)
                    ..multiply(Matrix4.diagonal3Values(k, k, 1));
                  return Transform(
                    alignment: Alignment.center,
                    transform: m,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius:
                            BorderRadius.circular(widget.borderRadius),
                        boxShadow: CoursesColors.depth(0.15 + 0.85 * lift),
                      ),
                      child: Stack(
                        children: [
                          child!,
                          // Brillo que sigue al cursor.
                          if (lift > 0.01)
                            Positioned.fill(
                              child: IgnorePointer(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(
                                      widget.borderRadius),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: RadialGradient(
                                        center: Alignment(tilt.dx, tilt.dy),
                                        radius: 1.1,
                                        colors: [
                                          CoursesColors.white
                                              .withValues(alpha: 0.16 * lift),
                                          CoursesColors.white
                                              .withValues(alpha: 0),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
                child: child,
              );
            },
            child: widget.child,
          ),
        ),
      );
    });
  }
}

// ===================================================================
// Entradas escalonadas
// ===================================================================

/// Hace aparecer su hijo con fundido, desplazamiento y escala. Con [index]
/// se escalona en listas (el retraso se limita para que nada espere mucho).
class NexusReveal extends StatefulWidget {
  const NexusReveal({
    super.key,
    required this.child,
    this.index = 0,
    this.delay = Duration.zero,
    this.offset = const Offset(0, 26),
    this.duration = const Duration(milliseconds: 700),
    this.scale = 0.97,
  });

  final Widget child;
  final int index;
  final Duration delay;
  final Offset offset;
  final Duration duration;
  final double scale;

  @override
  State<NexusReveal> createState() => _NexusRevealState();
}

class _NexusRevealState extends State<NexusReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.duration);
  late final Animation<double> _t =
      CurvedAnimation(parent: _c, curve: NexusCurves.out);

  Timer? _timer;
  VoidCallback? _cancelGate;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (nexusReduceMotion(context)) {
      _c.value = 1;
      return;
    }
    _cancelGate ??= nexusWhenGateOpen(context, () {
      final stagger = Duration(milliseconds: 55 * math.min(widget.index, 10));
      _timer = Timer(widget.delay + stagger, () {
        if (mounted) _c.forward();
      });
    });
  }

  @override
  void dispose() {
    _cancelGate?.call();
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) {
        final v = _t.value;
        if (v >= 1) return child!;
        return Opacity(
          opacity: Curves.easeOut.transform(_c.value),
          child: Transform.translate(
            offset: widget.offset * (1 - v),
            child: Transform.scale(
              scale: lerpDouble(widget.scale, 1, v),
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// Numero que cuenta desde 0 hasta [value] al aparecer o cambiar.
class NexusCountUp extends StatelessWidget {
  const NexusCountUp({
    super.key,
    required this.value,
    this.style,
    this.suffix = '',
    this.duration = const Duration(milliseconds: 1200),
  });

  final int value;
  final TextStyle? style;
  final String suffix;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: nexusReduceMotion(context) ? Duration.zero : duration,
      curve: NexusCurves.out,
      builder: (context, v, _) => Text(
        '${v.round()}$suffix',
        style: (style ?? const TextStyle()).copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

// ===================================================================
// Fondo vivo (aurora guinda)
// ===================================================================

/// Fondo animado con manchas de luz guinda que se desplazan lento, anillos
/// concentricos y una reticula fina. Pensado para heroes y el splash.
class NexusAurora extends StatefulWidget {
  const NexusAurora({
    super.key,
    this.child,
    this.intensity = 1,
    this.showGrid = true,
    this.period = const Duration(seconds: 18),
  });

  final Widget? child;
  final double intensity;
  final bool showGrid;
  final Duration period;

  @override
  State<NexusAurora> createState() => _NexusAuroraState();
}

class _NexusAuroraState extends State<NexusAurora>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.period);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (nexusReduceMotion(context)) {
      _c.stop();
      _c.value = 0.2;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _AuroraPainter(
                _c,
                intensity: widget.intensity,
                grid: widget.showGrid,
              ),
            ),
          ),
        ),
        if (widget.child != null) widget.child!,
      ],
    );
  }
}

class _AuroraPainter extends CustomPainter {
  _AuroraPainter(this.t, {required this.intensity, required this.grid})
      : super(repaint: t);

  final Animation<double> t;
  final double intensity;
  final bool grid;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()..shader = CoursesColors.heroGradient.createShader(rect),
    );

    final a = t.value * 2 * math.pi;
    final s = size.longestSide;
    void blob(Offset c, double r, Color color) {
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(colors: [
            color.withValues(alpha: color.a * intensity),
            color.withValues(alpha: 0),
          ]).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }

    blob(
      Offset(size.width * (0.18 + 0.12 * math.sin(a)),
          size.height * (0.25 + 0.18 * math.cos(a * 1.3))),
      s * 0.55,
      const Color(0x66B23A5C),
    );
    blob(
      Offset(size.width * (0.85 + 0.1 * math.cos(a * 0.8)),
          size.height * (0.8 + 0.15 * math.sin(a * 1.1))),
      s * 0.5,
      const Color(0x55210510),
    );
    blob(
      Offset(size.width * (0.6 + 0.2 * math.sin(a * 0.6 + 1)),
          size.height * (0.15 + 0.1 * math.sin(a * 1.7))),
      s * 0.35,
      const Color(0x33FFFFFF),
    );

    // Anillos concentricos que giran muy despacio.
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = CoursesColors.onBrand.withValues(alpha: 0.07 * intensity);
    final center = Offset(size.width * 0.92, size.height * 0.1);
    for (var i = 1; i <= 5; i++) {
      final r = s * 0.12 * i + 6 * math.sin(a + i);
      canvas.drawCircle(center, r, ring);
    }

    if (grid) {
      final g = Paint()
        ..color = CoursesColors.onBrand.withValues(alpha: 0.035 * intensity)
        ..strokeWidth = 1;
      const step = 28.0;
      final shift = (t.value * step * 4) % step;
      for (var x = -step + shift; x < size.width; x += step) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), g);
      }
      for (var y = -step + shift; y < size.height; y += step) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), g);
      }
    }
  }

  @override
  bool shouldRepaint(_AuroraPainter old) =>
      old.intensity != intensity || old.grid != grid;
}

/// Encabezado protagonista: fondo aurora guinda, esquinas amplias y sombra
/// profunda. Su contenido entra con una revelacion escalonada.
class NexusHeroHeader extends StatelessWidget {
  const NexusHeroHeader({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(22, 24, 22, 22),
    this.radius = 28,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: CoursesColors.brand900.withValues(alpha: 0.28),
            blurRadius: 32,
            offset: const Offset(0, 18),
            spreadRadius: -8,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: NexusAurora(
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Texto con un barrido de luz que lo recorre una vez al aparecer.
class NexusShineText extends StatefulWidget {
  const NexusShineText(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  State<NexusShineText> createState() => _NexusShineTextState();
}

class _NexusShineTextState extends State<NexusShineText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  Timer? _timer;
  VoidCallback? _cancelGate;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cancelGate ??= nexusWhenGateOpen(context, () {
      _timer = Timer(const Duration(milliseconds: 650), () {
        if (mounted && !nexusReduceMotion(context)) _c.forward();
      });
    });
  }

  @override
  void dispose() {
    _cancelGate?.call();
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Text(widget.text, style: widget.style);
    return AnimatedBuilder(
      animation: _c,
      child: text,
      builder: (context, child) {
        if (_c.value == 0 || _c.value == 1) return child!;
        final p = Curves.easeInOut.transform(_c.value) * 3 - 1;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (r) => LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              widget.style.color ?? CoursesColors.onBrand,
              CoursesColors.brand200,
              widget.style.color ?? CoursesColors.onBrand,
            ],
            stops: [
              (p - 0.25).clamp(0.0, 1.0),
              p.clamp(0.0, 1.0),
              (p + 0.25).clamp(0.0, 1.0),
            ],
          ).createShader(r),
          child: child,
        );
      },
    );
  }
}

/// Estado vacio animado: icono que flota suave dentro de un halo guinda.
class NexusEmptyState extends StatefulWidget {
  const NexusEmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String message;
  final Widget? action;

  @override
  State<NexusEmptyState> createState() => _NexusEmptyStateState();
}

class _NexusEmptyStateState extends State<NexusEmptyState>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!nexusReduceMotion(context) && !_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NexusReveal(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
        child: Column(
          children: [
            AnimatedBuilder(
              animation: _c,
              builder: (context, child) {
                final v = Curves.easeInOut.transform(_c.value);
                return Transform.translate(
                  offset: Offset(0, -6 * v),
                  child: child,
                );
              },
              child: Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [
                    CoursesColors.wine100,
                    CoursesColors.wine50,
                  ]),
                  border: Border.all(color: CoursesColors.wine200),
                  boxShadow: CoursesColors.depth(0.4),
                ),
                child:
                    Icon(widget.icon, size: 40, color: CoursesColors.wine600),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              widget.message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: CoursesColors.muted,
                fontSize: 15,
                height: 1.4,
              ),
            ),
            if (widget.action != null) ...[
              const SizedBox(height: 16),
              widget.action!,
            ],
          ],
        ),
      ),
    );
  }
}
