import 'package:cloud_firestore/cloud_firestore.dart';

class AppUser {
  final String uid;
  final String name;
  final String email;
  final String phone;
  final String idNumber;
  final String role;
  final bool active;
  final String? teamId;
  final DateTime? createdAt;

  const AppUser({
    required this.uid,
    required this.name,
    required this.email,
    required this.phone,
    required this.idNumber,
    required this.role,
    required this.active,
    this.teamId,
    this.createdAt,
  });

  bool get isSecurity => role == 'security';
  bool get isAdmin => role == 'admin';

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return AppUser(
      uid: doc.id,
      name: d['name'] ?? '',
      email: d['email'] ?? '',
      phone: d['phone'] ?? '',
      idNumber: d['idNumber'] ?? '',
      role: d['role'] ?? 'student',
      active: d['active'] ?? true,
      teamId: d['teamId'],
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'email': email,
        'phone': phone,
        'idNumber': idNumber,
        'role': role,
        'active': active,
        'teamId': teamId,
      };
}
