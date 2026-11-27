import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../services/auth_service.dart';
import '../services/spa_data_service.dart';

/// Cierra la sesión si nadie usa la app durante [timeout] (ni ratón ni
/// teclado). En la computadora de recepción evita que quien llegue después
/// entre con la cuenta de la administradora. Antes de cerrar espera a que se
/// guarden los cambios pendientes.
class InactivityLogout extends StatefulWidget {
  const InactivityLogout({
    super.key,
    required this.child,
    this.timeout = defaultTimeout,
  });

  static const defaultTimeout = Duration(minutes: 30);

  final Widget child;
  final Duration timeout;

  @override
  State<InactivityLogout> createState() => _InactivityLogoutState();
}

class _InactivityLogoutState extends State<InactivityLogout> {
  late DateTime _lastActivity;
  Timer? _check;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _lastActivity = DateTime.now();
    HardwareKeyboard.instance.addHandler(_onKey);
    // Revisar cada minuto basta: no hace falta un temporizador por evento.
    _check = Timer.periodic(const Duration(minutes: 1), (_) => _maybeExpire());
  }

  @override
  void dispose() {
    _check?.cancel();
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    _touch();
    return false; // la tecla sigue su camino normal
  }

  void _touch() => _lastActivity = DateTime.now();

  Future<void> _maybeExpire() async {
    if (_closing || DateTime.now().difference(_lastActivity) < widget.timeout) {
      return;
    }
    _closing = true;
    final spa = context.read<SpaDataService>();
    final auth = context.read<AuthService>();
    await spa.pendingWrites;
    final minutes = widget.timeout.inMinutes;
    await auth.logout(
      notice:
          'Por seguridad se cerró la sesión tras $minutes minutos sin uso. '
          'Vuelve a iniciar sesión para continuar.',
    );
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => _touch(),
    onPointerHover: (_) => _touch(),
    onPointerSignal: (_) => _touch(),
    child: widget.child,
  );
}
