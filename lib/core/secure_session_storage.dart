import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Guarda la sesión de Supabase cifrada (en Windows, con DPAPI: solo el
/// mismo usuario de Windows puede leerla). Por omisión Supabase la guarda en
/// un archivo de texto plano, que cualquier programa de la computadora
/// podría copiar para entrar como esa cuenta desde otro equipo.
class SecureSessionStorage extends LocalStorage {
  SecureSessionStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  static const _key = supabasePersistSessionKey;

  @override
  Future<void> initialize() async {
    // Borra la sesión que haya quedado en texto plano de versiones
    // anteriores de la app (habrá que volver a iniciar sesión una vez).
    final plain = SharedPreferencesLocalStorage(persistSessionKey: _key);
    await plain.initialize();
    if (await plain.hasAccessToken()) await plain.removePersistedSession();
  }

  @override
  Future<bool> hasAccessToken() => _storage.containsKey(key: _key);

  @override
  Future<String?> accessToken() => _storage.read(key: _key);

  @override
  Future<void> removePersistedSession() => _storage.delete(key: _key);

  @override
  Future<void> persistSession(String persistSessionString) =>
      _storage.write(key: _key, value: persistSessionString);
}
