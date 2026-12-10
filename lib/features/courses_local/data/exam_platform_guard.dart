import 'exam_platform_guard_stub.dart'
    if (dart.library.html) 'exam_platform_guard_web.dart' as impl;

/// Vigila el navegador durante una evaluacion supervisada (solo en web;
/// en las demas plataformas no hace nada).
/// onExit se llama cuando el alumno sale de la evaluacion (cambia de pestana,
/// pierde el foco o sale de pantalla completa). onBlocked, cuando intenta un
/// atajo bloqueado (copiar, pegar, herramientas del navegador...).
class ExamPlatformGuard {
  ExamPlatformGuard({required this.onExit, required this.onBlocked});

  final void Function(String reason) onExit;
  final void Function(String reason) onBlocked;
  Object? _handle;

  void start() {
    _handle = impl.startGuard(onExit, onBlocked);
  }

  void stop() {
    impl.stopGuard(_handle);
    _handle = null;
  }
}
