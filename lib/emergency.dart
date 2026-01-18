// responsive_emergency_page.dart
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:vawc_alert_clean/home.dart';
import 'package:vawc_alert_clean/login_page.dart';
import 'package:vawc_alert_clean/see_account_page.dart';
import 'package:vawc_alert_clean/setupaccount.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:async';

// Firebase
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_functions/cloud_functions.dart';

// Real alert composer deps
import 'package:image_picker/image_picker.dart';
import 'package:video_thumbnail/video_thumbnail.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

Future<void> openDialer(String number) async {
  final Uri url = Uri.parse('tel:$number');
  await launchUrl(url);
}

class EmergencyPage extends StatefulWidget {
  const EmergencyPage({super.key});
  @override
  State<EmergencyPage> createState() => _EmergencyPageState();
}

class _EmergencyPageState extends State<EmergencyPage> {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  Future<void> _ensureSignedIn() async {
    if (_auth.currentUser != null) return;
    await _auth.signInAnonymously();
  }

  // =======================
  // Center popups (replacing SnackBars)
  // =======================

  Future<void> _showAutoCenterPopupOn(
      BuildContext ctx,
      String message, {
        Duration showFor = const Duration(milliseconds: 1500),
      }) async {
    showGeneralDialog(
      context: ctx,
      barrierDismissible: true,
      barrierLabel: 'auto-popup',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (dCtx, a1, a2) {
        Future.delayed(showFor, () {
          if (Navigator.of(dCtx).canPop()) Navigator.of(dCtx).pop();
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
      transitionBuilder: (dCtx, anim, secondaryAnim, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOut,
          reverseCurve: Curves.easeIn,
        );
        return FadeTransition(opacity: curved, child: child);
      },
    );
  }

  Future<void> _showAutoCenterPopup(
      String message, {
        Duration showFor = const Duration(milliseconds: 1500),
      }) async {
    if (!mounted) return;
    return _showAutoCenterPopupOn(context, message, showFor: showFor);
  }

  // ✅ LOGOUT FIX (shows message on login screen, no named parameter needed)
  Future<void> _logoutToLogin() async {
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}

    if (!mounted) return;

    final nav = Navigator.of(context, rootNavigator: true);

    nav.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
          (route) => false,
    );

    // show popup AFTER navigation (on top of LoginPage)
    Future.delayed(const Duration(milliseconds: 10), () {
      _showAutoCenterPopupOn(nav.context, 'Logged out');
    });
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

  // Bell dropdown: ~3 visible, scrollable if more; tap outside closes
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
                            borderRadius: BorderRadius.circular(10),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              children: [
                                Expanded(
                                  child: docs.isEmpty
                                      ? const Center(child: Text('No notifications'))
                                      : ListView.separated(
                                    padding: const EdgeInsets.symmetric(vertical: 6),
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
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        subtitle: Text(
                                          body.isEmpty ? '(No details)' : body,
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
                                            body: body.isEmpty ? '(No details)' : body,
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
                                        builder: (_) => NotificationsPage(uid: userId),
                                      ),
                                    );
                                  },
                                  child: const Padding(
                                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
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

  Future<void> _ensureUserDocWithEmailMerge() async {
    final user = _auth.currentUser;
    if (user == null) return;

    final docRef = _db.collection('users').doc(user.uid);
    final snap = await docRef.get();

    if (snap.exists) {
      await docRef.set({
        'providers': user.providerData.map((p) => p.providerId).toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return;
    }

    final email = user.email;
    if (email != null && email.isNotEmpty) {
      final q =
      await _db.collection('users').where('email', isEqualTo: email).limit(1).get();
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
    }

    await docRef.set({
      'firstName': null,
      'lastName': null,
      'address': null,
      'govIdUrl': null,
      'hasProfile': false,
      'email': email,
      'providers': user.providerData.map((p) => p.providerId).toList(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<bool> _userHasAccount() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return false;
    try {
      final snap = await _db.collection('users').doc(uid).get();
      if (!snap.exists) return false;
      return (snap.data()?['hasProfile'] == true);
    } catch (_) {
      return false;
    }
  }

  Future<void> _verifyAndOpenSendAlert() async {
    final hasAccount = await _userHasAccount();
    if (!mounted) return;
    if (hasAccount) {
      _openRealAlertForm();
    } else {
      _openSendAlertForm();
    }
  }

  void _openSendAlertForm() {
    showGeneralDialog(
      context: context,
      barrierLabel: 'Set up account',
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.20),
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (context, anim1, anim2) {
        return SafeArea(
          child: Center(
            child: _SendAlertForm(
              onClose: () => Navigator.of(context).pop(),
              onSend: (_, __) {},
            ),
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
            scale: Tween<double>(begin: 0.95, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  void _openRealAlertForm() {
    showGeneralDialog(
      context: context,
      barrierLabel: 'Send Alert',
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.20),
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (context, anim1, anim2) {
        return SafeArea(
          child: Center(
            child: _RealSendAlertForm(
              onClose: () => Navigator.of(context).pop(),
              onSend: (message, location) async {
                Navigator.of(context).pop();
                await _showAutoCenterPopup('Alert sent'); // ✅ was SnackBar
              },
            ),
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
            scale: Tween<double>(begin: 0.95, end: 1.0).animate(curved),
            child: child,
          ),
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
    final media = MediaQuery.of(context);
    final Size screen = media.size;
    final mediaSize = media.size;

    double clamp(double v, double min, double max) => v < min ? min : (v > max ? max : v);

    final double topBarHeight = 80;
    final double safeH = screen.height - media.padding.top - media.padding.bottom - topBarHeight;

    final double headlineSize = clamp(screen.width * 0.048, 16, 22);
    final double smallText = clamp(screen.width * 0.040, 12, 16);
    final double avatarSize = clamp(screen.width * 0.12, 36, 72);
    final double guestFontSize = clamp(screen.width * 0.045, 12, 20);

    final double tilesPaddingH = screen.width * 0.04;
    final bool singleColumn = screen.width < 360;
    final double tileSpacing = 8;
    final double tileWidth = singleColumn
        ? screen.width - (tilesPaddingH * 2)
        : (screen.width - (tilesPaddingH * 2) - tileSpacing) / 2;
    final double tileHeight = clamp(safeH * 0.22, 120, 200);
    final double tileTitleFontLeft = clamp(tileHeight / 170 * 19, 14, 22);
    final double tileTitleFontRight = clamp(tileHeight / 170 * 18, 13, 20);
    final double tileImage = clamp(screen.width * 0.22, 68, 100);

    final double centerLogoW = clamp(tileWidth * 1.12, 250, 520);
    final double centerLogoH = clamp(tileHeight * 1.12, 190, 420);

    final EdgeInsets pagePad = EdgeInsets.fromLTRB(
      tilesPaddingH,
      topBarHeight + 16,
      tilesPaddingH,
      16 + media.viewInsets.bottom,
    );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.only(top: 27),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      minimumSize: Size(mediaSize.width * 0.45, 58),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5),
                        side: const BorderSide(color: Colors.black, width: 3),
                      ),
                      backgroundColor: const Color(0xD6E8E8EF),
                      foregroundColor: Colors.black,
                    ),
                    onPressed: () {},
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
                  padding: const EdgeInsets.only(top: 27),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      minimumSize: Size(mediaSize.width * 0.46, 59),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5),
                        side: const BorderSide(color: Colors.black, width: 1),
                      ),
                      backgroundColor: const Color(0xD6E8E8EF),
                      foregroundColor: Colors.black,
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const HomePage()),
                      );
                    },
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
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              "PRESS IN CASE OF EMERGENCY!",
              style: TextStyle(
                fontFamily: 'Inter',
                fontWeight: FontWeight.bold,
                fontSize: headlineSize,
                decoration: TextDecoration.none,
                color: Colors.black,
              ),
            ),
            const SizedBox(width: 6),
            SizedBox(
              width: clamp(screen.width * 0.09, 24, 36),
              height: clamp(screen.width * 0.09, 24, 36),
              child: Image.asset("assets/warningsign.png", fit: BoxFit.contain),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: tileSpacing,
          runSpacing: tileSpacing,
          children: [
            _tileButton(
              width: tileWidth,
              height: tileHeight,
              borderWidth: 5,
              title: "Send Alert",
              titleFont: tileTitleFontLeft,
              imagePath: 'assets/send_alert.png',
              imageSide: tileImage,
              onTap: _verifyAndOpenSendAlert,
            ),
            _tileButton(
              width: tileWidth,
              height: tileHeight,
              borderWidth: 5,
              title: "Emergency Call",
              titleFont: tileTitleFontRight,
              imagePath: 'assets/sos.png',
              imageSide: tileImage,
              onTap: () => openDialer('09555800023'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.center,
          child: SizedBox(
            width: tileWidth,
            height: tileHeight,
            child: Center(
              child: Image.asset(
                'assets/vawca_logo.png',
                width: centerLogoW,
                height: centerLogoH,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          constraints: BoxConstraints(minHeight: tileHeight + 30),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(clamp(screen.width * 0.04, 12, 18)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 6,
                offset: const Offset(0, 3),
              )
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'EMERGENCY HOTLINES',
                style: TextStyle(
                  fontSize: clamp(screen.width * 0.045, 16, 20),
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Inter',
                  color: Colors.black,
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'VAW DESK MABOLO',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: smallText,
                        fontFamily: 'Inter',
                        color: Colors.black,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'PNP MOBILE#',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: smallText,
                        fontFamily: 'Inter',
                        color: Colors.black,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Image.asset('assets/phone.png', width: 20, height: 20, fit: BoxFit.contain),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '23-1453\n\n09555800023',
                            style: TextStyle(fontSize: smallText, fontFamily: 'Inter', color: Colors.black),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Image.asset('assets/phone.png', width: 20, height: 20, fit: BoxFit.contain),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '911 - Cebu\n\n811 - Mabolo',
                            style: TextStyle(fontSize: smallText, fontFamily: 'Inter', color: Colors.black),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
    );

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: Image.asset("assets/login_bg.png", fit: BoxFit.cover)),
          Positioned.fill(
            child: Stack(
              children: [
                Positioned.fill(
                  child: SingleChildScrollView(
                    padding: pagePad,
                    child: content,
                  ),
                ),
                SafeArea(
                  child: Material(
                    color: const Color(0xFF991F59),
                    child: Container(
                      height: topBarHeight,
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(horizontal: screen.width * 0.04),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: mediaSize.width * 0.42,
                              maxHeight: mediaSize.height * 1,
                            ),
                            child: Image.asset('assets/vawca_logo.png', fit: BoxFit.contain),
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
                                        child: Image.asset(
                                          'assets/image_user.png',
                                          fit: BoxFit.cover,
                                          errorBuilder: (context, error, stackTrace) {
                                            return Container(
                                              color: Colors.grey.shade200,
                                              child: Icon(Icons.person, size: avatarSize * 0.6, color: Colors.grey.shade700),
                                            );
                                          },
                                        ),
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
                                    const Icon(Icons.arrow_drop_down, color: Colors.white),
                                    SizedBox(width: mediaSize.width * 0.02),
                                  ],
                                );
                              }

                              if (uid == null) {
                                return FutureBuilder<void>(
                                  future: _ensureSignedIn(),
                                  builder: (context, snap) {
                                    final guestUid = FirebaseAuth.instance.currentUser?.uid;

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
                                          offset: const Offset(0, 42),
                                          onSelected: (value) async {
                                            if (value == 'setup') {
                                              Navigator.push(context, MaterialPageRoute(builder: (_) => const SetUp()));
                                            } else if (value == 'logout') {
                                              await _logoutToLogin(); // ✅ fixed
                                            }
                                          },
                                          itemBuilder: (_) => const [
                                            PopupMenuItem<String>(value: 'setup', child: Text('Set Up an Account')),
                                            PopupMenuItem<String>(value: 'logout', child: Text('Logout')),
                                          ],
                                          child: avatarLabel('Guest'),
                                        ),
                                      ],
                                    );
                                  },
                                );
                              }

                              return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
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
                                          data?['givenName']) as String?;
                                      final fn = rawFirst?.trim();
                                      if (fn != null && fn.isNotEmpty) {
                                        displayName = fn;
                                      } else {
                                        final fbUser = FirebaseAuth.instance.currentUser;
                                        final authName = fbUser?.displayName?.trim();
                                        if (authName != null && authName.isNotEmpty) {
                                          displayName = authName.split(' ').first;
                                        } else {
                                          final email = fbUser?.email ?? '';
                                          if (email.contains('@')) displayName = email.split('@').first;
                                        }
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
                                          offset: const Offset(0, 42),
                                          onSelected: (value) async {
                                            if (value == 'see') {
                                              Navigator.push(context, MaterialPageRoute(builder: (_) => const SeeAccountPage()));
                                            } else if (value == 'logout') {
                                              await _logoutToLogin(); // ✅ fixed
                                            }
                                          },
                                          itemBuilder: (_) => const [
                                            PopupMenuItem<String>(value: 'see', child: Text('See account')),
                                            PopupMenuItem<String>(value: 'logout', child: Text('Logout')),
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
                                        offset: const Offset(0, 42),
                                        onSelected: (value) async {
                                          if (value == 'setup') {
                                            Navigator.push(context, MaterialPageRoute(builder: (_) => const SetUp()));
                                          } else if (value == 'logout') {
                                            await _logoutToLogin(); // ✅ fixed
                                          }
                                        },
                                        itemBuilder: (_) => const [
                                          PopupMenuItem<String>(value: 'setup', child: Text('Set Up an Account')),
                                          PopupMenuItem<String>(value: 'logout', child: Text('Logout')),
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
          ),
        ],
      ),
    );
  }

  Widget _tileButton({
    required double width,
    required double height,
    required double borderWidth,
    required String title,
    required double titleFont,
    required String imagePath,
    required double imageSide,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: width,
      height: height,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          padding: EdgeInsets.zero,
          alignment: Alignment.topCenter,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: Colors.black, width: borderWidth),
          ),
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onPressed: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: titleFont,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Center(
                  child: Image.asset(
                    imagePath,
                    width: imageSide,
                    height: imageSide,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Opens the dropdown to the RIGHT and BELOW the bell (so the bell won't be covered).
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

            final overlayBox = Overlay.of(ctx).context.findRenderObject() as RenderBox;
            final bellBox = ctx.findRenderObject() as RenderBox;

            const gap = 6.0;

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
                const Icon(Icons.notifications_none, color: Colors.white, size: 28),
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

  void _showDetails(BuildContext context, String title, String body, dynamic createdAt) {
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
          style: const TextStyle(fontFamily: 'Inter', fontSize: 18, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              body,
              style: const TextStyle(fontFamily: 'Inter', fontSize: 14, height: 1.35, color: Colors.black87),
            ),
            const SizedBox(height: 10),
            Text(
              tsText,
              style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: Colors.black.withOpacity(0.55)),
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.end,
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: const Color(0xFF7A3FA0)),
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
        .set({'read': true, 'readAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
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
          if (docs.isEmpty) return const Center(child: Text('No notifications'));

          return ListView.separated(
            itemCount: docs.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final data = docs[i].data();
              final title = (data['title'] ?? data['type'] ?? 'Notification').toString();
              final body = (data['body'] ?? data['message'] ?? '').toString();
              final createdAt = data['createdAt'];

              return ListTile(
                leading: const Icon(Icons.notifications),
                title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(body, maxLines: 2, overflow: TextOverflow.ellipsis),
                onTap: () async {
                  try {
                    await _markRead(docs[i].id);
                  } catch (_) {}
                  _showDetails(context, title, body.isEmpty ? '(No details)' : body, createdAt);
                },
              );
            },
          );
        },
      ),
    );
  }
}

/// =============== Setup-needed popup ===============
class _SendAlertForm extends StatefulWidget {
  final VoidCallback onClose;
  final void Function(String message, String? location) onSend;

  const _SendAlertForm({required this.onClose, required this.onSend});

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
                              MaterialPageRoute(builder: (context) => const SetUp()),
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

/// =================== REAL COMPOSER (uploads + Firestore + CFN) ===================
class _RealSendAlertForm extends StatefulWidget {
  final VoidCallback onClose;
  final void Function(String message, String? location) onSend;
  const _RealSendAlertForm({required this.onClose, required this.onSend});

  @override
  State<_RealSendAlertForm> createState() => _RealSendAlertFormState();
}

class _RealSendAlertFormState extends State<_RealSendAlertForm> {
  final _formKey = GlobalKey<FormState>();
  final _locationCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  final List<XFile> _mediaFiles = [];
  final Map<String, Uint8List?> _videoThumbs = {};

  double? _latitude;
  double? _longitude;

  bool _sending = false;
  int _selectedOption = 0;

  @override
  void dispose() {
    _locationCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _showAutoCenterPopupOn(
      BuildContext ctx,
      String message, {
        Duration showFor = const Duration(milliseconds: 1500),
      }) async {
    showGeneralDialog(
      context: ctx,
      barrierDismissible: true,
      barrierLabel: 'auto-popup',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (dCtx, a1, a2) {
        Future.delayed(showFor, () {
          if (Navigator.of(dCtx).canPop()) Navigator.of(dCtx).pop();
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
      transitionBuilder: (dCtx, anim, secondaryAnim, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOut,
          reverseCurve: Curves.easeIn,
        );
        return FadeTransition(opacity: curved, child: child);
      },
    );
  }

  Future<void> _showAutoCenterPopup(String message) async {
    if (!mounted) return;
    return _showAutoCenterPopupOn(context, message);
  }

  bool _isVideoFile(XFile? file) {
    if (file == null) return false;
    final p = file.path.toLowerCase();
    return p.endsWith('.mp4') ||
        p.endsWith('.mov') ||
        p.endsWith('.mkv') ||
        p.endsWith('.avi') ||
        p.endsWith('.webm');
  }

  Future<void> _generateVideoThumbnail(String videoPath) async {
    try {
      final uint8list = await VideoThumbnail.thumbnailData(
        video: videoPath,
        imageFormat: ImageFormat.JPEG,
        maxWidth: 160,
        quality: 75,
      );
      setState(() => _videoThumbs[videoPath] = uint8list);
    } catch (_) {
      setState(() => _videoThumbs[videoPath] = null);
    }
  }

  void _removeMediaAt(int index) {
    final removed = _mediaFiles.removeAt(index);
    _videoThumbs.remove(removed.path);
    setState(() {});
  }

  Future<void> _pickMedia() async {
    try {
      if (_mediaFiles.length >= 3) {
        await _showAutoCenterPopup('You can only upload up to 3 items.');
        return;
      }

      final choice = await showModalBottomSheet<String>(
        context: context,
        builder: (ctx) => SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera),
                title: const Text('Take Photo'),
                onTap: () => Navigator.of(ctx).pop('camera_photo'),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('Choose Photo from Gallery'),
                onTap: () => Navigator.of(ctx).pop('gallery_photo'),
              ),
              ListTile(
                leading: const Icon(Icons.videocam),
                title: const Text('Record Video'),
                onTap: () => Navigator.of(ctx).pop('camera_video'),
              ),
              ListTile(
                leading: const Icon(Icons.video_library),
                title: const Text('Choose Video from Gallery'),
                onTap: () => Navigator.of(ctx).pop('gallery_video'),
              ),
            ],
          ),
        ),
      );

      if (choice == null) return;

      XFile? picked;
      if (choice == 'camera_photo') {
        picked = await _picker.pickImage(source: ImageSource.camera, maxWidth: 2048);
      } else if (choice == 'gallery_photo') {
        picked = await _picker.pickImage(source: ImageSource.gallery, maxWidth: 2048);
      } else if (choice == 'camera_video') {
        picked = await _picker.pickVideo(
          source: ImageSource.camera,
          maxDuration: const Duration(seconds: 60),
        );
      } else if (choice == 'gallery_video') {
        picked = await _picker.pickVideo(source: ImageSource.gallery);
      }
      if (picked == null) return;

      if (_mediaFiles.length >= 3) {
        await _showAutoCenterPopup('Maximum of 3 uploads reached.');
        return;
      }

      _mediaFiles.add(picked);
      if (_isVideoFile(picked)) {
        await _generateVideoThumbnail(picked.path);
      }
      setState(() {});
    } catch (_) {
      if (!mounted) return;
      await _showAutoCenterPopup('Unable to pick media');
    }
  }

  Future<void> _getLocation() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      setState(() => _locationCtrl.text = 'Location services disabled');
      return;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      setState(() => _locationCtrl.text = 'Location permission denied');
      return;
    }

    try {
      final pos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
      _latitude = pos.latitude;
      _longitude = pos.longitude;
      setState(() {
        _locationCtrl.text = '${_latitude!.toStringAsFixed(6)}, ${_longitude!.toStringAsFixed(6)}';
      });
    } catch (_) {
      setState(() => _locationCtrl.text = 'Unable to get location');
    }
  }

  Future<List<Map<String, String>>> _uploadAllMedia(String alertId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? 'anonymous';
    final storage = FirebaseStorage.instance;
    final List<Map<String, String>> uploaded = [];

    for (int i = 0; i < _mediaFiles.length; i++) {
      final f = _mediaFiles[i];
      final isVid = _isVideoFile(f);
      final ext = f.path.split('.').last;
      final ref = storage.ref().child('alerts/$uid/$alertId/attachment_$i.$ext');

      final bytes = await f.readAsBytes();
      final metadata = SettableMetadata(
        contentType: isVid ? 'video/${ext.toLowerCase()}' : 'image/${ext.toLowerCase()}',
      );
      await ref.putData(bytes, metadata);
      final url = await ref.getDownloadURL();
      uploaded.add({'url': url, 'type': isVid ? 'video' : 'image'});
    }

    return uploaded;
  }

  Future<void> _sendAlert() async {
    if (_sending) return;
    setState(() => _sending = true);

    try {
      final fbUser = FirebaseAuth.instance.currentUser;
      final String? uid = fbUser?.uid;
      final String? email = fbUser?.email;

      final type = _selectedOption == 0 ? 'immediate' : 'report';
      final now = FieldValue.serverTimestamp();

      String? phoneE164;
      String? reporterName;
      if (uid != null) {
        try {
          final snap = await FirebaseFirestore.instance.collection('users').doc(uid).get();
          final u = snap.data();
          phoneE164 = u?['mobileE164']?.toString();

          final first = (u?['firstName'] ?? u?['firstname'] ?? '')?.toString().trim();
          final last = (u?['lastName'] ?? u?['lastname'] ?? '').toString().trim();
          reporterName = [first, last].where((s) => s != null && s.isNotEmpty).join(' ').trim();
          if (reporterName.isEmpty) reporterName = null;
        } catch (_) {}
      }

      final docRef = FirebaseFirestore.instance.collection('alerts').doc();
      final alertId = docRef.id;

      List<Map<String, String>> mediaList = [];
      if (_mediaFiles.isNotEmpty) {
        mediaList = await _uploadAllMedia(alertId);
      }

      final data = {
        'alertId': alertId,
        'type': type,
        'description': _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
        'locationText': _locationCtrl.text.isEmpty ? null : _locationCtrl.text,
        'lat': _latitude,
        'lng': _longitude,
        'media': mediaList,
        'mediaCount': mediaList.length,
        'userId': uid,
        'email': email,
        'reporter': {
          'uid': uid,
          'email': email,
          'name': reporterName,
          'mobileE164': phoneE164,
        },
        'mobileE164': phoneE164,
        'createdAt': now,
        'status': 'pending',
      };

      await docRef.set(data, SetOptions(merge: true));

      try {
        final callable = FirebaseFunctions.instance.httpsCallable('dispatchAlert');
        await callable.call(<String, dynamic>{'alertId': alertId, 'type': type});
      } catch (_) {}

      if (!mounted) return;

      await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Colors.black, width: 2),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/check_sendAlert.png',
                fit: BoxFit.cover,
                width: MediaQuery.of(context).size.width * 0.35,
                height: MediaQuery.of(context).size.height * 0.2,
              ),
              Text(
                'Your alert has been sent. Help is on the way.',
                style: TextStyle(fontSize: MediaQuery.of(context).size.width * 0.045),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFD622A0),
                  foregroundColor: Colors.white,
                  minimumSize: Size(MediaQuery.of(context).size.width * 0.4, 48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                ),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text(
                  'OK',
                  style: TextStyle(
                    fontSize: 16,
                    fontFamily: 'inter',
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      );

      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();

      // optional extra auto popup after closing form:
      // await _showAutoCenterPopup('Alert sent');

    } catch (e) {
      if (!mounted) return;
      await _showAutoCenterPopup('Failed to send alert: $e'); // ✅ was SnackBar
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
            child: Container(color: Colors.black.withOpacity(0.25)),
          ),
        ),
        Center(
          child: Material(
            color: Colors.transparent,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 360,
                minHeight: 380,
                maxHeight: MediaQuery.of(context).size.height - 48,
              ),
              child: Card(
                color: Colors.white.withOpacity(0.95),
                elevation: 16,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: LayoutBuilder(
                  builder: (ctx, box) {
                    final double mapH = math.min(180.0, box.maxHeight * 0.28);
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      child: Form(
                        key: _formKey,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 6),
                            const Text(
                              'How can we assist you?',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 12),
                            RadioListTile<int>(
                              value: 0,
                              groupValue: _selectedOption,
                              onChanged: (v) => setState(() => _selectedOption = v ?? 0),
                              title: const Text('I need Help Immediately'),
                              contentPadding: EdgeInsets.zero,
                            ),
                            RadioListTile<int>(
                              value: 1,
                              groupValue: _selectedOption,
                              onChanged: (v) => setState(() => _selectedOption = v ?? 1),
                              title: const Text('Report an Incident'),
                              contentPadding: EdgeInsets.zero,
                            ),
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text('What happened?', style: Theme.of(context).textTheme.bodyMedium),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _descCtrl,
                              maxLines: 4,
                              decoration: InputDecoration(
                                hintText: 'Describe the situation (optional)',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Upload a picture or a video (max 3)',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                            const SizedBox(height: 8),
                            GestureDetector(
                              onTap: _pickMedia,
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.grey.shade400),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: _mediaFiles.isEmpty
                                    ? SizedBox(
                                  height: 110,
                                  child: Center(
                                    child: Text(
                                      'Tap to add photo/video\n${3 - _mediaFiles.length} slot(s) left',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: Colors.grey[700]),
                                    ),
                                  ),
                                )
                                    : Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: List.generate(_mediaFiles.length, (i) {
                                        final f = _mediaFiles[i];
                                        final isVid = _isVideoFile(f);
                                        final thumb = _videoThumbs[f.path];

                                        return Stack(
                                          children: [
                                            ClipRRect(
                                              borderRadius: BorderRadius.circular(8),
                                              child: Container(
                                                width: 95,
                                                height: 95,
                                                color: Colors.grey.shade200,
                                                child: isVid
                                                    ? (thumb != null
                                                    ? Image.memory(thumb, fit: BoxFit.cover)
                                                    : const Center(child: Icon(Icons.videocam, size: 32)))
                                                    : Image.file(File(f.path), fit: BoxFit.cover),
                                              ),
                                            ),
                                            Positioned(
                                              top: 4,
                                              right: 4,
                                              child: InkWell(
                                                onTap: () => _removeMediaAt(i),
                                                child: Container(
                                                  decoration: BoxDecoration(
                                                    color: Colors.black.withOpacity(0.6),
                                                    shape: BoxShape.circle,
                                                  ),
                                                  padding: const EdgeInsets.all(4),
                                                  child: const Icon(Icons.close, color: Colors.white, size: 16),
                                                ),
                                              ),
                                            ),
                                          ],
                                        );
                                      }),
                                    ),
                                    const SizedBox(height: 10),
                                    if (_mediaFiles.length < 3)
                                      const Row(
                                        children: [
                                          Icon(Icons.add, size: 18),
                                          SizedBox(width: 6),
                                          Text('Tap to add more — slots left'),
                                        ],
                                      )
                                    else
                                      const Text('Maximum of 3 uploads reached'),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text('Share Location', style: Theme.of(context).textTheme.bodyMedium),
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _locationCtrl,
                              readOnly: true,
                              onTap: _getLocation,
                              decoration: InputDecoration(
                                hintText: 'Tap to get current location',
                                suffixIcon: IconButton(
                                  icon: const Icon(Icons.my_location),
                                  onPressed: _getLocation,
                                ),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                              ),
                            ),
                            if (_latitude != null && _longitude != null) ...[
                              const SizedBox(height: 10),
                              SizedBox(
                                height: mapH,
                                child: FlutterMap(
                                  options: MapOptions(
                                    initialCenter: LatLng(_latitude!, _longitude!),
                                    initialZoom: 15,
                                    interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                                  ),
                                  children: [
                                    TileLayer(
                                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                      userAgentPackageName: 'com.example.yourapp',
                                    ),
                                    MarkerLayer(markers: [
                                      Marker(
                                        point: LatLng(_latitude!, _longitude!),
                                        width: 40,
                                        height: 40,
                                        child: const Icon(Icons.location_on, color: Colors.red, size: 40),
                                      ),
                                    ]),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: _sending ? null : _sendAlert,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                child: _sending
                                    ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                                    : const Text('Send', style: TextStyle(fontSize: 16)),
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: _sending ? null : widget.onClose,
                              child: const Text('Cancel'),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
