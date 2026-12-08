import 'package:flutter/foundation.dart';

import 'dart:async';

import '../../data/repositories/auth_repository.dart';
import '../models/app_user.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider(this._repository) {
    _authSubscription = _repository.authChanges().listen((nextUser) {
      user = nextUser;
      notifyListeners();
    });
  }
  final AuthRepository _repository;
  StreamSubscription<AppUser?>? _authSubscription;
  AppUser? user;
  bool loading = false;
  bool sessionRestored = false;
  String? error;
  String? pendingAction;
  bool get isAuthenticated => user != null;

  Future<void> restoreSession() async {
    try {
      user = await _repository.currentUser();
    } catch (e) {
      user = null;
      error = e.toString().replaceFirst('Bad state: ', '');
    } finally {
      sessionRestored = true;
    }
    notifyListeners();
  }

  void rememberAction(String action) => pendingAction = action;
  void clearError() {
    error = null;
    notifyListeners();
  }

  String? takePendingAction() {
    final action = pendingAction;
    pendingAction = null;
    return action;
  }

  Future<bool> signIn(String email, String password) => _run(() async {
        user = await _repository.signIn(email, password);
      });
  Future<bool> signUp(String email, String password, String name) =>
      _run(() async {
        user = await _repository.signUp(email, password, name);
      });
  Future<bool> signInWithGoogle() => _run(() async {
        await _repository.signInWithGoogle();
      });

  Future<void> signOut() async {
    await _repository.signOut();
    user = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<bool> _run(Future<void> Function() action) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      await action();
      return true;
    } catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }
}
