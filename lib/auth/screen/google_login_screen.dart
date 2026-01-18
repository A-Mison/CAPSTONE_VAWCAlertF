import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

// GoogleSignIn instance (correct constructor)
final GoogleSignIn _googleSignIn = GoogleSignIn(
  scopes: [
    'email',
  ],
);

class GoogleLoginScreen extends StatefulWidget {
  const GoogleLoginScreen({super.key});

  @override
  State<GoogleLoginScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<GoogleLoginScreen> {
  GoogleSignInAccount? _currentUser;

  @override
  void initState() {
    super.initState();

    // Listen for account changes
    _googleSignIn.onCurrentUserChanged.listen((account) {
      if (mounted) {
        setState(() {
          _currentUser = account;
        });
      }
    });

    // Check if already signed in previously
    _googleSignIn.signInSilently();
  }

  Future<void> _handleSignIn() async {
      try {
        await _googleSignIn.signIn();
    } catch (error) {
      debugPrint("Google Sign-In Error: $error");
    }
  }

  Future<void> _handleSignOut() async {
    await _googleSignIn.disconnect();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.teal,
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 100),

          // Google Sign-In Button
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: ElevatedButton(
              onPressed: _handleSignIn,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
              ),
              child: const Text(
                "SIGN IN WITH GOOGLE",
                style: TextStyle(color: Colors.black, fontSize: 18),
              ),
            ),
          ),

          const SizedBox(height: 50),

          // Display logged-in info
          if (_currentUser != null) ...[
            Text(
              "Signed in as:",
              style: TextStyle(color: Colors.white, fontSize: 20),
            ),
            const SizedBox(height: 8),
            Text(
              _currentUser!.email,
              style: const TextStyle(color: Colors.white, fontSize: 18),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _handleSignOut,
              child: const Text("SIGN OUT"),
            ),
          ],
        ],
      ),
    );
  }
}
