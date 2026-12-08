import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../admin/admin_shell.dart';
import '../core/constants.dart';
import '../mobile/officer_shell.dart';
import '../mobile/user_shell.dart';
import '../models/app_user.dart';
import '../services/alert_service.dart';
import '../services/auth_service.dart';
import '../services/backend.dart';
import '../services/session.dart';
import 'login_screen.dart';

/// Decides which screen to show based on login state, platform and role.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  /// Demo mode on the web only: show the phone app inside a phone frame so it
  /// can be previewed in the browser.
  static bool previewMobile = false;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<String?>(
      stream: AuthService.authChanges(),
      builder: (context, auth) {
        if (auth.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final uid = auth.data;
        if (uid == null) {
          Session.user = null;
          AlertService.stop();
          return LoginScreen(adminMode: kIsWeb && !Backend.demo);
        }
        return StreamBuilder<AppUser?>(
          stream: AuthService.profile(uid),
          builder: (context, snap) {
            final user = snap.data;
            if (user == null) {
              // Loading, or the profile is still being written during registration.
              return const Scaffold(body: Center(child: CircularProgressIndicator()));
            }
            if (!user.active) {
              return const _Blocked(message: 'Your account has been deactivated. Contact campus security.');
            }
            final firstLoad = Session.user?.uid != user.uid;
            Session.user = user;

            final mobileShell = user.role == Roles.security ? OfficerShell(key: ValueKey(user.uid)) : UserShell(key: ValueKey(user.uid));

            if (kIsWeb) {
              final wantsMobile = Backend.demo && (previewMobile || !(user.isAdmin || user.isSecurity));
              if (wantsMobile) return PhoneFrame(child: mobileShell);
              if (user.isAdmin || user.isSecurity) return AdminShell(key: ValueKey(user.uid));
              return const _Blocked(message: 'The web dashboard is for administrators and security officers. Please use the mobile app.');
            }
            if (firstLoad) AlertService.start(user);
            return mobileShell;
          },
        );
      },
    );
  }
}

/// Phone-sized frame used to preview the mobile app in a browser (demo mode).
class PhoneFrame extends StatelessWidget {
  final Widget child;
  const PhoneFrame({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF2B2F36),
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text('Mobile app preview (demo mode)', style: TextStyle(color: Colors.white70)),
          ),
          Flexible(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 400, maxHeight: 840),
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(36),
                boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 30)],
              ),
              padding: const EdgeInsets.all(10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                // Render at a real phone size (390 x 844) and scale it to fit the window,
                // so the layout matches what a phone shows.
                child: FittedBox(
                  child: SizedBox(
                    width: 390,
                    height: 844,
                    child: MediaQuery(
                      data: MediaQuery.of(context).copyWith(size: const Size(390, 844)),
                      child: Navigator(onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => child)),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () {
              AuthGate.previewMobile = false;
              AuthService.logout();
            },
            icon: const Icon(Icons.logout, color: Colors.white70),
            label: const Text('Exit preview', style: TextStyle(color: Colors.white70)),
          ),
        ]),
      ),
    );
  }
}

class _Blocked extends StatelessWidget {
  final String message;
  const _Blocked({required this.message});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.block, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              const FilledButton(onPressed: AuthService.logout, child: Text('Log out')),
            ]),
          ),
        ),
      );
}
