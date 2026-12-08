import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'auth/auth_gate.dart';
import 'core/constants.dart';
import 'core/theme.dart';
import 'services/backend.dart';

/// One code base, two apps:
///   * Android / iOS  → mobile app for students, staff, visitors and security officers
///   * Web            → admin dashboard (administrators and security supervisors)
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Object? startupError;
  try {
    await Backend.init();
  } catch (e) {
    startupError = e;
  }
  runApp(CampusSafetyApp(startupError: startupError));
}

class CampusSafetyApp extends StatelessWidget {
  final Object? startupError;
  const CampusSafetyApp({super.key, this.startupError});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: kIsWeb ? '$kAppName – Admin' : kAppName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: startupError != null ? _SetupNeeded(error: startupError!) : const AuthGate(),
    );
  }
}

class _SetupNeeded extends StatelessWidget {
  final Object error;
  const _SetupNeeded({required this.error});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.cloud_off, size: 64, color: Colors.grey),
              const SizedBox(height: 16),
              const Text('Could not connect to Firebase', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('$error', textAlign: TextAlign.center),
            ]),
          ),
        ),
      );
}
