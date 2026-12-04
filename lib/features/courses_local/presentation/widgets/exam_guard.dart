import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/exam_platform_guard.dart';

/// Envuelve una evaluacion supervisada. Cuando [enabled]:
/// - registra cada salida de la pantalla (otra app, pestana o ventana);
/// - bloquea copiar, cortar, pegar y seleccionar todo;
/// - desactiva la seleccion de texto y el menu contextual del navegador;
/// - en web pide pantalla completa y bloquea atajos como Ctrl+P o F12;
/// - en el celular oculta las barras del sistema.
/// Una app no puede impedir que el sistema cambie de aplicacion; lo que hace
/// es detectarlo y registrarlo para que el profesor lo vea.
class ExamGuard extends StatefulWidget {
  const ExamGuard({
    super.key,
    required this.enabled,
    required this.onExit,
    required this.onBlocked,
    required this.child,
  });

  final bool enabled;
  final void Function(String reason) onExit;
  final void Function(String reason) onBlocked;
  final Widget child;

  @override
  State<ExamGuard> createState() => _ExamGuardState();
}

class _ExamGuardState extends State<ExamGuard> with WidgetsBindingObserver {
  ExamPlatformGuard? _platform;
  DateTime? _left;

  @override
  void initState() {
    super.initState();
    if (widget.enabled) _enable();
  }

  void _enable() {
    WidgetsBinding.instance.addObserver(this);
    _platform = ExamPlatformGuard(
      onExit: (r) => widget.onExit(r),
      onBlocked: (r) => widget.onBlocked(r),
    )..start();
    if (kIsWeb) {
      BrowserContextMenu.disableContextMenu();
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
  }

  void _disable() {
    WidgetsBinding.instance.removeObserver(this);
    _platform?.stop();
    _platform = null;
    if (kIsWeb) {
      BrowserContextMenu.enableContextMenu();
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  @override
  void dispose() {
    if (widget.enabled) _disable();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // En web las salidas las detecta el navegador (evita contarlas dos veces).
    if (kIsWeb || !widget.enabled) return;
    if (state == AppLifecycleState.resumed) {
      final since = _left;
      _left = null;
      if (since != null) {
        final secs = DateTime.now().difference(since).inSeconds;
        widget.onExit('Salio de la evaluacion ($secs s)');
      }
    } else {
      _left ??= DateTime.now();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Actions(
      actions: <Type, Action<Intent>>{
        CopySelectionTextIntent: CallbackAction<CopySelectionTextIntent>(
          onInvoke: (_) {
            widget.onBlocked('Intento de copiar o cortar');
            return null;
          },
        ),
        PasteTextIntent: CallbackAction<PasteTextIntent>(
          onInvoke: (_) {
            widget.onBlocked('Intento de pegar');
            return null;
          },
        ),
        SelectAllTextIntent: CallbackAction<SelectAllTextIntent>(
          onInvoke: (_) {
            widget.onBlocked('Intento de seleccionar todo');
            return null;
          },
        ),
      },
      child: SelectionContainer.disabled(child: widget.child),
    );
  }
}
