import 'package:firebase_auth/firebase_auth.dart' as fb;

/// Usuario de la app. Los datos viven en Firebase Authentication:
/// el nombre se guarda como `displayName` y la foto como `photoURL`.
/// La contraseña nunca se guarda en la app; la gestiona Firebase.
class User {
  final String id;
  final String name;
  final String email;
  final String? profilePictureUrl;

  User({
    required this.id,
    required this.name,
    required this.email,
    this.profilePictureUrl,
  });

  factory User.fromFirebase(fb.User user) {
    final email = user.email ?? '';
    final displayName = user.displayName?.trim() ?? '';
    return User(
      id: user.uid,
      name: displayName.isNotEmpty ? displayName : email.split('@').first,
      email: email,
      profilePictureUrl: user.photoURL,
    );
  }

  User copyWith({
    String? id,
    String? name,
    String? email,
    String? profilePictureUrl,
  }) {
    return User(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      profilePictureUrl: profilePictureUrl ?? this.profilePictureUrl,
    );
  }
}
