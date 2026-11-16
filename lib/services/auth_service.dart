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
    _currentUser = UserModel(
      id: user.id,
      name: profile['nombre'] as String,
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
    _currentUser = admin ? UserModel.adminElena : UserModel.specialistMartin;
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await _client.auth.signOut();
    } catch (_) {
      // Sin conexión (o en modo demostración) igual se cierra la sesión local.
    }
    _currentUser = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
