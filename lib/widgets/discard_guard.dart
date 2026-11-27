import 'package:flutter/material.dart';

/// Envuelve un formulario en diálogo: si se intenta cerrar (clic fuera,
/// Esc o un botón que use `Navigator.maybePop`) con cambios sin guardar,
/// pregunta antes de descartarlos. Guardar con `Navigator.pop` cierra sin
/// preguntar.
class DiscardGuard extends StatelessWidget {
  const DiscardGuard({super.key, required this.isDirty, required this.child});

  /// Indica si hay algo escrito o elegido que se perdería al cerrar.
  final bool Function() isDirty;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      final navigator = Navigator.of(context);
      if (!isDirty() || await confirmDiscard(context)) navigator.pop();
    },
    child: child,
  );
}

/// Pregunta si se descartan los cambios. True si la persona lo confirma.
Future<bool> confirmDiscard(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Descartar los cambios?'),
        content: const Text('Lo que escribiste en este formulario se perderá.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Seguir editando'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Descartar'),
          ),
        ],
      ),
    ) ??
    false;
