import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../presentation/theme/courses_theme.dart';

/// Preferencias de ConectaTEC Aprende guardadas en el dispositivo:
/// - Modo oscuro del modulo.
/// - Reducir animaciones.
/// - Cursos favoritos de cada usuario.
///
/// Solo afectan a ConectaTEC Aprende; el resto de la app no cambia.
class NexusPrefs extends ChangeNotifier {
  NexusPrefs._();

  static final NexusPrefs instance = NexusPrefs._();

  static const _kDark = 'nexus_aprende_dark';
  static const _kCalm = 'nexus_aprende_reduce_motion';
  static const _kFavPrefix = 'nexus_aprende_favs_';

  bool _loaded = false;
  bool reduceMotion = false;
  String _uid = '';
  final Set<String> _favorites = {};

  bool get dark => CoursesColors.dark;
  Set<String> get favorites => Set.unmodifiable(_favorites);
  bool isFavorite(String courseId) => _favorites.contains(courseId);

  /// Carga las preferencias (una vez) y los favoritos del usuario indicado.
  Future<void> load({String uid = ''}) async {
    try {
      final p = await SharedPreferences.getInstance();
      if (!_loaded) {
        CoursesColors.dark = p.getBool(_kDark) ?? false;
        reduceMotion = p.getBool(_kCalm) ?? false;
        _loaded = true;
      }
      if (uid != _uid) {
        _uid = uid;
        _favorites
          ..clear()
          ..addAll(p.getStringList('$_kFavPrefix$uid') ?? const []);
      }
      notifyListeners();
    } catch (e) {
      debugPrint('ConectaTEC Aprende: no se pudieron leer preferencias: $e');
    }
  }

  Future<void> setDark(bool value) async {
    if (CoursesColors.dark == value) return;
    CoursesColors.dark = value;
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_kDark, value);
    } catch (_) {}
  }

  Future<void> setReduceMotion(bool value) async {
    reduceMotion = value;
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_kCalm, value);
    } catch (_) {}
  }

  Future<void> toggleFavorite(String courseId) async {
    if (!_favorites.remove(courseId)) _favorites.add(courseId);
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList('$_kFavPrefix$_uid', _favorites.toList());
    } catch (_) {}
  }
}
