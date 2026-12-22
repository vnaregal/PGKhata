import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/application/auth_controller.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/otp_screen.dart';
import '../features/reminders/presentation/reminders_tab.dart';
import '../features/rent/presentation/rent_tab.dart';
import '../features/rooms/presentation/room_detail_screen.dart';
import '../features/rooms/presentation/rooms_tab.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/setup/presentation/setup_screen.dart';
import '../features/shell/presentation/home_shell.dart';
import '../features/subscription/application/subscription_providers.dart';
import '../features/subscription/presentation/plans_screen.dart';
import '../features/tenants/presentation/past_tenants_screen.dart';
import '../features/tenants/presentation/tenant_detail_screen.dart';
import '../features/tenants/presentation/tenants_tab.dart';
import 'providers.dart';

/// Notifies go_router when auth or owner state changes.
class RouterRefresh extends ChangeNotifier {
  RouterRefresh(Ref ref) {
    ref.listen(authStateProvider, (_, __) => notifyListeners());
    ref.listen(ownerProvider, (_, __) => notifyListeners());
    ref.listen(planStatusProvider, (_, __) => notifyListeners());
    ref.listen(authControllerProvider, (_, __) => notifyListeners());
  }
}

/// LLD 10.2. A missing owner doc read from CACHE is "unknown", not "new user".
String? appRedirect(Ref ref, String loc) {
  final auth = ref.read(authStateProvider);
  final atAuth = loc.startsWith('/login');

  if (auth.isLoading && !auth.hasValue) return loc == '/splash' ? null : '/splash';
  final user = auth.valueOrNull;
  if (user == null) {
    if (loc == '/login/otp' && ref.read(authControllerProvider) is! AuthCodeSent) return '/login';
    return atAuth ? null : '/login';
  }

  final ownerSnap = ref.read(ownerProvider);
  if (!ownerSnap.hasValue) return loc == '/splash' ? null : '/splash';
  final snap = ownerSnap.value!;
  if (snap.owner == null && snap.fromCache) return loc == '/splash' ? null : '/splash';
  if (snap.owner == null) return loc == '/setup' ? null : '/setup';

  if (atAuth || loc == '/setup' || loc == '/splash') return '/rent';
  if (loc == '/plans' && !ref.read(planStatusProvider).enabled) return '/rent';
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = RouterRefresh(ref);
  ref.onDispose(refresh.dispose);
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) => appRedirect(ref, state.matchedLocation),
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
      GoRoute(
        path: '/login',
        builder: (_, __) => const LoginScreen(),
        routes: [GoRoute(path: 'otp', builder: (_, __) => const OtpScreen())],
      ),
      GoRoute(path: '/setup', builder: (_, __) => const SetupScreen()),
      GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
      GoRoute(path: '/plans', builder: (_, __) => const PlansScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => HomeShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/rooms',
              builder: (_, __) => const RoomsTab(),
              routes: [
                GoRoute(path: ':roomId', builder: (_, s) => RoomDetailScreen(roomId: s.pathParameters['roomId']!)),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/tenants',
              builder: (_, __) => const TenantsTab(),
              routes: [
                GoRoute(path: 'past', builder: (_, __) => const PastTenantsScreen()),
                GoRoute(
                    path: ':tenantId', builder: (_, s) => TenantDetailScreen(tenantId: s.pathParameters['tenantId']!)),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [GoRoute(path: '/rent', builder: (_, __) => const RentTab())]),
          StatefulShellBranch(routes: [GoRoute(path: '/reminders', builder: (_, __) => const RemindersTab())]),
        ],
      ),
    ],
  );
});

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: CircularProgressIndicator()),
      );
}
