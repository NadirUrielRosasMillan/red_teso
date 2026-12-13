// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:html' as html;

/// Escucha el navegador durante una evaluacion supervisada.
Object? startGuard(
  void Function(String reason) onExit,
  void Function(String reason) onBlocked,
) {
  final subs = <StreamSubscription<dynamic>>[];

  subs.add(html.document.onVisibilityChange.listen((_) {
    if (html.document.hidden == true) {
      onExit('Cambio de pestana o ventana minimizada');
    }
  }));
  subs.add(html.window.onBlur.listen((_) {
    onExit('La ventana perdio el foco (otra aplicacion o ventana)');
  }));
  subs.add(html.document.onFullscreenChange.listen((_) {
    if (html.document.fullscreenElement == null) {
      onExit('Salio de la pantalla completa');
    }
  }));
  subs.add(html.document.onContextMenu.listen((e) => e.preventDefault()));
  subs.add(html.document.onKeyDown.listen((e) {
    final key = (e.key ?? '').toLowerCase();
    final ctrl = e.ctrlKey || e.metaKey;
    if (ctrl && const ['c', 'v', 'x', 'a', 'p', 's', 'u', 'f'].contains(key)) {
      e.preventDefault();
      onBlocked('Atajo bloqueado: Ctrl+${key.toUpperCase()}');
    } else if (key == 'f12' ||
        (ctrl && e.shiftKey && const ['i', 'j', 'c'].contains(key))) {
      e.preventDefault();
      onBlocked('Intento de abrir las herramientas del navegador');
    } else if (key == 'printscreen') {
      onBlocked('Intento de captura de pantalla');
    }
  }));
  subs.add(html.window.onBeforeUnload.listen((e) {
    if (e is html.BeforeUnloadEvent) {
      e.returnValue = 'La evaluacion esta en curso.';
    }
  }));

  try {
    final dynamic r = html.document.documentElement?.requestFullscreen();
    if (r is Future) r.catchError((_) {});
  } catch (_) {}
  return subs;
}

void stopGuard(Object? handle) {
  if (handle is List<StreamSubscription<dynamic>>) {
    for (final s in handle) {
      s.cancel();
    }
  }
  try {
    if (html.document.fullscreenElement != null) {
      html.document.exitFullscreen();
    }
  } catch (_) {}
}
