import 'package:cosmox_client_flutter/src/rust/api/cosmox.dart';

const serverProbeTimeout = Duration(seconds: 10);

class TokenVerification {
  final SystemInfo info;
  final String token;

  const TokenVerification({required this.info, required this.token});
}

/// Boundary used by AuthController to probe a server and bind the shared client.
///
/// Probe methods must not fire global session-expired or server-lost callbacks,
/// so callers own all resulting AuthStatus transitions.
abstract class ServerProbeGateway {
  Future<SystemInfo> probeAnonymous(String address);

  Future<TokenVerification> probeWithToken(String address, String token);

  void attachServer({required String address, String? token});
}
