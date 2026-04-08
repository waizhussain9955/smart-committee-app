import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../core/constants/app_styles.dart';
import '../../models/app_user.dart';

class MemberManagementScreen extends StatefulWidget {
  const MemberManagementScreen({super.key});

  @override
  State<MemberManagementScreen> createState() => _MemberManagementScreenState();
}

class _MemberManagementScreenState extends State<MemberManagementScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text("Manage Members", style: AppStyles.headlineSmall),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.onSurface),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _firestore.collection('users').where('role', isNotEqualTo: 'ADMIN').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: AppColors.primaryIndigo));
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Text("No members found. Add some to get started!", style: AppStyles.labelSmall),
            );
          }

          final members = snapshot.data!.docs.map((doc) => AppUser.fromMap(doc.data() as Map<String, dynamic>)).toList();

          return ListView.separated(
            padding: const EdgeInsets.all(24),
            itemCount: members.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final member = members[index];
              return _buildMemberTile(member);
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddMemberDialog(),
        backgroundColor: AppColors.primaryIndigo,
        child: const Icon(Icons.person_add, color: Colors.white),
      ),
    );
  }

  Widget _buildMemberTile(AppUser member) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppStyles.glassCard,
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppColors.primaryIndigo.withValues(alpha: 0.1),
            child: Text(member.name[0].toUpperCase(), style: const TextStyle(color: AppColors.primaryIndigo, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(member.name, style: AppStyles.bodyMedium.copyWith(fontWeight: FontWeight.bold)),
                Text(member.email, style: AppStyles.labelSmall),
              ],
            ),
          ),
          _buildRoleBadge(member.role),
          IconButton(
            icon: const Icon(Icons.more_vert, color: AppColors.onSurfaceVariant),
            onPressed: () => _showMemberOptions(member),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleBadge(String role) {
    bool isCoAdmin = role == 'CO-ADMIN';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isCoAdmin ? AppColors.secondaryViolet.withValues(alpha: 0.2) : AppColors.surfaceHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        role,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: isCoAdmin ? AppColors.secondaryViolet : AppColors.onSurfaceVariant,
        ),
      ),
    );
  }

  void _showAddMemberDialog() {
     // Dialog logic for adding member
  }

  void _showMemberOptions(AppUser member) {
     // Bottom sheet for edit/delete
  }
}
