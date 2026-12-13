import 'package:flutter/material.dart';

import '../../models/careers.dart';
import '../../models/local_course.dart';
import '../theme/courses_theme.dart';
import 'course_widgets.dart';
import 'nexus_motion.dart';

/// Hoja para elegir la portada de un curso. Devuelve con Navigator.pop:
/// - "nexus:<key>" para una portada predisenada,
/// - "tesoem:<carrera>" para la ilustracion de una carrera,
/// - una URL https pegada por el profesor,
/// - "__upload__" para subir un archivo a Firebase Storage,
/// - "" para quitar la portada.
///
/// Las dos primeras opciones no necesitan Firebase Storage, asi que
/// funcionan aunque la subida de archivos este bloqueada.
class CoverPickerSheet extends StatefulWidget {
  const CoverPickerSheet({super.key, required this.course});

  final LocalCourse course;

  @override
  State<CoverPickerSheet> createState() => _CoverPickerSheetState();
}

class _CoverPickerSheetState extends State<CoverPickerSheet> {
  final TextEditingController _url = TextEditingController();
  String? _urlError;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  void _useUrl() {
    final v = _url.text.trim();
    final uri = Uri.tryParse(v);
    if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
      setState(() => _urlError = 'Pega un enlace que empiece con https://');
      return;
    }
    Navigator.pop(context, v);
  }

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 10),
        child: Text(
          t,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: CoursesColors.ink,
            fontSize: 15,
          ),
        ),
      );

  Widget _tile(String value, String label, Widget preview, bool selected) {
    return NexusPressable(
      child: GestureDetector(
        onTap: () => Navigator.pop(context, value),
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 74,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected ? CoursesColors.wine600 : CoursesColors.line,
                  width: selected ? 2.5 : 1,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(selected ? 11.5 : 13),
                child: preview,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: CoursesColors.gray700,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.course.coverUrl.trim();
    final width = MediaQuery.sizeOf(context).width;
    final cols = width >= 700 ? 5 : 3;
    Widget grid(List<Widget> tiles) => LayoutBuilder(builder: (context, box) {
          const gap = 10.0;
          final w = (box.maxWidth - gap * (cols - 1)) / cols;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [for (final t in tiles) SizedBox(width: w, child: t)],
          );
        });

    return Material(
      color: CoursesColors.white,
      child: SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          maxChildSize: 0.95,
          minChildSize: 0.5,
          builder: (context, scroll) => ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              Text(
                'Portada del curso',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: CoursesColors.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Elige una portada prediseñada, una ilustracion del TESOEM, '
                'pega un enlace o sube tu imagen.',
                style: TextStyle(color: CoursesColors.muted),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => Navigator.pop(context, '__upload__'),
                      icon: const Icon(Icons.upload_rounded),
                      label: const Text('Subir imagen'),
                    ),
                  ),
                  if (current.isNotEmpty) ...[
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.pop(context, ''),
                      icon: const Icon(Icons.hide_image_outlined),
                      label: const Text('Quitar'),
                    ),
                  ],
                ],
              ),
              _title('Pegar enlace de imagen'),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _url,
                      keyboardType: TextInputType.url,
                      onSubmitted: (_) => _useUrl(),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'https://...',
                        errorText: _urlError,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton(
                    onPressed: _useUrl,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    child: const Text('Usar'),
                  ),
                ],
              ),
              _title('Portadas prediseñadas'),
              grid([
                for (final p in kNexusCoverPresets)
                  _tile(
                    'nexus:${p.key}',
                    p.label,
                    NexusPresetCover(preset: p),
                    current == 'nexus:${p.key}',
                  ),
              ]),
              _title('Ilustraciones TESOEM por carrera'),
              grid([
                for (final c in kTesoemCareers)
                  _tile(
                    'tesoem:${c.short}',
                    c.short,
                    Image.asset(
                      c.asset,
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, -0.4),
                      cacheWidth: 240,
                    ),
                    current == 'tesoem:${c.short}',
                  ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}
