import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/constants/app_styles.dart';
import '../../providers/user_provider.dart';

class PaymentsScreen extends StatelessWidget {
  const PaymentsScreen({super.key});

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
        title: Text("Payment History", style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.onSurface)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.onSurface, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: userId == null 
          ? const Center(child: Text("Please log in again")) 
          : StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('payments').where('userId', isEqualTo: userId).snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) return _buildEmptyState();

                final docs = snapshot.data!.docs;
                int totalPaid = 0;
                int completedMonths = 0;
                final List<DocumentSnapshot> sortedDocs = docs.toList()
                  ..sort((a, b) => ((b.data() as Map)['month'] as int).compareTo((a.data() as Map)['month'] as int));

                DocumentSnapshot? nextDue;
                List<DocumentSnapshot> pendingDocs = docs.where((doc) => (doc.data() as Map)['status'] != 'paid').toList()
                  ..sort((a, b) => ((a.data() as Map)['month'] as int).compareTo((b.data() as Map)['month'] as int));
                
                if (pendingDocs.isNotEmpty) nextDue = pendingDocs.first;

                for (var doc in docs) {
                  final data = doc.data() as Map<String, dynamic>;
                  if (data['status'] == 'paid') {
                    totalPaid += (data['amount'] as num).toInt();
                    completedMonths++;
                  }
                }

                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSummaryCard(totalPaid, completedMonths, docs.length),
                      const SizedBox(height: 24),
                      if (nextDue != null) ...[
                        _buildSectionHeader("Upcoming Due"),
                        const SizedBox(height: 12),
                        _buildNextDueSection(nextDue.data() as Map<String, dynamic>),
                        const SizedBox(height: 32),
                      ],
                      _buildSectionHeader("Full Transaction History"),
                      const SizedBox(height: 12),
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: sortedDocs.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) => _buildPaymentItem(sortedDocs[index].data() as Map<String, dynamic>),
                      ),
                      const SizedBox(height: 40),
                    ],
                  ),
                );
              }
            ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(title, style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.onSurface));
  }

  Widget _buildSummaryCard(int total, int completed, int totalMonths) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        gradient: AppStyles.primaryGradient,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(color: AppColors.primaryIndigo.withValues(alpha: 0.3), blurRadius: 20, offset: const Offset(0, 10))
        ],
      ),
      child: Column(
        children: [
          Text("Total Contributed", style: GoogleFonts.outfit(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500)),
          const SizedBox(height: 8),
          Text("Rs. ${_format(total)}", style: GoogleFonts.outfit(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold, letterSpacing: -1)),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(16)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_circle_rounded, color: AppColors.accentEmerald, size: 14),
                const SizedBox(width: 8),
                Text("$completed of $totalMonths Months Completed", style: GoogleFonts.outfit(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNextDueSection(Map<String, dynamic> data) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.accentGold.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.accentGold.withValues(alpha: 0.2), width: 1.5),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.accentGold, borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.priority_high_rounded, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Month ${data['month']} Payment", style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.onSurface)),
                const SizedBox(height: 2),
                Text("Amount Due: Rs. ${_format(data['amount'])}", style: GoogleFonts.outfit(color: AppColors.onSurfaceVariant, fontSize: 13, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
          const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppColors.accentGold),
        ],
      ),
    );
  }

  Widget _buildPaymentItem(Map<String, dynamic> data) {
    bool isPaid = data['status'] == 'paid';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.surfaceHighest, width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: (isPaid ? AppColors.accentEmerald : AppColors.accentRed).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(isPaid ? Icons.check_circle_rounded : Icons.pending_actions_rounded, 
                        color: isPaid ? AppColors.accentEmerald : AppColors.accentRed, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Month ${data['month']} Installment", style: GoogleFonts.outfit(fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.onSurface)),
                const SizedBox(height: 4),
                Text(isPaid && data['paidAt'] != null 
                  ? "Cleared • ${DateFormat('MMM dd, yyyy').format((data['paidAt'] as Timestamp).toDate())}" 
                  : "Status: ${data['status'].toString().toUpperCase()}", 
                  style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.w500, color: isPaid ? AppColors.accentEmerald : AppColors.onSurfaceVariant)),
              ],
            ),
          ),
          Text("Rs. ${_format(data['amount'])}", style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.onSurface)),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
             padding: const EdgeInsets.all(24),
             decoration: BoxDecoration(color: AppColors.surfaceHighest.withValues(alpha: 0.3), shape: BoxShape.circle),
             child: const Icon(Icons.payments_outlined, size: 64, color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(height: 20),
          Text("No transactions found", style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.onSurface)),
          const SizedBox(height: 8),
          Text("Your payment logs will appear here.", style: AppStyles.labelSmall),
        ],
      ),
    );
  }

  String _format(dynamic n) => n.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
}
