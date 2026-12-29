import 'dart:async';
import 'dart:convert';

import 'package:cosmox_client_flutter/core/server_probe.dart';
import 'package:cosmox_client_flutter/core/state.dart';
import 'package:cosmox_client_flutter/src/rust/api/cosmox.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeServerProbeGateway implements ServerProbeGateway {
  Future<SystemInfo> Function(String address)? onProbeAnonymous;
  Future<TokenVerification> Function(String address, String token)?
  onProbeToken;

  final List<String> anonymousAddresses = [];
  final List<({String address, String token})> tokenProbes = [];
  final List<({String address, String? token})> attached = [];

  @override
  Future<SystemInfo> probeAnonymous(String address) {
    anonymousAddresses.add(address);
    final handler = onProbeAnonymous;
    if (handler == null) {
      throw StateError('Unexpected anonymous probe for $address');
    }
    return handler(address);
  }

  @override
  Future<TokenVerification> probeWithToken(String address, String token) {
    tokenProbes.add((address: address, token: token));
    final handler = onProbeToken;
    if (handler == null) {
      throw StateError('Unexpected token probe for $address');
    }
    return handler(address, token);
  }

  @override
  void attachServer({required String address, String? token}) {
    attached.add((address: address, token: token));
  }
}

SystemInfo _info(bool isFirstBoot) => SystemInfo(
  os: 'Linux',
  name: 'cosmox',
  version: '1.0.0',
  author: 'test',
  isFirstBoot: isFirstBoot,
);

String _jwtForUid(int uid, {int nonce = 0}) {
  final header = base64Url.encode(utf8.encode('{"alg":"none"}'));
  final payload = base64Url.encode(
    utf8.encode('{"sub":"$uid","nonce":$nonce}'),
  );
  return '$header.$payload.sig';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeServerProbeGateway gateway;
  late AuthController auth;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    gateway = _FakeServerProbeGateway();
    auth = AuthController.forTesting(gateway);
  });

  group('AuthController cold start init', () {
    test(
      'without saved server stays serverUnselected without probing',
      () async {
        await auth.init();
        expect(auth.status, AuthStatus.serverUnselected);
        expect(gateway.anonymousAddresses, isEmpty);
      },
    );

    test('saved server in first boot enters serverUninitialized', () async {
      SharedPreferences.setMockInitialValues({
        'server_url': 'http://a.local:8080',
      });
      gateway.onProbeAnonymous = (_) async => _info(true);

      await auth.init();

      expect(auth.status, AuthStatus.serverUninitialized);
      expect(auth.address, 'http://a.local:8080');
      expect(gateway.attached.last.address, 'http://a.local:8080');
      expect(gateway.attached.last.token, isNull);
    });

    test(
      'saved server initialized without token enters unauthenticated',
      () async {
        SharedPreferences.setMockInitialValues({
          'server_url': 'http://a.local:8080',
        });
        gateway.onProbeAnonymous = (address) async =>
            Future<SystemInfo>.error(const SdkError.unauthenticated());

        await auth.init();

        expect(auth.status, AuthStatus.unauthenticated);
        expect(gateway.tokenProbes, isEmpty);
      },
    );

    test(
      'unreachable saved server stays serverUnselected and keeps address',
      () async {
        SharedPreferences.setMockInitialValues({
          'server_url': 'http://offline.local:8080',
        });
        gateway.onProbeAnonymous = (_) async =>
            throw const SdkError.connectionFailed('refused');

        await auth.init();

        expect(auth.status, AuthStatus.serverUnselected);
        expect(auth.address, 'http://offline.local:8080');
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('server_url'), 'http://offline.local:8080');
      },
    );

    test(
      'HTTP 500 on probe is serverError and not treated as login page',
      () async {
        SharedPreferences.setMockInitialValues({
          'server_url': 'http://a.local:8080',
        });
        gateway.onProbeAnonymous = (_) async =>
            throw const SdkError.httpError(status: 500, message: 'boom');

        await auth.init();

        expect(auth.status, AuthStatus.serverUnselected);
      },
    );
  });

  group('selectServer explicit transitions', () {
    test(
      'selecting an already initialized server goes to login, never guide',
      () async {
        gateway.onProbeAnonymous = (address) async =>
            Future<SystemInfo>.error(const SdkError.unauthenticated());

        final result = await auth.selectServer('http://init.local:8080/');

        expect(result.isSuccess, isTrue);
        expect(result.status, AuthStatus.unauthenticated);
        expect(auth.status, AuthStatus.unauthenticated);
        expect(auth.address, 'http://init.local:8080');
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('server_url'), 'http://init.local:8080');
      },
    );

    test('selecting a first-boot server enters serverUninitialized', () async {
      gateway.onProbeAnonymous = (_) async => _info(true);

      final result = await auth.selectServer('  http://fresh.local:8080  ');

      expect(result.status, AuthStatus.serverUninitialized);
      expect(auth.address, 'http://fresh.local:8080');
      expect(gateway.anonymousAddresses, ['http://fresh.local:8080']);
    });

    test('valid saved token for same address enters authenticated', () async {
      final token = _jwtForUid(7);
      SharedPreferences.setMockInitialValues({
        'server_url': 'http://a.local:8080',
        'token': token,
        'token_server_url': 'http://a.local:8080',
      });
      gateway.onProbeAnonymous = (_) async =>
          throw const SdkError.unauthenticated();
      final renewedToken = _jwtForUid(7, nonce: 1);
      gateway.onProbeToken = (_, t) async {
        expect(t, token);
        return TokenVerification(info: _info(false), token: renewedToken);
      };

      final result = await auth.selectServer('http://a.local:8080');

      expect(result.status, AuthStatus.authenticated);
      expect(auth.token, renewedToken);
      expect(auth.uid, 7);
      expect(gateway.attached.last.token, renewedToken);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('token'), renewedToken);
    });

    test(
      'legacy token without token_server_url still works for server_url',
      () async {
        final token = _jwtForUid(3);
        SharedPreferences.setMockInitialValues({
          'server_url': 'http://a.local:8080',
          'token': token,
        });
        gateway.onProbeAnonymous = (_) async =>
            throw const SdkError.unauthenticated();
        gateway.onProbeToken = (_, _) async =>
            TokenVerification(info: _info(false), token: token);

        await auth.selectServer('http://a.local:8080');

        expect(auth.status, AuthStatus.authenticated);
      },
    );

    test('expired saved token is cleared and falls back to login', () async {
      SharedPreferences.setMockInitialValues({
        'server_url': 'http://a.local:8080',
        'token': _jwtForUid(1),
        'token_server_url': 'http://a.local:8080',
      });
      gateway.onProbeAnonymous = (_) async =>
          throw const SdkError.unauthenticated();
      gateway.onProbeToken = (_, _) async =>
          throw const SdkError.unauthenticated();

      final result = await auth.selectServer('http://a.local:8080');

      expect(result.status, AuthStatus.unauthenticated);
      expect(auth.token, isNull);
      expect(gateway.attached.last.token, isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('token'), isNull);
      expect(prefs.getString('token_server_url'), isNull);
    });

    test(
      'token belonging to another server is never sent to new server',
      () async {
        SharedPreferences.setMockInitialValues({
          'server_url': 'http://a.local:8080',
          'token': _jwtForUid(1),
          'token_server_url': 'http://a.local:8080',
        });
        gateway.onProbeAnonymous = (_) async =>
            throw const SdkError.unauthenticated();

        await auth.selectServer('http://b.local:8080');

        expect(auth.status, AuthStatus.unauthenticated);
        expect(gateway.tokenProbes, isEmpty);
        expect(gateway.attached.last.address, 'http://b.local:8080');
        expect(gateway.attached.last.token, isNull);
      },
    );

    test(
      'transient error during token check keeps saved token for retry',
      () async {
        final token = _jwtForUid(1);
        SharedPreferences.setMockInitialValues({
          'server_url': 'http://a.local:8080',
          'token': token,
          'token_server_url': 'http://a.local:8080',
        });
        gateway.onProbeAnonymous = (_) async =>
            throw const SdkError.unauthenticated();
        gateway.onProbeToken = (_, _) async =>
            throw const SdkError.connectionFailed('drop');

        final result = await auth.selectServer('http://a.local:8080');

        expect(result.status, AuthStatus.serverUnselected);
        expect(result.failure, ServerProbeFailure.unreachable);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('token'), token);
      },
    );

    test('first-boot server clears stale leftover token', () async {
      SharedPreferences.setMockInitialValues({
        'server_url': 'http://a.local:8080',
        'token': _jwtForUid(1),
        'token_server_url': 'http://a.local:8080',
      });
      gateway.onProbeAnonymous = (_) async => _info(true);

      await auth.selectServer('http://a.local:8080');

      expect(auth.status, AuthStatus.serverUninitialized);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('token'), isNull);
    });

    test(
      'unreachable selection failure stays on select state with reason',
      () async {
        gateway.onProbeAnonymous = (_) async =>
            throw const SdkError.connectionFailed('dns failed');

        final result = await auth.selectServer('http://nope.local:8080');

        expect(result.isSuccess, isFalse);
        expect(result.failure, ServerProbeFailure.unreachable);
        expect(auth.status, AuthStatus.serverUnselected);
        expect(gateway.attached, isEmpty);
      },
    );

    test('non-JSON response maps to invalidResponse failure', () async {
      gateway.onProbeAnonymous = (_) async =>
          throw const SdkError.serdeError('expected value at line 1');

      final result = await auth.selectServer('http://html.local');

      expect(result.failure, ServerProbeFailure.invalidResponse);
      expect(auth.status, AuthStatus.serverUnselected);
    });

    test(
      'from login state (S2) selecting server never fakes authenticated',
      () async {
        gateway.onProbeAnonymous = (_) async => _info(true);
        await auth.selectServer('http://fresh.local:8080');
        expect(auth.status, AuthStatus.serverUninitialized);

        auth.backToServerSelection();
        expect(auth.status, AuthStatus.serverUnselected);

        gateway.onProbeAnonymous = (_) async =>
            throw const SdkError.unauthenticated();
        final result = await auth.selectServer('http://other-init.local:8080');
        expect(result.status, AuthStatus.unauthenticated);
      },
    );
  });

  group('completeFirstBoot guards', () {
    Future<void> enterGuide() async {
      gateway.onProbeAnonymous = (_) async => _info(true);
      await auth.selectServer('http://fresh.local:8080');
      expect(auth.status, AuthStatus.serverUninitialized);
    }

    test('stays in guide when server is still in first boot', () async {
      await enterGuide();

      final result = await auth.completeFirstBoot();

      expect(auth.status, AuthStatus.serverUninitialized);
      expect(result.failure, isNull);
    });

    test(
      'moves to unauthenticated only after server confirms initialized',
      () async {
        await enterGuide();
        gateway.onProbeAnonymous = (_) async => _info(false);

        final result = await auth.completeFirstBoot();

        expect(result.status, AuthStatus.unauthenticated);
        expect(auth.status, AuthStatus.unauthenticated);
      },
    );

    test('anonymous 401 also proves server is initialized', () async {
      await enterGuide();
      gateway.onProbeAnonymous = (_) async =>
          throw const SdkError.unauthenticated();

      final result = await auth.completeFirstBoot();

      expect(result.status, AuthStatus.unauthenticated);
      expect(auth.status, AuthStatus.unauthenticated);
    });

    test(
      'network failure keeps serverUninitialized with failure reason',
      () async {
        await enterGuide();
        gateway.onProbeAnonymous = (_) async =>
            throw const SdkError.connectionFailed('timeout');

        final result = await auth.completeFirstBoot();

        expect(result.status, AuthStatus.serverUninitialized);
        expect(result.failure, ServerProbeFailure.unreachable);
      },
    );
  });

  group('runtime transitions and races', () {
    test('403 during guide init can recheck and land on login', () async {
      gateway.onProbeAnonymous = (_) async => _info(true);
      await auth.selectServer('http://fresh.local:8080');

      gateway.onProbeAnonymous = (address) =>
          Future<SystemInfo>.error(const SdkError.unauthenticated());
      final result = await auth.recheckServerState();

      expect(result.status, AuthStatus.unauthenticated);
      expect(auth.status, AuthStatus.unauthenticated);
    });

    test(
      'stale slow probe cannot override newer backToServerSelection',
      () async {
        final completer = Completer<SystemInfo>();
        gateway.onProbeAnonymous = (_) => completer.future;

        final pending = auth.selectServer('http://slow.local:8080');
        auth.backToServerSelection();
        completer.complete(_info(true));
        final result = await pending;

        expect(result.status, AuthStatus.serverUnselected);
        expect(auth.status, AuthStatus.serverUnselected);
      },
    );

    test('stale slow probe cannot override fresh login', () async {
      final completer = Completer<SystemInfo>();
      gateway.onProbeAnonymous = (_) => completer.future;

      final pending = auth.selectServer('http://slow.local:8080');
      await auth.storeTokenAndRedirect(_jwtForUid(9));
      completer.complete(_info(true));
      await pending;

      expect(auth.status, AuthStatus.authenticated);
      expect(auth.uid, 9);
    });

    test(
      'session expiry on initialized server clears token and stays S2',
      () async {
        gateway.onProbeAnonymous = (_) async =>
            throw const SdkError.unauthenticated();
        await auth.selectServer('http://a.local:8080');
        final token = _jwtForUid(5);
        await auth.storeTokenAndRedirect(token);
        expect(auth.status, AuthStatus.authenticated);

        auth.triggerSessionExpired();
        expect(auth.status, AuthStatus.unauthenticated);
        await pumpEventQueue();

        expect(auth.status, AuthStatus.unauthenticated);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('token'), isNull);
      },
    );

    test(
      'session expiry on remotely reset first-boot server moves to S1',
      () async {
        gateway.onProbeAnonymous = (_) async =>
            throw const SdkError.unauthenticated();
        await auth.selectServer('http://a.local:8080');
        await auth.storeTokenAndRedirect(_jwtForUid(5));
        expect(auth.status, AuthStatus.authenticated);

        gateway.onProbeAnonymous = (_) async => _info(true);
        auth.triggerSessionExpired();
        await pumpEventQueue();

        expect(auth.status, AuthStatus.serverUninitialized);
      },
    );

    test('removeToken logs out to S2 without probing', () async {
      gateway.onProbeAnonymous = (_) async =>
          throw const SdkError.unauthenticated();
      await auth.selectServer('http://a.local:8080');
      final callsBefore = gateway.anonymousAddresses.length;

      await auth.removeToken();

      expect(auth.status, AuthStatus.unauthenticated);
      expect(gateway.anonymousAddresses.length, callsBefore);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('token'), isNull);
    });

    test('triggerServerLost preserves address for re-selection', () async {
      gateway.onProbeAnonymous = (_) async =>
          throw const SdkError.unauthenticated();
      await auth.selectServer('http://a.local:8080');

      auth.triggerServerLost();
      expect(auth.status, AuthStatus.serverUnselected);
      expect(auth.address, 'http://a.local:8080');

      final result = await auth.selectServer('http://a.local:8080');
      expect(result.status, AuthStatus.unauthenticated);
    });
  });
}
