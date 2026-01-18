// responsive_sign_up.dart
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:vawc_alert_clean/login_page.dart';
import 'package:vawc_alert_clean/home.dart'; // ⬅ redirect after social sign-in
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// same auth helpers used on login page
import 'package:vawc_alert_clean/auth/service/google_auth.dart';
import 'package:vawc_alert_clean/auth/service/facebook_auth.dart';

class SignUp extends StatefulWidget {
  const SignUp({super.key});

  @override
  State<SignUp> createState() => _SignUpState();
}

class _SignUpState extends State<SignUp> {
  bool _isObscured = true;
  bool _isGoogleLoading = false;
  bool _isFacebookLoading = false;

  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _pwdController = TextEditingController();
  final TextEditingController _cpwdController = TextEditingController();

  final FocusNode _emailFocus = FocusNode();
  final FocusNode _pwdFocus = FocusNode();
  final FocusNode _cpwdFocus = FocusNode();
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _pwdFocus.addListener(() => setState(() {}));
    _pwdController.addListener(() => setState(() {}));
    _cpwdController.addListener(() => setState(() {}));
    _cpwdFocus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _emailController.dispose();
    _pwdController.dispose();
    _cpwdController.dispose();
    _emailFocus.dispose();
    _pwdFocus.dispose();
    _cpwdFocus.dispose();
    super.dispose();
  }

  // ===========================
  // Center popups (replace SnackBars)
  // ===========================

  Future<void> _showCenterPopup(
      String message, {
        String buttonText = 'OK',
      }) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 320),
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.18),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 18,
                    fontWeight: FontWeight.w400, // ✅ NOT BOLD
                    height: 1.35,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD4229F),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(
                      buttonText,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showAutoCenterPopup(
      String message, {
        Duration showFor = const Duration(milliseconds: 1500), // ✅ 1–2 seconds
      }) async {
    if (!mounted) return;

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'auto-popup',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (ctx, a1, a2) {
        Future.delayed(showFor, () {
          if (Navigator.of(ctx).canPop()) Navigator.of(ctx).pop();
        });

        return SafeArea(
          child: Center(
            child: Material(
              color: Colors.transparent,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 320),
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.18),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 18,
                    fontWeight: FontWeight.w400, // ✅ NOT BOLD
                    height: 1.35,
                    color: Colors.black87,
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (ctx, anim, secondaryAnim, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOut,
          reverseCurve: Curves.easeIn,
        );
        return FadeTransition(opacity: curved, child: child); // ✅ fade out
      },
    );
  }

  // ---------------- Email helpers (accepts local part and auto-appends @gmail.com) ----------------
  String _normalizeEmail(String raw) {
    final e = raw.trim();
    if (e.isEmpty) return e;
    if (!e.contains('@')) return '$e@gmail.com';
    return e;
  }

  bool _looksReasonable(String e) {
    if (e.contains(' ')) return false;
    return e.length >= 3;
  }

  // --------------------------------- Create Account (email/password) ---------------------------------
  Future<void> _createAccount() async {
    final inputEmail = _emailController.text;
    final email = _normalizeEmail(inputEmail);
    final password = _pwdController.text.trim();
    final confirm = _cpwdController.text.trim();

    if (password != confirm) {
      await _showAutoCenterPopup("Passwords do not match");
      return;
    }
    if (!_looksReasonable(email)) {
      await _showAutoCenterPopup("Please enter a valid email");
      return;
    }

    try {
      final userCred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final uid = userCred.user!.uid;

      await userCred.user!.sendEmailVerification();

      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'email': email,
        'authProvider': 'email',
        'hasProfile': false,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted) return;

      // ✅ Keep as manual popup so user can read it
      await _showCenterPopup(
        "Please verify via the email we sent. If it’s not in your inbox, check Spam.",
      );

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
      );
    } on FirebaseAuthException catch (e) {
      String msg = e.message ?? "Registration failed";
      if (e.code == 'invalid-email') {
        msg = "That email looks invalid. Try entering a full email (e.g., name@gmail.com).";
      } else if (e.code == 'email-already-in-use') {
        msg = "That email is already registered. Try logging in instead.";
      } else if (e.code == 'weak-password') {
        msg = "Password is too weak. Use at least 6 characters.";
      }
      if (!mounted) return;
      await _showAutoCenterPopup(msg);
    } catch (e) {
      if (!mounted) return;
      await _showAutoCenterPopup(e.toString());
    }
  }

  // --------------------------------- Social sign-up / sign-in ---------------------------------
  Future<void> _onGoogleTap() async {
    setState(() => _isGoogleLoading = true);
    final ok = await FirebaseServices().signInWithGoogle();
    setState(() => _isGoogleLoading = false);

    if (!mounted) return;
    if (ok) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const HomePage()));
    } else {
      await _showAutoCenterPopup('Google Sign-In failed');
    }
  }

  Future<void> _onFacebookTap() async {
    setState(() => _isFacebookLoading = true);
    try {
      await facebookSignIn();
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const HomePage()));
    } catch (_) {
      if (!mounted) return;
      await _showAutoCenterPopup('Facebook login failed!');
    } finally {
      if (mounted) setState(() => _isFacebookLoading = false);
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
        extendBodyBehindAppBar: true,
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: true,
        body: Container(
          width: w,
          height: h,
          decoration: const BoxDecoration(
            image: DecorationImage(
              image: AssetImage("assets/signup_bg.png"),
              fit: BoxFit.cover,
            ),
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.symmetric(
                horizontal: wp(0.06),
                vertical: hp(0.03),
              ).copyWith(bottom: mq.viewInsets.bottom + hp(0.02)),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: h - mq.padding.top - mq.padding.bottom,
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(height: hp(0)),
                      SizedBox(
                        width: 300,
                        height: 230,
                        child: Center(
                          child: Image.asset(
                            'assets/vawca_logo.png',
                            width: 500,
                            height: 500,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),

                      // Email
                      SizedBox(
                        width: fieldMaxWidth,
                        child: TextFormField(
                          controller: _emailController,
                          focusNode: _emailFocus,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          validator: (value) {
                            final raw = value?.trim() ?? '';
                            if (raw.isEmpty) return 'Email is required';
                            if (!_looksReasonable(_normalizeEmail(raw))) return 'Invalid email';
                            return null;
                          },
                          decoration: InputDecoration(
                            hintText: "Email",
                            helperText: "Tip: If you enter only a name, we'll use @gmail.com",
                            hintStyle: TextStyle(fontSize: rf(0.05), color: Colors.grey),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(wp(0.02)),
                            ),
                            filled: true,
                            fillColor: Colors.white70,
                            contentPadding: EdgeInsets.symmetric(
                              vertical: hp(0.018),
                              horizontal: wp(0.03),
                            ),
                            prefixIcon: Icon(Icons.person, size: rf(0.06)),
                          ),
                          style: TextStyle(fontSize: rf(0.05)),
                          onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
                        ),
                      ),

                      SizedBox(height: hp(0.025)),

                      // Password
                      SizedBox(
                        width: fieldMaxWidth,
                        child: TextFormField(
                          controller: _pwdController,
                          focusNode: _pwdFocus,
                          obscureText: _isObscured,
                          textInputAction: TextInputAction.next,
                          validator: (value) {
                            if (value == null || value.isEmpty) return 'Password is required';
                            if (value.length < 6) return 'Password must be at least 6 characters';
                            return null;
                          },
                          decoration: InputDecoration(
                            hintText: "Password",
                            hintStyle: TextStyle(fontSize: rf(0.05), color: Colors.grey),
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
                            suffixIcon: (_pwdFocus.hasFocus && _pwdController.text.isNotEmpty)
                                ? IconButton(
                              onPressed: () => setState(() => _isObscured = !_isObscured),
                              icon: Icon(
                                _isObscured ? Icons.visibility_off : Icons.visibility,
                                size: rf(0.06),
                              ),
                            )
                                : null,
                          ),
                          style: TextStyle(fontSize: rf(0.05)),
                        ),
                      ),

                      SizedBox(height: hp(0.02)),

                      // Confirm Password
                      SizedBox(
                        width: fieldMaxWidth,
                        child: TextFormField(
                          controller: _cpwdController,
                          focusNode: _cpwdFocus,
                          obscureText: _isObscured,
                          textInputAction: TextInputAction.done,
                          validator: (value) {
                            if (value == null || value.isEmpty) return 'Confirm password is required';
                            if (value != _pwdController.text) return 'Passwords do not match';
                            return null;
                          },
                          decoration: InputDecoration(
                            hintText: "Confirm Password",
                            hintStyle: TextStyle(fontSize: rf(0.05), color: Colors.grey),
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
                            suffixIcon: (_cpwdFocus.hasFocus && _cpwdController.text.isNotEmpty)
                                ? IconButton(
                              onPressed: () => setState(() => _isObscured = !_isObscured),
                              icon: Icon(
                                _isObscured ? Icons.visibility_off : Icons.visibility,
                                size: rf(0.06),
                              ),
                            )
                                : null,
                          ),
                          style: TextStyle(fontSize: rf(0.05)),
                        ),
                      ),

                      SizedBox(height: hp(0.0)),
                      Container(
                        width: fieldMaxWidth * 0.36,
                        decoration: const BoxDecoration(
                          border: Border(bottom: BorderSide(color: Colors.white, width: 1)),
                        ),
                      ),

                      // Sign Up button
                      Padding(
                        padding: EdgeInsets.only(top: hp(0.025), bottom: hp(0.02)),
                        child: SizedBox(
                          width: MediaQuery.of(context).size.width * 0.7,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFD4229F),
                              minimumSize: Size(double.infinity, hp(0.07)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(wp(0.03)),
                              ),
                            ),
                            onPressed: () {
                              if (_formKey.currentState!.validate()) {
                                _createAccount();
                              }
                            },
                            child: Text(
                              "Sign Up",
                              style: TextStyle(
                                fontSize: rf(0.052),
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),

                      // OR
                      SizedBox(height: hp(0.02)),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: wp(0.01)),
                        child: Row(
                          children: [
                            const Expanded(
                              child: Divider(color: Colors.lightBlueAccent, thickness: 1),
                            ),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: wp(0.03)),
                              child: Text(
                                "OR",
                                style: TextStyle(
                                  fontSize: rf(0.045),
                                  fontWeight: FontWeight.bold,
                                  color: Colors.lightBlueAccent,
                                ),
                              ),
                            ),
                            const Expanded(
                              child: Divider(color: Colors.lightBlueAccent, thickness: 1),
                            ),
                          ],
                        ),
                      ),

                      SizedBox(height: hp(0.03)),

                      // Social row
                      SizedBox(
                        width: fieldMaxWidth,
                        child: Row(
                          children: [
                            // Facebook
                            Expanded(
                              child: InkWell(
                                onTap: _isFacebookLoading ? null : _onFacebookTap,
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
                                      if (_isFacebookLoading)
                                        const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        )
                                      else ...[
                                        Image.asset(
                                          "assets/fb_icon.png",
                                          width: rf(0.06),
                                          height: rf(0.06),
                                          fit: BoxFit.contain,
                                        ),
                                        SizedBox(width: wp(0.03)),
                                        Text(
                                          "Facebook",
                                          style: TextStyle(fontSize: rf(0.045), color: Colors.black),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            // Google
                            Expanded(
                              child: InkWell(
                                onTap: _isGoogleLoading ? null : _onGoogleTap,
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
                                      if (_isGoogleLoading)
                                        const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(strokeWidth: 2),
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
                                          style: TextStyle(fontSize: rf(0.045), color: Colors.black),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      SizedBox(height: hp(0.03)),

                      // Already have an account
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        runSpacing: 4,
                        children: [
                          Text(
                            "Already have an account?",
                            style: TextStyle(fontSize: rf(0.04), color: Colors.white),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const LoginPage()),
                            ),
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: hp(0.012),
                                horizontal: wp(0.02),
                              ),
                              child: Text(
                                "Log In",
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
      ),
    );
  }
}
