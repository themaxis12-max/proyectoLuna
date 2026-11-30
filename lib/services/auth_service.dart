import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_model.dart';

class AuthService extends ChangeNotifier {
  AuthService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client {
    _subscription = _client.auth.onAuthStateChange.listen((event) {
      if (event.event == AuthChangeEvent.signedOut) {
        _currentUser = null;
        notifyListeners();
      }
    });
    _restoreSession();
  }

  final SupabaseClient _client;
  StreamSubscription<AuthState>? _subscription;
  UserModel? _currentUser;
  bool _loading = true;

  UserModel? get currentUser => _currentUser;
  bool get isLoading => _loading;
  bool get isAuthenticated => _currentUser != null;
  bool get isAdmin => _currentUser?.isAdmin ?? false;
  bool get isSpecialist => _currentUser?.isSpecialist ?? false;

  /// Id de la cuenta de Supabase con sesión abierta (null sin sesión).
  String? get sessionUserId => _currentUser?.id;

  bool _mustChangePassword = false;

  /// La cuenta tiene una contraseña puesta por la administración (al
  /// crearla o restablecerla): debe cambiarla antes de usar la app.
  bool get mustChangePassword => isAuthenticated && _mustChangePassword;

  Future<void> _restoreSession() async {
    try {
      final user = _client.auth.currentUser;
      if (user != null) await _loadProfile(user);
    } catch (_) {
      _currentUser = null;
      // Perfil inactivo o rol sin acceso: se borra también la sesión
      // guardada en la computadora.
      try {
        await _client.auth.signOut();
      } catch (_) {}
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> _loadProfile(User user) async {
    // Todas las columnas: así la app también funciona con una base que aún
    // no tiene debe_cambiar_contrasena.
    final profile = await _client
        .from('perfiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();
    if (profile == null || profile['activo'] != true) {
      throw const AuthException('Tu cuenta no tiene un perfil activo.');
    }
    final role = switch (profile['rol']) {
      'administrador' => UserRole.administradora,
      'trabajador' => UserRole.especialista,
      _ => null,
    };
    if (role == null) {
      throw const AuthException(
        'Este rol todavía no tiene acceso a la aplicación.',
      );
    }
    // La agenda de una especialista se enlaza por el nombre de su ficha de
    // trabajador, que puede escribirse distinto que el de su perfil.
    var name = profile['nombre'] as String;
    if (role == UserRole.especialista) {
      final worker = await _client
          .from('trabajadores')
          .select('nombre')
          .eq('perfil_id', user.id)
          .maybeSingle();
      if (worker?['nombre'] case final String workerName) name = workerName;
    }
    _mustChangePassword = profile['debe_cambiar_contrasena'] == true;
    _currentUser = UserModel(
      id: user.id,
      name: name,
      email: user.email ?? '',
      role: role,
    );
    notifyListeners();
  }

  Future<void> login({required String email, required String password}) async {
    final response = await _client.auth.signInWithPassword(
      email: email,
      password: password,
    );
    final user = response.user;
    if (user == null) throw const AuthException('No se pudo iniciar sesión.');
    try {
      await _loadProfile(user);
    } catch (_) {
      await _client.auth.signOut();
      rethrow;
    }
  }

  /// Cambia la contraseña de la cuenta con sesión. Primero comprueba la
  /// actual (volviendo a iniciar sesión con ella) para que nadie la cambie
  /// en una computadora que quedó abierta. Devuelve null si se cambió, o el
  /// motivo por el que no.
  Future<String?> changePassword({
    required String current,
    required String next,
  }) async {
    final email = _client.auth.currentUser?.email;
    if (email == null) return 'No hay una sesión abierta.';
    if (next.length < 8) {
      return 'La nueva contraseña debe tener al menos 8 caracteres.';
    }
    if (next == current) {
      return 'La nueva contraseña debe ser distinta de la actual.';
    }
    try {
      await _client.auth.signInWithPassword(email: email, password: current);
    } on AuthException {
      return 'La contraseña actual no es correcta.';
    } catch (_) {
      return 'No se pudo conectar con el servidor. Intenta de nuevo.';
    }
    try {
      await _client.auth.updateUser(UserAttributes(password: next));
    } on AuthException catch (e) {
      return describePasswordError(e.message);
    } catch (_) {
      return 'No se pudo conectar con el servidor. Intenta de nuevo.';
    }
    // La contraseña ya es propia: se quita la marca de cambio obligatorio.
    try {
      await _client.rpc('contrasena_cambiada');
    } catch (_) {
      // Si no se pudo avisar, la próxima vez volverá a pedir el cambio.
    }
    if (_mustChangePassword) {
      _mustChangePassword = false;
      notifyListeners();
    }
    return null;
  }

  /// Mensaje en español para un error al iniciar sesión. Los errores que
  /// lanza la propia app (sin código de estado) ya vienen en español; los de
  /// Supabase llegan en inglés y se traducen.
  static String describeLoginError(AuthException error) {
    if (error.statusCode == null) return error.message;
    final m = error.message.toLowerCase();
    if (m.contains('invalid login credentials') || m.contains('invalid')) {
      return 'El correo o la contraseña no coinciden. Revísalos e intenta de '
          'nuevo.';
    }
    if (m.contains('not confirmed')) {
      return 'Esta cuenta aún no está confirmada. Pide ayuda a la '
          'administración.';
    }
    if (m.contains('banned')) {
      return 'Esta cuenta está desactivada. Pide ayuda a la administración.';
    }
    if (m.contains('rate limit') || m.contains('too many')) {
      return 'Demasiados intentos. Espera unos minutos e intenta de nuevo.';
    }
    return 'No pudimos iniciar sesión. Intenta de nuevo en un momento.';
  }

  /// Traduce los mensajes de Supabase Auth sobre contraseñas.
  static String describePasswordError(String message) {
    final m = message.toLowerCase();
    if (m.contains('different from the old')) {
      return 'La nueva contraseña debe ser distinta de la actual.';
    }
    if (m.contains('weak') || m.contains('pwned') || m.contains('known')) {
      return 'Esa contraseña es muy débil o aparece en filtraciones '
          'conocidas. Elige otra.';
    }
    if (m.contains('at least') || m.contains('characters')) {
      return 'La contraseña es muy corta. Usa al menos 8 caracteres.';
    }
    return 'No se pudo cambiar la contraseña: $message';
  }

  /// Cierra la sesión. [notice] es un aviso para la pantalla de inicio de
  /// sesión (por ejemplo, que se cerró por inactividad).
  Future<void> logout({String? notice}) async {
    try {
      await _client.auth.signOut();
    } catch (_) {
      // Sin conexión igual se cierra la sesión local.
    }
    _currentUser = null;
    _logoutNotice = notice;
    notifyListeners();
  }

  String? _logoutNotice;

  /// Devuelve el aviso del último cierre de sesión una sola vez.
  String? takeLogoutNotice() {
    final notice = _logoutNotice;
    _logoutNotice = null;
    return notice;
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
