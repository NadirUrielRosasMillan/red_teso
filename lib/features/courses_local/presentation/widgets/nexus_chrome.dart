import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:red_teso/core/widgets/profile_photo_avatar.dart';

import '../../data/local_course_store.dart';
import '../../data/nexus_prefs.dart';
import '../../models/careers.dart';
import '../../models/local_course.dart';
import '../theme/courses_theme.dart';
import 'nexus_motion.dart';

/// Piezas de la "carroceria" de ConectaTEC Aprende: barra superior con perfil,
/// iconos con indicador, menus desplegables en forma de pastilla, buscador
/// con texto animado, skeletons de carga, medallas y certificados.

// =================================================================
// Usuario
// =================================================================

String nexusUserName() {
  final n = LocalCourseStore.instance.userName.trim();
  if (n.isNotEmpty) return n;
  try {
    final u = FirebaseAuth.instance.currentUser;
    final d = (u?.displayName ?? '').trim();
    if (d.isNotEmpty) return d;
    final e = (u?.email ?? '').trim();
    if (e.isNotEmpty) return e.split('@').first;
  } catch (_) {}
  return 'Invitado';
}

String? nexusUserPhoto() {
  try {
    final url = FirebaseAuth.instance.currentUser?.photoURL;
    if (url != null && url.trim().isNotEmpty) return url.trim();
  } catch (_) {}
  return null;
}

String nexusRoleLabel() {
  switch (LocalCourseStore.instance.role) {
    case 'profesor':
      return 'Profesor';
    case 'admin':
      return 'Administrador';
    case 'empresa':
      return 'Empresa';
    case 'alumno':
      return 'Alumno';
    default:
      return 'ConectaTEC Aprende';
  }
}

String _initials(String name) {
  final parts =
      name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return 'N';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
}

/// Avatar circular con anillo guinda. Usa la foto del usuario si existe.
class NexusAvatar extends StatelessWidget {
  const NexusAvatar({super.key, this.size = 34});

  final double size;

  @override
  Widget build(BuildContext context) {
    final initials = _initials(nexusUserName());
    final fallback = DecoratedBox(
      decoration: const BoxDecoration(gradient: CoursesColors.heroGradient),
      child: Center(
        child: Text(
          initials,
          style: TextStyle(
            color: CoursesColors.onBrand,
            fontWeight: FontWeight.w800,
            fontSize: size * 0.38,
          ),
        ),
      ),
    );
    // Si Firebase aun no esta listo (pruebas, arranque), se usa la foto local.
    Stream<User?> changes;
    User? current;
    try {
      changes = FirebaseAuth.instance.userChanges();
      current = FirebaseAuth.instance.currentUser;
    } catch (_) {
      changes = const Stream<User?>.empty();
      current = null;
    }
    return StreamBuilder<User?>(
      stream: changes,
      initialData: current,
      builder: (context, snapshot) {
        final photo = snapshot.data?.photoURL ?? nexusUserPhoto();
        return Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const SweepGradient(colors: [
              CoursesColors.brand500,
              CoursesColors.brand900,
              CoursesColors.brand300,
              CoursesColors.brand500,
            ]),
            boxShadow: CoursesColors.depth(0.2),
          ),
          child: ClipOval(
            child: photo == null
                ? fallback
                : Image.network(
                    photo,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stack) => fallback,
                  ),
          ),
        );
      },
    );
  }
}

// =================================================================
// Barra superior
// =================================================================

/// Boton de icono con contenedor suave, microanimacion al pasar el cursor y
/// un indicador numerico opcional que aparece con rebote.
class NexusIconAction extends StatefulWidget {
  const NexusIconAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.badge = 0,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final int badge;

  @override
  State<NexusIconAction> createState() => _NexusIconActionState();
}

class _NexusIconActionState extends State<NexusIconAction> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: NexusPressable(
          scale: 0.9,
          child: GestureDetector(
            onTap: widget.onPressed,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: NexusCurves.out,
              width: 40,
              height: 40,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: _hover ? CoursesColors.wine50 : CoursesColors.gray100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _hover ? CoursesColors.wine200 : CoursesColors.line,
                ),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  AnimatedRotation(
                    turns: _hover ? -0.03 : 0,
                    duration: const Duration(milliseconds: 220),
                    child: Icon(
                      widget.icon,
                      size: 20,
                      color: _hover ? CoursesColors.wine700 : CoursesColors.gray700,
                    ),
                  ),
                  Positioned(
                    right: -5,
                    top: -5,
                    child: AnimatedScale(
                      scale: widget.badge > 0 ? 1 : 0,
                      duration: const Duration(milliseconds: 350),
                      curve: NexusCurves.spring,
                      child: Container(
                        constraints:
                            const BoxConstraints(minWidth: 18, minHeight: 18),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [
                            CoursesColors.brand600,
                            CoursesColors.brand800,
                          ]),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: CoursesColors.background,
                            width: 2,
                          ),
                        ),
                        child: Text(
                          widget.badge > 9 ? '9+' : '${widget.badge}',
                          style: const TextStyle(
                            color: CoursesColors.onBrand,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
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
  }
}

/// Opcion extra del menu de cuenta.
class NexusMenuEntry {
  const NexusMenuEntry(this.icon, this.label, this.onTap);

  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

/// Avatar con nombre y rol que abre el menu de la cuenta.
class NexusAccountButton extends StatelessWidget {
  const NexusAccountButton({
    super.key,
    this.compact = false,
    this.extra = const [],
  });

  final bool compact;
  final List<NexusMenuEntry> extra;

  @override
  Widget build(BuildContext context) {
    final name = nexusUserName();
    return PopupMenuButton<int>(
      tooltip: 'Tu cuenta',
      offset: const Offset(0, 52),
      position: PopupMenuPosition.over,
      onSelected: (i) {
        if (i < extra.length) {
          extra[i].onTap();
        } else if (i == 100) {
          NexusPrefs.instance.setDark(!NexusPrefs.instance.dark);
        } else if (i == 101) {
          showNexusSettings(context);
        } else if (i == 102) {
          Navigator.of(context).maybePop();
        } else if (i == 103) {
          showDialog<void>(
            context: context,
            builder: (_) => const EditProfilePhotoDialog(),
          );
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem<int>(
          enabled: false,
          child: Row(
            children: [
              const NexusAvatar(size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: CoursesColors.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      nexusRoleLabel(),
                      style: TextStyle(color: CoursesColors.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        for (var i = 0; i < extra.length; i++)
          _item(i, extra[i].icon, extra[i].label),
        _item(
          100,
          NexusPrefs.instance.dark
              ? Icons.light_mode_outlined
              : Icons.dark_mode_outlined,
          NexusPrefs.instance.dark ? 'Modo claro' : 'Modo oscuro',
        ),
        _item(101, Icons.tune_rounded, 'Personalizar'),
        _item(103, Icons.camera_alt_outlined, 'Cambiar foto de perfil'),
        const PopupMenuDivider(),
        _item(102, Icons.logout_rounded, 'Salir de ConectaTEC Aprende'),
      ],
      child: NexusPressable(
        child: Container(
          padding: EdgeInsets.fromLTRB(4, 4, compact ? 4 : 12, 4),
          margin: const EdgeInsets.only(left: 4, right: 8),
          decoration: BoxDecoration(
            color: CoursesColors.gray100,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: CoursesColors.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const NexusAvatar(size: 32),
              if (!compact) ...[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 150),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: CoursesColors.ink,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          height: 1.1,
                        ),
                      ),
                      Text(
                        nexusRoleLabel(),
                        style: TextStyle(
                          color: CoursesColors.muted,
                          fontSize: 11,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.expand_more_rounded,
                    size: 18, color: CoursesColors.muted),
              ],
            ],
          ),
        ),
      ),
    );
  }

  PopupMenuItem<int> _item(int v, IconData icon, String label) =>
      PopupMenuItem<int>(
        value: v,
        child: Row(
          children: [
            Icon(icon, size: 20, color: CoursesColors.wine700),
            const SizedBox(width: 12),
            Text(label, style: TextStyle(color: CoursesColors.ink)),
          ],
        ),
      );
}

/// Panel de personalizacion visual del modulo.
Future<void> showNexusSettings(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (_) => AnimatedBuilder(
      animation: kNexusUi,
      builder: (context, _) {
        final prefs = NexusPrefs.instance;
        return Theme(
          data: coursesTheme(),
          child: Material(
            color: CoursesColors.white,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Personalizar ConectaTEC Aprende',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: CoursesColors.ink,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(Icons.dark_mode_outlined,
                          color: CoursesColors.wine700),
                      title: Text('Modo oscuro',
                          style: TextStyle(color: CoursesColors.ink)),
                      subtitle: Text('Fondo oscuro con acentos guinda.',
                          style: TextStyle(color: CoursesColors.muted)),
                      value: prefs.dark,
                      onChanged: prefs.setDark,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(Icons.motion_photos_off_outlined,
                          color: CoursesColors.wine700),
                      title: Text('Reducir animaciones',
                          style: TextStyle(color: CoursesColors.ink)),
                      subtitle: Text(
                          'Muestra el contenido sin efectos de movimiento.',
                          style: TextStyle(color: CoursesColors.muted)),
                      value: prefs.reduceMotion,
                      onChanged: prefs.setReduceMotion,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Barra superior delgada y comun a las pantallas principales del modulo.
PreferredSizeWidget nexusTopBar(
  BuildContext context, {
  required String title,
  String? subtitle,
  List<Widget> actions = const [],
  List<NexusMenuEntry> menu = const [],
  bool showLogo = true,
}) {
  final width = MediaQuery.sizeOf(context).width;
  final compact = width < 640;
  final canPop = Navigator.of(context).canPop();
  return AppBar(
    toolbarHeight: compact ? 56 : 64,
    titleSpacing: canPop ? 0 : (compact ? 12 : 20),
    title: Row(
      children: [
        const NexusBrandMark(size: 30),
        const SizedBox(width: 10),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
              if (subtitle != null && !compact)
                Text(
                  subtitle,
                  style: TextStyle(
                    color: CoursesColors.muted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
        ),
        if (showLogo && width >= 900) ...[
          const SizedBox(width: 16),
          Container(width: 1, height: 26, color: CoursesColors.line),
          const SizedBox(width: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: CoursesColors.onBrand,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Image.asset(kAprendeLogoTesoem, height: 26, cacheHeight: 78),
          ),
        ],
      ],
    ),
    actions: [
      ...actions,
      NexusIconAction(
        icon: Icons.tune_rounded,
        tooltip: 'Personalizar',
        onPressed: () => showNexusSettings(context),
      ),
      NexusAccountButton(compact: compact, extra: menu),
    ],
    bottom: PreferredSize(
      preferredSize: const Size.fromHeight(1),
      child: Divider(height: 1, thickness: 1, color: CoursesColors.line),
    ),
  );
}

/// Monograma compacto de ConectaTEC Aprende.
class NexusBrandMark extends StatelessWidget {
  const NexusBrandMark({super.key, this.size = 30});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: CoursesColors.heroGradient,
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: [
          BoxShadow(
            color: CoursesColors.brand700.withValues(alpha: 0.35),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Text(
        'C',
        style: TextStyle(
          color: CoursesColors.onBrand,
          fontWeight: FontWeight.w900,
          fontSize: size * 0.55,
          height: 1,
        ),
      ),
    );
  }
}

// =================================================================
// Menus desplegables en forma de pastilla
// =================================================================

/// Pastilla que abre un menu de opciones. Seleccionada se pinta guinda y
/// muestra el valor elegido; la opcion vacia ('') significa "todas".
class NexusDropdownPill extends StatelessWidget {
  const NexusDropdownPill({
    super.key,
    required this.label,
    required this.icon,
    required this.options,
    required this.value,
    required this.onChanged,
    this.allLabel,
    this.counts,
  });

  final String label;
  final IconData icon;
  final Map<String, String> options;
  final String value;
  final ValueChanged<String> onChanged;
  final String? allLabel;
  final Map<String, int>? counts;

  @override
  Widget build(BuildContext context) {
    final selected = value.isNotEmpty;
    final shown = selected ? (options[value] ?? value) : label;
    return PopupMenuButton<String>(
      tooltip: label,
      initialValue: value,
      position: PopupMenuPosition.under,
      constraints: const BoxConstraints(minWidth: 220, maxHeight: 420),
      onSelected: onChanged,
      itemBuilder: (_) => [
        if (allLabel != null)
          _item('', allLabel!, value.isEmpty, null),
        for (final e in options.entries)
          _item(e.key, e.value, e.key == value, counts?[e.key]),
      ],
      child: NexusPressable(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          curve: NexusCurves.out,
          padding: const EdgeInsets.fromLTRB(12, 9, 8, 9),
          decoration: BoxDecoration(
            gradient: selected
                ? const LinearGradient(
                    colors: [CoursesColors.brand800, CoursesColors.brand600],
                  )
                : null,
            color: selected ? null : CoursesColors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: selected ? Colors.transparent : CoursesColors.line,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: CoursesColors.brand700.withValues(alpha: 0.28),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                      spreadRadius: -3,
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon,
                  size: 16,
                  color:
                      selected ? CoursesColors.onBrand : CoursesColors.wine700),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 190),
                child: Text(
                  shown,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color:
                        selected ? CoursesColors.onBrand : CoursesColors.gray700,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: selected ? CoursesColors.onBrand : CoursesColors.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  PopupMenuItem<String> _item(String v, String text, bool on, int? count) =>
      PopupMenuItem<String>(
        value: v,
        height: 42,
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: on ? CoursesColors.wine600 : Colors.transparent,
                border: Border.all(
                  color: on ? CoursesColors.wine600 : CoursesColors.gray400,
                  width: 2,
                ),
              ),
              child: on
                  ? const Icon(Icons.check_rounded,
                      size: 12, color: CoursesColors.onBrand)
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: CoursesColors.ink,
                  fontWeight: on ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ),
            if (count != null)
              Text('$count',
                  style: TextStyle(color: CoursesColors.muted, fontSize: 12)),
          ],
        ),
      );
}

// =================================================================
// Buscador con texto animado
// =================================================================

/// Placeholder que escribe y borra, letra por letra, los nombres de los
/// cursos disponibles. Se oculta en cuanto el usuario escribe.
class NexusTypingHint extends StatefulWidget {
  const NexusTypingHint({
    super.key,
    required this.words,
    required this.style,
    this.prefix = 'Buscar ',
  });

  final List<String> words;
  final TextStyle style;
  final String prefix;

  @override
  State<NexusTypingHint> createState() => _NexusTypingHintState();
}

class _NexusTypingHintState extends State<NexusTypingHint> {
  Timer? _timer;
  int _word = 0;
  int _chars = 0;
  bool _deleting = false;
  bool _caret = true;
  int _tick = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 55), (_) => _step());
  }

  void _step() {
    if (!mounted || widget.words.isEmpty) return;
    _tick++;
    if (_tick % 9 == 0) _caret = !_caret;
    final w = widget.words[_word % widget.words.length];
    if (!_deleting) {
      if (_chars < w.length) {
        _chars++;
      } else if (_tick % 30 == 0) {
        _deleting = true; // pausa ~1.6 s con la palabra completa
      } else {
        setState(() {});
        return;
      }
    } else {
      if (_chars > 0) {
        _chars = (_chars - 2).clamp(0, w.length);
      } else {
        _deleting = false;
        _word++;
      }
    }
    setState(() {});
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.words.isEmpty || nexusReduceMotion(context)) {
      return Text('${widget.prefix}cursos, temas o docentes',
          maxLines: 1, overflow: TextOverflow.ellipsis, style: widget.style);
    }
    final w = widget.words[_word % widget.words.length];
    final shown = w.substring(0, _chars.clamp(0, w.length));
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: widget.prefix),
        TextSpan(
          text: shown,
          style: TextStyle(
            color: CoursesColors.wine700,
            fontWeight: FontWeight.w600,
          ),
        ),
        TextSpan(
          text: '|',
          style: TextStyle(
            color: _caret ? CoursesColors.wine600 : Colors.transparent,
            fontWeight: FontWeight.w300,
          ),
        ),
      ]),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: widget.style,
    );
  }
}

// =================================================================
// Skeleton de carga
// =================================================================

/// Bloque gris con un brillo que lo recorre (skeleton).
class NexusShimmer extends StatefulWidget {
  const NexusShimmer({super.key, required this.child});

  final Widget child;

  @override
  State<NexusShimmer> createState() => _NexusShimmerState();
}

class _NexusShimmerState extends State<NexusShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = CoursesColors.gray100;
    final hi = CoursesColors.dark
        ? const Color(0xFF2E2A2C)
        : const Color(0xFFFFFFFF);
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (r) {
          final x = _c.value * 3 - 1;
          return LinearGradient(
            begin: Alignment(x - 1, -0.3),
            end: Alignment(x + 1, 0.3),
            colors: [base, hi, base],
            stops: const [0.35, 0.5, 0.65],
          ).createShader(r);
        },
        child: child,
      ),
    );
  }
}

/// Tarjeta de curso en esqueleto mientras se cargan los datos.
class NexusSkeletonCard extends StatelessWidget {
  const NexusSkeletonCard({super.key});

  @override
  Widget build(BuildContext context) {
    Widget bar(double w, double h) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: CoursesColors.gray100,
            borderRadius: BorderRadius.circular(8),
          ),
        );
    return NexusShimmer(
      child: Container(
        decoration: BoxDecoration(
          color: CoursesColors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: CoursesColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 168,
              decoration: BoxDecoration(
                color: CoursesColors.gray100,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(22)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  bar(90, 20),
                  const SizedBox(height: 12),
                  bar(double.infinity, 18),
                  const SizedBox(height: 8),
                  bar(160, 18),
                  const SizedBox(height: 14),
                  bar(double.infinity, 12),
                  const SizedBox(height: 6),
                  bar(200, 12),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      bar(70, 22),
                      const Spacer(),
                      bar(100, 36),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =================================================================
// Logros: medallas y certificados
// =================================================================

class NexusMedal {
  const NexusMedal({
    required this.title,
    required this.detail,
    required this.icon,
    required this.progress,
    required this.goal,
  });

  final String title;
  final String detail;
  final IconData icon;
  final int progress;
  final int goal;

  bool get earned => progress >= goal;
}

/// Medallas calculadas con el avance real del alumno.
List<NexusMedal> nexusMedals() {
  final store = LocalCourseStore.instance;
  final mine = store.courses.where(store.isEnrolled).toList();
  final finished = mine.where((c) => store.percentFor(c) >= 100).length;
  final certs = mine
      .where((c) => store.certificateStateFor(c) == CertificateState.issued)
      .length;
  final careers = <String>{
    for (final c in mine)
      for (final n in c.careerList)
        if (n != 'Todas las carreras') n,
  }.length;
  final favs = NexusPrefs.instance.favorites.length;
  return [
    NexusMedal(
      title: 'Primer paso',
      detail: 'Inscribete a tu primer curso',
      icon: Icons.rocket_launch_rounded,
      progress: mine.length,
      goal: 1,
    ),
    NexusMedal(
      title: 'Constante',
      detail: 'Termina 3 cursos',
      icon: Icons.local_fire_department_rounded,
      progress: finished,
      goal: 3,
    ),
    NexusMedal(
      title: 'Graduado',
      detail: 'Obten tu primer certificado',
      icon: Icons.workspace_premium_rounded,
      progress: certs,
      goal: 1,
    ),
    NexusMedal(
      title: 'Explorador',
      detail: 'Estudia cursos de 3 carreras',
      icon: Icons.explore_rounded,
      progress: careers,
      goal: 3,
    ),
    NexusMedal(
      title: 'Coleccionista',
      detail: 'Guarda 5 cursos favoritos',
      icon: Icons.favorite_rounded,
      progress: favs,
      goal: 5,
    ),
    NexusMedal(
      title: 'Leyenda TESOEM',
      detail: 'Obten 5 certificados',
      icon: Icons.military_tech_rounded,
      progress: certs,
      goal: 5,
    ),
  ];
}

/// Medalla circular: dorada-guinda si se obtuvo, gris con avance si no.
class NexusMedalBadge extends StatelessWidget {
  const NexusMedalBadge({super.key, required this.medal, this.size = 64});

  final NexusMedal medal;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = (medal.progress / medal.goal).clamp(0.0, 1.0);
    return Tooltip(
      message: '${medal.title}: ${medal.detail}',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: p),
                  duration: nexusReduceMotion(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 1200),
                  curve: NexusCurves.out,
                  builder: (context, v, _) => SizedBox(
                    width: size,
                    height: size,
                    child: CircularProgressIndicator(
                      value: v,
                      strokeWidth: 3,
                      backgroundColor: CoursesColors.line,
                      valueColor:
                          AlwaysStoppedAnimation(CoursesColors.wine600),
                    ),
                  ),
                ),
                Container(
                  width: size - 12,
                  height: size - 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: medal.earned
                        ? const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              CoursesColors.brand500,
                              CoursesColors.brand900,
                            ],
                          )
                        : null,
                    color: medal.earned ? null : CoursesColors.gray100,
                    boxShadow: medal.earned
                        ? [
                            BoxShadow(
                              color:
                                  CoursesColors.brand700.withValues(alpha: 0.4),
                              blurRadius: 12,
                              offset: const Offset(0, 5),
                            ),
                          ]
                        : null,
                  ),
                  child: Icon(
                    medal.earned ? medal.icon : Icons.lock_outline_rounded,
                    color: medal.earned
                        ? CoursesColors.onBrand
                        : CoursesColors.gray400,
                    size: size * 0.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: size + 24,
            child: Text(
              medal.title,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: medal.earned ? CoursesColors.ink : CoursesColors.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Miniatura de certificado (se usa para los obtenidos y como ejemplo).
class NexusCertificateMini extends StatelessWidget {
  const NexusCertificateMini({
    super.key,
    required this.courseTitle,
    required this.studentName,
    required this.folio,
    this.date,
    this.example = false,
  });

  final String courseTitle;
  final String studentName;
  final String folio;
  final DateTime? date;
  final bool example;

  @override
  Widget build(BuildContext context) {
    final d = date ?? DateTime.now();
    const months = [
      'ene', 'feb', 'mar', 'abr', 'may', 'jun',
      'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
    ];
    return AspectRatio(
      aspectRatio: 1.42,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFFFFFFF),
          borderRadius: BorderRadius.circular(12),
          boxShadow: CoursesColors.depth(0.35),
        ),
        padding: const EdgeInsets.all(5),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: CoursesColors.brand700, width: 2),
          ),
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Stack(
            children: [
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: [
                      CoursesColors.brand500,
                      CoursesColors.brand900,
                    ]),
                  ),
                  child: const Icon(Icons.workspace_premium_rounded,
                      size: 18, color: CoursesColors.onBrand),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Image.asset(kAprendeLogoTesoem,
                          height: 12, cacheHeight: 48),
                      const Spacer(),
                      if (example)
                        const Text(
                          'EJEMPLO',
                          style: TextStyle(
                            fontSize: 7,
                            letterSpacing: 1,
                            fontWeight: FontWeight.w800,
                            color: CoursesColors.brand600,
                          ),
                        ),
                    ],
                  ),
                  const Spacer(),
                  const Text(
                    'CONSTANCIA DE ACREDITACION',
                    style: TextStyle(
                      fontSize: 7,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF6E6A6C),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    studentName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: CoursesColors.brand900,
                    ),
                  ),
                  Text(
                    courseTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 8.5,
                      height: 1.2,
                      color: Color(0xFF3B383A),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Folio $folio  ·  ${d.day} ${months[d.month - 1]} ${d.year}',
                    style: const TextStyle(
                      fontSize: 7,
                      color: Color(0xFF6E6A6C),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bloque "Mis logros": medallas y certificados (o un ejemplo si aun no
/// tiene ninguno). Se usa en la columna lateral y en su pagina propia.
class NexusAchievementsPanel extends StatelessWidget {
  const NexusAchievementsPanel({super.key, this.medalSize = 56});

  final double medalSize;

  @override
  Widget build(BuildContext context) {
    final store = LocalCourseStore.instance;
    final medals = nexusMedals();
    final earned = medals.where((m) => m.earned).length;
    final certs = store.courses
        .where((c) =>
            store.isEnrolled(c) &&
            store.certificateStateFor(c) == CertificateState.issued)
        .map(store.certificateDataFor)
        .whereType<CertificateData>()
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Mis medallas',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: CoursesColors.ink,
                  fontSize: 15,
                ),
              ),
            ),
            Text(
              '$earned de ${medals.length}',
              style: TextStyle(
                color: CoursesColors.wine700,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 12,
          alignment: WrapAlignment.spaceBetween,
          children: [
            for (var i = 0; i < medals.length; i++)
              NexusReveal(
                index: i,
                child: NexusMedalBadge(medal: medals[i], size: medalSize),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          certs.isEmpty ? 'Asi se ve tu certificado' : 'Mis certificados',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: CoursesColors.ink,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: 10),
        if (certs.isEmpty)
          NexusCertificateMini(
            example: true,
            studentName: nexusUserName(),
            courseTitle: 'Completa un curso con certificado para obtenerlo',
            folio: 'TESOEM-0000',
          )
        else
          for (final c in certs.take(3)) ...[
            NexusCertificateMini(
              studentName: c.studentName,
              courseTitle: c.courseTitle,
              folio: c.folio,
              date: c.issuedAt,
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

/// Pagina completa de logros (para celular y tableta).
class NexusAchievementsPage extends StatelessWidget {
  const NexusAchievementsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: kNexusUi,
      builder: (context, _) => Theme(
        data: coursesTheme(),
        child: Scaffold(
          appBar: AppBar(title: const Text('Mis logros')),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: const [NexusAchievementsPanel(medalSize: 68)],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tarjeta lateral blanca con borde y sombra suave.
class NexusSideCard extends StatelessWidget {
  const NexusSideCard({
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
      padding: padding,
      decoration: BoxDecoration(
        color: CoursesColors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: CoursesColors.line),
        boxShadow: CoursesColors.depth(0.12),
      ),
      child: child,
    );
  }
}

/// Tarjeta de perfil para la columna lateral.
class NexusProfileCard extends StatelessWidget {
  const NexusProfileCard({super.key, required this.stats});

  /// Pares (valor, etiqueta).
  final List<(int, String)> stats;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: NexusAurora(
        showGrid: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const NexusAvatar(size: 48),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nexusUserName(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: CoursesColors.onBrand,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          nexusRoleLabel(),
                          style: const TextStyle(
                            color: CoursesColors.brand200,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  for (final s in stats)
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          NexusCountUp(
                            value: s.$1,
                            style: const TextStyle(
                              color: CoursesColors.onBrand,
                              fontWeight: FontWeight.w900,
                              fontSize: 20,
                            ),
                          ),
                          Text(
                            s.$2,
                            style: const TextStyle(
                              color: CoursesColors.brand200,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Logos institucionales al pie de la columna lateral.
class NexusInstitutionCard extends StatelessWidget {
  const NexusInstitutionCard({super.key});

  @override
  Widget build(BuildContext context) {
    return NexusSideCard(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: CoursesColors.onBrand,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Image.asset(kAprendeLogoTesoem, height: 44, cacheHeight: 132),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              gradient: CoursesColors.heroGradient,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Image.asset(kAprendeLogoTecnm, height: 26, cacheHeight: 78),
          ),
          const SizedBox(height: 10),
          Text(
            'Constancias con validez del Tecnologico de Estudios Superiores '
            'del Oriente del Estado de Mexico.',
            textAlign: TextAlign.center,
            style: TextStyle(color: CoursesColors.muted, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}
