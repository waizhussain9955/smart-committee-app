import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/app_user.dart';
import '../core/services/auth_service.dart';

class UserProvider with ChangeNotifier {
  AppUser? _user;
  bool _isLoading = true;
  final AuthService _authService = AuthService();

  AppUser? get user => _user;
  bool get isLoading => _isLoading;

  bool get isAdmin => _user?.role == 'admin' || _user?.role == 'co-admin';

  UserProvider() {
    FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) {
        _initUser();
      } else {
        _user = null;
        _isLoading = false;
        notifyListeners();
      }
    });
  }

  Future<void> _initUser() async {
    _isLoading = true;
    notifyListeners();
    try {
      _user = await _authService.getCurrentUserData();
      if (_user == null && FirebaseAuth.instance.currentUser != null) {
        await _authService.signOut();
      }
    } catch (e) {
      debugPrint("UserProvider init error: $e");
      _user = null;
      await _authService.signOut();
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> refreshUser() async {
    _isLoading = true;
    notifyListeners();
    _user = await _authService.getCurrentUserData();
    _isLoading = false;
    notifyListeners();
  }

  void setUser(AppUser? user) {
    _user = user;
    _isLoading = false;
    notifyListeners();
  }
}
