import 'package:cosmox_client_flutter/src/rust/api/cosmox.dart';
import 'package:flutter/material.dart';

/// Generic fallback for resources without a plugin-provided detail UI.
class MetadataTreeView extends StatelessWidget {
  const MetadataTreeView({super.key, required this.metadata});

  final MetadataNode metadata;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (metadata.description.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(metadata.description),
          ),
        for (final child in metadata.subMetadatas) _MetadataTile(node: child),
      ],
    );
  }
}

class _MetadataTile extends StatelessWidget {
  const _MetadataTile({required this.node});

  final MetadataNode node;

  @override
  Widget build(BuildContext context) {
    if (node.subMetadatas.isEmpty) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(node.name),
        subtitle: node.description.isEmpty ? null : Text(node.description),
      );
    }
    return ExpansionTile(
      title: Text(node.name),
      subtitle: node.description.isEmpty ? null : Text(node.description),
      children: [
        for (final child in node.subMetadatas) _MetadataTile(node: child),
      ],
    );
  }
}
