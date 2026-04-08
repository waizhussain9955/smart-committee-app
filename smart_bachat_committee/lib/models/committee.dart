import 'package:cloud_firestore/cloud_firestore.dart';

class Committee {
  final String id;
  final String title;
  final int totalMembers;
  final double monthlyContribution;
  final double totalPool;
  final int durationMonths;
  final double finePerDay;
  final String adminUid;
  final List<String> coAdminUids;
  final DateTime createdAt;

  Committee({
    required this.id,
    required this.title,
    this.totalMembers = 15,
    this.monthlyContribution = 20000.0,
    this.totalPool = 300000.0,
    this.durationMonths = 15,
    this.finePerDay = 100.0,
    required this.adminUid,
    this.coAdminUids = const [],
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'totalMembers': totalMembers,
      'monthlyContribution': monthlyContribution,
      'totalPool': totalPool,
      'durationMonths': durationMonths,
      'finePerDay': finePerDay,
      'adminUid': adminUid,
      'coAdminUids': coAdminUids,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  factory Committee.fromMap(Map<String, dynamic> map) {
    return Committee(
      id: map['id'] ?? '',
      title: map['title'] ?? '',
      totalMembers: map['totalMembers'] ?? 15,
      monthlyContribution: (map['monthlyContribution'] ?? 20000.0).toDouble(),
      totalPool: (map['totalPool'] ?? 300000.0).toDouble(),
      durationMonths: map['durationMonths'] ?? 15,
      finePerDay: (map['finePerDay'] ?? 100.0).toDouble(),
      adminUid: map['adminUid'] ?? '',
      coAdminUids: List<String>.from(map['coAdminUids'] ?? []),
      createdAt: (map['createdAt'] as Timestamp).toDate(),
    );
  }
}
