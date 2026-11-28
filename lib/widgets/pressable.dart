import 'package:flutter/material.dart';

/// Hace "presionable" un elemento dibujado a mano (tarjeta, ítem de menú,
/// botón personalizado) para ratón Y teclado: recibe el foco con Tab, se
/// activa con Enter o Espacio, muestra un contorno visible al tener el foco
/// y los lectores de pantalla lo anuncian como botón con [semanticLabel].
///
/// Reemplaza el patrón `MouseRegion` + `GestureDetector`, que solo funciona
/// con ratón (WCAG 2.1.1 y 2.4.7).
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onTap,
    required this.child,
    this.semanticLabel,
    this.onHighlight,
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
    this.focusColor = const Color(0xFF1D4ED8),
    this.selected = false,
  });

  final VoidCallback? onTap;
  final Widget child;
  final String? semanticLabel;

  /// Avisa cuando el elemento queda resaltado: ratón encima o foco del
  /// teclado (así el efecto de hover también se ve al navegar con Tab).
  final ValueChanged<bool>? onHighlight;
  final BorderRadius borderRadius;
  final Color focusColor;
  final bool selected;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _focused = false;
  bool _hovered = false;

  void _update({bool? focused, bool? hovered}) {
    final before = _focused || _hovered;
    setState(() {
      _focused = focused ?? _focused;
      _hovered = hovered ?? _hovered;
    });
    final now = _focused || _hovered;
    if (now != before) widget.onHighlight?.call(now);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      selected: widget.selected,
      label: widget.semanticLabel,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onShowFocusHighlight: (v) => _update(focused: v),
        onShowHoverHighlight: (v) => _update(hovered: v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            // El contorno va por encima para no mover nada de lugar.
            foregroundDecoration: _focused
                ? BoxDecoration(
                    borderRadius: widget.borderRadius,
                    border: Border.all(color: widget.focusColor, width: 2),
                  )
                : null,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
