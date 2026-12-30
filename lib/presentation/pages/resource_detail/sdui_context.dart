import 'dart:convert';

import 'package:cosmox_client_flutter/l10n/app_localizations.dart';
import 'package:cosmox_client_flutter/src/rust/api/cosmox.dart';

/// Builds the host context for the generic resource detail slots.
class ResourceDetailSdui {
  ResourceDetailSdui._({required this.context, required this.nodes});

  final Map<String, dynamic> context;
  final List<MetadataNode> nodes;

  MetadataNode? node(int id) {
    if (id < 0 || id >= nodes.length) return null;
    return nodes[id];
  }

  factory ResourceDetailSdui.build({
    required Resource resource,
    required MetadataNode metadata,
    required AppLocalizations loc,
    required double statusBarTop,
  }) {
    final nodes = <MetadataNode>[];
    final serialized = _serializeMetadata(metadata, nodes);
    return ResourceDetailSdui._(
      context: <String, dynamic>{
        'resource': <String, dynamic>{
          'rid': resource.rid,
          'name': resource.name,
          'description': resource.description,
          'level': resource.level.toInt(),
          'cover_file_map_id': metadata.coverFileMapId,
        },
        'metadata': serialized,
        'labels': <String, dynamic>{
          'play_now': loc.playNow,
          'close': loc.close,
          'unnamed': loc.unnamed,
        },
        'layout': <String, dynamic>{
          'header_padding': <double>[20, statusBarTop + 10, 20, 20],
          'content_padding': <double>[20, 20, 20, 20],
        },
      },
      nodes: nodes,
    );
  }
}

Map<String, dynamic> _serializeMetadata(
  MetadataNode node,
  List<MetadataNode> nodes,
) {
  final id = nodes.length;
  nodes.add(node);
  final extendJson = <String, dynamic>{};
  node.extend.forEach((key, value) {
    extendJson[key] = _parseJson(value);
  });
  return <String, dynamic>{
    'id': id,
    'lid': node.lid,
    'rid': node.rid,
    'name': node.name,
    'description': node.description,
    'type': node.metadataType.name,
    'cover_file_map_id': node.coverFileMapId,
    'data_file_map_id': node.dataFileMapId,
    'url': node.url,
    'origin': node.origin,
    'flags': node.flags,
    'extend': node.extend,
    'extend_json': extendJson,
    'children': node.subMetadatas
        .map((child) => _serializeMetadata(child, nodes))
        .toList(growable: false),
  };
}

dynamic _parseJson(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return raw;
  try {
    return jsonDecode(trimmed);
  } catch (_) {
    return raw;
  }
}
