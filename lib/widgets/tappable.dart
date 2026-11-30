import 'package:flutter/material.dart';

/// Área que se activa con el mouse y también con el teclado: recibe el foco
/// con Tab, se activa con Enter o Espacio y muestra un borde visible
/// mientras tiene el foco (decisión del equipo: login y menú usables con
/// teclado, además del mouse).
///
/// Reemplaza a un `GestureDetector` + `MouseRegion`, que solo responden al
/// mouse.
class Tappable extends StatefulWidget {
  const Tappable({
    super.key,
    required this.child,
    required this.onTap,
    this.onHover,
    this.borderRadius = 8,
    this.semanticLabel,
    this.autofocus = false,
  });

  final Widget child;
  final VoidCallback? onTap;

  /// Avisa cuando el mouse entra o sale (para los efectos de hover).
  final ValueChanged<bool>? onHover;
  final double borderRadius;
  final String? semanticLabel;
  final bool autofocus;

  /// Color del borde de foco: azul oscuro, con contraste suficiente sobre
  /// fondos claros y sobre el menú oscuro.
  static const focusColor = Color(0xFF3B82F6);

  @override
  State<Tappable> createState() => _TappableState();
}

class _TappableState extends State<Tappable> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel,
      child: FocusableActionDetector(
        enabled: enabled,
        autofocus: widget.autofocus,
        mouseCursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onShowHoverHighlight: widget.onHover,
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Container(
            foregroundDecoration: _focused
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(widget.borderRadius),
                    border: Border.all(color: Tappable.focusColor, width: 2.5),
                  )
                : null,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
