import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_styles.dart';
import '../../core/services/auth_service.dart';
import '../user/dashboard_screen.dart';
import 'manage_committee_screen.dart';
import '../../providers/user_provider.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  String? _activeCommitteeId;
  int _selectedMonth = 1;

  @override
  void initState() {
    super.initState();
    _runMaintenanceChecks();
  }

  void _runMaintenanceChecks() async {
    final now = DateTime.now();
    if (now.day > 10) {
       // Logic to trigger penality for pending users
       // This will mark 'penaltyApplied: true' in payments
       final pendingPayments = await FirebaseFirestore.instance.collection('payments')
           .where('month', isEqualTo: now.month) // Simple logic: This month's bill
           .where('status', isEqualTo: 'pending')
           .where('penaltyApplied', isNotEqualTo: true)
           .get();

       for (var doc in pendingPayments.docs) {
          await doc.reference.update({'penaltyApplied': true});
          // Send notification
          await _sendNotification(doc['userId'], "⚠️ Penalty Applied", "Your installment for this month is late. A late fee is applied to your balance.");
       }
    }
  }

  Future<void> _sendNotification(String userId, String title, String msg) async {
    await FirebaseFirestore.instance.collection('notifications').add({
      'userId': userId, 'title': title, 'message': msg, 'isRead': false, 'createdAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<AuthService>(context, listen: false);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent, 
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Row(
          children: [
            if (Provider.of<UserProvider>(context).user?.photoUrl != null)
              CircleAvatar(
                radius: 16,
                backgroundImage: NetworkImage(Provider.of<UserProvider>(context).user!.photoUrl!),
                backgroundColor: AppColors.surfaceHighest,
              )
            else
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: AppColors.primaryIndigo.withValues(alpha: 0.1), shape: BoxShape.circle),
                child: const Icon(Icons.shield_rounded, color: AppColors.primaryIndigo, size: 16),
              ),
            const SizedBox(width: 12),
            Text("Admin Console", style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.onSurface)),
          ],
        ),
        centerTitle: false,
        actions: [
          IconButton(
            icon: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('notifications').where('isRead', isEqualTo: false).snapshots(),
              builder: (context, snap) => Badge(
                isLabelVisible: (snap.data?.docs.length ?? 0) > 0,
                label: Text("${snap.data?.docs.length}"),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: AppColors.primaryIndigo.withValues(alpha: 0.1), shape: BoxShape.circle),
                  child: const Icon(Icons.notifications_none_rounded, color: AppColors.primaryIndigo, size: 18),
                ),
              ),
            ),
            onPressed: () => Navigator.pushNamed(context, '/notifications'),
          ),
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: AppColors.accentRed.withValues(alpha: 0.1), shape: BoxShape.circle),
              child: const Icon(Icons.logout_rounded, color: AppColors.accentRed, size: 18),
            ),
            onPressed: () => authService.signOut(),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ManageCommitteeScreen())),
        backgroundColor: AppColors.primaryIndigo,
        elevation: 4,
        icon: const Icon(Icons.add_task_rounded, color: Colors.white),
        label: Text("Manage Groups", style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: Colors.white)),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('committees').snapshots(),
        builder: (context, committeeSnap) {
          if (committeeSnap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          final committees = committeeSnap.data?.docs ?? [];
          if (committees.isEmpty) return _buildEmptyState(context);
          
          if (_activeCommitteeId == null || !committees.any((c) => c.id == _activeCommitteeId)) {
            _activeCommitteeId = committees.first.id;
          }

          final activeCommDoc = committees.firstWhere((c) => c.id == _activeCommitteeId);
          final activeComm = activeCommDoc.data() as Map<String, dynamic>;
          final bool isCommitteeCompleted = activeComm['isCompleted'] ?? false;

          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('committee_members').where('committeeId', isEqualTo: _activeCommitteeId).snapshots(),
            builder: (context, memberSnap) {
              final members = memberSnap.data?.docs ?? [];
              
              return StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance.collection('payments').where('committeeId', isEqualTo: _activeCommitteeId).snapshots(),
                builder: (context, paymentSnap) {
                   final allPayments = paymentSnap.data?.docs ?? [];
                   final currentMonthPayments = allPayments.where((p) => (p.data() as Map)['month'] == _selectedMonth).toList();

                   int paidCount = currentMonthPayments.where((p) => (p.data() as Map)['status'] == 'paid').length;
                   int totalMonthlyPool = members.length * (activeComm['monthlyAmount'] as int? ?? 0);

                   // Check if ALL payments for ALL months are done
                   bool allPaymentsVerified = allPayments.length == (members.length * (activeComm['totalMembers'] as int? ?? 1)) && allPayments.every((p) => (p.data() as Map)['status'] == 'paid');
                   if (allPaymentsVerified && !isCommitteeCompleted) {
                      FirebaseFirestore.instance.collection('committees').doc(_activeCommitteeId).update({'isCompleted': true});
                   }

                   return SingleChildScrollView(
                     physics: const BouncingScrollPhysics(),
                     padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                     child: Column(
                       crossAxisAlignment: CrossAxisAlignment.start,
                       children: [
                         _buildCommitteeSelector(committees),
                         const SizedBox(height: 24),
                         if (isCommitteeCompleted) _buildCompletionCard(activeCommDoc.reference, members),
                         _buildTopMetrics(members.length, totalMonthlyPool, paidCount, members.length - paidCount),
                         const SizedBox(height: 32),
                         _buildMonthPicker(activeComm['totalMembers'], activeComm),
                         const SizedBox(height: 24),
                         _buildSectionHeader("Member Dues (Month $_selectedMonth)"),
                         const SizedBox(height: 16),
                         _buildAdminMembersList(members, currentMonthPayments, activeComm['name'] ?? ""),
                         const SizedBox(height: 32),
                         _buildSectionHeader("Annual Collection Progress"),
                         const SizedBox(height: 16),
                         _buildAnnualTracker(activeComm['totalMembers'], allPayments),
                         const SizedBox(height: 48),
                         Center(
                           child: TextButton.icon(
                             onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const UserDashboard(isPreview: true))),
                             icon: const Icon(Icons.remove_red_eye_outlined, color: AppColors.primaryIndigo, size: 18),
                             label: Text("Preview as Member", style: GoogleFonts.outfit(color: AppColors.primaryIndigo, fontWeight: FontWeight.bold)),
                           ),
                         ),
                         const SizedBox(height: 100),
                       ],
                     ),
                   );
                }
              );
            }
          );
        }
      ),
    );
  }

  Widget _buildCompletionCard(DocumentReference commRef, List<QueryDocumentSnapshot> members) {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: AppColors.accentEmerald.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(24), border: Border.all(color: AppColors.accentEmerald.withValues(alpha: 0.3), width: 1.5)),
      child: Column(
        children: [
          const Icon(Icons.stars_rounded, color: AppColors.accentEmerald, size: 48),
          const SizedBox(height: 16),
          Text("Cycle Successfully Completed!", style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.accentEmerald)),
          const SizedBox(height: 8),
          const Text("All members have completed their turns and payments. Ready to restart?", textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant)),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: () => _restartCycle(commRef, members),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.accentEmerald, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text("Restart Next Cycle", style: TextStyle(fontWeight: FontWeight.bold)),
          )
        ],
      ),
    );
  }

  Future<void> _restartCycle(DocumentReference ref, List<QueryDocumentSnapshot> members) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Restart Committee?"),
        content: const Text("This will mark this committee as active again, increment the cycle count, and reset payment slots for all members. Continue?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel")),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), style: ElevatedButton.styleFrom(backgroundColor: AppColors.accentEmerald), child: const Text("Restart", style: TextStyle(color: Colors.white))),
        ],
      ),
    );

    if (confirm == true) {
      final batch = FirebaseFirestore.instance.batch();
      batch.update(ref, {'isCompleted': false, 'currentCycle': FieldValue.increment(1), 'lastRestartAt': FieldValue.serverTimestamp()});
      
      // Delete old payments and create blank new ones? 
      // Actually, better to keep old payments but they are filtered by cycle if we want to be professional.
      // For this version, let's just wipe old payments for this committee if we want to reset fully.
      final oldPayments = await FirebaseFirestore.instance.collection('payments').where('committeeId', isEqualTo: ref.id).get();
      for (var doc in oldPayments.docs) batch.delete(doc.reference);

      // We should also shuffle or keep positions. Let's keep them.
      for (var m in members) {
         final data = m.data() as Map;
         for (int i = 1; i <= members.length; i++) {
           batch.set(FirebaseFirestore.instance.collection('payments').doc(), {
              'committeeId': ref.id, 'userId': data['userId'], 'month': i, 'status': 'pending', 'amount': 0, 'createdAt': FieldValue.serverTimestamp(), 'penaltyApplied': false,
           });
         }
      }

      await batch.commit();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Committee Restarted Successfully! 🔄"), backgroundColor: AppColors.accentEmerald));
    }
  }

  Widget _buildCommitteeSelector(List<QueryDocumentSnapshot> committees) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Select Group to Manage", style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.onSurfaceVariant)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: Colors.white, 
            borderRadius: BorderRadius.circular(16), 
            border: Border.all(color: AppColors.surfaceHighest, width: 1.5),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _activeCommitteeId,
              isExpanded: true,
              icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.primaryIndigo, size: 30),
              items: committees.map((c) => DropdownMenuItem(
                value: c.id,
                child: Text(c['name'] ?? "Group", style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.onSurface)),
              )).toList(),
              onChanged: (val) => setState(() { _activeCommitteeId = val; _selectedMonth = 1; }),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMonthPicker(int total, Map<String, dynamic> activeComm) {
    if (total == 0) return const SizedBox.shrink();
    
    final startMStr = activeComm['startMonth'] ?? "April 2026";
    DateTime startM;
    try {
      startM = DateFormat("MMMM yyyy").parse(startMStr);
    } catch (e) { startM = DateTime.now(); }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
             Text("Select Cycle Month", style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.onSurface)),
             const SizedBox(width: 8),
             Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: AppColors.primaryIndigo.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)), child: Text("Cycle View", style: GoogleFonts.outfit(color: AppColors.primaryIndigo, fontSize: 10, fontWeight: FontWeight.bold))),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 70,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: total,
            itemBuilder: (context, i) {
              final mDate = DateTime(startM.year, startM.month + i, 1);
              final mName = DateFormat("MMM yyyy").format(mDate);
              bool sel = _selectedMonth == (i + 1);
              
              return GestureDetector(
                onTap: () => setState(() => _selectedMonth = i + 1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 90, margin: const EdgeInsets.only(right: 12),
                  decoration: BoxDecoration(
                    color: sel ? AppColors.primaryIndigo : Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: sel ? AppColors.primaryIndigo : AppColors.surfaceHighest, width: 1.5),
                    boxShadow: [if (sel) BoxShadow(color: AppColors.primaryIndigo.withValues(alpha: 0.2), blurRadius: 10, offset: const Offset(0, 4))],
                  ),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(mName.split(' ')[0], style: GoogleFonts.outfit(color: sel ? Colors.white : AppColors.onSurface, fontWeight: FontWeight.w900, fontSize: 14)),
                        Text(mName.split(' ')[1], style: GoogleFonts.outfit(color: sel ? Colors.white70 : AppColors.onSurfaceVariant, fontSize: 9, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildAdminMembersList(List<QueryDocumentSnapshot> members, List<DocumentSnapshot> payments, String groupName) {
    if (members.isEmpty) return const Center(child: Text("No members found. Use 'Manage Groups' to add some."));
    
    return Container(
      decoration: BoxDecoration(
        color: Colors.white, 
        borderRadius: BorderRadius.circular(24), 
        border: Border.all(color: AppColors.surfaceHighest, width: 1),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.01), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: ListView.separated(
        shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        itemCount: members.length,
        separatorBuilder: (_, _) => Divider(height: 1, color: AppColors.surfaceHighest.withValues(alpha: 0.5)),
        itemBuilder: (context, index) {
          final mSnap = members[index];
          final m = mSnap.data() as Map<String, dynamic>;
          final String uId = m['userId'] ?? "";
          final pMatches = payments.where((p) => (p.data() as Map)['userId'] == uId);
          final pDoc = pMatches.isNotEmpty ? pMatches.first : null;
          
          bool isPaid = pDoc != null && (pDoc.data() as Map)['status'] == 'paid';

          return InkWell(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MemberAnalyticsView(member: m, enrollmentId: mSnap.id))),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  if (m['photoUrl'] != null)
                    CircleAvatar(radius: 20, backgroundImage: NetworkImage(m['photoUrl']), backgroundColor: AppColors.surfaceHighest)
                  else
                    Container(
                      width: 44, height: 44,
                      decoration: BoxDecoration(color: AppColors.surfaceHighest.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(12)),
                      child: Center(child: Text("${m['position'] ?? '-'}", style: GoogleFonts.outfit(fontWeight: FontWeight.w900, color: AppColors.primaryIndigo, fontSize: 18))),
                    ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(m['name'] ?? 'Unknown Member', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.onSurface)),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(color: (isPaid ? AppColors.accentEmerald : AppColors.accentRed).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
                              child: Text(isPaid ? "PAID" : "PENDING", style: TextStyle(fontSize: 10, color: (isPaid ? AppColors.accentEmerald : AppColors.accentRed), fontWeight: FontWeight.w900)),
                            ),
                            if (!isPaid && pDoc != null && (pDoc.data() as Map)['penaltyApplied'] == true) ...[
                               const SizedBox(width: 8),
                               Container(
                                 padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                 decoration: BoxDecoration(color: AppColors.accentGold.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
                                 child: const Text("LATE", style: TextStyle(fontSize: 10, color: AppColors.accentGold, fontWeight: FontWeight.w900)),
                               ),
                            ],
                            if (!isPaid) ...[
                              const SizedBox(width: 8),
                              Flexible(
                                child: GestureDetector(
                                   onTap: () => _sendReminder(uId, groupName, context),
                                   child: Row(
                                     mainAxisSize: MainAxisSize.min,
                                     children: [
                                       const Icon(Icons.notifications_active_outlined, size: 12, color: AppColors.primaryIndigo),
                                       const SizedBox(width: 4),
                                       Flexible(child: Text("Alert Member", style: GoogleFonts.outfit(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.primaryIndigo), overflow: TextOverflow.ellipsis)),
                                     ],
                                   ),
                                ),
                              )
                            ]
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert_rounded, color: AppColors.onSurfaceVariant, size: 20),
                    onSelected: (v) {
                      if (v == 'delete' && pDoc != null) _deletePayment(pDoc.reference, context);
                      if (v == 'edit' && pDoc != null) _editPayment(pDoc.reference, (pDoc.data() as Map)['amount'], context);
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.edit_rounded, size: 16), SizedBox(width: 8), Text("Edit Amount")])),
                      const PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete_outline_rounded, size: 16, color: AppColors.accentRed), SizedBox(width: 8), Text("Delete Record", style: TextStyle(color: AppColors.accentRed))])),
                    ],
                  ),
                  const SizedBox(width: 4),
                  ElevatedButton(
                    onPressed: pDoc == null ? () => _createMissingPayment(uId, _activeCommitteeId!, _selectedMonth, context) : () => _markPaid(pDoc.reference, isPaid, uId, groupName, context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isPaid ? AppColors.surfaceHighest : AppColors.primaryIndigo,
                      foregroundColor: isPaid ? AppColors.onSurface : Colors.white,
                      elevation: 0, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(isPaid ? "Undo" : "Verify", style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900)),
                  )
                ],
              ),
            ),
          );
        },
      ),
    );
  }


  Widget _buildTopMetrics(int memCount, int pool, int paid, int pending) {
    return GridView.count(
      crossAxisCount: 2, crossAxisSpacing: 16, mainAxisSpacing: 16,
      shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), childAspectRatio: 1.4,
      children: [
        _buildMiniStat("Members", "$memCount", AppColors.primaryIndigo, Icons.people_rounded),
        _buildMiniStat("Pool Amount", _format(pool), AppColors.accentGold, Icons.account_balance_wallet_rounded),
        _buildMiniStat("Paid Status", "$paid", AppColors.accentEmerald, Icons.check_circle_rounded),
        _buildMiniStat("Pending", "$pending", AppColors.accentRed, Icons.info_rounded),
      ],
    );
  }

  Widget _buildMiniStat(String label, String val, Color c, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white, 
        borderRadius: BorderRadius.circular(24), 
        border: Border.all(color: AppColors.surfaceHighest, width: 1),
        boxShadow: [BoxShadow(color: c.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: c.withValues(alpha: 0.5), size: 14),
              const SizedBox(width: 6),
              Flexible(child: Text(label, style: GoogleFonts.outfit(fontSize: 11, color: AppColors.onSurfaceVariant, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis)),
            ],
          ),
          const SizedBox(height: 8),
          Text(val, style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.w900, color: c)),
        ],
      ),
    );
  }

  Widget _buildAnnualTracker(int total, List<DocumentSnapshot> all) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white, 
        borderRadius: BorderRadius.circular(28), 
        border: Border.all(color: AppColors.surfaceHighest, width: 1.5),
      ),
      child: ListView.separated(
        shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        itemCount: total,
        separatorBuilder: (_, _) => Divider(height: 32, color: AppColors.surfaceHighest),
        itemBuilder: (context, i) {
          final m = i + 1;
          final pM = all.where((p) => (p.data() as Map)['month'] == m).toList();
          int mP = pM.where((p) => (p.data() as Map)['status'] == 'paid').length;
          double progress = pM.isEmpty ? 0 : mP / pM.length;

          return Row(
            children: [
              SizedBox(
                width: 70,
                child: Text("Month $m", style: GoogleFonts.outfit(fontWeight: FontWeight.w800, fontSize: 13, color: AppColors.onSurface)),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Stack(
                      children: [
                        Container(height: 8, decoration: BoxDecoration(color: AppColors.surfaceHighest, borderRadius: BorderRadius.circular(10))),
                        AnimatedContainer(
                          duration: const Duration(seconds: 1),
                          height: 8, width: 150 * progress, // Approximation for progress bar
                          decoration: BoxDecoration(color: AppColors.accentEmerald, borderRadius: BorderRadius.circular(10)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text("$mP members paid", style: GoogleFonts.outfit(fontSize: 10, color: AppColors.onSurfaceVariant, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text("${(progress * 100).toInt()}%", style: GoogleFonts.outfit(fontWeight: FontWeight.w900, fontSize: 14, color: AppColors.accentEmerald)),
            ],
          );
        },
      ),
    );
  }

  Future<void> _sendReminder(String userId, String groupName, BuildContext context) async {
    await FirebaseFirestore.instance.collection('notifications').add({
      'userId': userId,
      'title': 'Payment Reminder 🔔',
      'message': 'Friendly Reminder: Please settle your committee payment for "$groupName". Your participation keeps the cycle moving!',
      'createdAt': FieldValue.serverTimestamp(),
      'isRead': false,
    });
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Reminder notification sent!"), backgroundColor: AppColors.primaryIndigo, behavior: SnackBarBehavior.floating));
    }
  }

  Future<void> _markPaid(DocumentReference ref, bool wasPaid, String uId, String groupName, BuildContext context) async {
    final batch = FirebaseFirestore.instance.batch();
    batch.update(ref, {
      'status': wasPaid ? 'pending' : 'paid', 
      'paidAt': wasPaid ? null : FieldValue.serverTimestamp(),
      'penaltyApplied': false // Clear penalty on verification
    });
    
    if (!wasPaid) {
      batch.set(FirebaseFirestore.instance.collection('notifications').doc(), {
        'userId': uId,
        'title': 'Payment Verified ✅',
        'message': 'The admin has verified your payment for "$groupName". Transaction successful.',
        'createdAt': FieldValue.serverTimestamp(),
        'isRead': false,
      });
    }
    await batch.commit();
  }

  Future<void> _createMissingPayment(String userId, String commId, int month, BuildContext context) async {
     await FirebaseFirestore.instance.collection('payments').add({
       'committeeId': commId, 'userId': userId, 'month': month, 'status': 'pending', 'amount': 0, 'createdAt': FieldValue.serverTimestamp(), 'penaltyApplied': false,
     });
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.group_work_rounded, size: 100, color: AppColors.onSurfaceVariant.withValues(alpha: 0.1)),
          const SizedBox(height: 24),
          Text("No Committees Found", style: GoogleFonts.outfit(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.onSurface)),
          const SizedBox(height: 12),
          const Text("Create a group to start tracking payments.", style: TextStyle(color: AppColors.onSurfaceVariant)),
          const SizedBox(height: 32),
          ElevatedButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ManageCommitteeScreen())),
                         style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryIndigo, padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 18), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                         child: const Text("Launch Group", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16))),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) => Text(title, style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.onSurface));
  String _format(dynamic n) => n.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');

  String _calculateTurnMonth(String startMonth, int position) {
    try {
      DateFormat format = DateFormat("MMMM yyyy");
      DateTime start = format.parse(startMonth);
      DateTime turn = DateTime(start.year, start.month + (position - 1));
      return format.format(turn);
    } catch (e) { return startMonth; }
  }

  Future<void> _deletePayment(DocumentReference ref, BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete Record?"),
        content: const Text("Are you sure? This will permanently wipe this payment record."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel")),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text("Delete", style: TextStyle(color: AppColors.accentRed))),
        ],
      ),
    );
    if (confirm == true) await ref.delete();
  }

  Future<void> _editPayment(DocumentReference ref, dynamic currentAmt, BuildContext context) async {
    final ctrl = TextEditingController(text: currentAmt.toString());
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Update Payment Amount"),
        content: TextField(controller: ctrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: "Revised Amount")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(onPressed: () { ref.update({'amount': int.tryParse(ctrl.text) ?? currentAmt}); Navigator.pop(ctx); }, child: const Text("Update")),
        ],
      ),
    );
  }
}

class MemberAnalyticsView extends StatelessWidget {
  final Map<String, dynamic> member;
  final String enrollmentId;

  const MemberAnalyticsView({super.key, required this.member, required this.enrollmentId});

  @override
  Widget build(BuildContext context) {
    final String uId = member['userId'] ?? "";
    final String cId = member['committeeId'] ?? "";

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text("${member['name']}'s Profile", style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: Colors.transparent, elevation: 0,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('payments')
            .where('userId', isEqualTo: uId)
            .where('committeeId', isEqualTo: cId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          final payments = snapshot.data?.docs ?? [];

          int paidCount = payments.where((p) => (p.data() as Map)['status'] == 'paid').length;
          int totalAmt = 0;
          for (var p in payments) {
             if ((p.data() as Map)['status'] == 'paid') totalAmt += ((p.data() as Map)['amount'] ?? 0) as int;
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildProfileHeader(paidCount, totalAmt),
                const SizedBox(height: 32),
                Text("Full Payment History", style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.onSurface)),
                const SizedBox(height: 16),
                if (payments.isEmpty) const Center(child: Text("No records found yet.")),
                ...payments.map((p) {
                   final d = p.data() as Map<String, dynamic>;
                   final isPaid = d['status'] == 'paid';
                   final date = d['paidAt'] != null ? DateFormat("d MMM, yyyy").format((d['paidAt'] as Timestamp).toDate()) : "N/A";
                   
                   return Container(
                     margin: const EdgeInsets.only(bottom: 12),
                     padding: const EdgeInsets.all(16),
                     decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppColors.surfaceHighest, width: 1.5)),
                     child: Row(
                       children: [
                         Container(
                           padding: const EdgeInsets.all(10),
                           decoration: BoxDecoration(color: (isPaid ? AppColors.accentEmerald : AppColors.accentRed).withValues(alpha: 0.1), shape: BoxShape.circle),
                           child: Icon(isPaid ? Icons.check_rounded : Icons.info_outline_rounded, color: isPaid ? AppColors.accentEmerald : AppColors.accentRed, size: 20),
                         ),
                         const SizedBox(width: 16),
                         Expanded(
                           child: Column(
                             crossAxisAlignment: CrossAxisAlignment.start,
                             children: [
                               Text("Cycle Month ${d['month']}", style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 14)),
                               Text(isPaid ? "Paid on $date" : "Unpaid / Pending", style: GoogleFonts.outfit(color: AppColors.onSurfaceVariant, fontSize: 11)),
                             ],
                           ),
                         ),
                         Text("Rs. ${d['amount'] ?? 0}", style: GoogleFonts.outfit(fontWeight: FontWeight.w900, color: AppColors.primaryIndigo)),
                       ],
                     ),
                   );
                }).toList(),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildProfileHeader(int count, int total) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(gradient: AppStyles.primaryGradient, borderRadius: BorderRadius.circular(28), boxShadow: [BoxShadow(color: AppColors.primaryIndigo.withValues(alpha: 0.3), blurRadius: 20, offset: const Offset(0, 10))]),
      child: Column(
        children: [
          if (member['photoUrl'] != null)
            CircleAvatar(radius: 35, backgroundImage: NetworkImage(member['photoUrl']), backgroundColor: Colors.white24)
          else
            const CircleAvatar(radius: 35, backgroundColor: Colors.white24, child: Icon(Icons.person_rounded, color: Colors.white, size: 40)),
          const SizedBox(height: 16),
          Text(member['name'] ?? "Member", style: GoogleFonts.outfit(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
          Text("Member Position: #${member['position']}", style: GoogleFonts.outfit(color: Colors.white70, fontSize: 12)),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStat("Months Paid", "$count"),
              _buildStat("Contribution", "Rs. $total"),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildStat(String l, String v) => Column(children: [Text(l, style: GoogleFonts.outfit(color: Colors.white60, fontSize: 10)), Text(v, style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16))]);
}

