import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';

Future<UserCredential> facebookSignIn() async {
  // 1) Facebook login
  final LoginResult result = await FacebookAuth.instance.login(
    permissions: ['email', 'public_profile'],
  );

  // 2) Handle outcomes
  if (result.status != LoginStatus.success || result.accessToken == null) {
    throw Exception('Facebook login failed: ${result.status} ${result.message ?? ''}');
  }

  // 3) Build Firebase credential (NOTE: .token, not .tokenString)
  final OAuthCredential credential =
  FacebookAuthProvider.credential(result.accessToken!.token);

  // 4) Sign in to Firebase and return the credential result
  return FirebaseAuth.instance.signInWithCredential(credential);
}
