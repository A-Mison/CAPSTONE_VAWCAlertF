import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:vawc_alert_clean/assessment_nextpageA.dart';

// Firebase
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// For dropdown actions
import 'package:vawc_alert_clean/see_account_page.dart';
import 'package:vawc_alert_clean/login_page.dart';
import 'package:vawc_alert_clean/setupaccount.dart';

class NextPage extends StatefulWidget {
  final List<String> previousAnswers;
  const NextPage({super.key, required this.previousAnswers});

  @override
  State<NextPage> createState() => _NextPageState();
}

class _NextPageState extends State<NextPage> {
  String? _selectedOption;

  final List<String> _options = [
    'Oo, madalas',
    'Oo, paminsan-minsan',
    'Halos hindi',
    'Hindi kailanman',
  ];

  // ✅ Firebase helpers (for bell + account)
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  Future<void> _ensureSignedIn() async {
    if (_auth.currentUser != null) return;
    await _auth.signInAnonymously(); // guest now gets a uid
  }

  Future<void> _ensureUserDocWithEmailMerge() async {
    final user = _auth.currentUser;
    if (user == null) return;

    final docRef = _db.collection('users').doc(user.uid);

    try {
      final snap = await docRef.get();
      if (snap.exists) {
        await docRef.set({
          'providers': user.providerData.map((p) => p.providerId).toList(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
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
            .get();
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

  String? _formatCreatedAt(dynamic createdAt) {
    if (createdAt is! Timestamp) return null;
    final dt = createdAt.toDate();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)}  ${two(dt.hour)}:${two(dt.minute)}';
  }

  // ✅ Styled dialog (borderRadius = 3) + timestamp
  void _showNotificationDialog({
    required String title,
    required String body,
    String? timestampText,
  }) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(3),
        ),
        titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
        contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontWeight: FontWeight.w700,
              ),
            ),
            if (timestampText != null && timestampText.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                timestampText,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ],
        ),
        content: SingleChildScrollView(
          child: Text(
            body,
            style: const TextStyle(
              fontFamily: 'Inter',
              height: 1.35,
              color: Colors.black87,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(), // ✅ works
            child: const Text('Close', style: TextStyle(fontFamily: 'Inter')),
          ),
        ],
      ),
    );
  }

  // ✅ Bell dropdown: ~3 visible, scrollable if more; tap outside closes; NOT bold
  Widget _buildNotificationBell({
    required Size mediaSize,
    required String? uid,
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
                          onTap: () {}, // absorb taps inside
                          child: Material(
                            color: Colors.white,
                            elevation: 10,
                            borderRadius: BorderRadius.circular(10),
                            clipBehavior: Clip.antiAlias,

                            // ✅ force normal weight in dropdown (prevents theme bold)
                            child: ListTileTheme(
                              data: const ListTileThemeData(
                                titleTextStyle: TextStyle(
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.normal,
                                  fontSize: 14,
                                  color: Colors.black87,
                                ),
                                subtitleTextStyle: TextStyle(
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.normal,
                                  fontSize: 12,
                                  color: Colors.black54,
                                ),
                              ),
                              child: DefaultTextStyle(
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.normal,
                                  color: Colors.black87,
                                ),
                                child: Column(
                                  children: [
                                    Expanded(
                                      child: docs.isEmpty
                                          ? const Center(
                                        child: Text(
                                          'No notifications',
                                          style: TextStyle(
                                            fontFamily: 'Inter',
                                            fontWeight: FontWeight.normal,
                                          ),
                                        ),
                                      )
                                          : ListView.separated(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 6,
                                        ),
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
                                          final ts = _formatCreatedAt(
                                              data['createdAt']);

                                          return ListTile(
                                            leading: const Icon(
                                              Icons.notifications,
                                              color: Colors.black54,
                                            ),
                                            isThreeLine: true,
                                            title: Text(
                                              title,
                                              maxLines: 1,
                                              overflow:
                                              TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontFamily: 'Inter',
                                                fontWeight:
                                                FontWeight.normal,
                                              ),
                                            ),
                                            subtitle: Text(
                                              body.isEmpty
                                                  ? '(No details)'
                                                  : body,
                                              maxLines: 2,
                                              overflow:
                                              TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontFamily: 'Inter',
                                                fontWeight:
                                                FontWeight.normal,
                                              ),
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
                                                timestampText: ts,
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
                                          horizontal: 12,
                                          vertical: 12,
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(Icons.list_alt, size: 18),
                                            SizedBox(width: 8),
                                            Text(
                                              'View all notifications',
                                              style: TextStyle(
                                                fontFamily: 'Inter',
                                                fontWeight: FontWeight.normal,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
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
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final mediaSize = MediaQuery.of(context).size;
    final paddingTop = MediaQuery.of(context).padding.top;

    // ===== Top bar sizing =====
    final double topBarHeight = (mediaSize.height * 0.09).clamp(56.0, 96.0);
    final double logoMaxWidth = (mediaSize.width * 0.35).clamp(120.0, 260.0);

    // Spacer so content never scrolls under the pinned bar
    final double topNavSpacer =
        paddingTop + topBarHeight + (mediaSize.height * 0.01);

    // Responsive sizes
    final double arrowSize = (mediaSize.width * 0.09).clamp(30.0, 60.0);
    final double titleFont = (mediaSize.width * 0.05).clamp(16.0, 24.0);
    final double questionFont = (mediaSize.width * 0.042).clamp(14.0, 20.0);
    final double optionFont = (mediaSize.width * 0.045).clamp(13.0, 18.0);
    final double questionPadding = mediaSize.width * 0.04;
    final double betweenSpacing = mediaSize.height * 0.018;

    // Avatar size is derived from the bar height
    final double avatarSize = (topBarHeight * 0.70).clamp(32.0, 64.0);

    // Next button slightly smaller (as requested)
    final double nextBtnHeight = (mediaSize.height * 0.05).clamp(36.0, 52.0);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        constraints: BoxConstraints(minHeight: mediaSize.height),
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/login_bg.png'),
            fit: BoxFit.cover,
          ),
        ),
        child: Stack(
          children: [
            // ===== Scrollable page content =====
            SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: topNavSpacer),
                  SizedBox(height: mediaSize.height * 0.03),

                  // Back arrow + Title
                  Padding(
                    padding:
                    EdgeInsets.symmetric(horizontal: mediaSize.width * 0.04),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        GestureDetector(
                          onTap: () => Navigator.of(context).pop(),
                          child: Image.asset(
                            'assets/arrow-left.png',
                            width: arrowSize,
                            height: arrowSize,
                            fit: BoxFit.contain,
                          ),
                        ),
                        Expanded(
                          child: Center(
                            child: Text(
                              'ASSESSMENT',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontWeight: FontWeight.bold,
                                fontSize: titleFont,
                                color: Colors.black,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: arrowSize),
                      ],
                    ),
                  ),

                  SizedBox(height: betweenSpacing),

                  Center(
                    child: Text(
                      '2/10',
                      style: TextStyle(
                        fontSize: mediaSize.width * 0.08,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Inter',
                      ),
                    ),
                  ),

                  SizedBox(height: betweenSpacing),

                  Padding(
                    padding:
                    EdgeInsets.symmetric(horizontal: mediaSize.width * 0.04),
                    child: Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(questionPadding),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        border: Border.all(color: Colors.black, width: 1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Naranasan mo na bang sigawan, insultuhin, o pagbantaan ng iyong asawa/kinakasama o kapamilya?',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: questionFont,
                          color: Colors.black87,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ),

                  SizedBox(height: betweenSpacing),

                  Padding(
                    padding:
                    EdgeInsets.symmetric(horizontal: mediaSize.width * 0.04),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < _options.length; i++) ...[
                          RadioListTile<String>(
                            value: _options[i],
                            groupValue: _selectedOption,
                            onChanged: (val) =>
                                setState(() => _selectedOption = val),
                            title: Text(
                              _options[i],
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: optionFont,
                                color: Colors.black,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: mediaSize.width * 0.02,
                              vertical: mediaSize.height * 0.001,
                            ),
                            activeColor: const Color(0xFFA43784),
                          ),
                          SizedBox(height: mediaSize.height * 0.012),
                        ],
                        SizedBox(height: mediaSize.height * 0.008),

                        SizedBox(
                          width: double.infinity,
                          height: nextBtnHeight,
                          child: ElevatedButton(
                            onPressed: _selectedOption == null
                                ? null
                                : () {
                              final updatedAnswers =
                              List<String>.from(widget.previousAnswers)
                                ..add(_selectedOption!);
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => NextPageA(
                                      previousAnswers: updatedAnswers),
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFA43784),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              elevation: 2,
                            ),
                            child: Text(
                              'Next',
                              style: TextStyle(
                                fontSize: (mediaSize.width * 0.045)
                                    .clamp(14.0, 20.0),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),

                        SizedBox(height: mediaSize.height * 0.03),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ===== Pinned Top Bar =====
            SafeArea(
              child: Material(
                color: const Color(0xFF991F59),
                child: Container(
                  height: topBarHeight,
                  width: double.infinity,
                  padding:
                  EdgeInsets.symmetric(horizontal: mediaSize.width * 0.04),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: logoMaxWidth * 1.10,
                          maxHeight: topBarHeight * 1.10,
                        ),
                        child: FittedBox(
                          fit: BoxFit.contain,
                          alignment: Alignment.centerLeft,
                          child: Image.asset(
                            'assets/vawca_logo.png',
                            height: topBarHeight * 1.10,
                          ),
                        ),
                      ),

                      // ✅ Right: bell + account dropdown
                      Flexible(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Builder(
                            builder: (context) {
                              final uid = FirebaseAuth.instance.currentUser?.uid;

                              return Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _buildNotificationBell(
                                    mediaSize: mediaSize,
                                    uid: uid,
                                  ),
                                  _TopRightAccount(avatarSize: avatarSize),
                                ],
                              );
                            },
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

            final overlayBox =
            Overlay.of(ctx).context.findRenderObject() as RenderBox;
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

// ---------------- Account widget with DROPDOWN (Firestore first name) --------------
class _TopRightAccount extends StatelessWidget {
  const _TopRightAccount({required this.avatarSize});
  final double avatarSize;

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    Widget avatarLabel(String label) {
      final screen = MediaQuery.of(context).size;
      final font = math.min(math.max(screen.width * 0.045, 12), 20).toDouble();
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
          SizedBox(width: screen.width * 0.02),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontSize: font,
                fontFamily: 'Inter',
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SizedBox(width: screen.width * 0.01),
          const Icon(Icons.arrow_drop_down, color: Colors.white),
          SizedBox(width: screen.width * 0.02),
        ],
      );
    }

    if (uid == null) {
      return PopupMenuButton<String>(
        offset: const Offset(0, 42),
        onSelected: (value) async {
          if (value == 'setup') {
            if (!context.mounted) return;
            Navigator.push(context, MaterialPageRoute(builder: (_) => const SetUp()));
          } else if (value == 'logout') {
            await FirebaseAuth.instance.signOut();
            if (!context.mounted) return;
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginPage()));
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Logged out')));
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem<String>(value: 'setup', child: Text('Set Up an Account')),
          PopupMenuItem<String>(value: 'logout', child: Text('Logout')),
        ],
        child: avatarLabel('Guest'),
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

        if (hasProfile) {
          return PopupMenuButton<String>(
            offset: const Offset(0, 42),
            onSelected: (value) async {
              if (value == 'see') {
                if (!context.mounted) return;
                Navigator.push(context, MaterialPageRoute(builder: (_) => const SeeAccountPage()));
              } else if (value == 'logout') {
                await FirebaseAuth.instance.signOut();
                if (!context.mounted) return;
                Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginPage()));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Logged out')));
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem<String>(value: 'see', child: Text('See account')),
              PopupMenuItem<String>(value: 'logout', child: Text('Logout')),
            ],
            child: avatarLabel(displayName),
          );
        }

        return PopupMenuButton<String>(
          offset: const Offset(0, 42),
          onSelected: (value) async {
            if (value == 'setup') {
              if (!context.mounted) return;
              Navigator.push(context, MaterialPageRoute(builder: (_) => const SetUp()));
            } else if (value == 'logout') {
              await FirebaseAuth.instance.signOut();
              if (!context.mounted) return;
              Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginPage()));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Logged out')));
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem<String>(value: 'setup', child: Text('Set Up an Account')),
            PopupMenuItem<String>(value: 'logout', child: Text('Logout')),
          ],
          child: avatarLabel(displayName),
        );
      },
    );
  }
}

// ✅ View-all page (same styling + Close works)
class NotificationsPage extends StatelessWidget {
  final String uid;

  const NotificationsPage({super.key, required this.uid});

  String? _formatCreatedAt(dynamic createdAt) {
    if (createdAt is! Timestamp) return null;
    final dt = createdAt.toDate();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)}  ${two(dt.hour)}:${two(dt.minute)}';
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

  void _showDetails(BuildContext context, String title, String body, String? ts) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
        titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
        contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontWeight: FontWeight.w700,
              ),
            ),
            if (ts != null && ts.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                ts,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ],
        ),
        content: SingleChildScrollView(
          child: Text(
            body,
            style: const TextStyle(
              fontFamily: 'Inter',
              height: 1.35,
              color: Colors.black87,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Close', style: TextStyle(fontFamily: 'Inter')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stream = FirebaseFirestore.instance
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
              final title =
              (data['title'] ?? data['type'] ?? 'Notification').toString();
              final body = (data['body'] ?? data['message'] ?? '').toString();
              final ts = _formatCreatedAt(data['createdAt']);

              return ListTile(
                leading: const Icon(Icons.notifications),
                title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(body, maxLines: 2, overflow: TextOverflow.ellipsis),
                onTap: () async {
                  try {
                    await _markRead(docs[i].id);
                  } catch (_) {}
                  _showDetails(context, title, body.isEmpty ? '(No details)' : body, ts);
                },
              );
            },
          );
        },
      ),
    );
  }
}
