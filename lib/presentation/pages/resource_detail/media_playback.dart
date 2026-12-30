import 'package:cosmox_client_flutter/core/sdk_proxy.dart';
import 'package:cosmox_client_flutter/presentation/pages/media_playback/video_player.dart';
import 'package:cosmox_client_flutter/presentation/pages/resource_detail/metadata_parser.dart';
import 'package:cosmox_client_flutter/src/rust/api/cosmox.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:logging/logging.dart';

// Playback helpers for the resource detail page: resolve authenticated media
// URLs and route to the video player.
final Logger _playbackLogger = Logger('MediaPlayback');

/// Resolves the auth-aware pull URL for a file node, or null when there is no
/// `data_file_map_id` or the pull fails.
Future<String?> mediaUrl(MetadataNode node) async {
  final id = node.dataFileMapId;
  if (id == null) return null;
  try {
    final url = await SdkProxy.instance.itemPull(id: id);
    return url.isEmpty ? null : url;
  } catch (error) {
    _playbackLogger.severe('Failed to resolve media URL', error);
    return null;
  }
}

/// Collects every metadata node that has a media file attached, in tree order.
List<MetadataNode> collectMediaNodes(MetadataNode root) {
  final out = <MetadataNode>[];
  void walk(MetadataNode node) {
    if (node.dataFileMapId != null) out.add(node);
    for (final child in node.subMetadatas) {
      walk(child);
    }
  }

  walk(root);
  return out;
}

/// Opens the player for all media nodes under [root], starting at [startAt]
/// when provided. This does not depend on any plugin-specific metadata shape.
Future<void> openMediaPlayback(
  BuildContext context,
  MetadataNode root, {
  MetadataNode? startAt,
}) async {
  final files = collectMediaNodes(root);
  final items = <PlaybackItem>[];
  int? resolvedStart;
  for (final file in files) {
    final url = await mediaUrl(file);
    if (url == null) continue;
    if (identical(file, startAt)) resolvedStart = items.length;
    final title = cleanFileName(file.name.isEmpty ? 'Media' : file.name);
    items.add(PlaybackItem(title: title, url: url));
  }
  if (items.isEmpty) return;

  final token = SdkProxy.instance.getToken();
  if (!context.mounted) return;

  context.push(
    '/player/video/playlist',
    extra: VideoPlaybackPayload(
      items: items,
      token: token,
      startIndex: resolvedStart ?? 0,
    ),
  );
}
