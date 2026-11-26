import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../entities/user.dart';

class AuthState {
  final User? currentUser;
  final String? errorMessage;

  AuthState({
    this.currentUser,
    this.errorMessage,
  });

  bool get isAuthenticated => currentUser != null;

  AuthState copyWith({
    User? currentUser,
    bool clearCurrentUser = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      currentUser: clearCurrentUser ? null : (currentUser ?? this.currentUser),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Maneja la sesión con Firebase Authentication (correo y contraseña).
/// Firebase guarda la sesión, así que el usuario sigue logueado
/// aunque se cierre o recargue la app.
class AuthNotifier extends Notifier<AuthState> {
  fb.FirebaseAuth get _auth => fb.FirebaseAuth.instance;

  @override
  AuthState build() {
    final subscription = _auth.userChanges().listen((fbUser) {
      state = state.copyWith(
        currentUser: fbUser != null ? User.fromFirebase(fbUser) : null,
        clearCurrentUser: fbUser == null,
      );
    });
    ref.onDispose(subscription.cancel);

    final fbUser = _auth.currentUser;
    return AuthState(
      currentUser: fbUser != null ? User.fromFirebase(fbUser) : null,
    );
  }

  Future<bool> login(String email, String password) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      _setUser(credential.user);
      return true;
    } on fb.FirebaseAuthException catch (e) {
      state = state.copyWith(errorMessage: _messageFor(e));
      return false;
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final fbUser = credential.user;
      await fbUser?.updateDisplayName(name.trim());
      await fbUser?.reload();
      _setUser(_auth.currentUser);
      return true;
    } on fb.FirebaseAuthException catch (e) {
      state = state.copyWith(errorMessage: _messageFor(e));
      return false;
    }
  }

  Future<void> logout() async {
    await _auth.signOut();
    state = state.copyWith(clearCurrentUser: true, clearError: true);
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }

  Future<bool> updateProfile({String? name, String? profilePictureUrl}) async {
    final fbUser = _auth.currentUser;
    if (fbUser == null) return false;
    try {
      if (name != null) await fbUser.updateDisplayName(name);
      // Si viene null se borra la foto del perfil.
      await fbUser.updatePhotoURL(profilePictureUrl);
      await fbUser.reload();
      _setUser(_auth.currentUser);
      return true;
    } on fb.FirebaseAuthException catch (e) {
      state = state.copyWith(errorMessage: _messageFor(e));
      return false;
    }
  }

  /// Firebase exige que el usuario se haya autenticado hace poco para
  /// cambiar la contraseña, por eso se pide la actual y se re-autentica.
  Future<bool> updatePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final fbUser = _auth.currentUser;
    if (fbUser == null || fbUser.email == null) return false;
    try {
      final credential = fb.EmailAuthProvider.credential(
        email: fbUser.email!,
        password: currentPassword,
      );
      await fbUser.reauthenticateWithCredential(credential);
      await fbUser.updatePassword(newPassword);
      state = state.copyWith(clearError: true);
      return true;
    } on fb.FirebaseAuthException catch (e) {
      state = state.copyWith(errorMessage: _messageFor(e));
      return false;
    }
  }

  void _setUser(fb.User? fbUser) {
    state = AuthState(
      currentUser: fbUser != null ? User.fromFirebase(fbUser) : null,
    );
  }

  String _messageFor(fb.FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-credential':
      case 'invalid-login-credentials':
      case 'user-not-found':
      case 'wrong-password':
        return 'Correo o contraseña incorrectos';
      case 'invalid-email':
        return 'El correo electrónico no es válido';
      case 'email-already-in-use':
        return 'El correo electrónico ya se encuentra registrado';
      case 'weak-password':
        return 'La contraseña es demasiado débil (mínimo 6 caracteres)';
      case 'user-disabled':
        return 'Esta cuenta fue deshabilitada';
      case 'too-many-requests':
        return 'Demasiados intentos. Intenta de nuevo más tarde';
      case 'network-request-failed':
        return 'Sin conexión. Revisa tu internet';
      case 'requires-recent-login':
        return 'Por seguridad, vuelve a iniciar sesión e inténtalo de nuevo';
      case 'operation-not-allowed':
        return 'El inicio de sesión con correo no está habilitado en Firebase';
      default:
        return e.message ?? 'Ocurrió un error inesperado';
    }
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(() {
  return AuthNotifier();
});
