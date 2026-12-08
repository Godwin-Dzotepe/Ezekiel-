import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../firebase_options.dart';
import 'demo_data.dart';

/// Chooses the data source when the app starts.
///
/// * **Live mode** – `lib/firebase_options.dart` has been generated with
///   `flutterfire configure`: the app uses the real Firebase project.
/// * **Demo mode** – Firebase is not configured yet: the app runs on an
///   in-memory database filled with sample data so every screen can be
///   tried out. Demo data is reset every time the app restarts.
class Backend {
  Backend._();

  static bool demo = false;
  static late FirebaseFirestore db;
  static FirebaseStorage? storage;

  static Future<void> init({bool forceDemo = false}) async {
    FirebaseOptions? options;
    try {
      // The placeholder firebase_options.dart throws here until
      // "flutterfire configure" generates the real file.
      options = DefaultFirebaseOptions.currentPlatform;
    } catch (_) {
      options = null;
    }
    if (!forceDemo && options != null) {
      await Firebase.initializeApp(options: options);
      db = FirebaseFirestore.instance;
      storage = FirebaseStorage.instance;
      demo = false;
      return;
    }
    demo = true;
    if (kReleaseMode) {
      throw StateError(
        "Demo mode only works in debug builds. Run the app in debug mode, or connect Firebase "
        "(flutterfire configure) to make a release build. See SETUP.md.",
      );
    }
    db = FakeFirebaseFirestore();
    storage = null;
    await DemoData.seed(db);
  }
}
