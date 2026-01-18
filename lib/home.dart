// responsive_home_page.dart
import 'dart:math' as math;
import 'dart:async'; // for unawaited

import 'package:flutter/material.dart';
import 'package:vawc_alert_clean/Assessment.dart';
import 'package:vawc_alert_clean/Awareness.dart';
import 'package:vawc_alert_clean/emergency.dart';
import 'package:vawc_alert_clean/login_page.dart';
import 'package:vawc_alert_clean/see_account_page.dart';
import 'package:vawc_alert_clean/setupaccount.dart';

// Firebase
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  Future<void> _ensureSignedIn() async {
    if (_auth.currentUser != null) return;
    await _auth.signInAnonymously(); // guest now gets a uid
  }

  // ✅ LOGOUT: signOut + clear stack + go to a wrapper that shows popup ON LOGIN
  Future<void> _logoutToLogin() async {
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}

    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => const _LoginWithAutoPopup(message: 'Logged out'),
      ),
          (route) => false,
    );
  }

  // =======================
  // Center popups (replacing SnackBars)
  // =======================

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
                    height: 1.35,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7A3FA0),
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

  // =======================
  // Notification dialog (unchanged)
  // =======================

  String _two(int n) => n.toString().padLeft(2, '0');

  String _formatDateTime(DateTime dt) {
    final y = dt.year;
    final m = _two(dt.month);
    final d = _two(dt.day);

    int hour = dt.hour;
    final ampm = hour >= 12 ? 'PM' : 'AM';
    hour = hour % 12;
    if (hour == 0) hour = 12;

    final hh = _two(hour);
    final mm = _two(dt.minute);

    return '$y-$m-$d  $hh:$mm $ampm';
  }

  String _formatTimestamp(dynamic createdAt) {
    try {
      if (createdAt == null) return '—';
      if (createdAt is Timestamp) return _formatDateTime(createdAt.toDate());
      if (createdAt is DateTime) return _formatDateTime(createdAt);
    } catch (_) {}
    return '—';
  }

  void _showNotificationDialog({
    required String title,
    required String body,
    required dynamic createdAt,
  }) {
    final tsText = _formatTimestamp(createdAt);

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(3),
        ),
        backgroundColor: Colors.white,
        titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
        contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        title: Text(
          title,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              body,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                height: 1.35,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              tsText,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                color: Colors.black.withOpacity(0.55),
              ),
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.end,
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF7A3FA0),
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close', style: TextStyle(fontFamily: 'Inter')),
          ),
        ],
      ),
    );
  }

  Future<void> _ensureUserDocWithEmailMerge() async {
    final user = _auth.currentUser;
    if (user == null) return;
    final docRef = _db.collection('users').doc(user.uid);

    try {
      final cacheSnap =
      await docRef.get(const GetOptions(source: Source.cache));
      if (cacheSnap.exists) {
        unawaited(docRef.set({
          'providers': user.providerData.map((p) => p.providerId).toList(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true)));
        return;
      }
    } catch (_) {}

    try {
      final serverSnap =
      await docRef.get().timeout(const Duration(milliseconds: 1200));
      if (serverSnap.exists) {
        unawaited(docRef.set({
          'providers': user.providerData.map((p) => p.providerId).toList(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true)));
        return;
      }
    } catch (_) {}

    final email = user.email;
    if (email != null && email.isNotEmpty) {
      try {
        final q = await _db
            .collection('users')
            .where('email', isEqualTo: email)
            .limit(1)
            .get()
            .timeout(const Duration(milliseconds: 1200));
        if (q.docs.isNotEmpty) {
          final oldData = q.docs.first.data();
          await docRef.set({
            ...oldData,
            'email': email,
            'providers': user.providerData.map((p) => p.providerId).toList(),
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
          return;
        }
      } catch (_) {}
    }

    unawaited(docRef.set({
      'firstName': null,
      'lastName': null,
      'address': null,
      'govIdUrl': null,
      'hasProfile': false,
      'email': email,
      'providers': user.providerData.map((p) => p.providerId).toList(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true)));
  }

  Future<bool> userHasProfile() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return false;
    final snap = await _db.collection('users').doc(uid).get();
    return (snap.data()?['hasProfile'] == true);
  }

  Future<void> _requireProfileOrNavigate(Widget pageIfAllowed) async {
    if (await userHasProfile()) {
      if (!mounted) return;
      Navigator.push(context, MaterialPageRoute(builder: (_) => pageIfAllowed));
    } else {
      _openSendAlertForm();
    }
  }

  void _openSendAlertForm() {
    showGeneralDialog(
      context: context,
      barrierLabel: 'Send Alert',
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.20),
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (context, anim1, anim2) {
        return SafeArea(
          child: Stack(
            children: [
              Center(
                child: _SendAlertForm(
                  onClose: () => Navigator.of(context).pop(),
                  onSend: (message, location) async {
                    Navigator.of(context).pop();
                    await _showCenterPopup('Alert sent');
                  },
                ),
              ),
            ],
          ),
        );
      },
      transitionBuilder: (context, anim, secondaryAnim, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween(begin: 0.95, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> _notificationsStream(String uid) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .orderBy('createdAt', descending: true)
        .limit(10)
        .snapshots(includeMetadataChanges: true);
  }

  Future<void> _markNotificationRead({
    required String uid,
    required String notifId,
  }) async {
    await _db
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .doc(notifId)
        .set({
      'read': true,
      'readAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Widget _buildNotificationBell({
    required Size mediaSize,
    required String? uid,
    required bool hasProfile,
    required double guestFontSize,
  }) {
    if (uid == null) {
      return _BellMenuButton(
        rightPadding: mediaSize.width * 0.02,
        showDot: false,
        onOpenMenu: null,
      );
    }

    final String userId = uid;

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _notificationsStream(userId),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? [];
        final bool showDot =
        docs.any((d) => (d.data()['read'] == true) ? false : true);

        return _BellMenuButton(
          rightPadding: mediaSize.width * 0.02,
          showDot: showDot,
          onOpenMenu: (anchorContext, anchor, overlaySize) async {
            const double menuWidth = 340;
            const double menuHeight = 240;
            const double margin = 8;

            final double left =
            anchor.dx.clamp(margin, overlaySize.width - menuWidth - margin);
            final double top =
            anchor.dy.clamp(margin, overlaySize.height - menuHeight - margin);

            await showGeneralDialog(
              context: context,
              barrierDismissible: true,
              barrierLabel: 'notifications',
              barrierColor: Colors.transparent,
              transitionDuration: const Duration(milliseconds: 120),
              pageBuilder: (ctx, a1, a2) {
                return Material(
                  color: Colors.transparent,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => Navigator.of(ctx).pop(),
                          child: const SizedBox(),
                        ),
                      ),
                      Positioned(
                        left: left,
                        top: top,
                        width: menuWidth,
                        height: menuHeight,
                        child: GestureDetector(
                          onTap: () {},
                          child: Material(
                            color: Colors.white,
                            elevation: 10,
                            borderRadius: BorderRadius.circular(3),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              children: [
                                Expanded(
                                  child: docs.isEmpty
                                      ? const Center(
                                      child: Text('No notifications'))
                                      : ListView.separated(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 6),
                                    itemCount: docs.length,
                                    separatorBuilder: (_, __) =>
                                    const Divider(height: 1),
                                    itemBuilder: (context, i) {
                                      final d = docs[i];
                                      final data = d.data();

                                      final title = (data['title'] ??
                                          data['type'] ??
                                          'Notification')
                                          .toString();
                                      final body = (data['body'] ??
                                          data['message'] ??
                                          '')
                                          .toString();
                                      final createdAt = data['createdAt'];

                                      return ListTile(
                                        leading: const Icon(
                                          Icons.notifications,
                                          color: Colors.black54,
                                        ),
                                        isThreeLine: true,
                                        title: Text(
                                          title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontWeight:
                                              FontWeight.w600),
                                        ),
                                        subtitle: Text(
                                          body.isEmpty
                                              ? '(No details)'
                                              : body,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        onTap: () async {
                                          Navigator.of(ctx).pop();

                                          try {
                                            await _markNotificationRead(
                                              uid: userId,
                                              notifId: d.id,
                                            );
                                          } catch (_) {}

                                          _showNotificationDialog(
                                            title: title,
                                            body: body.isEmpty
                                                ? '(No details)'
                                                : body,
                                            createdAt: createdAt,
                                          );
                                        },
                                      );
                                    },
                                  ),
                                ),
                                const Divider(height: 1),
                                InkWell(
                                  onTap: () {
                                    Navigator.of(ctx).pop();
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            NotificationsPage(uid: userId),
                                      ),
                                    );
                                  },
                                  child: const Padding(
                                    padding: EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 12),
                                    child: Row(
                                      children: [
                                        Icon(Icons.list_alt, size: 18),
                                        SizedBox(width: 8),
                                        Text('View all notifications'),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _ensureSignedIn();
      await _ensureUserDocWithEmailMerge();
    });
  }

  @override
  Widget build(BuildContext context) {
    final mediaSize = MediaQuery.of(context).size;
    final responsiveFont = mediaSize.width * 0.045;

    final double avatarBase = mediaSize.width * 0.12;
    final double avatarSize =
    avatarBase < 36 ? 36 : (avatarBase > 72 ? 72 : avatarBase);

    final double guestFontBase = mediaSize.width * 0.045;
    final double guestFontSize =
    guestFontBase < 12 ? 12 : (guestFontBase > 20 ? 20 : guestFontBase);

    final double buttonInnerImageSize = math.min(100.0, mediaSize.width * 0.22);
    final double buttonLabelFont =
    ((mediaSize.width * 0.04).clamp(12.0, 18.0)) as double;
    final double centerLogoSize = math.min(315.0, mediaSize.width * 0.68);

    return Container(
      decoration: const BoxDecoration(
        image: DecorationImage(
          image: AssetImage("assets/login_bg.png"),
          fit: BoxFit.cover,
        ),
      ),
      child: Stack(
        children: [
          Column(
            children: [
              // top buttons
              Container(
                padding: const EdgeInsets.all(8.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 107),
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            minimumSize: Size(mediaSize.width * 0.47, 60),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(5),
                              side: const BorderSide(
                                  color: Colors.black, width: 1),
                            ),
                            backgroundColor: const Color(0xD6E8E8EF),
                            foregroundColor: Colors.black,
                          ),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (context) => const EmergencyPage()),
                            );
                          },
                          child: const Text(
                            "EMERGENCY",
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 1),
                    Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 107),
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            minimumSize: Size(mediaSize.width * 0.47, 60),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(5),
                              side: const BorderSide(
                                  color: Colors.black, width: 3),
                            ),
                            backgroundColor: const Color(0xD6E8E8EF),
                            foregroundColor: Colors.black,
                          ),
                          onPressed: () {},
                          child: const Text(
                            "HOME",
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 15),

              // tiles
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      fixedSize: Size(mediaSize.width * 0.40, 145),
                      padding: EdgeInsets.zero,
                      alignment: Alignment.topCenter,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5),
                        side: const BorderSide(color: Colors.black, width: 6),
                      ),
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const AssessmentPage()),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.asset(
                            'assets/image 4.png',
                            width: buttonInnerImageSize,
                            height: buttonInnerImageSize,
                            fit: BoxFit.contain,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            "Assessment",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: buttonLabelFont,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.bold,
                              height: 1.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 18),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      fixedSize: Size(mediaSize.width * 0.40, 145),
                      padding: EdgeInsets.zero,
                      alignment: Alignment.topCenter,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5),
                        side: const BorderSide(color: Colors.black, width: 6),
                      ),
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const AwarenessPage()),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.asset(
                            'assets/image 3.png',
                            width: buttonInnerImageSize,
                            height: buttonInnerImageSize,
                            fit: BoxFit.contain,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            "Awareness",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: buttonLabelFont,
                              fontFamily: 'Inter',
                              fontWeight: FontWeight.bold,
                              height: 1.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              Image.asset(
                'assets/vawca_logo.png',
                width: centerLogoSize,
                height: centerLogoSize,
                fit: BoxFit.contain,
              ),

              // emergency hotlines (same as your earlier full code)
              Container(
                width: mediaSize.width * 0.95,
                height: mediaSize.height * 0.24,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 6,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    Text(
                      'EMERGENCY HOTLINES',
                      style: TextStyle(
                        fontSize: responsiveFont,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Inter',
                        color: Colors.black,
                        decoration: TextDecoration.none,
                      ),
                    ),
                    const SizedBox(height: 25),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Text(
                          'VAW DESK MABOLO',
                          style: TextStyle(
                            fontSize: responsiveFont * 0.95,
                            fontFamily: 'Inter',
                            color: Colors.black,
                            decoration: TextDecoration.none,
                          ),
                        ),
                        const SizedBox(width: 20),
                        Text(
                          'PNP MOBILE#',
                          style: TextStyle(
                            fontSize: responsiveFont * 0.95,
                            fontFamily: 'Inter',
                            color: Colors.black,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Row(
                          children: [
                            Image.asset('assets/phone.png',
                                width: 22, height: 22, fit: BoxFit.contain),
                            const SizedBox(width: 15),
                            Text(
                              '23-1453\n \n09555800023',
                              style: TextStyle(
                                fontSize: responsiveFont,
                                fontFamily: 'Inter normal',
                                color: Colors.black,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 20),
                        Row(
                          children: [
                            Image.asset('assets/phone.png',
                                width: 22, height: 22, fit: BoxFit.contain),
                            const SizedBox(width: 15),
                            Text(
                              '911 - Cebu\n \n811 - Mabolo',
                              style: TextStyle(
                                fontSize: responsiveFont,
                                fontFamily: 'Inter normal',
                                color: Colors.black,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          // ===== Nav bar =====
          SafeArea(
            child: Material(
              color: Colors.transparent,
              child: Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(horizontal: mediaSize.width * 0.04),
                color: const Color(0xFF991F59),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: mediaSize.width * 0.40,
                        maxHeight: mediaSize.height * 0.09,
                      ),
                      child: Image.asset('assets/vawca_logo.png',
                          fit: BoxFit.cover),
                    ),
                    Builder(
                      builder: (context) {
                        final uid = FirebaseAuth.instance.currentUser?.uid;

                        Widget avatarLabel(String label) {
                          return Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ClipOval(
                                child: SizedBox(
                                  width: avatarSize,
                                  height: avatarSize,
                                  child: Image.asset('assets/image_user.png',
                                      fit: BoxFit.cover),
                                ),
                              ),
                              SizedBox(width: mediaSize.width * 0.02),
                              Text(
                                label,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: guestFontSize,
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w600,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                              SizedBox(width: mediaSize.width * 0.01),
                              const Icon(Icons.arrow_drop_down,
                                  color: Colors.white),
                              SizedBox(width: mediaSize.width * 0.02),
                            ],
                          );
                        }

                        if (uid == null) {
                          return FutureBuilder<void>(
                            future: _ensureSignedIn(),
                            builder: (context, snap) {
                              final guestUid =
                                  FirebaseAuth.instance.currentUser?.uid;

                              return Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _buildNotificationBell(
                                    mediaSize: mediaSize,
                                    uid: guestUid,
                                    hasProfile: false,
                                    guestFontSize: guestFontSize,
                                  ),
                                  PopupMenuButton<String>(
                                    position: PopupMenuPosition.under,
                                    offset: const Offset(0, 2),
                                    onSelected: (value) async {
                                      if (value == 'setup') {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                              builder: (_) => const SetUp()),
                                        );
                                      } else if (value == 'logout') {
                                        await _logoutToLogin();
                                      }
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem<String>(
                                        value: 'setup',
                                        child: Text('Set Up an Account'),
                                      ),
                                      PopupMenuItem<String>(
                                        value: 'logout',
                                        child: Text('Logout'),
                                      ),
                                    ],
                                    child: avatarLabel('Guest'),
                                  ),
                                ],
                              );
                            },
                          );
                        }

                        return StreamBuilder<
                            DocumentSnapshot<Map<String, dynamic>>>(
                          stream: FirebaseFirestore.instance
                              .collection('users')
                              .doc(uid)
                              .snapshots(includeMetadataChanges: true),
                          builder: (context, snapshot) {
                            String displayName = 'Guest';
                            bool hasProfile = false;

                            if (snapshot.hasData && snapshot.data!.exists) {
                              final data = snapshot.data!.data();
                              hasProfile = (data?['hasProfile'] == true);

                              if (hasProfile) {
                                final rawFirst = (data?['firstName'] ??
                                    data?['firstname'] ??
                                    data?['first_name'] ??
                                    data?['givenName'])
                                as String?;
                                final fn = rawFirst?.trim();
                                if (fn != null && fn.isNotEmpty) {
                                  displayName = fn;
                                }
                              }
                            }

                            final bell = _buildNotificationBell(
                              mediaSize: mediaSize,
                              uid: uid,
                              hasProfile: hasProfile,
                              guestFontSize: guestFontSize,
                            );

                            if (hasProfile) {
                              return Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  bell,
                                  PopupMenuButton<String>(
                                    position: PopupMenuPosition.under,
                                    offset: const Offset(0, 2),
                                    onSelected: (value) async {
                                      if (value == 'see') {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                              builder: (_) =>
                                              const SeeAccountPage()),
                                        );
                                      } else if (value == 'logout') {
                                        await _logoutToLogin();
                                      }
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem<String>(
                                          value: 'see',
                                          child: Text('See account')),
                                      PopupMenuItem<String>(
                                          value: 'logout', child: Text('Logout')),
                                    ],
                                    child: avatarLabel(displayName),
                                  ),
                                ],
                              );
                            }

                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                bell,
                                PopupMenuButton<String>(
                                  position: PopupMenuPosition.under,
                                  offset: const Offset(0, 2),
                                  onSelected: (value) async {
                                    if (value == 'setup') {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                            builder: (_) => const SetUp()),
                                      );
                                    } else if (value == 'logout') {
                                      await _logoutToLogin();
                                    }
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem<String>(
                                        value: 'setup',
                                        child: Text('Set Up an Account')),
                                    PopupMenuItem<String>(
                                        value: 'logout', child: Text('Logout')),
                                  ],
                                  child: avatarLabel(displayName),
                                ),
                              ],
                            );
                          },
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BellMenuButton extends StatelessWidget {
  final bool showDot;
  final double rightPadding;
  final Future<void> Function(BuildContext, Offset, Size)? onOpenMenu;

  const _BellMenuButton({
    required this.showDot,
    required this.rightPadding,
    required this.onOpenMenu,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (ctx) {
        return InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () async {
            if (onOpenMenu == null) return;

            final overlayBox =
            Overlay.of(ctx).context.findRenderObject() as RenderBox;
            final bellBox = ctx.findRenderObject() as RenderBox;

            const gap = 8.0;

            final anchor = bellBox.localToGlobal(
              Offset(bellBox.size.width + gap, bellBox.size.height + gap),
              ancestor: overlayBox,
            );

            await onOpenMenu!(ctx, anchor, overlayBox.size);
          },
          child: Padding(
            padding: EdgeInsets.only(right: rightPadding),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.notifications_none,
                    color: Colors.white, size: 28),
                if (showDot)
                  Positioned(
                    right: -1,
                    top: -1,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: Colors.redAccent,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class NotificationsPage extends StatelessWidget {
  final String uid;

  const NotificationsPage({super.key, required this.uid});

  String _two(int n) => n.toString().padLeft(2, '0');

  String _formatDateTime(DateTime dt) {
    final y = dt.year;
    final m = _two(dt.month);
    final d = _two(dt.day);

    int hour = dt.hour;
    final ampm = hour >= 12 ? 'PM' : 'AM';
    hour = hour % 12;
    if (hour == 0) hour = 12;

    final hh = _two(hour);
    final mm = _two(dt.minute);

    return '$y-$m-$d  $hh:$mm $ampm';
  }

  String _formatTimestamp(dynamic createdAt) {
    try {
      if (createdAt == null) return '—';
      if (createdAt is Timestamp) return _formatDateTime(createdAt.toDate());
      if (createdAt is DateTime) return _formatDateTime(createdAt);
    } catch (_) {}
    return '—';
  }

  void _showDetails(
      BuildContext context, String title, String body, dynamic createdAt) {
    final tsText = _formatTimestamp(createdAt);

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
        backgroundColor: Colors.white,
        titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
        contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        title: Text(
          title,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              body,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                height: 1.35,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              tsText,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                color: Colors.black.withOpacity(0.55),
              ),
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.end,
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF7A3FA0),
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close', style: TextStyle(fontFamily: 'Inter')),
          ),
        ],
      ),
    );
  }

  Future<void> _markRead(String notifId) async {
    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .doc(notifId)
        .set({
      'read': true,
      'readAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  @override
  Widget build(BuildContext context) {
    final db = FirebaseFirestore.instance;

    final stream = db
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots();

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: stream,
        builder: (context, snap) {
          final docs = snap.data?.docs ?? [];

          if (docs.isEmpty) {
            return const Center(child: Text('No notifications'));
          }

          return ListView.separated(
            itemCount: docs.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final data = docs[i].data();
              final title =
              (data['title'] ?? data['type'] ?? 'Notification').toString();
              final body = (data['body'] ?? data['message'] ?? '').toString();
              final createdAt = data['createdAt'];

              return ListTile(
                leading: const Icon(Icons.notifications),
                title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle:
                Text(body, maxLines: 2, overflow: TextOverflow.ellipsis),
                onTap: () async {
                  try {
                    await _markRead(docs[i].id);
                  } catch (_) {}
                  _showDetails(
                    context,
                    title,
                    body.isEmpty ? '(No details)' : body,
                    createdAt,
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

/// Wrapper screen (HomePage-only fix):
/// shows LoginPage + auto popup (1–2s) with fade-out.
class _LoginWithAutoPopup extends StatefulWidget {
  final String message;
  final Duration showFor;

  const _LoginWithAutoPopup({
    required this.message,
    this.showFor = const Duration(milliseconds: 1500),
  });

  @override
  State<_LoginWithAutoPopup> createState() => _LoginWithAutoPopupState();
}

class _LoginWithAutoPopupState extends State<_LoginWithAutoPopup> {
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_shown) return;
      _shown = true;
      _showAutoCenterPopup(context, widget.message, showFor: widget.showFor);
    });
  }

  @override
  Widget build(BuildContext context) {
    return const LoginPage();
  }

  void _showAutoCenterPopup(
      BuildContext context,
      String message, {
        required Duration showFor,
      }) {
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
                    fontWeight: FontWeight.w600,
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
        return FadeTransition(opacity: curved, child: child);
      },
    );
  }
}

/// Small, white, centered pop-up form used by "Send Alert".
class _SendAlertForm extends StatefulWidget {
  final VoidCallback onClose;
  final void Function(String message, String? location) onSend;

  const _SendAlertForm({
    required this.onClose,
    required this.onSend,
  });

  @override
  State<_SendAlertForm> createState() => _SendAlertFormState();
}

class _SendAlertFormState extends State<_SendAlertForm> {
  final _formKey = GlobalKey<FormState>();
  final _messageCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();

  @override
  void dispose() {
    _messageCtrl.dispose();
    _locationCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 290, minHeight: 240),
      child: Material(
        color: Colors.transparent,
        child: Card(
          color: Colors.white,
          elevation: 16,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Form(
              key: _formKey,
              child: IntrinsicWidth(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 30),
                    const Text(
                      'Setup your account first to access "Send Alert" and "Actions".',
                      style: TextStyle(fontSize: 18),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 40),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextButton(
                          style: TextButton.styleFrom(
                            backgroundColor: const Color(0xFFD4229F),
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (context) => const SetUp()),
                            );
                          },
                          child: const Text('Setup Account'),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 110,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              foregroundColor: const Color(0xFFD4229F),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(40),
                                side: const BorderSide(color: Colors.black, width: 1),
                              ),
                            ),
                            onPressed: widget.onClose,
                            child: const Text('Cancel'),
                          ),
                        ),
                      ],
                    ),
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
