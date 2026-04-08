import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:rxdart/rxdart.dart';
import '../../core/constants/app_styles.dart';

class ManageCommitteeScreen extends StatefulWidget {
  const ManageCommitteeScreen({super.key});

  @override
  State<ManageCommitteeScreen> createState() => _ManageCommitteeScreenState();
}

class _ManageCommitteeScreenState extends State<ManageCommitteeScreen> {
  final _committeeNameCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _membersCtrl = TextEditingController();
  final _monthCtrl = TextEditingController();
  final _positionCtrl = TextEditingController();
  
  String? _selectedCommitteeId;
  String? _selectedUserId;
  Map<String, dynamic>? _selectedUserObj;
  bool _isWorking = false;
  bool _isEditing = false;
  String? _editingId;

  Future<void> _upsertCommittee() async {
    if (_committeeNameCtrl.text.isEmpty || _amountCtrl.text.isEmpty || _membersCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("All fields are required")));
      return;
    }
    setState(() => _isWorking = true);
    try {
      final String finalStartMonth = _monthCtrl.text.isEmpty ? DateFormat("MMMM yyyy").format(DateTime.now()) : _monthCtrl.text;
      
      final data = {
        'name': _committeeNameCtrl.text,
        'totalMembers': int.tryParse(_membersCtrl.text) ?? 10,
        'monthlyAmount': int.tryParse(_amountCtrl.text) ?? 0,
        'startMonth': finalStartMonth,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (_isEditing && _editingId != null) {
        await FirebaseFirestore.instance.collection('committees').doc(_editingId).update(data);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Committee Updated! ✏️"), backgroundColor: AppColors.primaryIndigo));
      } else {
        data['createdAt'] = FieldValue.serverTimestamp();
        await FirebaseFirestore.instance.collection('committees').add(data);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Committee Created! ✨"), backgroundColor: AppColors.accentEmerald));
      }
      
      _resetForm();
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  void _resetForm() {
    _committeeNameCtrl.clear();
    _amountCtrl.clear();
    _membersCtrl.clear();
    _monthCtrl.clear();
    _isEditing = false;
    _editingId = null;
    setState(() {});
  }

  void _editCommittee(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    _committeeNameCtrl.text = data['name'] ?? "";
    _amountCtrl.text = (data['monthlyAmount'] ?? 0).toString();
    _membersCtrl.text = (data['totalMembers'] ?? 0).toString();
    _monthCtrl.text = data['startMonth'] ?? "";
    _editingId = doc.id;
    _isEditing = true;
    setState(() {});
  }

  Future<void> _deleteCommittee(String id, String name) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Delete Committee?", style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
        content: Text("Are you sure you want to delete '$name'? This will also delete all associated members and payments across the system. This cannot be undone."),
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
        
        // 1. Delete Committee
        batch.delete(FirebaseFirestore.instance.collection('committees').doc(id));
        
        // 2. Delete Members
        final members = await FirebaseFirestore.instance.collection('committee_members').where('committeeId', isEqualTo: id).get();
        for (var doc in members.docs) batch.delete(doc.reference);
        
        // 3. Delete Payments
        final payments = await FirebaseFirestore.instance.collection('payments').where('committeeId', isEqualTo: id).get();
        for (var doc in payments.docs) batch.delete(doc.reference);
        
        await batch.commit();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Committee & related data wiped! 🧹"), backgroundColor: Colors.black));
      } finally {
        if (mounted) setState(() => _isWorking = false);
      }
    }
  }

  String _calculateTurnMonth(String startMonth, int position) {
    try {
      DateFormat format = DateFormat("MMMM yyyy");
      DateTime start = format.parse(startMonth);
      DateTime turn = DateTime(start.year, start.month + (position - 1));
      return format.format(turn);
    } catch (e) {
      return startMonth;
    }
  }

  Future<void> _addMemberToCommittee(Map<String, dynamic> committee) async {
    if (_selectedUserId == null || _positionCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Select user and position")));
      return;
    }
    setState(() => _isWorking = true);
    
    try {
      final int position = int.tryParse(_positionCtrl.text) ?? 1;
      final String assignedMonth = _calculateTurnMonth(committee['startMonth'] ?? 'April 2026', position);

      final batch = FirebaseFirestore.instance.batch();
      final memberRef = FirebaseFirestore.instance.collection('committee_members').doc();
      batch.set(memberRef, {
        'name': _selectedUserObj?['name'] ?? 'Unknown',
        'email': _selectedUserObj?['email'] ?? 'Unknown',
        'userId': _selectedUserId,
        'committeeId': committee['id'],
        'position': position,
        'assignedMonth': assignedMonth,
        'photoUrl': _selectedUserObj?['photoUrl'],
        'role': 'user',
        'addedAt': FieldValue.serverTimestamp(),
      });

      final totalMonths = committee['totalMembers'] as int;
      final startMonthStr = committee['startMonth'] ?? DateFormat("MMMM yyyy").format(DateTime.now());
      DateFormat format = DateFormat("MMMM yyyy");
      DateTime startDate = format.parse(startMonthStr);

      for (int i = 0; i < totalMonths; i++) {
        final paymentDate = DateTime(startDate.year, startDate.month + i, 1);
        final paymentMonthName = format.format(paymentDate);
        
        final paymentRef = FirebaseFirestore.instance.collection('payments').doc();
        batch.set(paymentRef, {
          'userId': _selectedUserId,
          'memberName': _selectedUserObj?['name'] ?? 'Unknown',
          'memberEmail': _selectedUserObj?['email'] ?? 'Unknown',
          'committeeId': committee['id'],
          'month': i + 1,
          'monthName': paymentMonthName,
          'amount': committee['monthlyAmount'],
          'status': 'pending',
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();
      _positionCtrl.clear();
      setState(() { _selectedUserId = null; _selectedUserObj = null; });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Member Added & Payment Schedule Set! ✅"), backgroundColor: AppColors.accentEmerald));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: AppColors.accentRed));
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  Future<void> _removeMember(String memberDocId, String userId, String committeeId) async {
    setState(() => _isWorking = true);
    try {
      final batch = FirebaseFirestore.instance.batch();
      batch.delete(FirebaseFirestore.instance.collection('committee_members').doc(memberDocId));
      
      final payments = await FirebaseFirestore.instance.collection('payments')
          .where('userId', isEqualTo: userId)
          .where('committeeId', isEqualTo: committeeId)
          .get();
      
      for (var d in payments.docs) batch.delete(d.reference);
      
      await batch.commit();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Member & Payment Schedule Removed! 🗑️"), backgroundColor: AppColors.accentRed));
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text("Committee Hub", style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.onSurface)),
        backgroundColor: Colors.transparent, elevation: 0, centerTitle: true,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.onSurface, size: 20), onPressed: () => Navigator.pop(context)),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('committees').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          final committees = snapshot.data!.docs;
          
          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionHeader(_isEditing ? "Edit Committee" : "New Committee", "Configure your bachat cycle"),
                const SizedBox(height: 16),
                _buildUpsertForm(),
                const SizedBox(height: 48),
                
                _buildSectionHeader("Existing Committees", "Manage and update cycles"),
                const SizedBox(height: 16),
                if (committees.isEmpty) _buildNoDataPlaceholder("No committees found")
                else _buildCommitteeList(committees),
                
                const SizedBox(height: 48),
                if (committees.isNotEmpty) ...[
                  _buildSectionHeader("Assign Members", "Add accounts and set positions"),
                  const SizedBox(height: 16),
                  _buildCommitteeSelector(committees),
                  if (_selectedCommitteeId != null) ...[
                    const SizedBox(height: 16),
                    _buildCommitteeManagementArea(committees.firstWhere((c) => c.id == _selectedCommitteeId)),
                  ],
                ]
              ],
            ),
          );
        }
      ),
    );
  }

  Widget _buildCommitteeList(List<QueryDocumentSnapshot> committees) {
    return ListView.separated(
      shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
      itemCount: committees.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, i) {
        final c = committees[i].data() as Map<String, dynamic>;
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: AppColors.surfaceHighest, width: 1.5)),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c['name'] ?? "Cycle", style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16)),
                    Text("Rs. ${c['monthlyAmount']} / Month • ${c['totalMembers']} Slots", style: GoogleFonts.outfit(fontSize: 12, color: AppColors.onSurfaceVariant)),
                  ],
                ),
              ),
              IconButton(onPressed: () => _editCommittee(committees[i]), icon: const Icon(Icons.edit_note_rounded, color: AppColors.primaryIndigo)),
              IconButton(onPressed: () => _deleteCommittee(committees[i].id, c['name'] ?? ""), icon: const Icon(Icons.delete_sweep_rounded, color: AppColors.accentRed)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSectionHeader(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.onSurface)),
        Text(subtitle, style: GoogleFonts.outfit(fontSize: 13, color: AppColors.onSurfaceVariant, fontWeight: FontWeight.w500)),
      ],
    );
  }

  Widget _buildUpsertForm() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: AppColors.surfaceHighest, width: 1)),
      child: Column(
        children: [
          _buildField(_committeeNameCtrl, "Committee Name", Icons.badge_rounded),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _buildField(_membersCtrl, "Total Slots", Icons.person_add_alt_1_rounded, isNumber: true)),
              const SizedBox(width: 16),
              Expanded(child: _buildField(_amountCtrl, "Monthly Amt", Icons.payments_rounded, isNumber: true)),
            ],
          ),
          const SizedBox(height: 16),
          _buildMonthPickerField(),
          const SizedBox(height: 24),
          Row(
            children: [
              if (_isEditing) ...[
                Expanded(child: OutlinedButton(onPressed: _resetForm, style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), child: const Text("Cancel"))),
                const SizedBox(width: 12),
              ],
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: _isWorking ? null : _upsertCommittee,
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryIndigo, minimumSize: const Size(0, 56), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), elevation: 0),
                  child: _isWorking ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) 
                  : Text(_isEditing ? "Update Cycle" : "Create Committee", style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                ),
              ),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildMonthPickerField() {
    return TextField(
      controller: _monthCtrl, readOnly: true,
      onTap: () async {
        final date = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2024), lastDate: DateTime(2030));
        if (date != null) _monthCtrl.text = DateFormat("MMMM yyyy").format(date);
      },
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.calendar_month_rounded, color: AppColors.onSurfaceVariant, size: 20),
        labelText: "Start Cycle", hintText: "Select Month",
        labelStyle: GoogleFonts.outfit(color: AppColors.onSurfaceVariant, fontSize: 13, fontWeight: FontWeight.w500),
        filled: true, fillColor: AppColors.surfaceHighest.withValues(alpha: 0.05),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: AppColors.surfaceHighest, width: 1)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: AppColors.surfaceHighest, width: 1)),
      ),
    );
  }

  Widget _buildCommitteeSelector(List<QueryDocumentSnapshot> committees) {
    return DropdownButtonFormField<String>(
      initialValue: _selectedCommitteeId,
      hint: Text("Select Target Committee", style: GoogleFonts.outfit(color: AppColors.onSurfaceVariant, fontSize: 14)),
      dropdownColor: Colors.white,
      items: committees.map((doc) => DropdownMenuItem<String>(value: doc.id, child: Text(doc['name'] ?? "Unnamed", style: GoogleFonts.outfit(color: AppColors.onSurface, fontWeight: FontWeight.bold)))).toList(),
      onChanged: (val) => setState(() => _selectedCommitteeId = val),
      decoration: InputDecoration(filled: true, fillColor: Colors.white, contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: AppColors.surfaceHighest, width: 1)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: AppColors.surfaceHighest, width: 1))),
    );
  }

  Widget _buildCommitteeManagementArea(DocumentSnapshot committeeDoc) {
    final committee = committeeDoc.data() as Map<String, dynamic>;
    committee['id'] = committeeDoc.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(color: AppColors.surfaceHighest.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(24), border: Border.all(color: AppColors.surfaceHighest, width: 1)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Member Enrollment", style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 16),
              StreamBuilder<List<QuerySnapshot>>(
                stream: Rx.combineLatest2(
                  FirebaseFirestore.instance.collection('users').snapshots(),
                  FirebaseFirestore.instance.collection('admins').snapshots(),
                  (a, b) => [a, b],
                ),
                builder: (context, multiSnap) {
                  if (!multiSnap.hasData) return const LinearProgressIndicator();
                  final users = multiSnap.data![0].docs;
                  final admins = multiSnap.data![1].docs;
                  final allAccounts = [...users, ...admins];

                  if (allAccounts.isEmpty) {
                    return Text("No registered users found. Have they signed in yet?", style: GoogleFonts.outfit(color: AppColors.accentRed, fontSize: 12));
                  }

                  return DropdownButtonFormField<String>(
                    initialValue: _selectedUserId, hint: Text("Choose Account", style: GoogleFonts.outfit(color: AppColors.onSurfaceVariant, fontSize: 13)),
                    dropdownColor: Colors.white,
                    isExpanded: true,
                    items: allAccounts.map((u) {
                      final uData = u.data() as Map<String, dynamic>;
                      final bool isAdm = uData['role'] == 'admin' || uData['role'] == 'co-admin' || u.reference.parent.id == 'admins';
                      return DropdownMenuItem<String>(
                        value: u.id, 
                        child: Row(
                          children: [
                            if (uData['photoUrl'] != null)
                              CircleAvatar(radius: 12, backgroundImage: NetworkImage(uData['photoUrl']), backgroundColor: Colors.transparent)
                            else
                              Icon(isAdm ? Icons.shield_rounded : Icons.account_circle, size: 24, color: isAdm ? AppColors.primaryIndigo : AppColors.onSurfaceVariant),
                            const SizedBox(width: 12),
                            Expanded(child: Text("${uData['name'] ?? uData['email']} ${isAdm ? '(Admin)' : ''}", style: GoogleFonts.outfit(color: AppColors.onSurface, fontSize: 13), overflow: TextOverflow.ellipsis)),
                          ],
                        ),
                        onTap: () {
                          _selectedUserObj = uData;
                          if (isAdm && _selectedUserObj!['role'] == null) _selectedUserObj!['role'] = 'admin';
                        },
                      );
                    }).toList(),
                    onChanged: (val) => setState(() => _selectedUserId = val),
                    decoration: InputDecoration(filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
                  );
                }
              ),
              const SizedBox(height: 12),
              _buildField(_positionCtrl, "Bachat Turn Number", Icons.format_list_numbered_rounded, isNumber: true),
              const SizedBox(height: 20),
              ElevatedButton(onPressed: _isWorking ? null : () => _addMemberToCommittee(committee), style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryIndigo.withValues(alpha: 0.1), minimumSize: const Size(double.infinity, 50), elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), child: Text("Register Member", style: GoogleFonts.outfit(color: AppColors.primaryIndigo, fontWeight: FontWeight.bold))),
            ],
          ),
        ),
        const SizedBox(height: 40),
        _buildSectionHeader("Current Enrollment", "List of all group members"),
        const SizedBox(height: 16),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('committee_members').where('committeeId', isEqualTo: committee['id']).snapshots(),
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
            final members = snap.data!.docs;
            if (members.isEmpty) return _buildNoDataPlaceholder("No enrollments yet");
            
            return ListView.separated(
              shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
              itemCount: members.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final memDoc = members[index];
                final mem = memDoc.data() as Map<String, dynamic>;
                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppColors.surfaceHighest)),
                  child: ListTile(
                    dense: true,
                    leading: mem['photoUrl'] != null 
                      ? CircleAvatar(radius: 20, backgroundImage: NetworkImage(mem['photoUrl']), backgroundColor: AppColors.surfaceHighest)
                      : Container(width: 48, height: 48, decoration: BoxDecoration(color: AppColors.primaryIndigo.withValues(alpha: 0.05), shape: BoxShape.circle), child: const Icon(Icons.person_outline_rounded, color: AppColors.primaryIndigo, size: 24)),
                    title: Text(mem['name'] ?? "Anonymous", style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16)),
                    subtitle: Text(mem['assignedMonth'] ?? "TBD", style: GoogleFonts.outfit(fontSize: 11, color: AppColors.onSurfaceVariant)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text("#${mem['position']}", style: GoogleFonts.outfit(fontWeight: FontWeight.w900, color: AppColors.accentGold, fontSize: 18)),
                        const SizedBox(width: 8),
                        IconButton(onPressed: () => _removeMember(memDoc.id, mem['userId'], committee['id']), icon: const Icon(Icons.remove_circle_outline_rounded, color: AppColors.accentRed, size: 20)),
                      ],
                    ),
                  ),
                );
              }
            );
          }
        ),
      ],
    );
  }

  Widget _buildField(TextEditingController controller, String label, IconData icon, {bool isNumber = false}) {
    return TextField(
      controller: controller, keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      style: GoogleFonts.outfit(color: AppColors.onSurface, fontWeight: FontWeight.w600, fontSize: 14),
      decoration: InputDecoration(prefixIcon: Icon(icon, color: AppColors.onSurfaceVariant, size: 20), labelText: label, labelStyle: GoogleFonts.outfit(color: AppColors.onSurfaceVariant, fontSize: 13, fontWeight: FontWeight.w500), filled: true, fillColor: AppColors.surfaceHighest.withValues(alpha: 0.05), contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16), border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: AppColors.surfaceHighest, width: 1)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: AppColors.surfaceHighest, width: 1))),
    );
  }

  Widget _buildNoDataPlaceholder(String text) {
    return Container(
      width: double.infinity, padding: const EdgeInsets.all(48),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: AppColors.surfaceHighest)),
      child: Column(children: [Icon(Icons.layers_clear_rounded, color: AppColors.onSurfaceVariant.withValues(alpha: 0.2), size: 64), const SizedBox(height: 16), Text(text, style: GoogleFonts.outfit(color: AppColors.onSurfaceVariant, fontSize: 14, fontWeight: FontWeight.w600))]),
    );
  }
}
