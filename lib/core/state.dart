import 'dart:async';
import 'dart:convert';

import 'package:cosmox_client_flutter/core/constants.dart';
import 'package:cosmox_client_flutter/core/server_probe.dart';
import 'package:cosmox_client_flutter/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:logging/logging.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cosmox_client_flutter/core/sdk_proxy.dart';
import 'package:cosmox_client_flutter/src/rust/api/cosmox.dart';

class ServerController extends ChangeNotifier {
  static JsonEncoder encoder = const JsonEncoder();
  static JsonDecoder decoder = const JsonDecoder();
}

class ThemeController extends ChangeNotifier {
  final Logger _logger = Logger('ThemeController');
  ThemeMode _themeMode = ThemeMode.system;
  ColorSeed _colorSeed = ColorSeed.baseColor;
  ColorImageProvider imageSelected = ColorImageProvider.leaves;
  ColorScheme? imageColorScheme = const ColorScheme.light();
  ColorSelectionMethod _colorSelectionMethod = ColorSelectionMethod.colorSeed;

  ColorSeed get colorSeed => _colorSeed;
  ColorSelectionMethod get colorSelectionMethod => _colorSelectionMethod;
  ThemeMode get themeMode => _themeMode;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final colorSeedString = prefs.getString('theme_color_seed');
      final themeModeString = prefs.getString('theme_mode');
      final colorSelectionMethodString = prefs.getString(
        'theme_color_selection_method',
      );

      if (colorSeedString != null) {
        _colorSeed = ColorSeed.values.byName(colorSeedString);
      }

      if (themeModeString != null) {
        _themeMode = ThemeMode.values.byName(themeModeString);
      }
      if (colorSelectionMethodString != null) {
        _colorSelectionMethod = ColorSelectionMethod.values.byName(
          colorSelectionMethodString,
        );
      }
    } catch (error, st) {
      _logger.severe('Failed to load theme settings', error, st);
    }
  }

  Future<void> updateColorSeed(ColorSeed seed) async {
    _colorSeed = seed;

    final prefs = await SharedPreferences.getInstance();
    prefs.setString('theme_color_seed', seed.name);
    notifyListeners();
  }

  Future<void> updateThemeMode(ThemeMode themeMode) async {
    _themeMode = themeMode;

    final prefs = await SharedPreferences.getInstance();
    prefs.setString('theme_mode', themeMode.name);
    notifyListeners();
  }

  Future<void> updateColorSelectionMethod(
    ColorSelectionMethod colorSelectionMethod,
  ) async {
    _colorSelectionMethod = colorSelectionMethod;

    final prefs = await SharedPreferences.getInstance();
    prefs.setString('theme_color_selection_method', colorSelectionMethod.name);
    notifyListeners();
  }
}

enum AuthStatus {
  serverUnselected,
  serverUninitialized,
  unauthenticated,
  authenticated,
}

enum ServerProbeFailure { unreachable, serverError, invalidResponse }

String serverProbeFailureText(
  AppLocalizations l10n,
  ServerProbeFailure failure,
) {
  return switch (failure) {
    ServerProbeFailure.unreachable => l10n.serverUnreachable,
    ServerProbeFailure.serverError => l10n.serverResponseError,
    ServerProbeFailure.invalidResponse => l10n.invalidServerResponse,
  };
}

class ServerSelectionResult {
  final AuthStatus status;
  final ServerProbeFailure? failure;

  const ServerSelectionResult(this.status, {this.failure});

  bool get isSuccess => failure == null;
}

class AuthController extends ChangeNotifier {
  final Logger _logger = Logger('AuthController');
  static final AuthController _instance = AuthController._internal();
  final ServerProbeGateway _gateway;
  AuthStatus _status = AuthStatus.serverUnselected;
  String? _address;
  String? _token;
  int? _uid;
  int _operationId = 0;
  bool _checkingExpiry = false;

  AuthStatus get status => _status;
  String? get address => _address;
  String? get token => _token;
  int? get uid => _uid;

  static AuthController get instance => _instance;

  AuthController._internal([ServerProbeGateway? gateway])
    : _gateway = gateway ?? SdkProxy.instance;

  @visibleForTesting
  factory AuthController.forTesting(ServerProbeGateway gateway) =>
      AuthController._internal(gateway);

  factory AuthController() => _instance;

  void _updateUidFromToken(String token) {
    try {
      final parts = token.split('.');
      if (parts.length < 2) return;
      final payload = utf8.decode(
        base64Url.decode(base64Url.normalize(parts[1])),
      );
      final claims = jsonDecode(payload) as Map<String, dynamic>;
      final uid = int.parse(claims['sub']?.toString() ?? '');
      _uid = uid;
      _logger.fine('[Auth] Parsed user ID from token: $uid');
    } catch (error, st) {
      _logger.severe('[Auth] Failed to parse token', error, st);
    }
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final server = prefs.getString('server_url');

    if (server == null || server.trim().isEmpty) {
      _status = AuthStatus.serverUnselected;
      return;
    }

    _address = server.trim();
    await _resolveServer(_address!);
  }

  Future<ServerSelectionResult> selectServer(String address) async {
    final normalized = address.trim().replaceFirst(RegExp(r'/+$'), '');
    return _resolveServer(normalized);
  }

  Future<ServerSelectionResult> recheckServerState() async {
    final address = _address;
    if (address == null) {
      return const ServerSelectionResult(
        AuthStatus.serverUnselected,
        failure: ServerProbeFailure.unreachable,
      );
    }
    return _resolveServer(address, persistAddress: false);
  }

  Future<ServerSelectionResult> _resolveServer(
    String address, {
    bool persistAddress = true,
  }) async {
    final op = ++_operationId;
    final prefs = await SharedPreferences.getInstance();
    final savedToken = _savedTokenFor(prefs, address);

    bool isFirstBoot;
    try {
      final info = await _gateway.probeAnonymous(address);
      isFirstBoot = info.isFirstBoot;
    } on SdkError_Unauthenticated {
      isFirstBoot = false;
    } catch (error) {
      if (op != _operationId) return ServerSelectionResult(_status);
      _logger.warning('[Auth] Server probe failed for $address: $error');
      _token = null;
      _uid = null;
      _address = address;
      _status = AuthStatus.serverUnselected;
      notifyListeners();
      return ServerSelectionResult(
        _status,
        failure: _classifyProbeError(error),
      );
    }

    if (op != _operationId) return ServerSelectionResult(_status);

    if (isFirstBoot) {
      await _clearStoredToken(prefs);
      if (op != _operationId) return ServerSelectionResult(_status);
      _gateway.attachServer(address: address);
      _address = address;
      if (persistAddress) await prefs.setString('server_url', address);
      _status = AuthStatus.serverUninitialized;
      notifyListeners();
      return ServerSelectionResult(_status);
    }

    if (savedToken != null) {
      try {
        final verification = await _gateway.probeWithToken(address, savedToken);
        if (op != _operationId) return ServerSelectionResult(_status);
        if (!verification.info.isFirstBoot) {
          _gateway.attachServer(address: address, token: verification.token);
          _address = address;
          await storeToken(verification.token);
          if (persistAddress) await prefs.setString('server_url', address);
          _status = AuthStatus.authenticated;
          notifyListeners();
          return ServerSelectionResult(_status);
        }
      } on SdkError_Unauthenticated {
        _logger.info('[Auth] Stored token rejected by server');
      } catch (error) {
        if (op != _operationId) return ServerSelectionResult(_status);
        _logger.warning('[Auth] Token verification failed: $error');
        _token = null;
        _uid = null;
        _address = address;
        _status = AuthStatus.serverUnselected;
        notifyListeners();
        return ServerSelectionResult(
          _status,
          failure: _classifyProbeError(error),
        );
      }
    }

    if (op != _operationId) return ServerSelectionResult(_status);
    await _clearStoredToken(prefs);
    if (op != _operationId) return ServerSelectionResult(_status);
    _gateway.attachServer(address: address);
    _address = address;
    if (persistAddress) await prefs.setString('server_url', address);
    _status = AuthStatus.unauthenticated;
    notifyListeners();
    return ServerSelectionResult(_status);
  }

  /// Completes first-boot setup only when the server is confirmed initialized.
  Future<ServerSelectionResult> completeFirstBoot() async {
    final address = _address;
    if (address == null) {
      return const ServerSelectionResult(
        AuthStatus.serverUnselected,
        failure: ServerProbeFailure.unreachable,
      );
    }

    final op = ++_operationId;
    bool isFirstBoot;
    try {
      final info = await _gateway.probeAnonymous(address);
      isFirstBoot = info.isFirstBoot;
    } on SdkError_Unauthenticated {
      isFirstBoot = false;
    } catch (error) {
      if (op != _operationId) return ServerSelectionResult(_status);
      _logger.warning('[Auth] First-boot completion check failed: $error');
      return ServerSelectionResult(
        AuthStatus.serverUninitialized,
        failure: _classifyProbeError(error),
      );
    }

    if (op != _operationId) return ServerSelectionResult(_status);
    if (isFirstBoot) {
      return const ServerSelectionResult(AuthStatus.serverUninitialized);
    }

    final prefs = await SharedPreferences.getInstance();
    await _clearStoredToken(prefs);
    if (op != _operationId) return ServerSelectionResult(_status);
    _gateway.attachServer(address: address);
    _status = AuthStatus.unauthenticated;
    notifyListeners();
    return ServerSelectionResult(_status);
  }

  void backToServerSelection() {
    _operationId++;
    _status = AuthStatus.serverUnselected;
    notifyListeners();
  }

  void triggerSessionExpired() {
    final op = _checkingExpiry ? _operationId : ++_operationId;
    _token = null;
    _uid = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();

    if (_checkingExpiry) return;
    _checkingExpiry = true;
    unawaited(_recoverAfterSessionExpiry(op));
  }

  Future<void> _recoverAfterSessionExpiry(int op) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await _clearStoredToken(prefs);
      final address = _address;
      if (address == null || op != _operationId) return;

      final info = await _gateway.probeAnonymous(address);
      if (op != _operationId || _status != AuthStatus.unauthenticated) return;
      if (info.isFirstBoot) {
        _gateway.attachServer(address: address);
        _status = AuthStatus.serverUninitialized;
        notifyListeners();
      }
    } on SdkError_Unauthenticated {
      // Initialized server keeps anonymous systemInfo behind auth.
    } catch (error) {
      _logger.fine('[Auth] Post-expiry probe skipped: $error');
    } finally {
      _checkingExpiry = false;
    }
  }

  void triggerServerLost() {
    if (_status == AuthStatus.serverUnselected) return;
    _status = AuthStatus.serverUnselected;
    notifyListeners();
  }

  Future<void> storeAddress(String address) async {
    _address = address;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('server_url', address);
    _logger.fine('[Auth] Server address saved: $address');
  }

  Future<void> removeToken() async {
    _operationId++;
    final prefs = await SharedPreferences.getInstance();
    await _clearStoredToken(prefs);
    try {
      SdkProxy.instance.logout();
    } catch (_) {
      // SDK client may not be initialised; ignore
    }
    _logger.info('[Auth] Token removed - logging out');
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  Future<void> storeToken(String token) async {
    _updateUidFromToken(token);

    _token = token;
    try {
      SdkProxy.instance.setToken(token: token);
    } catch (_) {
      // SDK client may not be initialised; ignore
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', token);
    if (_address != null) {
      await prefs.setString('token_server_url', _address!);
    }

    _logger.info('[Auth] Token saved successfully');
  }

  Future<void> storeTokenAndRedirect(String token) async {
    await storeToken(token);

    _operationId++;
    _status = AuthStatus.authenticated;
    notifyListeners();
  }

  String? _savedTokenFor(SharedPreferences prefs, String address) {
    final token = prefs.getString('token');
    if (token == null || token.isEmpty) return null;
    final owner =
        prefs.getString('token_server_url') ?? prefs.getString('server_url');
    return owner == address ? token : null;
  }

  Future<void> _clearStoredToken(SharedPreferences prefs) async {
    _token = null;
    _uid = null;
    await prefs.remove('token');
    await prefs.remove('token_server_url');
  }

  ServerProbeFailure _classifyProbeError(Object error) {
    if (error is SdkError_HttpError) return ServerProbeFailure.serverError;
    if (error is SdkError_SerdeError) return ServerProbeFailure.invalidResponse;
    return ServerProbeFailure.unreachable;
  }
}
