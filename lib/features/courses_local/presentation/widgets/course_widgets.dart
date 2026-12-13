import 'package:flutter/material.dart';
import '../../models/careers.dart';
import '../../models/local_course.dart';
import '../theme/courses_theme.dart';
import 'nexus_motion.dart';

/// Etiqueta redondeada pequena.
class CoursePill extends StatelessWidget {
  const CoursePill({
    super.key,
    required this.text,
    Color? background,
    Color? foreground,
    this.icon,
  })  : _background = background,
        _foreground = foreground;

  final String text;
  final Color? _background;
  final Color? _foreground;
  Color get background => _background ?? CoursesColors.wine100;
  Color get foreground => _foreground ?? CoursesColors.wine800;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: foreground,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Barra de progreso con etiqueta opcional. value va de 0.0 a 1.0.
class CourseProgressBar extends StatelessWidget {
  const CourseProgressBar({super.key, required this.value, this.label});

  final double value;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: TextStyle(
              color: CoursesColors.muted,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
        ],
        _AnimatedBar(value: v),
      ],
    );
  }
}

class _AnimatedBar extends StatelessWidget {
  const _AnimatedBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: nexusReduceMotion(context)
          ? Duration.zero
          : const Duration(milliseconds: 1100),
      curve: NexusCurves.out,
      builder: (context, v, _) => Container(
        height: 8,
        decoration: BoxDecoration(
          color: CoursesColors.wine100,
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: v.clamp(0.0, 1.0),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              gradient: const LinearGradient(
                colors: [CoursesColors.brand800, CoursesColors.brand500],
              ),
              boxShadow: [
                BoxShadow(
                  color: CoursesColors.wine600.withValues(alpha: 0.35),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Insignia "Con certificado": indica que el curso ofrece certificacion.
/// No significa que el estudiante ya lo haya obtenido.
class CertificateBadge extends StatelessWidget {
  const CertificateBadge({super.key, this.onDark = false});

  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return CoursePill(
      text: 'Con certificado',
      icon: Icons.workspace_premium_rounded,
      background: onDark ? CoursesColors.white : CoursesColors.wine100,
      foreground: CoursesColors.wine800,
    );
  }
}

/// Estado del certificado del estudiante (pendiente, disponible, obtenido).
class CertificateStatusChip extends StatelessWidget {
  const CertificateStatusChip({super.key, required this.state});

  final CertificateState state;

  @override
  Widget build(BuildContext context) {
    switch (state) {
      case CertificateState.notOffered:
        return CoursePill(
          text: 'Sin certificado',
          icon: Icons.block_rounded,
          background: CoursesColors.gray100,
          foreground: CoursesColors.muted,
        );
      case CertificateState.locked:
        return CoursePill(
          text: 'Certificado pendiente',
          icon: Icons.lock_outline_rounded,
          background: CoursesColors.gray100,
          foreground: CoursesColors.gray700,
        );
      case CertificateState.eligible:
        return CoursePill(
          text: 'Certificado disponible',
          icon: Icons.verified_outlined,
          background: CoursesColors.wine200,
          foreground: CoursesColors.wine900,
        );
      case CertificateState.issued:
        return CoursePill(
          text: 'Certificado obtenido',
          icon: Icons.verified_rounded,
          background: CoursesColors.wine600,
          foreground: CoursesColors.onBrand,
        );
    }
  }
}

/// Portada predisenada de ConectaTEC Aprende (no necesita subir archivos).
/// Se guarda en coverUrl como "nexus:<key>".
class NexusCoverPreset {
  const NexusCoverPreset(this.key, this.label, this.icon, this.colors);

  final String key;
  final String label;
  final IconData icon;
  final List<Color> colors;
}

const List<NexusCoverPreset> kNexusCoverPresets = [
  NexusCoverPreset('codigo', 'Programacion', Icons.code_rounded,
      [CoursesColors.brand900, CoursesColors.brand600]),
  NexusCoverPreset('datos', 'Datos e IA', Icons.auto_graph_rounded,
      [Color(0xFF1E1A1C), CoursesColors.brand700]),
  NexusCoverPreset('redes', 'Redes', Icons.hub_rounded,
      [CoursesColors.brand800, Color(0xFF3B383A)]),
  NexusCoverPreset('seguridad', 'Ciberseguridad', Icons.shield_rounded,
      [Color(0xFF141214), CoursesColors.brand800]),
  NexusCoverPreset('negocios', 'Negocios', Icons.trending_up_rounded,
      [CoursesColors.brand700, CoursesColors.brand500]),
  NexusCoverPreset('finanzas', 'Finanzas', Icons.account_balance_rounded,
      [Color(0xFF2A2628), CoursesColors.brand600]),
  NexusCoverPreset('cocina', 'Cocina', Icons.restaurant_rounded,
      [CoursesColors.brand800, CoursesColors.brand500]),
  NexusCoverPreset('reposteria', 'Reposteria', Icons.cake_rounded,
      [CoursesColors.brand600, Color(0xFFC06A84)]),
  NexusCoverPreset('industria', 'Industria', Icons.precision_manufacturing_rounded,
      [Color(0xFF3B383A), CoursesColors.brand800]),
  NexusCoverPreset('seguridad_ind', 'Seguridad e higiene', Icons.health_and_safety_rounded,
      [CoursesColors.brand900, Color(0xFF4A4547)]),
  NexusCoverPreset('ambiente', 'Medio ambiente', Icons.eco_rounded,
      [Color(0xFF2E2B2C), CoursesColors.brand600]),
  NexusCoverPreset('auto', 'Automotriz', Icons.directions_car_filled_rounded,
      [Color(0xFF141214), CoursesColors.brand700]),
  NexusCoverPreset('energia', 'Energias', Icons.solar_power_rounded,
      [CoursesColors.brand800, Color(0xFF6E6A6C)]),
  NexusCoverPreset('idiomas', 'Idiomas', Icons.translate_rounded,
      [CoursesColors.brand700, Color(0xFF3B383A)]),
  NexusCoverPreset('liderazgo', 'Habilidades', Icons.groups_rounded,
      [CoursesColors.brand600, CoursesColors.brand900]),
  NexusCoverPreset('diseno', 'Diseno', Icons.palette_rounded,
      [Color(0xFF232023), CoursesColors.brand500]),
];

const Map<String, String> _kCategoryPreset = {
  'Programacion y Desarrollo de Software': 'codigo',
  'Ciberseguridad': 'seguridad',
  'Redes y Telecomunicaciones': 'redes',
  'Ciencia de Datos e Inteligencia Artificial': 'datos',
  'Negocios y Emprendimiento': 'negocios',
  'Habilidades Blandas': 'liderazgo',
  'Idiomas': 'idiomas',
  'Ingenieria y Energias Renovables': 'energia',
  'Gastronomia y Cocina': 'cocina',
  'Manufactura y Calidad': 'industria',
  'Seguridad e Higiene': 'seguridad_ind',
  'Contabilidad y Finanzas': 'finanzas',
  'Medio Ambiente y Sustentabilidad': 'ambiente',
  'Automotriz y Mecanica': 'auto',
  'Diseno y Comunicacion': 'diseno',
};

NexusCoverPreset? coverPresetByKey(String key) {
  for (final p in kNexusCoverPresets) {
    if (p.key == key) return p;
  }
  return null;
}

/// Portada por defecto segun la categoria del curso.
NexusCoverPreset coverPresetFor(LocalCourse course) {
  final url = course.coverUrl.trim();
  if (url.startsWith('nexus:')) {
    final p = coverPresetByKey(url.substring(6));
    if (p != null) return p;
  }
  final k = _kCategoryPreset[course.category];
  if (k != null) return coverPresetByKey(k)!;
  var sum = 0;
  for (final u in course.category.codeUnits) {
    sum += u;
  }
  return kNexusCoverPresets[sum % kNexusCoverPresets.length];
}

/// Portada del curso. Acepta:
/// - una URL de imagen (subida o pegada),
/// - "nexus:<key>" para una portada predisenada,
/// - "tesoem:<carrera>" para la ilustracion oficial de una carrera.
/// Sin portada, dibuja la portada predisenada de su categoria.
class CourseCover extends StatelessWidget {
  const CourseCover({super.key, required this.course, this.height});

  final LocalCourse course;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final url = course.coverUrl.trim();
    Widget content;
    if (url.startsWith('tesoem:')) {
      final career = careerByShort(url.substring(7));
      content = career == null
          ? NexusPresetCover(preset: coverPresetFor(course))
          : Image.asset(
              career.asset,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.35),
              cacheWidth: 640,
            );
    } else if (url.isEmpty || url.startsWith('nexus:')) {
      content = NexusPresetCover(preset: coverPresetFor(course));
    } else {
      content = Image.network(
        url,
        fit: BoxFit.cover,
        webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
        errorBuilder: (context, error, stack) =>
            NexusPresetCover(preset: coverPresetFor(course)),
      );
    }
    return SizedBox(height: height, width: double.infinity, child: content);
  }
}

/// Dibujo de una portada predisenada: degradado, anillos y un icono grande
/// recortado en la esquina, con un icono pequeno en placa de vidrio.
class NexusPresetCover extends StatelessWidget {
  const NexusPresetCover({super.key, required this.preset});

  final NexusCoverPreset preset;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final h = box.maxHeight.isFinite ? box.maxHeight : 160.0;
      final small = h < 100;
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: preset.colors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(right: -h * 0.3, top: -h * 0.3, child: _ring(h * 1.1)),
            Positioned(right: h * 0.05, top: h * 0.05, child: _ring(h * 0.6)),
            Positioned(
              right: -h * 0.12,
              bottom: -h * 0.18,
              child: Icon(
                preset.icon,
                size: h * 0.95,
                color: CoursesColors.onBrand.withValues(alpha: 0.12),
              ),
            ),
            Center(
              child: Container(
                padding: EdgeInsets.all(small ? 8 : 14),
                decoration: BoxDecoration(
                  color: CoursesColors.onBrand.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(small ? 12 : 20),
                  border: Border.all(
                    color: CoursesColors.onBrand.withValues(alpha: 0.22),
                  ),
                ),
                child: Icon(
                  preset.icon,
                  size: small ? 22 : 38,
                  color: CoursesColors.onBrand,
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _ring(double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: CoursesColors.onBrand.withValues(alpha: 0.09),
            width: 1.2,
          ),
        ),
      );
}

/// Titulo de seccion consistente.
class CourseSectionTitle extends StatelessWidget {
  const CourseSectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 20,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [CoursesColors.brand500, CoursesColors.brand800],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: CoursesColors.ink,
                letterSpacing: -0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Contenedor blanco con borde gris y esquinas redondeadas.
class CoursePanel extends StatelessWidget {
  const CoursePanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      padding: padding,
      decoration: BoxDecoration(
        color: CoursesColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: CoursesColors.line),
        boxShadow: CoursesColors.depth(0.12),
      ),
      child: child,
    );
  }
}

/// Icono y nombre de cada tipo de bloque de contenido.
IconData contentKindIcon(ContentKind k) {
  switch (k) {
    case ContentKind.rich:
      return Icons.article_outlined;
    case ContentKind.question:
      return Icons.help_outline_rounded;
    case ContentKind.text:
      return Icons.text_fields;
    case ContentKind.image:
      return Icons.image_outlined;
    case ContentKind.video:
      return Icons.video_file_outlined;
    case ContentKind.youtube:
      return Icons.smart_display_outlined;
    case ContentKind.document:
      return Icons.description_outlined;
    case ContentKind.program:
      return Icons.archive_outlined;
  }
}

String contentKindLabel(ContentKind k) {
  switch (k) {
    case ContentKind.rich:
      return 'Contenido enriquecido';
    case ContentKind.question:
      return 'Pregunta';
    case ContentKind.text:
      return 'Texto';
    case ContentKind.image:
      return 'Imagen';
    case ContentKind.video:
      return 'Video';
    case ContentKind.youtube:
      return 'YouTube';
    case ContentKind.document:
      return 'Documento';
    case ContentKind.program:
      return 'Programa';
  }
}

/// Aviso de error con boton para cerrarlo (lectura o escritura en Firebase).
class CourseErrorBanner extends StatelessWidget {
  const CourseErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CoursesColors.gray100,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: CoursesColors.gray400),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: CoursesColors.gray700),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: CoursesColors.gray700),
            ),
          ),
        ],
      ),
    );
  }
}

/// Boton principal con degradado guinda, sombra profunda y rebote al tocar.
class CoursePrimaryButton extends StatelessWidget {
  const CoursePrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.expand = false,
    this.small = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final button = Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [CoursesColors.brand800, CoursesColors.brand600],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: CoursesColors.wine700.withValues(alpha: 0.32),
                blurRadius: 16,
                offset: const Offset(0, 8),
                spreadRadius: -4,
              ),
            ],
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onPressed,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: small ? 12 : 18,
                vertical: small ? 8 : 12,
              ),
              child: Row(
                mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 18, color: CoursesColors.onBrand),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: CoursesColors.onBrand,
                        fontWeight: FontWeight.w700,
                        fontSize: small ? 13 : 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final pressable = NexusPressable(scale: 0.96, haptic: true, child: button);
    return expand
        ? SizedBox(width: double.infinity, child: pressable)
        : pressable;
  }
}
