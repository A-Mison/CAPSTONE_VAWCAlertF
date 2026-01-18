import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // <-- for FilteringTextInputFormatter
import 'package:vawc_alert_clean/emergency.dart';
import 'package:vawc_alert_clean/main.dart';
import 'package:vawc_alert_clean/sign_up.dart';
import 'package:vawc_alert_clean/setupaccount.dart'; // <-- needed for SetUp()
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:vawc_alert_clean/auth/service/google_auth.dart';
import 'package:vawc_alert_clean/auth/service/facebook_auth.dart';
import 'package:vawc_alert_clean/home.dart'; // for redirect
import 'package:google_sign_in/google_sign_in.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool isGoogleLoading = false;

  bool _isObscured = true;
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _pwdController = TextEditingController();

  final FocusNode _emailFocus = FocusNode();
  final FocusNode _pwdFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _pwdFocus.addListener(() => setState(() {}));
    _pwdController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _emailController.dispose();
    _pwdController.dispose();
    _emailFocus.dispose();
    _pwdFocus.dispose();
    super.dispose();
  }

  // ✅ Center popup helper (replaces SnackBar)
  Future<void> _showCenterPopup(String message) async {
    if (!mounted) return;

    FocusScope.of(context).unfocus();

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          contentPadding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
          content: Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 18, // ✅ bigger
              height: 1.35,
              fontWeight: FontWeight.w600,
            ),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFD622A0),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text(
                  'OK',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }


  // --- Email sanitization helpers ---
  String _sanitizeEmail(String raw) {
    var s = raw.trim();
    const junk = [
      '\u200B', // ZERO WIDTH SPACE
      '\u200C', // ZERO WIDTH NON-JOINER
      '\u200D', // ZERO WIDTH JOINER
      '\u2060', // WORD JOINER
      '\uFEFF', // ZERO WIDTH NO-BREAK SPACE
      '\u200E', // LRM
      '\u200F', // RLM
      '\u2066', // LRI
      '\u2067', // RLI
      '\u2068', // FSI
      '\u2069', // PDI
    ];
    for (final j in junk) {
      s = s.replaceAll(j, '');
    }
    // remove all whitespace anywhere
    s = s.replaceAll(RegExp(r'\s+'), '');
    return s;
  }

  // Helper: attempt google sign-in
  Future<void> _onGoogleTap() async {
    setState(() => isGoogleLoading = true);
    final success = await FirebaseServices().signInWithGoogle();
    setState(() => isGoogleLoading = false);

    if (success) {
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const HomePage()),
        );
      }
    } else {
      await _showCenterPopup('Google Sign-In failed');
    }
  }

  Future<void> _loginWithEmailPassword() async {
    try {
      final cleanedEmail = _sanitizeEmail(_emailController.text);
      final password = _pwdController.text.trim();

      UserCredential userCred =
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: cleanedEmail,
        password: password,
      );

      User user = userCred.user!;

      // Keep: Email verification check
      if (!user.emailVerified) {
        await FirebaseAuth.instance.signOut();
        throw 'Please verify your email first.';
      }

      // Check if setup data exists
      final uid = user.uid;
      final doc =
      await FirebaseFirestore.instance.collection('users').doc(uid).get();

      if (!mounted) return;

      // Redirect based on setup status
      if (doc.exists) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const HomePage()),
        );
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const SetUp()),
        );
      }
    } on FirebaseAuthException catch (e) {
      await _showCenterPopup(e.message ?? e.code);
    } catch (e) {
      await _showCenterPopup(e.toString());
    }
  }

  Future<void> _forgotPassword() async {
    final cleanedEmail = _sanitizeEmail(_emailController.text);

    if (cleanedEmail.isEmpty) {
      await _showCenterPopup('Please enter your email first');
      return;
    }

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: cleanedEmail);
      await _showCenterPopup('Password reset email sent. Check your inbox.');
    } on FirebaseAuthException catch (e) {
      String message = e.message ?? 'Failed to send reset email';
      if (e.code == 'user-not-found') {
        message = 'No account found for this email';
      } else if (e.code == 'invalid-email') {
        message = 'Invalid email address';
      }
      await _showCenterPopup(message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final w = mq.size.width;
    final h = mq.size.height;

    double wp(double percent) => w * percent;
    double hp(double percent) => h * percent;
    double rf(double factor) {
      final val = w * factor;
      return math.max(12.0, math.min(val, 28.0));
    }

    final fieldMaxWidth = math.min(wp(0.9), 720.0);

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        extendBodyBehindAppBar: true,
        backgroundColor: Colors.transparent,
        body: Container(
          width: w,
          height: h,
          decoration: const BoxDecoration(
            image: DecorationImage(
              image: AssetImage("assets/login_bg.png"),
              fit: BoxFit.cover,
            ),
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.symmetric(
                horizontal: wp(0.06),
                vertical: hp(0.03),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: h - mq.padding.top - mq.padding.bottom,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(height: hp(0)),
                    SizedBox(
                      width: 600,
                      height: 250,
                      child: Center(
                        child: Image.asset(
                          "assets/vawca_logo.png",
                          width: 500,
                          height: 500,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),

                    // Email
                    SizedBox(
                      width: fieldMaxWidth,
                      child: TextField(
                        controller: _emailController,
                        focusNode: _emailFocus,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        inputFormatters: [
                          // block any whitespace characters while typing
                          FilteringTextInputFormatter.deny(RegExp(r'\s')),
                        ],
                        decoration: InputDecoration(
                          hintText: "Email",
                          hintStyle: TextStyle(
                            fontSize: rf(0.05),
                            color: Colors.grey,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(wp(0.02)),
                          ),
                          filled: true,
                          fillColor: Colors.white70,
                          contentPadding: EdgeInsets.symmetric(
                            vertical: hp(0.018),
                            horizontal: wp(0.03),
                          ),
                          prefixIcon: Icon(
                            Icons.person,
                            size: rf(0.06),
                          ),
                        ),
                        style: TextStyle(fontSize: rf(0.05)),
                        onSubmitted: (_) => FocusScope.of(context).nextFocus(),
                      ),
                    ),

                    SizedBox(height: hp(0.025)),

                    // Password
                    SizedBox(
                      width: fieldMaxWidth,
                      child: TextField(
                        controller: _pwdController,
                        focusNode: _pwdFocus,
                        obscureText: _isObscured,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          hintText: "Password",
                          hintStyle:
                          TextStyle(fontSize: rf(0.05), color: Colors.grey),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(wp(0.02)),
                          ),
                          filled: true,
                          fillColor: Colors.white70,
                          contentPadding: EdgeInsets.symmetric(
                            vertical: hp(0.018),
                            horizontal: wp(0.03),
                          ),
                          prefixIcon: Icon(Icons.lock, size: rf(0.06)),
                          suffixIcon: (_pwdFocus.hasFocus &&
                              _pwdController.text.isNotEmpty)
                              ? IconButton(
                            onPressed: () =>
                                setState(() => _isObscured = !_isObscured),
                            icon: Icon(
                              _isObscured
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                              size: rf(0.06),
                            ),
                          )
                              : null,
                        ),
                        style: TextStyle(fontSize: rf(0.05)),
                      ),
                    ),

                    SizedBox(height: hp(0.015)),

                    Container(
                      width: fieldMaxWidth,
                      alignment: Alignment.center,
                      child: TextButton(
                        onPressed: _forgotPassword,
                        child: Text(
                          "Forgot Password?",
                          style: TextStyle(
                            fontSize: rf(0.04),
                            decoration: TextDecoration.underline,
                            decorationColor: Colors.white,
                            color: Colors.white,
                          ),
                        ),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.symmetric(horizontal: wp(0.02)),
                          minimumSize: const Size(0, 0),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    ),

                    SizedBox(height: hp(0.03)),

                    // Login
                    SizedBox(
                      width: MediaQuery.of(context).size.width * 0.7,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          minimumSize: Size(double.infinity, hp(0.07)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(wp(0.03)),
                          ),
                          elevation: 4,
                        ),
                        onPressed: _loginWithEmailPassword,
                        child: Text(
                          "LOGIN",
                          style: TextStyle(
                            fontSize: rf(0.05),
                            fontWeight: FontWeight.bold,
                            color: Colors.pinkAccent,
                          ),
                        ),
                      ),
                    ),

                    SizedBox(height: hp(0.035)),

                    // OR
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: wp(0.01)),
                      child: Row(
                        children: [
                          const Expanded(
                              child: Divider(color: Colors.white, thickness: 1)),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: wp(0.03)),
                            child: Text(
                              "OR",
                              style: TextStyle(
                                fontSize: rf(0.045),
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const Expanded(
                              child: Divider(color: Colors.white, thickness: 1)),
                        ],
                      ),
                    ),

                    SizedBox(height: hp(0.03)),

                    // Social buttons
                    SizedBox(
                      width: fieldMaxWidth,
                      child: Row(
                        children: [
                          // Facebook
                          Expanded(
                            child: InkWell(
                              onTap: () async {
                                try {
                                  await facebookSignIn();
                                  if (!mounted) return;
                                  Navigator.pushReplacement(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) => const HomePage()),
                                  );
                                } catch (e) {
                                  await _showCenterPopup('Facebook login failed!');
                                }
                              },
                              child: Container(
                                height: hp(0.07),
                                margin: EdgeInsets.only(right: wp(0.02)),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(wp(0.02)),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Image.asset(
                                      "assets/fb_icon.png",
                                      width: rf(0.06),
                                      height: rf(0.06),
                                      fit: BoxFit.contain,
                                    ),
                                    SizedBox(width: wp(0.03)),
                                    Text(
                                      "Facebook",
                                      style: TextStyle(
                                          fontSize: rf(0.045),
                                          color: Colors.black),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          // Google
                          Expanded(
                            child: InkWell(
                              onTap: _onGoogleTap,
                              child: Container(
                                height: hp(0.07),
                                margin: EdgeInsets.only(left: wp(0.02)),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(wp(0.02)),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (isGoogleLoading)
                                      const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    else ...[
                                      Image.asset(
                                        "assets/google_icon.png",
                                        width: rf(0.06),
                                        height: rf(0.06),
                                        fit: BoxFit.contain,
                                      ),
                                      SizedBox(width: wp(0.03)),
                                      Text(
                                        "Google",
                                        style: TextStyle(
                                          fontSize: rf(0.045),
                                          color: Colors.black,
                                        ),
                                      ),
                                    ]
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    SizedBox(height: hp(0.045)),

                    // Sign up
                    Wrap(
                      alignment: WrapAlignment.center,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          "Don't have an account yet?",
                          style: TextStyle(
                              fontSize: rf(0.04), color: Colors.white),
                        ),
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const SignUp()),
                          ),
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                                vertical: hp(0.012), horizontal: wp(0.02)),
                            child: Text(
                              "Sign Up",
                              style: TextStyle(
                                fontSize: rf(0.04),
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    SizedBox(height: hp(0.05)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
