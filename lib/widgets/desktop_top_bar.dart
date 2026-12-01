import '../core/utils/spa_clock.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../services/spa_data_service.dart';
import 'design_scale.dart';

/// Barra superior del escritorio (diseño Stitch): "Luna Spa" a la izquierda y
/// la fecha a la derecha. Solo muestra un aviso cuando hay un problema con la
/// conexión. Medidas del diseño: 64 px de alto, título 18 px.
class DesktopTopBar extends StatelessWidget {
  const DesktopTopBar({super.key});

  static const _text = Color(0xFF0F1D29);
  static const _textVariant = Color(0xFF534344);

  @override
  Widget build(BuildContext context) {
    // Dentro de una pantalla ampliada con DesignScale las medidas se dividen
    // por su factor, para que la barra quede siempre al tamaño del diseño.
    final k = DesignScale.factorOf(context);
    double z(double v) => v / k;

    final raw = DateFormat(
      "EEEE, d 'de' MMMM 'de' y",
      'es_ES',
    ).format(SpaClock.now());
    // "Martes, 24 de Octubre de 2024"
    final date = raw
        .split(' ')
        .map(
          (w) =>
              w == 'de' || w.isEmpty ? w : w[0].toUpperCase() + w.substring(1),
        )
        .join(' ');

    final spa = context.watch<SpaDataService>();
    // El aviso solo aparece cuando algo falla; si todo está bien no se
    // muestra nada.
    final problem = switch (spa) {
      _ when !spa.isConnected => 'SIN CONEXIÓN A LA BASE / SIN GUARDAR',
      _ when spa.loadError != null => 'SIN CONEXIÓN CON EL SERVIDOR',
      _ => null,
    };

    return Container(
      height: z(64),
      padding: EdgeInsets.symmetric(horizontal: z(32)),
      decoration: const BoxDecoration(
        color: Color(0xFFF7F9FF),
        boxShadow: [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 8,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        children: [
          // Lado izquierdo: nombre, aviso de conexión y botón de actualizar.
          // Ocupa todo el espacio libre, así la fecha queda pegada a la
          // derecha.
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    'Luna Spa',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.playfairDisplay(
                      fontSize: z(18),
                      fontWeight: FontWeight.w600,
                      color: _text,
                    ),
                  ),
                ),
                if (problem != null) ...[
                  SizedBox(width: z(14)),
                  Flexible(
                    flex: 6,
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: z(8),
                        vertical: z(4),
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFDAD6),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.cloud_off_rounded,
                            size: z(14),
                            color: const Color(0xFF93000A),
                          ),
                          SizedBox(width: z(4)),
                          Flexible(
                            child: Text(
                              problem,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: z(11),
                                fontWeight: FontWeight.w500,
                                letterSpacing: 0.3,
                                color: const Color(0xFF93000A),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (spa.isConnected) ...[
                  SizedBox(width: z(8)),
                  Tooltip(
                    message: spa.lastRefresh == null
                        ? 'Actualizar datos'
                        : 'Actualizar datos (última vez: '
                              '${DateFormat('HH:mm').format(spa.lastRefresh!)})',
                    child: InkResponse(
                      radius: z(18),
                      onTap: spa.isLoading
                          ? null
                          : () async {
                              final messenger = ScaffoldMessenger.of(context);
                              await spa.refresh();
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    spa.loadError == null
                                        ? 'Datos actualizados.'
                                        : 'No se pudo actualizar: ${spa.loadError}',
                                  ),
                                ),
                              );
                            },
                      child: SizedBox(
                        width: z(28),
                        height: z(28),
                        child: spa.isLoading
                            ? Padding(
                                padding: EdgeInsets.all(z(6)),
                                child: const CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(
                                Icons.sync_rounded,
                                size: z(20),
                                color: _textVariant,
                              ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(width: z(16)),
          // La app usa la hora del spa; si la computadora está en otra zona
          // se avisa para que la corrijan (las horas igual se ven bien).
          if (!SpaClock.deviceMatchesSpa) ...[
            Tooltip(
              message:
                  'La zona horaria de esta computadora no coincide con la del '
                  'spa (${SpaClock.zoneName}). La app muestra la hora del spa; '
                  'conviene corregir la zona en la configuración de Windows.',
              child: Icon(
                Icons.schedule,
                size: z(18),
                color: const Color(0xFFB7791F),
              ),
            ),
            SizedBox(width: z(4)),
            Text(
              'Hora del spa',
              style: GoogleFonts.plusJakartaSans(
                fontSize: z(11),
                fontWeight: FontWeight.w600,
                color: const Color(0xFFB7791F),
              ),
            ),
            SizedBox(width: z(12)),
          ],
          Icon(Icons.calendar_today, size: z(18), color: _textVariant),
          SizedBox(width: z(6)),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: z(300)),
            child: Text(
              date,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: z(13),
                color: _textVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
