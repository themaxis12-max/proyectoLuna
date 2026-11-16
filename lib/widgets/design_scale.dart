import 'package:flutter/material.dart';

/// Amplía de forma uniforme una pantalla que fue construida a menor escala
/// que el diseño Stitch (letra y espacios ~25 % más pequeños), para que se
/// vea al tamaño del diseño cuando la ventana lo permite.
///
/// El factor se adapta al ancho disponible: nunca reduce el ancho lógico de
/// la pantalla por debajo de [minLogicalWidth], así que en ventanas angostas
/// la pantalla queda como estaba en vez de desbordarse.
class DesignScale extends StatelessWidget {
  const DesignScale({
    super.key,
    required this.child,
    this.maxFactor = 1.33,
    this.minLogicalWidth = 900,
  });

  final Widget child;
  final double maxFactor;
  final double minLogicalWidth;

  /// Factor aplicado por el [DesignScale] más cercano (1 si no hay ninguno).
  static double factorOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Scope>()?.factor ?? 1;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        if (!box.hasBoundedWidth || !box.hasBoundedHeight) return child;
        final k = (box.maxWidth / minLogicalWidth).clamp(1.0, maxFactor);
        if (k <= 1.001) return child;
        final w = box.maxWidth / k, h = box.maxHeight / k;
        return ClipRect(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: w,
            maxWidth: w,
            minHeight: h,
            maxHeight: h,
            child: Transform.scale(
              scale: k,
              alignment: Alignment.topLeft,
              child: _Scope(factor: k, child: child),
            ),
          ),
        );
      },
    );
  }
}

class _Scope extends InheritedWidget {
  const _Scope({required this.factor, required super.child});

  final double factor;

  @override
  bool updateShouldNotify(_Scope old) => old.factor != factor;
}
