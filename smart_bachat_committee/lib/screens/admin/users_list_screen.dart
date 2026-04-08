import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/constants/app_styles.dart';

class UsersListScreen extends StatefulWidget {
  const UsersListScreen({super.key});

  @override
  State<UsersListScreen> createState() => _UsersListScreenState();
}

class _UsersListScreenState extends State<UsersListScreen> {
  bool _isWorking = false;

  Future<void> _toggleBlock(String userId, bool currentStatus) async {
    setState(() => _isWorking = true);
    try {
      await FirebaseFirestore.instance.collection('users').doc(userId).update({
        'isBlocked': !currentStatus,
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(!currentStatus ? "User Blocked 🚫" : "User Unblocked ✅"),
        backgroundColor: !currentStatus ? AppColors.accentRed : AppColors.accentEmerald,
      ));
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  Future<void> _deleteUser(String userId, String name) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Delete User?", style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
        content: Text("Are you sure you want to delete '$name'? This will permanently remove them from all committees and delete their entire payment history. (Note: This only removes Firestore data, not Auth account)."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true), 
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.accentRed),
            child: const Text("Delete Everything", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      setState(() => _isWorking = true);
      try {
        final batch = FirebaseFirestore.instance.batch();
        
        // 1. Delete from users collection
        batch.delete(FirebaseFirestore.instance.collection('users').doc(userId));
        
        // 2. Delete from committee_members
        final members = await FirebaseFirestore.instance.collection('committee_members').where('userId', isEqualTo: userId).get();
        for (var doc in members.docs) batch.delete(doc.reference);
        
        // 3. Delete related payments
        final payments = await FirebaseFirestore.instance.collection('payments').where('userId', isEqualTo: userId).get();
        for (var doc in payments.docs) batch.delete(doc.reference);
        
        await batch.commit();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("User and all related data deleted! 🗑️"), backgroundColor: Colors.black));
      } finally {
        if (mounted) setState(() => _isWorking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text("System Users", style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.onSurface)),
        backgroundColor: Colors.transparent, elevation: 0, centerTitle: true,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.onSurface, size: 20), onPressed: () => Navigator.pop(context)),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('users').where('role', isEqualTo: 'user').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          final users = snapshot.data?.docs ?? [];
          
          if (users.isEmpty) {
             return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.person_off_rounded, size: 64, color: AppColors.onSurfaceVariant.withValues(alpha: 0.1)), const SizedBox(height: 16), Text("No users registered yet.", style: GoogleFonts.outfit(color: AppColors.onSurfaceVariant))]));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(24),
            physics: const BouncingScrollPhysics(),
            itemCount: users.length,
            itemBuilder: (context, index) {
              final userDoc = users[index];
              final u = userDoc.data() as Map<String, dynamic>;
              final bool isBlocked = u['isBlocked'] ?? false;

              return Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: isBlocked ? AppColors.accentRed.withValues(alpha: 0.3) : AppColors.surfaceHighest, width: 1.5), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))]),
                child: Row(
                  children: [
                    Container(
                      width: 52, height: 52,
                      decoration: BoxDecoration(color: (isBlocked ? AppColors.accentRed : AppColors.primaryIndigo).withValues(alpha: 0.1), shape: BoxShape.circle),
                      child: Icon(isBlocked ? Icons.block_flipped : Icons.person_rounded, color: isBlocked ? AppColors.accentRed : AppColors.primaryIndigo),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(u['name'] ?? 'Guest User', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16, color: isBlocked ? AppColors.accentRed : AppColors.onSurface)),
                          Text(u['email'] ?? 'No email', style: GoogleFonts.outfit(fontSize: 12, color: AppColors.onSurfaceVariant, fontWeight: FontWeight.w500)),
                          if (isBlocked) Container(margin: const EdgeInsets.only(top: 4), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: AppColors.accentRed, borderRadius: BorderRadius.circular(4)), child: Text("BLOCKED", style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 8))),
                        ],
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(onPressed: _isWorking ? null : () => _toggleBlock(userDoc.id, isBlocked), icon: Icon(isBlocked ? Icons.check_circle_outline_rounded : Icons.block_rounded, color: isBlocked ? AppColors.accentEmerald : AppColors.accentGold, size: 22), tooltip: isBlocked ? "Unblock User" : "Block User"),
                        IconButton(onPressed: _isWorking ? null : () => _deleteUser(userDoc.id, u['name'] ?? "User"), icon: const Icon(Icons.delete_forever_rounded, color: AppColors.accentRed, size: 22), tooltip: "Delete User"),
                      ],
                    )
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
