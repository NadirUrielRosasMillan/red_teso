import 'package:flutter/material.dart';

/// Animación original para los reels de cursos que todavía no tienen video.
/// La escena muestra una auditoría defensiva simulada, sin realizar conexiones.
class EthicalHackingReelScene extends StatefulWidget {
  const EthicalHackingReelScene({super.key, this.title = 'Hacker ético'});

  final String title;

  @override
  State<EthicalHackingReelScene> createState() => _EthicalHackingReelSceneState();
}

class _EthicalHackingReelSceneState extends State<EthicalHackingReelScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 5200),
  )..repeat();

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, _) {
        final phase = _animation.value;
        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF061713), Color(0xFF0B3024), Color(0xFF07120F)],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: _CircuitPainter(phase)),
              Positioned(
                top: MediaQuery.sizeOf(context).height * (0.22 + phase * 0.48),
                left: 0,
                right: 0,
                child: Container(
                  height: 2,
                  decoration: BoxDecoration(
                    color: const Color(0xFF73F4AA).withOpacity(0.8),
                    boxShadow: [
                      BoxShadow(color: const Color(0xFF42EF94).withOpacity(0.8), blurRadius: 18),
                    ],
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 38),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _badge(Icons.verified_user_rounded, 'ConectaTEC  /  SECURITY LAB'),
                      const Spacer(),
                      const Icon(Icons.shield_moon_rounded, color: Color(0xFF7EF0A5), size: 54),
                      const SizedBox(height: 18),
                      Text(
                        widget.title.toUpperCase(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 30, height: 1.05, fontWeight: FontWeight.w900, letterSpacing: 0.4),
                      ),
                      const SizedBox(height: 8),
                      const Text('CIBERSEGURIDAD RESPONSABLE', style: TextStyle(color: Color(0xFF8CEEB0), fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 2)),
                      const SizedBox(height: 24),
                      _terminal(phase),
                      const SizedBox(height: 20),
                      const Text('IDENTIFICA  ·  PROTEGE  ·  PREVIENE', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
                      const Spacer(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _badge(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.08), borderRadius: BorderRadius.circular(30), border: Border.all(color: Colors.white24)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 15, color: const Color(0xFF7EF0A5)), const SizedBox(width: 8), Text(text, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.2))]),
      );

  Widget _terminal(double phase) {
    final steps = <(String, String)>[
      ('01', 'Revisión de activos autorizados'),
      ('02', 'Análisis de configuración'),
      ('03', 'Evaluación de riesgos'),
      ('04', 'Recomendaciones de protección'),
    ];
    final active = (phase * steps.length).floor().clamp(0, steps.length - 1);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: const Color(0xD90A1713), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFF4AC87D).withOpacity(0.45)), boxShadow: [BoxShadow(color: const Color(0xFF29D66F).withOpacity(0.12), blurRadius: 28)]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [for (final color in [Colors.redAccent, Colors.amber, const Color(0xFF58D68D)]) Container(width: 7, height: 7, margin: const EdgeInsets.only(right: 5), decoration: BoxDecoration(color: color, shape: BoxShape.circle)), const SizedBox(width: 8), const Text('auditoria_segura.sh', style: TextStyle(color: Colors.white54, fontSize: 10, fontFamily: 'monospace'))]),
        const SizedBox(height: 16),
        for (var i = 0; i < steps.length; i++) Padding(
          padding: const EdgeInsets.only(bottom: 11),
          child: Row(children: [
            Text('[${steps[i].$1}]', style: const TextStyle(color: Color(0xFF71D992), fontSize: 11, fontFamily: 'monospace')),
            const SizedBox(width: 10),
            Expanded(child: Text(steps[i].$2, style: TextStyle(color: i <= active ? Colors.white : Colors.white38, fontSize: 12, fontFamily: 'monospace'))),
            Icon(i < active ? Icons.check_circle_rounded : i == active ? Icons.sync_rounded : Icons.circle_outlined, size: 15, color: i <= active ? const Color(0xFF7EF0A5) : Colors.white24),
          ]),
        ),
        const SizedBox(height: 2),
        ClipRRect(borderRadius: BorderRadius.circular(5), child: LinearProgressIndicator(value: phase, minHeight: 4, backgroundColor: Colors.white12, color: const Color(0xFF67E892))),
      ]),
    );
  }
}

class _CircuitPainter extends CustomPainter {
  _CircuitPainter(this.phase);
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()..color = const Color(0xFF70E89A).withOpacity(0.10)..strokeWidth = 1;
    const gap = 34.0;
    for (double x = 0; x < size.width; x += gap) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
    }
    for (double y = 0; y < size.height; y += gap) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    final pulse = Paint()..color = const Color(0xFF69ED95).withOpacity(0.22 + 0.15 * (1 - (phase - 0.5).abs() * 2));
    for (var i = 0; i < 11; i++) {
      final x = ((i * 83.0 + phase * size.width * 0.55) % size.width);
      final y = ((i * 137.0 + 39) % size.height);
      canvas.drawCircle(Offset(x, y), i % 3 == 0 ? 2.2 : 1.2, pulse);
    }
  }

  @override
  bool shouldRepaint(covariant _CircuitPainter oldDelegate) => oldDelegate.phase != phase;
}
