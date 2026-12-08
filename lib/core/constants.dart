import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

/// Name shown across the app and the admin dashboard.
const String kAppName = 'VVU Campus Safety';

/// Valley View University, Oyibi campus (approximate centre).
const LatLng kCampusCenter = LatLng(5.7956, -0.1239);

/// Default campus security phone number (admin can change it in Settings).
const String kDefaultSecurityPhone = '+233000000000';

/// User roles.
class Roles {
  static const student = 'student';
  static const staff = 'staff';
  static const visitor = 'visitor';
  static const security = 'security';
  static const admin = 'admin';

  static const all = [student, staff, visitor, security, admin];

  static String label(String role) => switch (role) {
        student => 'Student',
        staff => 'Staff',
        visitor => 'Visitor',
        security => 'Security Officer',
        admin => 'Administrator',
        _ => role,
      };
}

/// Incident kinds: a one-touch SOS or a normal incident report.
class IncidentKind {
  static const sos = 'sos';
  static const report = 'report';
}

/// Incident life-cycle.
class IncidentStatus {
  static const pending = 'pending';
  static const assigned = 'assigned';
  static const inProgress = 'in_progress';
  static const resolved = 'resolved';

  static const all = [pending, assigned, inProgress, resolved];

  static String label(String s) => switch (s) {
        pending => 'Pending',
        assigned => 'Assigned',
        inProgress => 'In progress',
        resolved => 'Resolved',
        _ => s,
      };

  static Color color(String s) => switch (s) {
        pending => const Color(0xFFD32F2F),
        assigned => const Color(0xFFF57C00),
        inProgress => const Color(0xFF1976D2),
        resolved => const Color(0xFF388E3C),
        _ => Colors.grey,
      };
}

/// Incident categories offered when reporting.
class IncidentCategory {
  static const all = [
    'Theft',
    'Assault',
    'Harassment',
    'Medical emergency',
    'Fire outbreak',
    'Accident',
    'Suspicious activity',
    'Unauthorized entry',
    'Other',
  ];
  static const sos = 'SOS emergency';
}

/// Firestore collection names.
class Col {
  static const users = 'users';
  static const idRegistry = 'id_registry';
  static const incidents = 'incidents';
  static const updates = 'updates';
  static const contacts = 'contacts';
  static const notifications = 'notifications';
  static const teams = 'teams';
  static const auditLogs = 'audit_logs';
  static const settings = 'settings';
}
