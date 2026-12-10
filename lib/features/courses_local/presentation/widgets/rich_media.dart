import 'package:flutter/material.dart';

import '../../models/careers.dart';
import '../theme/courses_theme.dart';

/// Ilustraciones con icono para el contenido de las lecciones. Se guardan
/// como "ico:<clave>". La lista es constante para que el compilador conserve
/// los iconos.
const Map<String, IconData> kRichIcons = {
  'escuela': Icons.school_rounded,
  'idea': Icons.lightbulb_rounded,
  'seguridad': Icons.shield_rounded,
  'candado': Icons.lock_rounded,
  'codigo': Icons.code_rounded,
  'terminal': Icons.terminal_rounded,
  'red': Icons.hub_rounded,
  'nube': Icons.cloud_rounded,
  'datos': Icons.storage_rounded,
  'grafica': Icons.insights_rounded,
  'libro': Icons.menu_book_rounded,
  'meta': Icons.flag_rounded,
  'cohete': Icons.rocket_launch_rounded,
  'equipo': Icons.groups_rounded,
  'persona': Icons.person_rounded,
  'trabajo': Icons.work_rounded,
  'engrane': Icons.settings_rounded,
  'herramienta': Icons.build_rounded,
  'ciencia': Icons.science_rounded,
  'planeta': Icons.public_rounded,
  'energia': Icons.bolt_rounded,
  'hoja': Icons.eco_rounded,
  'auto': Icons.directions_car_rounded,
  'cocina': Icons.restaurant_rounded,
  'dinero': Icons.payments_rounded,
  'calculadora': Icons.calculate_rounded,
  'reloj': Icons.schedule_rounded,
  'alerta': Icons.warning_rounded,
  'pregunta': Icons.help_rounded,
  'chat': Icons.forum_rounded,
  'video': Icons.smart_display_rounded,
  'trofeo': Icons.emoji_events_rounded,
  'estrella': Icons.star_rounded,
  'corazon': Icons.favorite_rounded,
  'busqueda': Icons.travel_explore_rounded,
  'bug': Icons.bug_report_rounded,
  'huella': Icons.fingerprint_rounded,
  'computadora': Icons.computer_rounded,
  'celular': Icons.smartphone_rounded,
  'robot': Icons.smart_toy_rounded,
};

/// Imagenes de las carreras incluidas en la app ("asset:<ruta>").
List<MapEntry<String, String>> richAssetImages() => [
      for (final c in kTesoemCareers) MapEntry('asset:${c.asset}', c.short),
    ];

/// Muestra la imagen de un elemento: enlace, imagen de la app o icono.
class RichMedia extends StatelessWidget {
  const RichMedia({
    super.key,
    required this.source,
    this.frame = 'rounded',
    this.accent,
  });

  final String source;
  final String frame; // none, rounded, circle, shadow
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final src = source.trim();
    final circle = frame == 'circle';
    final radius = BorderRadius.circular(
      frame == 'none' ? 0 : (circle ? 999 : 18),
    );

    if (src.isEmpty) {
      return AspectRatio(
        aspectRatio: circle ? 1 : 4 / 3,
        child: Container(
          decoration: BoxDecoration(
            color: CoursesColors.gray100,
            borderRadius: radius,
            border: Border.all(color: CoursesColors.line),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add_photo_alternate_outlined,
                  size: 40, color: CoursesColors.gray400),
              const SizedBox(height: 6),
              Text(
                'Elige una imagen',
                style: TextStyle(color: CoursesColors.muted, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    if (src.startsWith('ico:')) {
      final icon = kRichIcons[src.substring(4)] ?? Icons.auto_awesome_rounded;
      final color = accent ?? CoursesColors.brand600;
      return AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(
          builder: (context, box) => Container(
            decoration: BoxDecoration(
              shape: circle ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: circle ? null : radius,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(color, Colors.white, 0.15)!,
                  Color.lerp(color, Colors.black, 0.25)!,
                ],
              ),
              boxShadow: frame == 'shadow' || circle
                  ? [
                      BoxShadow(
                        color: color.withValues(alpha: 0.28),
                        blurRadius: 30,
                        offset: const Offset(0, 14),
                      ),
                    ]
                  : null,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  right: box.maxWidth * 0.08,
                  top: box.maxWidth * 0.1,
                  child: Container(
                    width: box.maxWidth * 0.22,
                    height: box.maxWidth * 0.22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                ),
                Icon(icon, size: box.maxWidth * 0.46, color: Colors.white),
              ],
            ),
          ),
        ),
      );
    }

    final Widget image = src.startsWith('asset:')
        ? Image.asset(src.substring(6), fit: BoxFit.cover)
        : Image.network(
            src,
            fit: BoxFit.cover,
            webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
            errorBuilder: (context, error, stack) => Container(
              color: CoursesColors.gray100,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(16),
              child: Text(
                'No se pudo cargar la imagen.',
                textAlign: TextAlign.center,
                style: TextStyle(color: CoursesColors.muted),
              ),
            ),
          );

    Widget w = ClipRRect(
      borderRadius: radius,
      child: circle ? AspectRatio(aspectRatio: 1, child: image) : image,
    );
    if (frame == 'shadow' || circle) {
      w = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.14),
              blurRadius: 26,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: w,
      );
    }
    return w;
  }
}

/// Colores de cada estilo de portada.
class BannerLook {
  const BannerLook(this.gradient, this.title, this.text, this.kicker);

  final List<Color> gradient;
  final Color title;
  final Color text;
  final Color kicker;
}

const Map<String, String> kBannerLabels = {
  'wine': 'Guinda',
  'dark': 'Oscuro',
  'soft': 'Rosa suave',
  'light': 'Claro',
};

BannerLook bannerLook(String style) {
  switch (style) {
    case 'dark':
      return const BannerLook(
        [Color(0xFF141214), Color(0xFF2B2228), Color(0xFF3E0A1A)],
        Colors.white,
        Color(0xFFD3CFD1),
        CoursesColors.brand300,
      );
    case 'soft':
      return const BannerLook(
        [CoursesColors.brand50, CoursesColors.brand100, CoursesColors.brand200],
        CoursesColors.brand900,
        CoursesColors.brand700,
        CoursesColors.brand600,
      );
    case 'light':
      return const BannerLook(
        [Colors.white, Color(0xFFF7F6F6), Color(0xFFF1EFF0)],
        CoursesColors.inkFixed,
        Color(0xFF3B383A),
        CoursesColors.brand600,
      );
    default:
      return const BannerLook(
        [CoursesColors.brand900, CoursesColors.brand700, CoursesColors.brand500],
        Colors.white,
        CoursesColors.brand100,
        CoursesColors.brand200,
      );
  }
}
