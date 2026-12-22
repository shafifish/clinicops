
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  AuthService({
    this.firebaseAuth,
    this.firestore,
  });

  final FirebaseAuth? firebaseAuth;
  final FirebaseFirestore? firestore;

  FirebaseAuth get _auth => firebaseAuth ?? FirebaseAuth.instance;

  FirebaseFirestore get _db =>
      firestore ?? FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;

  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final user = credential.user;

    if (user == null) {
      await _auth.signOut();
      throw StateError('Authentication returned no user.');
    }

    try {
      final profile = await _db
          .collection('users')
          .doc(user.uid)
          .get();

      if (!profile.exists) {
        throw FirebaseAuthException(
          code: 'account-profile-missing',
          message: 'Your account profile could not be found.',
        );
      }

      final accountStatus = profile.data()?['accountStatus'];

      if (accountStatus != 'active') {
        throw FirebaseAuthException(
          code: 'user-disabled',
          message: 'This account is not active.',
        );
      }

      return credential;
    } catch (_) {
      await _auth.signOut();
      rethrow;
    }
  }

  Future<void> signOut() {
    return _auth.signOut();
  }
}
