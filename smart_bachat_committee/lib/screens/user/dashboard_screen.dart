import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/constants/app_styles.dart';
import '../../core/services/auth_service.dart';
import '../../providers/user_provider.dart';
import 'notifications_screen.dart';

class UserDashboard extends StatelessWidget {
  final bool isPreview;
  const UserDashboard({super.key, this.isPreview = false});

  @override
  Widget build(BuildContext context) {
    final userProvider = Provider.of<UserProvider>(context);
    final authService = Provider.of<AuthService>(context, listen: false);
    final userId = userProvider.user?.uid;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        title: Row(
          children: [
            if (userProvider.user?.photoUrl != null)
              CircleAvatar(
                radius: 18,
                backgroundImage: NetworkImage(userProvider.user!.photoUrl!),
                backgroundColor: AppColors.surfaceHighest,
              )
            else
              Container(
                width: 36, height: 36,
                decoration: BoxDecoration(color: AppColors.primaryIndigo.withValues(alpha: 0.1), shape: BoxShape.circle),
                child: const Icon(Icons.person_rounded, color: AppColors.primaryIndigo, size: 20),
              ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Welcome back,", style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.onSurfaceVariant)),
                Text(userProvider.user?.name ?? "User", style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.onSurface)),
              ],
            ),
          ],
        ),
        actions: [
          _buildNotificationBadge(context, userId),
          const SizedBox(width: 8),
          _buildLogoutButton(context, authService),
          const SizedBox(width: 16),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('committee_members').where('userId', isEqualTo: userId).snapshots(),
        builder: (context, memberSnap) {
          if (memberSnap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (!memberSnap.hasData || memberSnap.data!.docs.isEmpty) return _buildNoCommitteeState();

          final enrollments = memberSnap.data!.docs;

          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            physics: const BouncingScrollPhysics(),
            itemCount: enrollments.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) return _buildTurnTimelineSummary(enrollments);
              final mem = enrollments[i-1].data() as Map<String, dynamic>;
              return _buildCommitteeMainCard(context, mem);
            },
          );
        },
      ),
    );
  }

  Widget _buildCommitteeMainCard(BuildContext context, Map<String, dynamic> member) {
    final committeeId = member['committeeId'];
    
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('committees').doc(committeeId).snapshots(),
      builder: (context, committeeSnap) {
        if (!committeeSnap.hasData) return const SizedBox(height: 100, child: Center(child: LinearProgressIndicator()));
        if (!committeeSnap.data!.exists) return const SizedBox.shrink();
        
        final committee = committeeSnap.data!.data() as Map<String, dynamic>;
        final userId = member['userId'];

        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('payments').where('userId', isEqualTo: userId).where('committeeId', isEqualTo: committeeId).snapshots(),
          builder: (context, paymentSnap) {
            final payments = paymentSnap.data?.docs ?? [];
            int totalPaid = 0;
            int pendingAmt = 0;
            for (var p in payments) {
              final data = p.data() as Map<String, dynamic>;
              if (data['status'] == 'paid') {
                totalPaid += (data['amount'] as num).toInt();
              } else {
                pendingAmt += (data['amount'] as num).toInt();
              }
            }

            final int position = member['position'] is int ? member['position'] : int.tryParse(member['position'] ?? '0') ?? 0;
            final String turnMonth = member['assignedMonth'] ?? "TBD";

            return Container(
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: AppColors.surfaceHighest, width: 1.5),
                boxShadow: [
                  BoxShadow(color: AppColors.onSurface.withValues(alpha: 0.03), blurRadius: 15, offset: const Offset(0, 8))
                ],
              ),
              child: InkWell(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CommitteeDetailView(member: member, committee: committee, payments: payments))),
                borderRadius: BorderRadius.circular(28),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(color: AppColors.primaryIndigo.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
                            child: Text(committee['name'] ?? "Bachat Group", style: GoogleFonts.outfit(color: AppColors.primaryIndigo, fontWeight: FontWeight.bold, fontSize: 12)),
                          ),
                          Icon(Icons.arrow_forward_ios_rounded, color: AppColors.onSurfaceVariant.withValues(alpha: 0.5), size: 16),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text("My Contribution", style: GoogleFonts.outfit(color: AppColors.onSurfaceVariant, fontSize: 13, fontWeight: FontWeight.w500)),
                      Text("Rs. ${_format(totalPaid)}", style: GoogleFonts.outfit(fontSize: 28, fontWeight: FontWeight.bold, color: AppColors.onSurface)),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          _buildCardMiniMetric("Turn", turnMonth, Icons.event_note_rounded, AppColors.accentGold),
                          const SizedBox(width: 16),
                          _buildCardMiniMetric("Position", "#$position", Icons.tag_rounded, AppColors.accentEmerald),
                          const SizedBox(width: 16),
                          _buildCardMiniMetric("Pending", "Rs. ${_format(pendingAmt)}", Icons.history_rounded, AppColors.accentRed),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      }
    );
  }

  Widget _buildCardMiniMetric(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 12),
              const SizedBox(width: 4),
              Flexible(child: Text(label, style: GoogleFonts.outfit(fontSize: 10, color: AppColors.onSurfaceVariant, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
            ],
          ),
          const SizedBox(height: 2),
          Text(value, style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.onSurface), overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _buildNotificationBadge(BuildContext context, String? uId) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('notifications').where('userId', isEqualTo: uId).where('isRead', isEqualTo: false).snapshots(),
      builder: (context, snap) {
        final count = snap.data?.docs.length ?? 0;
        return InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen())),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(8),
            child: Badge(
              label: count > 0 ? Text("$count") : null,
              isLabelVisible: count > 0,
              backgroundColor: AppColors.accentRed,
              child: const Icon(Icons.notifications_none_rounded, color: AppColors.onSurface, size: 26),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLogoutButton(BuildContext context, AuthService authService) {
    return IconButton(
      icon: const Icon(Icons.logout_rounded, color: AppColors.onSurface, size: 24),
      onPressed: () => isPreview ? Navigator.pop(context) : authService.signOut(),
    );
  }

  Widget _buildNoCommitteeState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(color: AppColors.surfaceHighest.withValues(alpha: 0.1), shape: BoxShape.circle),
              child: const Icon(Icons.account_balance_wallet_outlined, size: 64, color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 24),
            Text("No Committees Found", style: GoogleFonts.outfit(fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.onSurface)),
            const SizedBox(height: 12),
            Text("You haven't been enrolled in any bachat committees yet. Please contact the administrator to get started.", 
                 textAlign: TextAlign.center,
                 style: GoogleFonts.outfit(color: AppColors.onSurfaceVariant, fontSize: 14, height: 1.5)),
          ],
        ),
      ),
    );
  }

  String _calculateTurnMonth(String startMonth, int position) {
    try {
      DateFormat format = DateFormat("MMMM yyyy");
      DateTime start = format.parse(startMonth);
      DateTime turn = DateTime(start.year, start.month + (position - 1));
      return format.format(turn);
    } catch (e) { return startMonth; }
  }

  String _format(dynamic n) => n.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');

  Widget _buildTurnTimelineSummary(List<QueryDocumentSnapshot> enrollments) {
     final sorted = List.from(enrollments)..sort((a, b) {
       final aM = (a.data() as Map)['assignedMonth'] ?? "";
       final bM = (b.data() as Map)['assignedMonth'] ?? "";
       try {
         final aD = DateFormat("MMMM yyyy").parse(aM);
         final bD = DateFormat("MMMM yyyy").parse(bM);
         return aD.compareTo(bD);
       } catch(e) { return 0; }
     });

     return Column(
       crossAxisAlignment: CrossAxisAlignment.start,
       children: [
         if (isPreview) Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: AppColors.accentGold.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
            child: Row(children: [Icon(Icons.visibility_rounded, color: AppColors.accentGold, size: 16), const SizedBox(width: 8), Text("ADMIN PREVIEW MODE", style: GoogleFonts.outfit(color: AppColors.accentGold, fontWeight: FontWeight.w900, fontSize: 11))]),
         ),
         Text("Upcoming Payout Cycle 🚀", style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.onSurface)),
         const SizedBox(height: 16),
         SizedBox(
           height: 90,
           child: ListView.builder(
             scrollDirection: Axis.horizontal,
             itemCount: sorted.length,
             itemBuilder: (context, i) {
               final mem = sorted[i].data() as Map<String, dynamic>;
               return Container(
                 width: 130, margin: const EdgeInsets.only(right: 12),
                 padding: const EdgeInsets.all(14),
                 decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppColors.surfaceHighest, width: 1.5)),
                 child: Column(
                   mainAxisAlignment: MainAxisAlignment.center,
                   children: [
                     Text(mem['assignedMonth'] ?? "TBD", style: GoogleFonts.outfit(fontWeight: FontWeight.w900, fontSize: 13, color: AppColors.primaryIndigo)),
                     const SizedBox(height: 4),
                     Text("Payout #${mem['position']}", style: GoogleFonts.outfit(fontSize: 10, color: AppColors.onSurfaceVariant, fontWeight: FontWeight.bold)),
                   ],
                 ),
               );
             },
           ),
         ),
         const SizedBox(height: 32),
         Text("Active Participation", style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.onSurface)),
         const SizedBox(height: 8),
       ],
     );
  }
}

class CommitteeDetailView extends StatelessWidget {
  final Map<String, dynamic> member;
  final Map<String, dynamic> committee;
  final List<QueryDocumentSnapshot> payments;

  const CommitteeDetailView({super.key, required this.member, required this.committee, required this.payments});

  @override
  Widget build(BuildContext context) {
    int totalPaid = 0;
    int pendingAmt = 0;
    for (var p in payments) {
      final data = p.data() as Map<String, dynamic>;
      if (data['status'] == 'paid') {
        totalPaid += (data['amount'] as num).toInt();
      } else {
        pendingAmt += (data['amount'] as num).toInt();
      }
    }

    final int position = member['position'] is int ? member['position'] : int.tryParse(member['position'] ?? '0') ?? 0;
    final String turnMonth = member['assignedMonth'] ?? "TBD";
    final int pool = (committee['totalMembers'] as int? ?? 0) * (committee['monthlyAmount'] as int? ?? 0);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(committee['name'] ?? "Details", style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 18)),
            Text("Committee Status & History", style: GoogleFonts.outfit(fontSize: 10, color: AppColors.onSurfaceVariant)),
          ],
        ),
        backgroundColor: Colors.transparent, elevation: 0,
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Column(
          children: [
            _buildMainBalanceCard(totalPaid, pool, turnMonth),
            const SizedBox(height: 24),
            _buildMetricsGrid(position, pendingAmt, committee['monthlyAmount'] ?? 0),
            const SizedBox(height: 32),
            _buildSectionHeader("Cycle Timeline & Schedule", subtitle: "Tracking past, present and future turns"),
            const SizedBox(height: 16),
            _buildEnhancedTimelineView(committee, position),
            const SizedBox(height: 32),
            _buildSectionHeader("Payment History", subtitle: "Records of your monthly bachat"),
            const SizedBox(height: 12),
            _buildPaymentHistoryList(payments),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, {String? subtitle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.onSurface)),
        if (subtitle != null) Text(subtitle, style: GoogleFonts.outfit(fontSize: 12, color: AppColors.onSurfaceVariant)),
      ],
    );
  }

  Widget _buildMainBalanceCard(int paid, int pool, String turn) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: AppStyles.primaryGradient,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(color: AppColors.primaryIndigo.withValues(alpha: 0.3), blurRadius: 20, offset: const Offset(0, 10))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Current Contribution", style: GoogleFonts.outfit(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500)),
          const SizedBox(height: 8),
          Text("Rs. ${_format(paid)}", style: GoogleFonts.outfit(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold)),
          const SizedBox(height: 24),
          Row(
            children: [
              Flexible(child: _buildBalanceDetail("Target Pool", "Rs. ${_format(pool)}")),
              const SizedBox(width: 16),
              Flexible(child: _buildBalanceDetail("My Payout", turn)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBalanceDetail(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: GoogleFonts.outfit(color: Colors.white60, fontSize: 11, fontWeight: FontWeight.w500)),
        const SizedBox(height: 2),
        Text(value, style: GoogleFonts.outfit(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
      ],
    );
  }

  Widget _buildMetricsGrid(int position, int pending, int monthly) {
    return GridView.count(
      crossAxisCount: 3, crossAxisSpacing: 12, mainAxisSpacing: 12,
      shrinkWrap: true, childAspectRatio: 0.85,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        _buildMetricItem("Position", "#$position", Icons.leaderboard_rounded, AppColors.accentGold),
        _buildMetricItem("Pending", "Rs. ${_format(pending)}", Icons.hourglass_empty_rounded, AppColors.accentRed),
        _buildMetricItem("Installment", "Rs. ${_format(monthly)}", Icons.payments_rounded, AppColors.accentAzure),
      ],
    );
  }

  Widget _buildMetricItem(String label, String value, IconData icon, Color color) {
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppColors.surfaceHighest, width: 1.5)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(height: 10),
          Text(value, style: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.onSurface), textAlign: TextAlign.center),
          const SizedBox(height: 2),
          Text(label, style: AppStyles.labelSmall.copyWith(fontSize: 10)),
        ],
      ),
    );
  }


  Widget _buildPaymentHistoryList(List<QueryDocumentSnapshot> paymentsSorted) {
    if (paymentsSorted.isEmpty) return const Center(child: Text("No records"));
    final sorted = List.from(paymentsSorted)..sort((a, b) => (b['month'] as int).compareTo(a['month'] as int));
    
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: AppColors.surfaceHighest, width: 1.5)),
      child: ListView.separated(
        shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        itemCount: sorted.length.clamp(0, 6),
        separatorBuilder: (_, _) => Divider(height: 1, color: AppColors.surfaceHighest, indent: 64),
        itemBuilder: (context, i) {
          final p = sorted[i].data() as Map<String, dynamic>;
          final isPaid = p['status'] == 'paid';
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: (isPaid ? AppColors.accentEmerald : AppColors.accentGold).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14)),
              child: Icon(isPaid ? Icons.check_circle_rounded : Icons.pending_actions_rounded, color: isPaid ? AppColors.accentEmerald : AppColors.accentGold, size: 22),
            ),
            title: Text("Month ${p['month']}", style: GoogleFonts.outfit(fontWeight: FontWeight.w600, fontSize: 15)),
            subtitle: Text(isPaid ? "Received" : "Pending", style: AppStyles.labelSmall.copyWith(fontSize: 12)),
            trailing: Text("Rs. ${_format(p['amount'])}", style: GoogleFonts.outfit(fontWeight: FontWeight.w700, fontSize: 14)),
          );
        },
      ),
    );
  }

  Widget _buildEnhancedTimelineView(Map<String, dynamic> committee, int userPos) {
    final startMonthStr = committee['startMonth'] ?? "April 2026";
    final totalMonths = committee['totalMembers'] as int? ?? 0;
    
    DateTime startMonth;
    try {
      startMonth = DateFormat("MMMM yyyy").parse(startMonthStr);
    } catch (e) {
      startMonth = DateTime.now();
    }

    final now = DateTime.now();
    final currentCycleMonth = DateTime(now.year, now.month, 1);

    return SizedBox(
      height: 120,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: totalMonths,
        itemBuilder: (context, i) {
          final isUser = (i + 1) == userPos;
          final monthDate = DateTime(startMonth.year, startMonth.month + i, 1);
          final monthStr = DateFormat("MMM yyyy").format(monthDate);
          
          bool isPast = monthDate.isBefore(currentCycleMonth);
          bool isCurrent = monthDate.isAtSameMomentAs(currentCycleMonth);
          
          Color? statusColor;
          IconData? statusIcon;
          String statusText = "";

          if (isPast) {
            statusColor = AppColors.accentEmerald;
            statusIcon = Icons.check_circle_rounded;
            statusText = "Completed";
          } else if (isCurrent) {
            statusColor = AppColors.accentAzure;
            statusIcon = Icons.stars_rounded;
            statusText = "Current Active";
          } else {
            statusColor = AppColors.onSurfaceVariant.withValues(alpha: 0.3);
            statusIcon = Icons.schedule_rounded;
            statusText = "Upcoming";
          }

          return Container(
            width: 140, margin: const EdgeInsets.only(right: 14),
            decoration: BoxDecoration(
              color: isUser ? AppColors.primaryIndigo : Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: isUser ? AppColors.primaryIndigo : AppColors.surfaceHighest, width: 1.5),
              boxShadow: [
                if (isUser) BoxShadow(color: AppColors.primaryIndigo.withValues(alpha: 0.2), blurRadius: 10, offset: const Offset(0, 4))
              ],
            ),
            child: Stack(
              children: [
                if (isUser) Positioned(
                  top: 8, right: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(6)),
                    child: Text("YOU", style: GoogleFonts.outfit(color: Colors.white, fontSize: 8, fontWeight: FontWeight.w900)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(monthStr, style: GoogleFonts.outfit(color: isUser ? Colors.white : AppColors.onSurface, fontWeight: FontWeight.bold, fontSize: 13)),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(statusIcon, size: 12, color: isUser ? Colors.white70 : statusColor),
                          const SizedBox(width: 4),
                          Text(statusText, style: GoogleFonts.outfit(color: isUser ? Colors.white70 : AppColors.onSurfaceVariant, fontSize: 9, fontWeight: FontWeight.w600)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text("Pos ${i + 1}", style: GoogleFonts.outfit(color: isUser ? Colors.white60 : AppColors.onSurfaceVariant.withValues(alpha: 0.5), fontSize: 9, fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _calculateTurnMonth(String startMonth, int position) {
    try {
      DateFormat format = DateFormat("MMMM yyyy");
      DateTime start = format.parse(startMonth);
      DateTime turn = DateTime(start.year, start.month + (position - 1));
      return format.format(turn);
    } catch (e) { return startMonth; }
  }

  String _format(dynamic n) => n.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
}


