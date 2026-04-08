import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_styles.dart';
import '../../providers/user_provider.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final userProvider = Provider.of<UserProvider>(context);
    final userId = userProvider.user?.uid;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Text("Notifications", style: AppStyles.headlineSmall),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.primaryIndigo, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (userId != null)
            TextButton(
              onPressed: () => _markAllAsRead(userId),
              child: const Text("Clear all", style: TextStyle(color: AppColors.primaryIndigo, fontWeight: FontWeight.w600, fontSize: 13)),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: userId == null ? const Center(child: Text("Please log in again")) : StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('notifications')
            .where('userId', isEqualTo: userId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          final docs = (snapshot.data?.docs ?? [])..sort((a, b) {
             final aTime = (a.data() as Map)['createdAt'] as Timestamp?;
             final bTime = (b.data() as Map)['createdAt'] as Timestamp?;
             if (aTime == null || bTime == null) return 0;
             return bTime.compareTo(aTime);
          });
          if (docs.isEmpty) return _buildEmptyState();

          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            itemCount: docs.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data() as Map<String, dynamic>;
              final bool isRead = data['isRead'] ?? false;

              return InkWell(
                onTap: () => doc.reference.update({'isRead': true}),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: AppStyles.glassCard.copyWith(
                    border: Border.all(color: isRead ? Colors.transparent : AppColors.primaryIndigo.withValues(alpha: 0.1), width: 1.5),
                    color: isRead ? AppColors.surface : Colors.white,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isRead ? AppColors.surfaceHighest.withValues(alpha: 0.5) : AppColors.primaryIndigo.withValues(alpha: 0.08),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isRead ? Icons.notifications_none_rounded : Icons.notifications_active_rounded,
                          color: isRead ? AppColors.onSurfaceVariant : AppColors.primaryIndigo,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(data['title'] ?? 'Notification', style: TextStyle(fontWeight: isRead ? FontWeight.w500 : FontWeight.bold, fontSize: 15, color: AppColors.onSurface)),
                                if (!isRead) Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.primaryIndigo, shape: BoxShape.circle)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(data['message'] ?? '', style: const TextStyle(fontSize: 13, color: AppColors.onSurfaceVariant, height: 1.4)),
                            const SizedBox(height: 10),
                            Text(
                              _formatTimestamp(data['createdAt']),
                              style: TextStyle(fontSize: 11, color: isRead ? AppColors.onSurfaceVariant : AppColors.primaryIndigo, fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _markAllAsRead(String uId) async {
    final batch = FirebaseFirestore.instance.batch();
    final snapshots = await FirebaseFirestore.instance.collection('notifications').where('userId', isEqualTo: uId).where('isRead', isEqualTo: false).get();
    for (var doc in snapshots.docs) {
      batch.update(doc.reference, {'isRead': true});
    }
    await batch.commit();
  }

  String _formatTimestamp(dynamic timestamp) {
    if (timestamp == null) return "";
    DateTime docDate = (timestamp as Timestamp).toDate();
    DateTime now = DateTime.now();
    Duration diff = now.difference(docDate);

    if (diff.inMinutes < 1) return "Just now";
    if (diff.inMinutes < 60) return "${diff.inMinutes}m ago";
    if (diff.inHours < 24) return "${diff.inHours}h ago";
    if (diff.inDays < 7) return "${diff.inDays}d ago";
    return DateFormat('MMM dd').format(docDate);
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: AppColors.surfaceHighest.withValues(alpha: 0.3), shape: BoxShape.circle),
            child: Icon(Icons.notifications_off_outlined, size: 48, color: AppColors.onSurfaceVariant.withValues(alpha: 0.5)),
          ),
          const SizedBox(height: 20),
          Text("No notifications", style: AppStyles.headlineSmall.copyWith(color: AppColors.onSurfaceVariant, fontSize: 18)),
          const SizedBox(height: 8),
          const Text("We'll notify you when your payment is confirmed", style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 13)),
        ],
      ),
    );
  }
}
