// awareness_page.dart
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

// Firebase
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// Destinations for dropdown
import 'package:vawc_alert_clean/see_account_page.dart';
import 'package:vawc_alert_clean/login_page.dart';
import 'package:vawc_alert_clean/setupaccount.dart';

class AwarenessPage extends StatefulWidget {
  const AwarenessPage({super.key});

  @override
  State<AwarenessPage> createState() => _AwarenessPageState();
}

class _AwarenessPageState extends State<AwarenessPage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  late YoutubePlayerController _youtubeController;
  List<bool> _expanded = [false, false, false, false];

  bool _isPlayerFullscreen = false;

  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  final List<String> _buttonTitles = [
    'Ano ang "Anti violence Against Women and their Children Act?"',
    'Sino ang puwedeng maghain ng kaso sa ilalim ng RA9262?',
    'Mga uri ng pag-aabuso.',
    'Ano ang Battered Women Syndrome (BWS)?'
  ];

  final List<String> _buttonDescriptions = [
    'Ang “Anti-Violence Against Women and Their Children Act” (RA 9262) ay batas sa Pilipinas na naglalayong protektahan ang kababaihan at kanilang mga anak laban sa anumang anyo ng karahasan—pisikal, emosyonal, sekswal, at iba pa—at nagbibigay ng remedyo at parusa laban sa mga maysala.',
    'Maaaring maghain ng kaso ang mismong biktima, o ang sinumang may legal na kapasidad o personalidad na kumatawan sa interes ng biktima (hal. magulang o tagapag-alaga para sa mga bata). May mga pagkakataon din na maaaring tumulong ang mga awtoridad o ahensya sa pag-file ng kaso.',
    'Kabilang sa mga uri ng pag-aabuso ang: pisikal (pagpapalo, pananakit), emosyonal/psychological (panlalait, pagbabanta), sekswal (sapilitang pakikipagtalik o panghahalay), at ekonomikal (pagtanggi ng suporta, kontrol sa pera).',
    'Ang Battered Woman Syndrome (BWS) ay isang pattern ng psychological at behavioral responses ng mga babae na matagal na inabuso — kadalasang may trauma, takot, at pagbabago sa kakayahang kumilos o magpasya dahil sa sistematikong pang-aabuso.'
  ];

  Future<void> _ensureSignedIn() async {
    if (_auth.currentUser != null) return;
    await _auth.signInAnonymously();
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

  String _formatTimestamp(dynamic createdAt) {
    try {
      if (createdAt == null) return '—';
      if (createdAt is Timestamp) {
        final dt = createdAt.toDate();
        return _formatDateTime(dt);
      }
      if (createdAt is DateTime) return _formatDateTime(createdAt);
    } catch (_) {}
    return '—';
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  String _formatDateTime(DateTime dt) {
    // Example: 2025-12-18 08:36 PM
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

  // ✅ Styled details dialog + timestamp + borderRadius=3px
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
          borderRadius: BorderRadius.circular(3), // ✅ 3px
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
              foregroundColor: const Color(0xFF7A3FA0), // close text style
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
                                      final body =
                                      (data['body'] ?? data['message'] ?? '').toString();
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
                                          style: const TextStyle(fontWeight: FontWeight.w600),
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

  @override
  void initState() {
    super.initState();
    _youtubeController = YoutubePlayerController(
      initialVideoId: 'AF2iOwmjHTM',
      flags: const YoutubePlayerFlags(autoPlay: false, mute: false),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _ensureSignedIn();
      await _ensureUserDocWithEmailMerge();
    });
  }

  @override
  void dispose() {
    _youtubeController.dispose();
    super.dispose();
  }

  Future<bool> _onWillPop() async {
    if (_isPlayerFullscreen) {
      setState(() => _isPlayerFullscreen = false);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final mediaSize = MediaQuery.of(context).size;
    final padding = MediaQuery.of(context).padding;

    final double topBarHeight = (mediaSize.height * 0.09).clamp(56.0, 96.0);
    final double logoMaxWidth = (mediaSize.width * 0.35).clamp(120.0, 260.0);
    final double topNavSpacer =
        padding.top + topBarHeight + (mediaSize.height * 0.01);

    final double bottomInset = padding.bottom;
    final double listBottomPadding = bottomInset + mediaSize.height * 0.02;

    final double avatarSize = (topBarHeight * 0.70).clamp(32.0, 64.0);

    final double guestFontBase = mediaSize.width * 0.045;
    final double guestFontSize =
    guestFontBase < 12 ? 12 : (guestFontBase > 20 ? 20 : guestFontBase);

    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            image: DecorationImage(
              image: AssetImage("assets/login_bg.png"),
              fit: BoxFit.cover,
            ),
          ),
          child: YoutubePlayerBuilder(
            player: YoutubePlayer(
              controller: _youtubeController,
              showVideoProgressIndicator: true,
              progressIndicatorColor: Colors.pink,
            ),
            builder: (context, player) {
              return Stack(
                children: [
                  Column(
                    children: [
                      SizedBox(height: topNavSpacer),

                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: mediaSize.width * 0.04),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            GestureDetector(
                              onTap: () => Navigator.of(context).pop(),
                              child: Image.asset(
                                'assets/arrow-left.png',
                                width: (mediaSize.width * 0.09).clamp(30.0, 60.0),
                                height: (mediaSize.width * 0.09).clamp(30.0, 60.0),
                                fit: BoxFit.contain,
                              ),
                            ),
                            Expanded(
                              child: Center(
                                child: Text(
                                  'AWARENESS',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontWeight: FontWeight.bold,
                                    fontSize: (mediaSize.width * 0.05).clamp(16.0, 24.0),
                                    color: Colors.black,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(width: (mediaSize.width * 0.09).clamp(30.0, 60.0)),
                          ],
                        ),
                      ),
                      SizedBox(height: mediaSize.height * 0.02),

                      !_isPlayerFullscreen
                          ? Padding(
                        padding:
                        EdgeInsets.symmetric(horizontal: mediaSize.width * 0.03),
                        child: player,
                      )
                          : const SizedBox.shrink(),

                      SizedBox(height: mediaSize.height * 0.02),

                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: mediaSize.width * 0.04),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Video Courtesy: GP ANGELES  AND ASSOCIATES LAW OFFICE',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: (mediaSize.width * 0.04).clamp(12.0, 18.0),
                              color: Colors.black,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: mediaSize.height * 0.03),

                      Expanded(
                        child: ListView.builder(
                          itemCount: _buttonTitles.length,
                          padding: EdgeInsets.fromLTRB(
                            mediaSize.width * 0.04,
                            0,
                            mediaSize.width * 0.04,
                            listBottomPadding,
                          ),
                          itemBuilder: (context, index) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _expanded[index] = !_expanded[index];
                                    });
                                  },
                                  child: Container(
                                    width: double.infinity,
                                    padding: EdgeInsets.symmetric(
                                      vertical: mediaSize.height * 0.018,
                                      horizontal: mediaSize.width * 0.04,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFA43784),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: Colors.black, width: 1),
                                    ),
                                    child: Text(
                                      _buttonTitles[index],
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: (mediaSize.width * 0.040).clamp(12.0, 18.0),
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                                if (_expanded[index])
                                  Container(
                                    width: double.infinity,
                                    margin: EdgeInsets.only(top: mediaSize.height * 0.012),
                                    padding: EdgeInsets.all(mediaSize.width * 0.04),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      _buttonDescriptions[index],
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: (mediaSize.width * 0.038).clamp(12.0, 18.0),
                                        color: Colors.black87,
                                        height: 1.35,
                                      ),
                                      textAlign: TextAlign.left,
                                    ),
                                  ),
                                SizedBox(height: mediaSize.height * 0.018),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  ),

                  SafeArea(
                    child: Material(
                      color: const Color(0xFF991F59),
                      child: Container(
                        height: topBarHeight,
                        width: double.infinity,
                        padding: EdgeInsets.symmetric(horizontal: mediaSize.width * 0.04),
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
                            Flexible(
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: Builder(
                                  builder: (context) {
                                    final uid = FirebaseAuth.instance.currentUser?.uid;

                                    Widget avatarLabel(String label) {
                                      final screen = MediaQuery.of(context).size;
                                      final font =
                                      math.min(math.max(screen.width * 0.045, 12), 20).toDouble();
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
                                                    child: Icon(
                                                      Icons.person,
                                                      size: avatarSize * 0.6,
                                                      color: Colors.grey.shade700,
                                                    ),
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
                                                    Navigator.push(
                                                      context,
                                                      MaterialPageRoute(builder: (_) => const SetUp()),
                                                    );
                                                  } else if (value == 'logout') {
                                                    await FirebaseAuth.instance.signOut();
                                                    if (!context.mounted) return;
                                                    Navigator.pushReplacement(
                                                      context,
                                                      MaterialPageRoute(builder: (_) => const LoginPage()),
                                                    );
                                                    if (!context.mounted) return;
                                                    ScaffoldMessenger.of(context).showSnackBar(
                                                      const SnackBar(content: Text('Logged out')),
                                                    );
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
                                                    Navigator.push(
                                                      context,
                                                      MaterialPageRoute(builder: (_) => const SeeAccountPage()),
                                                    );
                                                  } else if (value == 'logout') {
                                                    await FirebaseAuth.instance.signOut();
                                                    if (!context.mounted) return;
                                                    Navigator.pushReplacement(
                                                      context,
                                                      MaterialPageRoute(builder: (_) => const LoginPage()),
                                                    );
                                                    if (!context.mounted) return;
                                                    ScaffoldMessenger.of(context).showSnackBar(
                                                      const SnackBar(content: Text('Logged out')),
                                                    );
                                                  }
                                                },
                                                itemBuilder: (_) => const [
                                                  PopupMenuItem<String>(
                                                    value: 'see',
                                                    child: Text('See account'),
                                                  ),
                                                  PopupMenuItem<String>(
                                                    value: 'logout',
                                                    child: Text('Logout'),
                                                  ),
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
                                                  Navigator.push(
                                                    context,
                                                    MaterialPageRoute(builder: (_) => const SetUp()),
                                                  );
                                                } else if (value == 'logout') {
                                                  await FirebaseAuth.instance.signOut();
                                                  if (!context.mounted) return;
                                                  Navigator.pushReplacement(
                                                    context,
                                                    MaterialPageRoute(builder: (_) => const LoginPage()),
                                                  );
                                                  if (!context.mounted) return;
                                                  ScaffoldMessenger.of(context).showSnackBar(
                                                    const SnackBar(content: Text('Logged out')),
                                                  );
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
                                              child: avatarLabel(displayName),
                                            ),
                                          ],
                                        );
                                      },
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

                  if (_isPlayerFullscreen)
                    Positioned.fill(
                      child: Material(
                        color: Colors.black,
                        child: SafeArea(
                          child: Center(
                            child: SizedBox.expand(child: player),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
            onEnterFullScreen: () async {
              setState(() => _isPlayerFullscreen = true);
              await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

              WidgetsBinding.instance.addPostFrameCallback((_) async {
                await Future.delayed(const Duration(milliseconds: 200));
                if (mounted) {
                  try {
                    _youtubeController.play();
                  } catch (_) {}
                }
              });
            },
            onExitFullScreen: () async {
              setState(() => _isPlayerFullscreen = false);
              await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

              WidgetsBinding.instance.addPostFrameCallback((_) async {
                await Future.delayed(const Duration(milliseconds: 200));
                if (mounted) {
                  try {
                    _youtubeController.play();
                  } catch (_) {}
                }
              });
            },
          ),
        ),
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

  // ✅ Styled details dialog + timestamp + borderRadius=3px
  void _showDetails(BuildContext context, String title, String body, dynamic createdAt) {
    final tsText = _formatTimestamp(createdAt);

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(3), // ✅ 3px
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
      appBar: AppBar(
        title: const Text('Notifications'),
      ),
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
