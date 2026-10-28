import 'package:flutter/foundation.dart';
import '../models/user_model.dart';

class AuthService extends ChangeNotifier {
  UserModel? _currentUser = UserModel.adminElena; // Iniciar por defecto como Elena para visualización inmediata

  UserModel? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  bool get isAdmin => _currentUser?.isAdmin ?? false;
  bool get isSpecialist => _currentUser?.isSpecialist ?? false;

  void loginAsAdmin() {
    _currentUser = UserModel.adminElena;
    notifyListeners();
  }

  void loginAsSpecialist() {
    _currentUser = UserModel.specialistMartin;
    notifyListeners();
  }

  bool login({
    required String email,
    required String password,
    required UserRole role,
  }) {
    if (role == UserRole.administradora) {
      _currentUser = UserModel.adminElena;
    } else {
      _currentUser = UserModel.specialistMartin;
    }
    notifyListeners();
    return true;
  }

  void logout() {
    _currentUser = null;
    notifyListeners();
  }
}
