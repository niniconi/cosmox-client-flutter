import 'dart:convert';

import 'package:cosmox_client_flutter/core/sdk_proxy.dart';
import 'package:cosmox_client_flutter/l10n/app_localizations.dart';
import 'package:cosmox_client_flutter/presentation/pages/resource_detail/metadata_parser.dart';
import 'package:cosmox_client_flutter/src/rust/api/cosmox.dart';
import 'package:flutter/material.dart';

Future<void> showMetadataDetailDialog(BuildContext context, MetadataNode node) {
  return showDialog<void>(
    context: context,
    builder: (_) => _MetadataDetailDialog(node: node),
  );
}

class _MetadataDetailDialog extends StatelessWidget {
  const _MetadataDetailDialog({required this.node});

  final MetadataNode node;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final loc = AppLocalizations.of(context)!;
    final entries = node.extend.entries.toList(growable: false);
    final coverId = node.coverFileMapId;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (coverId != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                        width: 90,
                        height: 120,
                        child: _Cover(coverId: coverId),
                      ),
                    ),
                  if (coverId != null) const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      node.name,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              if (node.description.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  node.description,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: colorScheme.onSurface,
                  ),
                ),
              ],
              if (entries.isNotEmpty) ...[
                const SizedBox(height: 16),
                ...entries.map((entry) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 110,
                          child: Text(
                            entry.key,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            _formatExtendValue(entry.value),
                            style: TextStyle(
                              fontSize: 13,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(loc.close),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({required this.coverId});

  final BigInt coverId;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: coverUrl(coverId),
      builder: (context, snapshot) {
        final url = snapshot.hasData ? snapshot.data : null;
        return SdkProxy.instance.authImage(url, context: context);
      },
    );
  }
}

String _formatExtendValue(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return raw;
  try {
    final decoded = jsonDecode(trimmed);
    if (decoded is List) {
      return decoded
          .map((item) {
            if (item is Map && item['name'] is String) {
              return item['name'] as String;
            }
            return item.toString();
          })
          .join(' / ');
    }
    if (decoded is Map) {
      return decoded.entries
          .map((entry) => '${entry.key}: ${entry.value}')
          .join(', ');
    }
    return decoded.toString();
  } catch (_) {
    return raw;
  }
}
