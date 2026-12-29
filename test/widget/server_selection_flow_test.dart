import 'package:cosmox_client_flutter/core/global_keys.dart';
import 'package:cosmox_client_flutter/core/server_probe.dart';
import 'package:cosmox_client_flutter/core/state.dart';
import 'package:cosmox_client_flutter/l10n/app_localizations.dart';
import 'package:cosmox_client_flutter/presentation/pages/login.dart';
import 'package:cosmox_client_flutter/presentation/pages/select_server.dart';
import 'package:cosmox_client_flutter/src/rust/api/cosmox.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ScriptedGateway implements ServerProbeGateway {
  Object Function(String address)? onAnonymous;

  @override
  Future<SystemInfo> probeAnonymous(String address) async {
    final result = onAnonymous!(address);
    if (result is SystemInfo) return result;
    throw result;
  }

  @override
  Future<TokenVerification> probeWithToken(String address, String token) {
    throw const SdkError.unauthenticated();
  }

  @override
  void attachServer({required String address, String? token}) {}
}

SystemInfo _systemInfo(bool isFirstBoot) => SystemInfo(
  os: 'Linux',
  name: 'cosmox',
  version: '1.0.0',
  author: 'test',
  isFirstBoot: isFirstBoot,
);

Future<GoRouter> _pumpApp(WidgetTester tester, AuthController auth) async {
  final router = GoRouter(
    initialLocation: '/select/server',
    refreshListenable: auth,
    redirect: (context, state) {
      final location = state.matchedLocation;
      final status = auth.status;
      final isLoggingIn = location == '/login';
      final isSelectServer = location == '/select/server';
      final isGuide = location.startsWith('/guide/');

      return switch (status) {
        AuthStatus.serverUnselected => isSelectServer ? null : '/select/server',
        AuthStatus.serverUninitialized => isGuide ? null : '/guide/1',
        AuthStatus.unauthenticated =>
          (isLoggingIn || isSelectServer) ? null : '/login',
        AuthStatus.authenticated =>
          (isGuide || isSelectServer || isLoggingIn) ? '/home' : null,
      };
    },
    routes: [
      GoRoute(
        path: '/select/server',
        builder: (_, _) => const SelectServerPage(),
      ),
      GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
      GoRoute(
        path: '/guide/1',
        builder: (_, _) => const Scaffold(body: Text('guide-page')),
      ),
      GoRoute(
        path: '/home',
        builder: (_, _) => const Scaffold(body: Text('home-page')),
      ),
    ],
  );

  await tester.pumpWidget(
    ChangeNotifierProvider<AuthController>.value(
      value: auth,
      child: MaterialApp.router(
        routerConfig: router,
        scaffoldMessengerKey: scaffoldMessengerKey,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('selecting initialized server navigates to login, not guide', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final gateway = _ScriptedGateway()
      ..onAnonymous = (_) => const SdkError.unauthenticated();
    final auth = AuthController.forTesting(gateway);

    await _pumpApp(tester, auth);

    await tester.enterText(
      find.byType(TextFormField),
      'http://server.local:8080',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Confirm'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.text('guide-page'), findsNothing);
    expect(auth.status, AuthStatus.unauthenticated);
  });

  testWidgets('selecting first-boot server navigates to guide', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final gateway = _ScriptedGateway()..onAnonymous = (_) => _systemInfo(true);
    final auth = AuthController.forTesting(gateway);

    await _pumpApp(tester, auth);

    await tester.enterText(
      find.byType(TextFormField),
      'http://fresh.local:8080',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Confirm'));
    await tester.pumpAndSettle();

    expect(find.text('guide-page'), findsOneWidget);
    expect(auth.status, AuthStatus.serverUninitialized);
  });

  testWidgets('unreachable server stays on select page and shows error', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final gateway = _ScriptedGateway()
      ..onAnonymous = (_) => const SdkError.connectionFailed('offline');
    final auth = AuthController.forTesting(gateway);

    await _pumpApp(tester, auth);

    await tester.enterText(
      find.byType(TextFormField),
      'http://down.local:8080',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Confirm'));
    await tester.pumpAndSettle();

    expect(find.byType(SelectServerPage), findsOneWidget);
    expect(find.textContaining('Cannot reach the server'), findsOneWidget);
    expect(auth.status, AuthStatus.serverUnselected);
  });

  testWidgets('selecting initialized server from login never fakes session', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'server_url': 'http://a.local:8080',
    });
    final gateway = _ScriptedGateway()
      ..onAnonymous = (_) => const SdkError.unauthenticated();
    final auth = AuthController.forTesting(gateway);
    await auth.init();

    final router = await _pumpApp(tester, auth);
    router.go('/select/server');
    await tester.pumpAndSettle();
    expect(find.byType(SelectServerPage), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'http://b.local:8080');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Confirm'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.text('home-page'), findsNothing);
    expect(auth.status, AuthStatus.unauthenticated);
  });
}
