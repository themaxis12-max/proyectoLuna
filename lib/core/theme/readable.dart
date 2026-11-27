/// Tamaño mínimo de letra legible (decisión del equipo): 12 px para texto y
/// 11 px para etiquetas (las mayúsculas con espaciado entre letras). El
/// diseño original tenía textos de 7 a 9 px en calendario, panel y menú.
const minTextSize = 12.0;
const minLabelSize = 11.0;

/// [size] con el mínimo aplicado. [label] para etiquetas.
double readableSize(double size, {bool label = false}) {
  final min = label ? minLabelSize : minTextSize;
  return size < min ? min : size;
}
