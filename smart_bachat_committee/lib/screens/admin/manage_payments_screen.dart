import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/constants/app_styles.dart';

class ManagePaymentsScreen extends StatefulWidget {
  const ManagePaymentsScreen({super.key});

  @override
  State<ManagePaymentsScreen> createState() => _ManagePaymentsScreenState();
}

class _ManagePaymentsScreenState extends State<ManagePaymentsScreen> {
  String? selectedUserId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Manage Payments", style: AppStyles.headlineSmall),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.onSurface),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Column(
        children: [
          _buildUserSelector(),
          Expanded(
            child: selectedUserId == null 
               ? const Center(child: Text("Please select a user to view payments."))
               : _buildPaymentList(),
          ),
        ],
      ),
    );
  }

  Widget _buildUserSelector() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('members').snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox.shrink();
        final members = snapshot.data!.docs;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: DropdownButtonFormField<String>(
            decoration: InputDecoration(
              filled: true,
              fillColor: AppColors.surfaceContainer,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              hintText: "Select User to Manage Payments",
            ),
            initialValue: selectedUserId,
            items: members.map((doc) {
              final data = doc.data() as Map<String, dynamic>;
              return DropdownMenuItem<String>(
                value: data['userId'] as String?,
                child: Text(data['name'] ?? 'Unknown User'),
              );
            }).toList(),
            onChanged: (val) => setState(() => selectedUserId = val),
          ),
        );
      },
    );
  }

  Widget _buildPaymentList() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('payments')
          .where('userId', isEqualTo: selectedUserId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        var payments = snapshot.data?.docs ?? [];
        if (payments.isEmpty) {
          return const Center(child: Text("No payment records found for this user."));
        }
        
        // Sorting locally since we are using 'where' filter which requires composite index if combined with orderBy in firestore.
        final sortedPayments = payments.toList()
          ..sort((a, b) => ((a.data() as Map)['month'] as int).compareTo((b.data() as Map)['month'] as int));

        return ListView.builder(
          itemCount: sortedPayments.length,
          padding: const EdgeInsets.all(24),
          itemBuilder: (context, index) {
            final doc = sortedPayments[index];
            final data = doc.data() as Map<String, dynamic>;
            final isPaid = data['status'] == 'paid';
            
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: AppStyles.glassCard,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: (isPaid ? AppColors.accentEmerald : Colors.orangeAccent).withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isPaid ? Icons.check : Icons.priority_high,
                      color: isPaid ? AppColors.accentEmerald : Colors.orangeAccent,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("${data['memberName'] ?? 'Unknown'}", style: AppStyles.bodyMedium.copyWith(fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
                        Text("Month ${data['month']} - ${data['amount']} PKR", style: AppStyles.labelSmall),
                        if (isPaid && data['paidAt'] != null)
                          Text("Paid on: ${(data['paidAt'] as Timestamp).toDate().toString().split(' ')[0]}", style: AppStyles.labelSmall.copyWith(fontSize: 10, color: AppColors.accentEmerald)),
                      ],
                    ),
                  ),
                  TextButton(
                     onPressed: () => _updatePaymentStatus(doc.reference, data, !isPaid),
                     child: Text(isPaid ? "Mark Unpaid" : "Mark Paid", 
                          style: TextStyle(color: isPaid ? Colors.orangeAccent : AppColors.accentEmerald)),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _updatePaymentStatus(DocumentReference docRef, Map<String, dynamic> paymentData, bool markAsPaid) async {
    final batch = FirebaseFirestore.instance.batch();
    
    batch.update(docRef, {
      'status': markAsPaid ? 'paid' : 'pending',
      'paidAt': markAsPaid ? FieldValue.serverTimestamp() : null,
    });

    if (markAsPaid) {
      final notifRef = FirebaseFirestore.instance.collection('notifications').doc();
      batch.set(notifRef, {
        'userId': paymentData['userId'],
        'title': 'Payment Received',
        'message': 'You have successfully paid Month ${paymentData['month']} payment.',
        'createdAt': FieldValue.serverTimestamp(),
        'isRead': false,
      });
    }

    await batch.commit();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(markAsPaid ? "Payment marked as paid & notification sent" : "Payment reverted to pending")));
    }
  }
}
