class AppUser {
  final String uid;
  final String name;
  final String email;
  final String role; // ADMIN, CO-ADMIN, MEMBER
  final String? joinedCommitteeId;
  final String? photoUrl;
  final String? fcmToken;

  AppUser({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    this.joinedCommitteeId,
    this.photoUrl,
    this.fcmToken,
  });

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'role': role,
      'joinedCommitteeId': joinedCommitteeId,
      'photoUrl': photoUrl,
      'fcmToken': fcmToken,
    };
  }

  factory AppUser.fromMap(Map<String, dynamic> map) {
    return AppUser(
      uid: map['uid'] ?? '',
      name: map['name'] ?? '',
      email: map['email'] ?? '',
      role: map['role'] ?? 'MEMBER',
      joinedCommitteeId: map['joinedCommitteeId'],
      photoUrl: map['photoUrl'],
      fcmToken: map['fcmToken'],
    );
  }
}
