// PLACEHOLDER – replace this file by running, inside the project folder:
//
//   dart pub global activate flutterfire_cli
//   flutterfire configure
//
// That command connects the app to YOUR Firebase project and overwrites this
// file with the real keys for Android, iOS and Web. See SETUP.md.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => throw UnsupportedError(
        'Firebase is not configured yet. Run "flutterfire configure" in the project folder (see SETUP.md).',
      );
}
