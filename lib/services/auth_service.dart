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

  bool _demo = false;

  /// Sesión abierta con el acceso de demostración (sin Supabase).
  bool get isDemoSession => _demo && _currentUser != null;

  /// Id de la cuenta de Supabase con sesión real (null en demostración).
  String? get sessionUserId => _demo ? null : _currentUser?.id;

  Future<void> _restoreSession() async {
    try {
      final user = _client.auth.currentUser;
      if (user != null) await _loadProfile(user);
    } catch (_) {
      _currentUser = null;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> _loadProfile(User user) async {
    final profile = await _client
        .from('perfiles')
        .select('id,nombre,rol,activo')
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
    _demo = false;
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

  /// Acceso de demostración sin conexión (chips "Acceso rápido" del login).
  /// Solo existe en compilaciones de depuración y no abre sesión en Supabase:
  /// sirve para revisar las pantallas mientras la base de datos no está conectada.
  bool get demoAccessAvailable => kDebugMode;

  void loginDemo({required bool admin}) {
    if (!demoAccessAvailable) return;
    _demo = true;
    _currentUser = admin ? UserModel.adminElena : UserModel.specialistMartin;
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await _client.auth.signOut();
    } catch (_) {
      // Sin conexión (o en modo demostración) igual se cierra la sesión local.
    }
    _demo = false;
    _currentUser = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
