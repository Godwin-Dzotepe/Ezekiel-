import '../models/app_user.dart';

/// Holds the signed-in user's profile so services can stamp records with it.
/// The AuthGate keeps it up to date from the live Firestore profile.
class Session {
  Session._();
  static AppUser? user;
}
