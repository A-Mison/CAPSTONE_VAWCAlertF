import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class NotificationsPage extends StatelessWidget {
  final String uid;
  const NotificationsPage({super.key, required this.uid});

  String? _formatCreatedAt(dynamic createdAt) {
    if (createdAt is! Timestamp) return null;
    final dt = createdAt.toDate();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)}  ${two(dt.hour)}:${two(dt.minute)}';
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
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: Colors.black54,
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
              fontWeight: FontWeight.w400,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text(
              'Close',
              style: TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w400),
            ),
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
        .set(
      {
        'read': true,
        'readAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    // base styles
    const titleStyle = TextStyle(
      fontFamily: 'Inter',
      fontWeight: FontWeight.w400,
      fontSize: 14,
      color: Colors.black87,
    );

    const subtitleStyle = TextStyle(
      fontFamily: 'Inter',
      fontWeight: FontWeight.w400,
      fontSize: 12,
      color: Colors.black54,
    );

    final db = FirebaseFirestore.instance;
    final stream = db
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots();

    // ⭐ color for unread highlight
    final unreadBgColor =
    Theme.of(context).colorScheme.primary.withOpacity(0.08);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications', style: TextStyle(fontFamily: 'Inter')),
      ),
      body: Theme(
        data: Theme.of(context).copyWith(
          listTileTheme: const ListTileThemeData(
            titleTextStyle: titleStyle,
            subtitleTextStyle: subtitleStyle,
          ),
        ),
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: stream,
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            final docs = snap.data?.docs ?? [];
            if (docs.isEmpty) {
              return const Center(
                child: Text('No notifications', style: subtitleStyle),
              );
            }

            return ListView.separated(
              itemCount: docs.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final doc = docs[i];
                final data = doc.data();
                final title =
                (data['title'] ?? data['type'] ?? 'Notification').toString();
                final body =
                (data['body'] ?? data['message'] ?? '').toString();
                final ts = _formatCreatedAt(data['createdAt']);

                // ⭐ Treat any value other than true as UNREAD
                final bool isRead = data['read'] == true;
                final bool isUnread = !isRead;

                return Container(
                  // ⭐ Highlight unread with a background color
                  color: isUnread ? unreadBgColor : null,
                  child: ListTile(
                    // ⭐ Icon color changes for unread
                    leading: Icon(
                      Icons.notifications,
                      color: isUnread
                          ? Theme.of(context).colorScheme.primary
                          : Colors.grey[700],
                    ),

                    // ⭐ Title slightly bolder when unread
                    title: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: isUnread
                          ? titleStyle.copyWith(fontWeight: FontWeight.w600)
                          : titleStyle,
                    ),

                    subtitle: Text(
                      body.isEmpty ? '(No details)' : body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: subtitleStyle,
                    ),

                    onTap: () async {
                      try {
                        // ⭐ Mark as read in Firestore
                        await _markRead(doc.id);
                      } catch (_) {
                        // optionally show a snackbar if needed
                      }
                      _showDetails(
                        context,
                        title,
                        body.isEmpty ? '(No details)' : body,
                        ts,
                      );
                    },
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
