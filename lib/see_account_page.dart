// lib/see_account_page.dart
import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

// NEW: disk-cached network image
import 'package:cached_network_image/cached_network_image.dart';

class SeeAccountPage extends StatefulWidget {
  const SeeAccountPage({super.key});
  @override
  State<SeeAccountPage> createState() => _SeeAccountPageState();
}

class _SeeAccountPageState extends State<SeeAccountPage> {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  // Brand colors
  static const _magenta = Color(0xFFD4229F);
  static const _deepMagenta = Color(0xFF991F59);
  static const _textPrimary = Color(0xFF1B1B1B);
  static const _textSecondary = Color(0xFF565656);

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/login_bg.png', fit: BoxFit.cover),
          Container(color: Colors.black.withOpacity(0.04)),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: user == null
                  ? const _GlassCard(
                child: _CenteredInfo(
                  icon: Icons.person_outline,
                  title: 'Not signed in',
                  subtitle: 'Please log in to view your account.',
                ),
              )
                  : StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: _db.collection('users').doc(user.uid).snapshots(),
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snap.hasError) {
                    return const _GlassCard(
                      child: _CenteredInfo(
                        icon: Icons.error_outline,
                        title: 'Error',
                        subtitle: 'Could not load your account.',
                      ),
                    );
                  }
                  if (!snap.hasData || !snap.data!.exists) {
                    return const _GlassCard(
                      child: _CenteredInfo(
                        icon: Icons.info_outline,
                        title: 'No profile yet',
                        subtitle: 'Set up your account to see your details.',
                      ),
                    );
                  }

                  final data = snap.data!.data()!;
                  final first = (data['firstName'] ??
                      data['firstname'] ??
                      data['first_name'] ??
                      data['givenName'] ??
                      '')
                      .toString()
                      .trim();
                  final last = (data['lastName'] ?? data['lastname'] ?? '')
                      .toString()
                      .trim();
                  final name =
                  [first, last].where((s) => s.isNotEmpty).join(' ').trim();
                  final email = (data['email'] ?? user.email ?? '').toString();
                  final address = (data['address'] ?? '').toString().trim();

                  // NEW: show E.164 mobile number exactly as stored
                  final mobileE164 =
                  (data['mobileE164'] ?? '').toString().trim();

                  // Fields saved by your setup flow
                  final idType = (data['idType'] ?? '').toString().trim();

                  String? frontThumb = (data['idImageFrontThumbUrl'] ??
                      data['idImageFrontUrl'] ??
                      data['idImageUrl'] ??
                      data['govIdUrl'])
                      ?.toString()
                      .trim();
                  if (frontThumb != null && frontThumb.isEmpty) frontThumb = null;

                  String? frontFull =
                  (data['idImageFrontUrl'] ?? '').toString().trim();
                  if (frontFull.isEmpty) frontFull = frontThumb;

                  String? backThumb =
                  (data['idImageBackThumbUrl'] ?? data['idImageBackUrl'])
                      ?.toString()
                      .trim();
                  if (backThumb != null && backThumb.isEmpty) backThumb = null;

                  String? backFull =
                  (data['idImageBackUrl'] ?? '').toString().trim();
                  if (backFull.isEmpty) backFull = backThumb;

                  // decode-size hints
                  final dpr = MediaQuery.of(context).devicePixelRatio;
                  final cardWidthPx =
                  (MediaQuery.of(context).size.width * dpr).round();
                  final inlineMemWidth = _clampInt(cardWidthPx, 600, 1200);

                  return SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Top row: back arrow + title
                        Row(
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => Navigator.of(context).maybePop(),
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.5),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: _deepMagenta.withOpacity(0.35),
                                    width: 1,
                                  ),
                                ),
                                child: Image.asset(
                                  'assets/arrow-left.png',
                                  width: 22,
                                  height: 22,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'See Account',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(
                                color: _textPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Header card with initials
                        _GlassCard(
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 34,
                                backgroundColor: _deepMagenta,
                                child: Text(
                                  (name.isNotEmpty
                                      ? name.characters.first
                                      : (email.isNotEmpty
                                      ? email.characters.first
                                      : '?'))
                                      .toUpperCase(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                  CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name.isEmpty ? 'Unnamed user' : name,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                        color: _textPrimary,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      email,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                        color: _textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 12),

                        // NEW: Mobile Number (E.164)
                        _InfoTile(
                          title: 'Mobile Number',
                          value: mobileE164.isEmpty ? '—' : mobileE164,
                        ),

                        const SizedBox(height: 12),

                        _InfoTile(
                          title: 'Address',
                          value: address.isEmpty
                              ? '—'
                              : address.replaceAll('\n', ', '),
                        ),

                        const SizedBox(height: 12),

                        // Valid ID (type + centered front/back with cache)
                        _GlassCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Valid ID',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(
                                  color: _deepMagenta,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: .2,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.75),
                                  borderRadius:
                                  BorderRadius.circular(999),
                                  border: Border.all(
                                    color:
                                    _deepMagenta.withOpacity(0.2),
                                  ),
                                ),
                                child: Text(
                                  idType.isEmpty
                                      ? '— Not provided —'
                                      : idType,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(
                                    color: _textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),

                              const SizedBox(height: 14),

                              Text('Front',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelLarge
                                      ?.copyWith(
                                      color: _textSecondary,
                                      fontWeight: FontWeight.w700)),
                              const SizedBox(height: 6),
                              _CenteredCachedImage(
                                imageUrl: frontThumb,
                                zoomUrl: frontFull,
                                height: 170,
                                memCacheWidth: inlineMemWidth,
                              ),

                              const SizedBox(height: 14),

                              Text('Back',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelLarge
                                      ?.copyWith(
                                      color: _textSecondary,
                                      fontWeight: FontWeight.w700)),
                              const SizedBox(height: 6),
                              _CenteredCachedImage(
                                imageUrl: backThumb,
                                zoomUrl: backFull,
                                height: 170,
                                memCacheWidth: inlineMemWidth,
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 8),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  static int _clampInt(int v, int min, int max) =>
      v < min ? min : (v > max ? max : v);
}

/// Simple frosted-glass card
class _GlassCard extends StatelessWidget {
  final Widget child;
  const _GlassCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.72),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFF991F59).withOpacity(0.15),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  final String title;
  final String value;
  const _InfoTile({required this.title, required this.value});

  @override
  Widget build(BuildContext context) {
    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              letterSpacing: 1.0,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF991F59),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value.isEmpty ? '—' : value,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: const Color(0xFF1B1B1B),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _CenteredInfo extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  const _CenteredInfo(
      {required this.icon, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 260,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: const Color(0xFF991F59), size: 40),
          const SizedBox(height: 12),
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: const Color(0xFF1B1B1B),
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: const Color(0xFF565656),
            ),
          ),
        ],
      ),
    );
  }
}

/// Centered, disk-cached image with placeholder/error and tap-to-zoom dialog.
/// Uses a thumbnail URL inline; opens the full URL in a zoomable dialog if provided.
class _CenteredCachedImage extends StatelessWidget {
  final String? imageUrl;
  final String? zoomUrl;
  final double height;
  final int? memCacheWidth;

  const _CenteredCachedImage({
    required this.imageUrl,
    this.zoomUrl,
    this.height = 170,
    this.memCacheWidth,
  });

  @override
  Widget build(BuildContext context) {
    if (imageUrl == null || imageUrl!.isEmpty) {
      return SizedBox(
        height: height,
        child: const Center(
          child: Text('No image uploaded'),
        ),
      );
    }

    final border = BorderRadius.circular(12);

    return ClipRRect(
      borderRadius: border,
      child: GestureDetector(
        onTap: () {
          final url =
          (zoomUrl != null && zoomUrl!.isNotEmpty) ? zoomUrl! : imageUrl!;
          showDialog(
            context: context,
            barrierColor: Colors.black54,
            builder: (ctx) => Dialog(
              insetPadding: const EdgeInsets.all(12),
              backgroundColor: Colors.transparent,
              child: InteractiveViewer(
                minScale: 0.6,
                maxScale: 5,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: CachedNetworkImage(
                    imageUrl: url,
                    fit: BoxFit.contain, // CENTERED in dialog
                    alignment: Alignment.center,
                    placeholder: (c, _) =>
                    const Center(child: CircularProgressIndicator()),
                    errorWidget: (c, e, st) => Container(
                      color: Colors.white,
                      alignment: Alignment.center,
                      child: const Text('Could not load ID'),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: CachedNetworkImage(
            imageUrl: imageUrl!,
            memCacheWidth: memCacheWidth, // decode-size hint for speed
            fit: BoxFit.contain, // CENTERED inline
            alignment: Alignment.center,
            placeholder: (c, _) => const Center(
              child: CircularProgressIndicator(
                  color: _SeeAccountPageState._magenta),
            ),
            errorWidget: (c, e, st) => Container(
              color: Colors.white,
              alignment: Alignment.center,
              child: const Text('Could not load ID'),
            ),
          ),
        ),
      ),
    );
  }
}
