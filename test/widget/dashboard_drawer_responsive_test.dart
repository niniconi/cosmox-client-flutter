import 'package:cosmox_client_flutter/core/layout.dart';
import 'package:cosmox_client_flutter/l10n/app_localizations.dart';
import 'package:cosmox_client_flutter/presentation/pages/dashboard_shell.dart';
import 'package:cosmox_client_flutter/presentation/widgets/drawer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:responsive_framework/responsive_framework.dart';

void main() {
  Future<void> pumpDashboard(WidgetTester tester, double width) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 1000);
    addTearDown(tester.view.reset);

    final router = GoRouter(
      initialLocation: '/dashboard',
      routes: [
        GoRoute(
          path: '/dashboard',
          builder: (context, state) =>
              const DashboardShellPage(child: Text('Dashboard content')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ResponsiveBreakpoints.builder(
        breakpoints: appBreakpoints,
        child: MaterialApp.router(
          routerConfig: router,
          locale: const Locale('zh'),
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
  }

  group('Dashboard drawer responsiveness', () {
    for (final width in [1280.0, 1920.0, 1920.5, 2560.0, 3840.0]) {
      testWidgets('keeps permanent drawer at width $width', (tester) async {
        await pumpDashboard(tester, width);

        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
        expect(scaffold.drawer, isNull);
        expect(find.byIcon(Icons.menu), findsNothing);
        expect(find.byType(DashboardDrawerComponent), findsOneWidget);
      });
    }

    testWidgets('opens modal drawer on mobile', (tester) async {
      await pumpDashboard(tester, 400);

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.drawer, isNotNull);
      expect(find.byIcon(Icons.menu), findsOneWidget);
      expect(find.byType(DashboardDrawerComponent), findsNothing);

      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();

      expect(find.byType(DashboardDrawerComponent), findsOneWidget);
    });

    for (final width in [450.5, 800.5]) {
      testWidgets('keeps sidebar at fractional boundary $width', (
        tester,
      ) async {
        await pumpDashboard(tester, width);

        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
        expect(scaffold.drawer, isNull);
        expect(find.byType(DashboardDrawerComponent), findsOneWidget);
      });
    }
  });
}
