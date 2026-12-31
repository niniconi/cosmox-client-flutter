import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:cosmox_client_flutter/core/server_probe.dart';
import 'package:cosmox_client_flutter/core/state.dart';
import 'package:cosmox_client_flutter/src/rust/api/cosmox.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';

/// Singleton proxy around [CosmoxSdk].
///
/// Catches [SdkError] variants and routes them to the right provider:
///   - [SdkError_Unauthenticated] → [AuthController.triggerSessionExpired]
///   - [SdkError_ConnectionFailed] → [AuthController.triggerServerLost]
/// Other errors are rethrown so callers can handle UI state.
class SdkProxy implements ServerProbeGateway {
  static final SdkProxy _instance = SdkProxy._internal();
  static SdkProxy get instance => _instance;
  factory SdkProxy() => _instance;
  SdkProxy._internal();

  /// Cosmox sdk
  late CosmoxSdk _cosmox;

  T _sync<T>(T Function() fn) {
    try {
      return fn();
    } on SdkError_Unauthenticated {
      AuthController.instance.triggerSessionExpired();
      rethrow;
    } on SdkError_ConnectionFailed {
      AuthController.instance.triggerServerLost();
      rethrow;
    }
  }

  /// Persist a slide-renewed token back to the shared store so a later app
  /// restart reuses the live token instead of a revoked one.
  Future<void> _syncRenewedToken() async {
    final current = getToken();
    if (current != null && current != AuthController.instance.token) {
      await AuthController.instance.storeToken(current);
    }
  }

  Future<void> _void(Future<void> Function() fn) async {
    try {
      await fn();
      await _syncRenewedToken();
    } on SdkError_Unauthenticated {
      AuthController.instance.triggerSessionExpired();
      rethrow;
    } on SdkError_ConnectionFailed {
      AuthController.instance.triggerServerLost();
      rethrow;
    }
  }

  Future<T> _value<T>(Future<T> Function() fn) async {
    try {
      final result = await fn();
      await _syncRenewedToken();
      return result;
    } on SdkError_Unauthenticated {
      AuthController.instance.triggerSessionExpired();
      rethrow;
    } on SdkError_ConnectionFailed {
      AuthController.instance.triggerServerLost();
      rethrow;
    }
  }

  void init({required String address}) => _cosmox = CosmoxSdk(address: address);

  @override
  void attachServer({required String address, String? token}) {
    init(address: address);
    if (token != null && token.isNotEmpty) {
      _cosmox.setToken(token: token);
    }
  }

  @override
  Future<SystemInfo> probeAnonymous(String address) async {
    final client = CosmoxSdk(address: address);
    try {
      return await client.systemInfo().timeout(serverProbeTimeout);
    } on TimeoutException {
      throw const SdkError.connectionFailed('Probe timed out');
    }
  }

  @override
  Future<TokenVerification> probeWithToken(String address, String token) async {
    final client = CosmoxSdk(address: address);
    try {
      client.setToken(token: token);
      final info = await client.systemInfo().timeout(serverProbeTimeout);
      return TokenVerification(info: info, token: client.getToken() ?? token);
    } on TimeoutException {
      throw const SdkError.connectionFailed('Probe timed out');
    }
  }

  void setToken({required String token}) =>
      _sync(() => _cosmox.setToken(token: token));

  String? getToken() => _sync(() => _cosmox.getToken());

  /// Image widget for a server file map id. The bytes are fetched through the
  /// SDK so authentication and token renewal stay on the SDK transport.
  Widget itemImage(
    BigInt? id, {
    required BuildContext context,
    double? width,
    double? height,
    BoxFit fit = BoxFit.cover,
  }) {
    final placeholder = Container(
      width: width,
      height: height,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
    );
    if (id == null) return placeholder;
    return Image(
      image: SdkItemImageProvider(id),
      width: width,
      height: height,
      fit: fit,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded) return child;
        if (frame == null) return placeholder;
        return child;
      },
      errorBuilder: (context, error, stackTrace) => placeholder,
    );
  }

  Future<SystemInfo> systemInfo() => _value(() => _cosmox.systemInfo());

  Future<void> systemRestart() => _void(() => _cosmox.systemRestart());

  Future<void> systemShutdown() => _void(() => _cosmox.systemShutdown());

  Future<SystemLogResponse> systemLog({required SystemLogRequest params}) =>
      _value(() => _cosmox.systemLog(params: params));

  Future<List<LogFileInfo>> systemLogFiles() =>
      _value(() => _cosmox.systemLogFiles());

  Future<String> systemAbout() => _value(() => _cosmox.systemAbout());

  Future<InitStatus> initialize({
    required String adminPassword,
    required String confirmPassword,
  }) => _value(
    () => _cosmox.initialize(
      adminPassword: adminPassword,
      confirmPassword: confirmPassword,
    ),
  );

  Future<String?> login({required String username, required String password}) =>
      _value(() => _cosmox.login(username: username, password: password));

  Future<List<User>> userQuery() => _value(() => _cosmox.userQuery());

  Future<User> userGet({required BigInt uid}) =>
      _value(() => _cosmox.userGet(uid: uid));

  Future<User> userSelf() => _value(() => _cosmox.userSelf());

  Future<List<DeviceSession>> userQueryDevices({
    BigInt? uid,
    String? sort,
    BigInt? page,
    BigInt? pageSize,
  }) => _value(
    () => _cosmox.userQueryDevices(
      uid: uid,
      sort: sort,
      page: page,
      pageSize: pageSize ?? BigInt.from(40),
    ),
  );

  Future<void> logoutDevice({required BigInt did}) =>
      _void(() => _cosmox.logoutDevice(did: did));

  Future<void> logoutUser({required BigInt uid}) =>
      _void(() => _cosmox.logoutUser(uid: uid));

  Future<UserResp> userRegister({
    required String username,
    required String password,
    required String confirmPassword,
  }) => _value(
    () => _cosmox.userRegister(
      username: username,
      password: password,
      confirmPassword: confirmPassword,
    ),
  );

  Future<UserResp> userRegisterWithProfile({
    required String username,
    required String password,
    required String confirmPassword,
    String? nickname,
    String? email,
  }) => _value(
    () => _cosmox.userRegisterWithProfile(
      username: username,
      password: password,
      confirmPassword: confirmPassword,
      nickname: nickname,
      email: email,
    ),
  );

  Future<List<Library>> libraryQuery() => _value(() => _cosmox.libraryQuery());

  Future<Library> libraryGet({required BigInt lid}) =>
      _value(() => _cosmox.libraryGet(lid: lid));

  Future<List<Map<String, dynamic>>> uiContributions({
    required String slot,
  }) async {
    final raw = await _value(() => _cosmox.uiContributionsJson(slot: slot));
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return decoded
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList(growable: false);
    }
    throw StateError('Invalid UI contributions response');
  }

  Future<List<LibraryType>> libraryTypes() =>
      _value(() => _cosmox.libraryTypes());

  Future<(Library, List<LibrariesRelatedTags>, List<LibraryPath>)> libraryAdd({
    required String name,
    String? description,
    required BigInt typeId,
    required Uint64List tags,
    required List<String> libraryPaths,
  }) => _value(
    () => _cosmox.libraryAdd(
      name: name,
      description: description,
      typeId: typeId,
      tags: tags,
      libraryPaths: libraryPaths,
    ),
  );

  Future<ScannerInfo> scannerInfo() => _value(() => _cosmox.scannerInfo());

  Future<ScanTask> scannerTaskAdd({
    required ScanTaskMode mode,
    required ScanTaskScope scope,
    bool force = false,
    PlatformInt64? ttlSecs,
  }) => _value(
    () => _cosmox.scannerTaskAdd(
      params: ScanTaskAddRequest(
        mode: mode,
        scope: scope,
        force: force,
        ttlSecs: ttlSecs,
      ),
    ),
  );

  Future<ScanTask> scannerTaskGet({required BigInt id}) =>
      _value(() => _cosmox.scannerTaskGet(id: id));

  Future<List<ScanTask>> scannerTaskQuery({
    BigInt? lid,
    String? status,
    ScanTaskMode? mode,
    String? scope,
    String? sort,
    BigInt? page,
    BigInt? pageSize,
  }) => _value(
    () => _cosmox.scannerTaskQuery(
      params: ScanTaskQueryRequest(
        lid: lid,
        status: status,
        mode: mode,
        scope: scope,
        sort: sort,
        page: page,
        pageSize: pageSize ?? BigInt.from(40),
      ),
    ),
  );

  Future<ScanTask> scannerTaskCancel({required BigInt id}) =>
      _value(() => _cosmox.scannerTaskCancel(id: id));

  Future<List<Resource>> resourceQuery({required BigInt lid}) =>
      _value(() => _cosmox.resourceQuery(lid: lid));

  Future<Resource> resourceGet({required BigInt rid}) =>
      _value(() => _cosmox.resourceGet(rid: rid));

  Future<List<TagCatalogEntry>> tagCatalog() =>
      _value(() => _cosmox.tagCatalog());

  Future<List<TagGroup>> tagGroupQuery() =>
      _value(() => _cosmox.tagGroupQuery());

  Future<List<Tag>> tagQuery() => _value(() => _cosmox.tagQuery());

  Future<void> systemDeleteAll() => _void(() => _cosmox.systemDeleteAll());

  Future<void> userDelete({required BigInt uid}) =>
      _void(() => _cosmox.userDelete(uid: uid));

  Future<void> userRoleAdd({required BigInt uid, required BigInt rid}) =>
      _void(() => _cosmox.userRoleAdd(uid: uid, rid: rid));

  Future<PushResponse> userUploadAvatar({
    required BigInt uid,
    required Uint8List data,
  }) => _value(() => _cosmox.userUploadAvatar(uid: uid, data: data));

  Future<void> libraryModify({
    required BigInt lid,
    String? name,
    String? description,
  }) => _void(
    () => _cosmox.libraryModify(lid: lid, name: name, description: description),
  );

  Future<void> libraryDelete({required BigInt lid}) =>
      _void(() => _cosmox.libraryDelete(lid: lid));

  Future<String> resourceAdd({
    required String name,
    required BigInt lid,
    String? description,
    required BigInt level,
  }) => _value(
    () => _cosmox.resourceAdd(
      name: name,
      lid: lid,
      description: description,
      level: level,
    ),
  );

  Future<void> resourceDelete({required BigInt rid}) =>
      _void(() => _cosmox.resourceDelete(rid: rid));

  Future<List<ResourcesRelatedTags>> resourceAddTag({
    required BigInt rid,
    required Uint64List tagIds,
  }) => _value(() => _cosmox.resourceAddTag(rid: rid, tagIds: tagIds));

  Future<Tag> tagGet({required BigInt tid}) =>
      _value(() => _cosmox.tagGet(tid: tid));

  Future<BigInt> tagAdd({required String label, required BigInt tgid}) =>
      _value(() => _cosmox.tagAdd(label: label, tgid: tgid));

  Future<TagGroup> tagGroupGet({required BigInt tgid}) =>
      _value(() => _cosmox.tagGroupGet(tgid: tgid));

  Future<BigInt> tagGroupAdd({required String label}) =>
      _value(() => _cosmox.tagGroupAdd(label: label));

  Future<void> tagGroupDelete({required BigInt tgid}) =>
      _void(() => _cosmox.tagGroupDelete(tgid: tgid));

  Future<List<String>> pathSubPath({
    required String path,
    required bool showHide,
  }) => _value(() => _cosmox.pathSubPath(path: path, showHide: showHide));

  Future<MetadataNode> metadataQuery({
    BigInt? rootNode,
    required BigInt depth,
    BigInt? lid,
  }) => _value(
    () => _cosmox.metadataQuery(rootNode: rootNode, depth: depth, lid: lid),
  );

  Future<List<Resource>> search({
    required String keyword,
    List<String>? tags,
    BigInt? lid,
    DateTime? beforeCreateDatetime,
    DateTime? afterCreateDatetime,
    DateTime? beforeLastUpdateDatetime,
    DateTime? afterLastUpdateDatetime,
  }) => _value(
    () => _cosmox.search(
      request: SearchRequest(
        keyword: keyword,
        tags: tags,
        lid: lid,
        beforeCreateDatetime: beforeCreateDatetime,
        afterCreateDatetime: afterCreateDatetime,
        beforeLastUpdateDatetime: beforeLastUpdateDatetime,
        afterLastUpdateDatetime: afterLastUpdateDatetime,
        sort: null,
        page: null,
        pageSize: BigInt.from(40),
      ),
    ),
  );

  Future<PushResponse> itemPush({required Uint8List data}) =>
      _value(() => _cosmox.itemPush(data: data));

  Future<Uint8List> itemPull({required BigInt id}) =>
      _value(() => _cosmox.itemPull(id: id));

  String itemStreamUrl({required BigInt id}) => _cosmox.itemStreamUrl(id: id);

  String staticItem({required String path}) => _cosmox.staticItem(path: path);

  void logout() => _sync(() => _cosmox.logout());

  Future<MetadataNode> metadataGet({required BigInt rid}) =>
      _value(() => _cosmox.metadataGet(rid: rid));

  Future<String> openapi() => _value(() => _cosmox.openapi());

  Future<String> docs() => _value(() => _cosmox.docs());

  Future<String> pluginInfo() => _value(() => _cosmox.pluginInfo());

  Future<List<PluginQueryItem>> pluginQuery({
    String? name,
    String? status,
    String? pluginType,
  }) => _value(
    () =>
        _cosmox.pluginQuery(name: name, status: status, pluginType: pluginType),
  );

  Future<void> pluginInstall({String? url}) =>
      _void(() => _cosmox.pluginInstall(url: url));

  Future<void> pluginUninstall({required String name}) =>
      _void(() => _cosmox.pluginUninstall(name: name));

  Future<void> pluginEnable({required String name}) =>
      _void(() => _cosmox.pluginEnable(name: name));

  Future<void> pluginDisable({required String name}) =>
      _void(() => _cosmox.pluginDisable(name: name));

  Future<void> pluginReload({required String name}) =>
      _void(() => _cosmox.pluginReload(name: name));

  Future<PluginHealth> pluginHealth({required String name}) =>
      _value(() => _cosmox.pluginHealth(name: name));

  Future<PluginConfig> pluginGetConfig({required String name}) =>
      _value(() => _cosmox.pluginGetConfig(name: name));

  Future<void> pluginSetConfig({
    required String name,
    required String settings,
  }) => _void(() => _cosmox.pluginSetConfig(name: name, settings: settings));

  Future<void> pluginCommand({
    required String name,
    required String command,
    List<String> args = const [],
  }) => _void(
    () => _cosmox.pluginCommand(name: name, command: command, args: args),
  );

  Future<List<Role>> aclQueryRole() => _value(() => _cosmox.aclQueryRole());

  Future<List<Permission>> aclQueryPermission() =>
      _value(() => _cosmox.aclQueryPermission());

  Future<void> aclAddRole({required String name, String? description}) =>
      _void(() => _cosmox.aclAddRole(name: name, description: description));

  Future<void> aclDeleteRole({required BigInt rid}) =>
      _void(() => _cosmox.aclDeleteRole(rid: rid));

  Future<void> aclAddPermission({required String name, String? description}) =>
      _void(
        () => _cosmox.aclAddPermission(name: name, description: description),
      );

  Future<void> aclDeletePermission({required BigInt pid}) =>
      _void(() => _cosmox.aclDeletePermission(pid: pid));

  Future<void> aclAddPermissionForRole({
    required BigInt rid,
    required BigInt pid,
  }) => _void(() => _cosmox.aclAddPermissionForRole(rid: rid, pid: pid));
}

class SdkItemImageProvider extends ImageProvider<SdkItemImageProvider> {
  const SdkItemImageProvider(this.id, {this.scale = 1.0});

  final BigInt id;
  final double scale;

  @override
  Future<SdkItemImageProvider> obtainKey(ImageConfiguration configuration) {
    return SynchronousFuture<SdkItemImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    SdkItemImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key, decode),
      scale: key.scale,
      debugLabel: 'SdkItemImageProvider(${key.id})',
    );
  }

  Future<ui.Codec> _loadAsync(
    SdkItemImageProvider key,
    ImageDecoderCallback decode,
  ) async {
    final bytes = await SdkProxy.instance.itemPull(id: key.id);
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    return decode(buffer);
  }

  @override
  bool operator ==(Object other) =>
      other is SdkItemImageProvider && other.id == id && other.scale == scale;

  @override
  int get hashCode => Object.hash(id, scale);

  @override
  String toString() => 'SdkItemImageProvider($id)';
}
