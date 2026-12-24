import 'dart:io';

import 'package:hooks/hooks.dart';

const _crateName = 'rust_lib_cosmox_client_flutter';
const _targetTriple = 'wasm32-unknown-unknown';

void main(List<String> args) async {
  await build(args, (input, output) async {
    // The hook protocol does not populate code-asset target fields on web builds.
    final isWeb =
        input.config.buildAssetTypes.isEmpty &&
        input.config.json['target_os'] == null;
    if (!isWeb) {
      return;
    }

    final packageRoot = input.packageRoot;
    output.dependencies.addAll([
      packageRoot.resolve('hook/build.dart'),
      packageRoot.resolve('rust-toolchain.toml'),
      packageRoot.resolve('rust/Cargo.toml'),
      packageRoot.resolve('rust/Cargo.lock'),
    ]);
    final rustSrcDir = Directory.fromUri(packageRoot.resolve('rust/src/'));
    for (final entity in rustSrcDir.listSync(recursive: true)) {
      if (entity is File && entity.path.endsWith('.rs')) {
        output.dependencies.add(entity.uri);
      }
    }

    try {
      await _buildWasm(packageRoot);
    } catch (_) {
      final rustup = _findOnPath('rustup');
      if (rustup == null) rethrow;
      await _run(rustup, ['target', 'add', _targetTriple], packageRoot);
      await _buildWasm(packageRoot);
    }

    final lockContent = await File.fromUri(
      packageRoot.resolve('rust/Cargo.lock'),
    ).readAsString();
    final bindgenVersion = RegExp(
      r'name = "wasm-bindgen"\nversion = "([^"]+)"',
    ).firstMatch(lockContent)?.group(1);
    if (bindgenVersion == null) {
      throw StateError('wasm-bindgen version not found in rust/Cargo.lock');
    }

    final bindgenExe = await _resolveWasmBindgen(packageRoot, bindgenVersion);
    final wasmFile = packageRoot
        .resolve('rust/target/$_targetTriple/release/$_crateName.wasm')
        .toFilePath();
    await _run(bindgenExe, [
      wasmFile,
      '--out-dir',
      packageRoot.resolve('web/pkg/').toFilePath(),
      '--no-typescript',
      '--target',
      'no-modules',
    ], packageRoot);
    stderr.writeln('[hook] Built wasm package into web/pkg');
  });
}

Future<void> _buildWasm(Uri packageRoot) async {
  await _run('cargo', [
    'build',
    '--locked',
    '--manifest-path',
    'rust/Cargo.toml',
    '--target',
    _targetTriple,
    '--release',
  ], packageRoot);
}

Future<String> _resolveWasmBindgen(Uri packageRoot, String version) async {
  final onPath = _findOnPath('wasm-bindgen');
  if (onPath != null) {
    final versionResult = await Process.run(onPath, ['--version']);
    final found = (versionResult.stdout as String).trim().split(' ').lastOrNull;
    if (found == version) {
      return onPath;
    }
  }

  final cachedDir = Directory.fromUri(
    packageRoot.resolve('.dart_tool/wasm-bindgen/$version/'),
  );
  final cachedExe = File(
    '${cachedDir.path}${Platform.pathSeparator}wasm-bindgen'
    '${Platform.isWindows ? '.exe' : ''}',
  );
  if (cachedExe.existsSync()) {
    return cachedExe.path;
  }

  final archiveTarget = _archiveTarget();
  final ext = Platform.isWindows ? 'zip' : 'tar.gz';
  final url =
      'https://github.com/rustwasm/wasm-bindgen/releases/download/$version/'
      'wasm-bindgen-$version-$archiveTarget.$ext';
  stderr.writeln('[hook] Downloading wasm-bindgen $version from $url');

  cachedDir.createSync(recursive: true);
  final archivePath = '${cachedDir.path}${Platform.pathSeparator}$ext.$ext';
  await _run('curl', ['-fsSL', url, '-o', archivePath], packageRoot);

  if (Platform.isWindows) {
    await _run('tar', ['-xf', archivePath, '-C', cachedDir.path], packageRoot);
  } else {
    await _run('tar', ['-xzf', archivePath, '-C', cachedDir.path], packageRoot);
  }

  final extracted = cachedDir
      .listSync(recursive: true)
      .whereType<File>()
      .where(
        (f) =>
            f.path.endsWith('wasm-bindgen${Platform.isWindows ? '.exe' : ''}'),
      )
      .toList();
  if (extracted.isEmpty) {
    throw StateError('wasm-bindgen binary not found after extracting $url');
  }

  final targetExe =
      '${cachedDir.path}${Platform.pathSeparator}wasm-bindgen'
      '${Platform.isWindows ? '.exe' : ''}';
  extracted.first.copySync(targetExe);
  if (!Platform.isWindows) {
    Process.runSync('chmod', ['+x', targetExe]);
  }
  File(archivePath).deleteSync();
  return targetExe;
}

String _archiveTarget() {
  if (Platform.isWindows) {
    return 'x86_64-pc-windows-msvc';
  }
  final arch = Process.runSync('uname', ['-m']).stdout.toString().trim();
  final isArm64 = arch == 'arm64' || arch == 'aarch64';
  if (Platform.isMacOS) {
    return isArm64 ? 'aarch64-apple-darwin' : 'x86_64-apple-darwin';
  }
  return isArm64 ? 'aarch64-unknown-linux-musl' : 'x86_64-unknown-linux-musl';
}

String? _findOnPath(String name) {
  final pathEnv = Platform.environment['PATH'] ?? '';
  final exeName = Platform.isWindows ? '$name.exe' : name;
  for (final dir in pathEnv.split(Platform.isWindows ? ';' : ':')) {
    if (dir.isEmpty) continue;
    final candidate = '$dir${Platform.pathSeparator}$exeName';
    if (File(candidate).existsSync()) {
      return candidate;
    }
  }
  return null;
}

Future<void> _run(
  String executable,
  List<String> arguments,
  Uri workingDirectory,
) async {
  final result = await Process.run(
    executable,
    arguments,
    workingDirectory: workingDirectory.toFilePath(),
    runInShell: Platform.isWindows,
  );
  if (result.exitCode != 0) {
    stderr.writeln(result.stdout);
    stderr.writeln(result.stderr);
    throw ProcessException(
      executable,
      arguments,
      'exit code ${result.exitCode}',
    );
  }
}
