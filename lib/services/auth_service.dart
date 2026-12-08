import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../core/constants.dart';
import '../models/app_user.dart';
import 'audit_service.dart';
import 'backend.dart';
import 'demo_data.dart';
import 'session.dart';

class AuthException implements Exception {
  final String message;
  AuthException(this.message);
  @override
  String toString() => message;
}

/// Authentication with student/staff ID verification (requirement 4.2.1).
///
/// In live mode this uses Firebase Authentication (passwords are stored
/// hashed by Firebase). In demo mode a small in-memory account list is used.
class AuthService {
  static FirebaseAuth get _auth => FirebaseAuth.instance;
  static FirebaseFirestore get _db => Backend.db;

  // ------------------------------------------------------------ demo auth
  static final Map<String, ({String uid, String password})> _demoAccounts = {
    for (final a in DemoData.accounts) a.email: (uid: a.uid, password: a.password),
  };
  static final _demoState = StreamController<String?>.broadcast();
  static String? _demoUid;

  static Future<String> _demoSignIn(String email, String password) async {
    final acc = _demoAccounts[email.trim().toLowerCase()];
    if (acc == null || acc.password != password) throw AuthException('Incorrect email or password.');
    return acc.uid;
  }

  static void _demoSetUser(String? uid) {
    _demoUid = uid;
    _demoState.add(uid);
  }

  // ------------------------------------------------------------ state
  /// Emits the signed-in user's id, or null when signed out.
  static Stream<String?> authChanges() {
    if (Backend.demo) {
      // Emit the current value first, then changes.
      final c = StreamController<String?>();
      c.add(_demoUid);
      final sub = _demoState.stream.listen(c.add);
      c.onCancel = () => sub.cancel();
      return c.stream;
    }
    return _auth.authStateChanges().map((u) => u?.uid);
  }

  static Stream<AppUser?> profile(String uid) => _db
      .collection(Col.users)
      .doc(uid)
      .snapshots()
      .map((d) => d.exists ? AppUser.fromDoc(d) : null);

  static String _friendly(FirebaseAuthException e) => switch (e.code) {
        'invalid-email' => 'The email address is not valid.',
        'user-disabled' => 'This account has been disabled.',
        'user-not-found' || 'wrong-password' || 'invalid-credential' => 'Incorrect email or password.',
        'email-already-in-use' => 'An account already exists for this email.',
        'weak-password' => 'Password must be at least 6 characters.',
        'requires-recent-login' => 'Please log out and log in again, then retry.',
        'network-request-failed' => 'No internet connection.',
        _ => e.message ?? 'Authentication failed.',
      };

  static Future<void> _signOutRaw() async {
    if (Backend.demo) {
      _demoSetUser(null);
    } else {
      await _auth.signOut();
    }
  }

  /// Logs in and checks that the account is active.
  /// When [requireRoles] is given, only those roles may sign in (used by the web dashboard).
  static Future<AppUser> login(String email, String password, {List<String>? requireRoles}) async {
    try {
      final uid = Backend.demo
          ? await _demoSignIn(email, password)
          : (await _auth.signInWithEmailAndPassword(email: email.trim(), password: password)).user!.uid;
      final doc = await _db.collection(Col.users).doc(uid).get();
      if (!doc.exists) {
        await _signOutRaw();
        throw AuthException('No profile found for this account. Contact the administrator.');
      }
      final user = AppUser.fromDoc(doc);
      if (!user.active) {
        await _signOutRaw();
        throw AuthException('Your account has been deactivated. Contact campus security.');
      }
      if (requireRoles != null && !requireRoles.contains(user.role)) {
        await _signOutRaw();
        throw AuthException('This dashboard is for administrators and security officers only.');
      }
      Session.user = user;
      if (Backend.demo) _demoSetUser(uid);
      await AuditService.log('login', '${user.name} signed in');
      return user;
    } on FirebaseAuthException catch (e) {
      throw AuthException(_friendly(e));
    }
  }

  /// Registers a student or staff member. The ID number must exist in the
  /// university ID registry (uploaded by the admin) and must not be used yet.
  static Future<void> registerWithId({
    required String idNumber,
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    final id = idNumber.trim().toUpperCase();
    final mail = email.trim().toLowerCase();
    String uid;
    UserCredential? cred;
    if (Backend.demo) {
      if (_demoAccounts.containsKey(mail)) throw AuthException('An account already exists for this email.');
      uid = 'demo-${DateTime.now().millisecondsSinceEpoch}';
    } else {
      try {
        cred = await _auth.createUserWithEmailAndPassword(email: mail, password: password);
        uid = cred.user!.uid;
      } on FirebaseAuthException catch (e) {
        throw AuthException(_friendly(e));
      }
    }
    try {
      final reg = await _db.collection(Col.idRegistry).doc(id).get();
      if (!reg.exists) {
        throw AuthException('ID number $id is not in the university records.');
      }
      final claimedBy = reg.data()?['claimedBy'];
      if (claimedBy != null && claimedBy != uid) {
        throw AuthException('ID number $id is already linked to another account.');
      }
      final role = reg.data()?['role'] ?? Roles.student;
      final batch = _db.batch();
      batch.set(_db.collection(Col.users).doc(uid), {
        'name': name.trim(),
        'email': mail,
        'phone': phone.trim(),
        'idNumber': id,
        'role': role,
        'active': true,
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.update(_db.collection(Col.idRegistry).doc(id), {'claimedBy': uid});
      await batch.commit();
      if (Backend.demo) {
        _demoAccounts[mail] = (uid: uid, password: password);
        _demoSetUser(uid);
      } else {
        await cred!.user!.updateDisplayName(name.trim());
      }
    } catch (e) {
      // Roll back the auth account so the person can try again.
      if (cred != null) {
        try {
          await cred.user!.delete();
        } catch (_) {}
      }
      await _signOutRaw();
      if (e is AuthException) rethrow;
      throw AuthException('Registration failed: $e');
    }
  }

  static Future<void> sendPasswordReset(String email) async {
    if (Backend.demo) return; // nothing to send in demo mode
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw AuthException(_friendly(e));
    }
  }

  static Future<void> changePassword(String current, String newPassword) async {
    if (Backend.demo) {
      final u = Session.user;
      final entry = _demoAccounts.entries.where((e) => e.value.uid == u?.uid).firstOrNull;
      if (entry == null || entry.value.password != current) throw AuthException('Current password is incorrect.');
      _demoAccounts[entry.key] = (uid: entry.value.uid, password: newPassword);
      await AuditService.log('password_change', '${u?.name} changed their password');
      return;
    }
    final user = _auth.currentUser;
    if (user == null || user.email == null) throw AuthException('Not signed in.');
    try {
      await user.reauthenticateWithCredential(EmailAuthProvider.credential(email: user.email!, password: current));
      await user.updatePassword(newPassword);
      await AuditService.log('password_change', '${Session.user?.name} changed their password');
    } on FirebaseAuthException catch (e) {
      throw AuthException(_friendly(e));
    }
  }

  static Future<void> logout() async {
    await AuditService.log('logout', '${Session.user?.name} signed out');
    Session.user = null;
    await _signOutRaw();
  }

  /// Admin creates an account (security officers, visitors, other admins).
  /// Uses a secondary Firebase app so the admin stays signed in.
  static Future<void> adminCreateUser({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String role,
    String idNumber = '',
  }) async {
    final mail = email.trim().toLowerCase();
    final profile = {
      'name': name.trim(),
      'email': mail,
      'phone': phone.trim(),
      'idNumber': idNumber.trim().toUpperCase(),
      'role': role,
      'active': true,
      'createdAt': FieldValue.serverTimestamp(),
      'createdBy': Session.user?.uid,
    };
    if (Backend.demo) {
      if (_demoAccounts.containsKey(mail)) throw AuthException('An account already exists for this email.');
      final uid = 'demo-${DateTime.now().millisecondsSinceEpoch}';
      await _db.collection(Col.users).doc(uid).set(profile);
      _demoAccounts[mail] = (uid: uid, password: password);
      await AuditService.log('user_create', 'Created ${Roles.label(role)} account for $name ($mail)');
      return;
    }
    final secondary = await Firebase.initializeApp(
      name: 'admin-create-${DateTime.now().millisecondsSinceEpoch}',
      options: Firebase.app().options,
    );
    try {
      final secAuth = FirebaseAuth.instanceFor(app: secondary);
      final cred = await secAuth.createUserWithEmailAndPassword(email: mail, password: password);
      await _db.collection(Col.users).doc(cred.user!.uid).set(profile);
      await secAuth.signOut();
      await AuditService.log('user_create', 'Created ${Roles.label(role)} account for $name ($mail)');
    } on FirebaseAuthException catch (e) {
      throw AuthException(_friendly(e));
    } finally {
      await secondary.delete();
    }
  }
}
