import 'package:cosmox_client_flutter/core/sdk_proxy.dart';
import 'package:cosmox_client_flutter/presentation/pages/resource_detail/metadata_parser.dart';
import 'package:cosmox_client_flutter/presentation/widgets/page_switcher.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class SduiValue {
  const SduiValue._({this.literal, this.pointer});

  final dynamic literal;
  final String? pointer;

  factory SduiValue.fromJson(dynamic json) {
    if (json is Map && json.length == 1 && json['bind'] is String) {
      return SduiValue._(pointer: json['bind'] as String);
    }
    return SduiValue._(literal: json);
  }

  dynamic resolve(Map<String, dynamic> scope) {
    final path = pointer;
    if (path != null) return _resolvePointer(scope, path);
    return _resolveNested(literal, scope);
  }
}

class SduiAction {
  const SduiAction(this.action, this.args);

  final String action;
  final Map<String, SduiValue> args;

  factory SduiAction.fromJson(Map<String, dynamic> json) {
    final action = json['action'] as String? ?? '';
    final args = <String, SduiValue>{};
    json.forEach((key, value) {
      if (key != 'action') args[key] = SduiValue.fromJson(value);
    });
    return SduiAction(action, args);
  }

  dynamic arg(String name, Map<String, dynamic> scope) {
    return args[name]?.resolve(scope);
  }
}

class SduiDocument {
  const SduiDocument({required this.schemaVersion, required this.root});

  final int schemaVersion;
  final SduiNode root;

  factory SduiDocument.fromJson(Map<String, dynamic> json) {
    return SduiDocument(
      schemaVersion: (json['schema_version'] as num?)?.toInt() ?? 1,
      root: SduiNode.fromJson(_asMap(json['root'])),
    );
  }
}

class SduiNode {
  const SduiNode({
    required this.type,
    required this.props,
    required this.children,
    required this.on,
    this.id,
    this.template,
  });

  final String? id;
  final String type;
  final Map<String, SduiValue> props;
  final List<SduiNode> children;
  final SduiNode? template;
  final Map<String, SduiAction> on;

  factory SduiNode.fromJson(Map<String, dynamic> json) {
    final props = <String, SduiValue>{};
    final rawProps = json['props'];
    if (rawProps is Map) {
      rawProps.forEach((key, value) {
        props[key.toString()] = SduiValue.fromJson(value);
      });
    }

    final on = <String, SduiAction>{};
    final rawOn = json['on'];
    if (rawOn is Map) {
      rawOn.forEach((key, value) {
        if (value is Map) {
          on[key.toString()] = SduiAction.fromJson(
            Map<String, dynamic>.from(value),
          );
        }
      });
    }

    final children = <SduiNode>[];
    final rawChildren = json['children'];
    if (rawChildren is List) {
      for (final child in rawChildren) {
        if (child is Map) {
          children.add(SduiNode.fromJson(Map<String, dynamic>.from(child)));
        }
      }
    }

    final rawTemplate = json['template'];
    final template = rawTemplate is Map
        ? SduiNode.fromJson(Map<String, dynamic>.from(rawTemplate))
        : null;

    return SduiNode(
      id: json['id'] as String?,
      type: json['type'] as String? ?? '',
      props: props,
      children: children,
      template: template,
      on: on,
    );
  }
}

class SduiActionCallbacks {
  const SduiActionCallbacks({
    required this.onOpenResource,
    required this.onPageChanged,
    this.onRefresh,
    this.onInvokeCommand,
  });

  final void Function(BigInt rid) onOpenResource;
  final void Function(int page) onPageChanged;
  final VoidCallback? onRefresh;
  final void Function(String command, Map<String, dynamic> args)?
  onInvokeCommand;
}

class SduiSlot extends StatefulWidget {
  const SduiSlot({
    super.key,
    required this.slot,
    required this.context,
    required this.fallback,
    required this.callbacks,
    this.revision = 0,
    this.fill = false,
  });

  final String slot;
  final Map<String, dynamic> context;
  final Widget fallback;
  final SduiActionCallbacks callbacks;
  final int revision;
  final bool fill;

  @override
  State<SduiSlot> createState() => _SduiSlotState();
}

class _SduiSlotState extends State<SduiSlot> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant SduiSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.slot != widget.slot ||
        oldWidget.revision != widget.revision) {
      _future = _load();
    }
  }

  Future<List<Map<String, dynamic>>> _load() {
    return SdkProxy.instance.uiContributions(slot: widget.slot);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return widget.fallback;
        }

        final children = snapshot.data!
            .map((contribution) {
              final rawDocument = contribution['document'];
              if (rawDocument is! Map) return const SizedBox.shrink();
              final document = SduiDocument.fromJson(
                Map<String, dynamic>.from(rawDocument),
              );
              return SduiRenderer(
                document: document,
                context: widget.context,
                callbacks: widget.callbacks,
              );
            })
            .toList(growable: false);
        if (widget.fill) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children
                .map((child) => Expanded(child: child))
                .toList(growable: false),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        );
      },
    );
  }
}

class SduiRenderer extends StatelessWidget {
  const SduiRenderer({
    super.key,
    required this.document,
    required this.context,
    required this.callbacks,
  });

  final SduiDocument document;
  final Map<String, dynamic> context;
  final SduiActionCallbacks callbacks;

  @override
  Widget build(BuildContext context) {
    return _buildNode(context, document.root, {'context': this.context});
  }

  Widget _buildNode(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
  ) {
    switch (node.type) {
      case 'section':
        return _buildSection(context, node, scope);
      case 'column':
        return _buildFlex(context, node, scope, direction: Axis.vertical);
      case 'row':
        return _buildFlex(context, node, scope, direction: Axis.horizontal);
      case 'stack':
        return _buildStack(context, node, scope);
      case 'tabs':
        return _buildTabs(context, node, scope);
      case 'divider':
        return _buildDivider(context, node, scope);
      case 'text':
        return _buildText(context, node, scope);
      case 'markdown':
        return Text(
          _asText(_prop(node, 'value', scope)) ?? '',
          style: Theme.of(context).textTheme.bodyMedium,
        );
      case 'badge':
        return _buildBadge(context, node, scope);
      case 'image':
        return _buildImage(
          context,
          _prop(node, 'source', scope),
          width: _asDouble(_prop(node, 'width', scope)),
          height: _asDouble(_prop(node, 'height', scope)),
          fit: _boxFit(_prop(node, 'fit', scope)),
        );
      case 'card':
        return _buildCard(context, node, scope);
      case 'grid':
        return _buildGrid(context, node, scope);
      case 'list':
        return _buildList(context, node, scope);
      case 'list_tile':
        return _buildListTile(context, node, scope);
      case 'pagination':
        return _buildPagination(context, node, scope);
      case 'alphabet_index':
        return _buildAlphabetIndex(context, node, scope);
      case 'button':
        return _buildButton(context, node, scope);
      case 'key_value':
        return _buildKeyValue(context, node, scope);
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildSection(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
  ) {
    final title = _asText(_prop(node, 'title', scope));
    final subtitle = _asText(_prop(node, 'subtitle', scope));
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final spacing = _asDouble(_prop(node, 'spacing', scope)) ?? 12;
    final children = <Widget>[];

    if (title != null && title.isNotEmpty) {
      children.add(
        Text(
          title,
          style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
      );
    }
    if (subtitle != null && subtitle.isNotEmpty) {
      children.add(
        Text(
          subtitle,
          style: textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
            height: 1.4,
          ),
        ),
      );
    }
    for (final child in node.children) {
      if (children.isNotEmpty && spacing > 0) {
        children.add(SizedBox(height: spacing));
      }
      children.add(_buildNode(context, child, scope));
    }

    final onTap = node.on['tap'];
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap == null ? null : () => _dispatch(context, onTap, scope),
        child: Padding(
          padding: _asEdgeInsets(_prop(node, 'padding', scope), fallback: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        ),
      ),
    );
  }

  Widget _buildFlex(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope, {
    required Axis direction,
  }) {
    final spacing = _asDouble(_prop(node, 'spacing', scope)) ?? 0;
    final padding = _asEdgeInsets(_prop(node, 'padding', scope));
    final children = node.children
        .map((child) => _buildNode(context, child, scope))
        .toList(growable: false);
    final spaced = <Widget>[];

    for (var i = 0; i < children.length; i++) {
      if (i > 0 && spacing > 0) {
        spaced.add(
          direction == Axis.vertical
              ? SizedBox(height: spacing)
              : SizedBox(width: spacing),
        );
      }
      spaced.add(children[i]);
    }

    final flex = direction == Axis.vertical
        ? Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: _mainAxisAlignment(
              _prop(node, 'main_axis_alignment', scope),
            ),
            crossAxisAlignment: _crossAxisAlignment(
              _prop(node, 'cross_axis_alignment', scope),
              fallback: CrossAxisAlignment.start,
            ),
            children: spaced,
          )
        : Row(
            mainAxisAlignment: _mainAxisAlignment(
              _prop(node, 'main_axis_alignment', scope),
            ),
            crossAxisAlignment: _crossAxisAlignment(
              _prop(node, 'cross_axis_alignment', scope),
              fallback: CrossAxisAlignment.center,
            ),
            children: spaced,
          );

    return Padding(padding: padding, child: flex);
  }

  Widget _buildTabs(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
  ) {
    final count = node.children.length;
    if (count == 0) return const SizedBox.shrink();
    final rawLabels = _prop(node, 'labels', scope);
    final labels = rawLabels is List
        ? rawLabels.map((label) => _asText(label) ?? '').toList(growable: false)
        : const <String>[];
    final tabs = List.generate(
      count,
      (index) => Tab(text: index < labels.length ? labels[index] : ''),
    );
    return DefaultTabController(
      length: count,
      child: Column(
        children: [
          TabBar(isScrollable: count > 3, tabs: tabs),
          Expanded(
            child: TabBarView(
              children: node.children
                  .map(
                    (child) => SingleChildScrollView(
                      child: _buildNode(context, child, scope),
                    ),
                  )
                  .toList(growable: false),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
  ) {
    final padding = _asEdgeInsets(_prop(node, 'padding', scope), fallback: 8);
    return Padding(padding: padding, child: const Divider(height: 1));
  }

  Widget _buildBadge(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
  ) {
    final value = _asText(_prop(node, 'value', scope)) ?? '';
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        value,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: colorScheme.onSecondaryContainer,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildButton(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
  ) {
    final label = _asText(_prop(node, 'label', scope)) ?? '';
    final variant = _asText(_prop(node, 'variant', scope)) ?? 'filled';
    final onPressed = node.on['tap'] == null
        ? null
        : () => _dispatch(context, node.on['tap'], scope);
    final child = Text(label);

    switch (variant) {
      case 'tonal':
        return FilledButton.tonal(onPressed: onPressed, child: child);
      case 'outlined':
        return OutlinedButton(onPressed: onPressed, child: child);
      case 'text':
        return TextButton(onPressed: onPressed, child: child);
      default:
        return FilledButton(onPressed: onPressed, child: child);
    }
  }

  Widget _buildKeyValue(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
  ) {
    final label = _asText(_prop(node, 'label', scope)) ?? '';
    final value = _asText(_prop(node, 'value', scope)) ?? '';
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: textTheme.labelMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(value, style: textTheme.bodyMedium)),
        ],
      ),
    );
  }

  Widget _buildStack(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
  ) {
    if (node.children.isEmpty) return const SizedBox.shrink();
    final first = _buildNode(context, node.children.first, scope);
    if (node.children.length == 1) return first;

    return Stack(
      children: [
        first,
        ...node.children
            .skip(1)
            .map(
              (child) => Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                child: Center(child: _buildNode(context, child, scope)),
              ),
            ),
      ],
    );
  }

  Widget _buildText(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
  ) {
    final value = _asText(_prop(node, 'value', scope)) ?? '';
    final styleName = _asText(_prop(node, 'style', scope)) ?? 'body';
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final maxLines = _asInt(_prop(node, 'max_lines', scope));

    final style = switch (styleName) {
      'headline' => textTheme.headlineSmall,
      'title' => textTheme.titleLarge,
      'subtitle' => textTheme.titleMedium,
      'caption' => textTheme.bodySmall?.copyWith(
        color: colorScheme.onSurfaceVariant,
      ),
      'label' => textTheme.labelLarge,
      _ => textTheme.bodyMedium,
    };

    return Text(
      value,
      style: style,
      maxLines: maxLines,
      overflow: maxLines == null ? TextOverflow.visible : TextOverflow.ellipsis,
      textAlign: _textAlign(_prop(node, 'text_align', scope)),
    );
  }

  Widget _buildImage(
    BuildContext context,
    dynamic source, {
    double? width,
    double? height,
    BoxFit fit = BoxFit.cover,
  }) {
    if (source is String && source.isNotEmpty) {
      return SdkProxy.instance.authImage(
        source,
        context: context,
        width: width,
        height: height,
        fit: fit,
      );
    }
    if (source is BigInt) {
      return FutureBuilder<String?>(
        future: coverUrl(source),
        builder: (context, snapshot) {
          return SdkProxy.instance.authImage(
            snapshot.hasData ? snapshot.data : null,
            context: context,
            width: width,
            height: height,
            fit: fit,
          );
        },
      );
    }
    if (source is int) {
      return _buildImage(
        context,
        BigInt.from(source),
        width: width,
        height: height,
        fit: fit,
      );
    }
    return SdkProxy.instance.authImage(
      null,
      context: context,
      width: width,
      height: height,
      fit: fit,
    );
  }

  Widget _buildCard(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
  ) {
    final title = _asText(_prop(node, 'title', scope));
    final subtitle = _asText(_prop(node, 'subtitle', scope));
    final cover = _prop(node, 'cover', scope);
    final coverHeight = _asDouble(_prop(node, 'cover_height', scope)) ?? 200;
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _dispatch(context, node.on['tap'], scope),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: coverHeight, child: _buildImage(context, cover)),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title ?? 'Unknown name',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle != null && subtitle.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        height: 1.25,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGrid(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
  ) {
    final items = _prop(node, 'items', scope);
    final list = items is List ? items : const [];
    final selected = _selectItems(node, scope, list);
    if (selected.isEmpty) {
      return _buildEmptyState(context, node, scope);
    }

    final template = node.template;
    if (template == null) return const SizedBox.shrink();

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: _asEdgeInsets(_prop(node, 'padding', scope), fallback: 16),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent:
            _asDouble(_prop(node, 'max_cross_axis_extent', scope)) ?? 150,
        mainAxisExtent:
            _asDouble(_prop(node, 'main_axis_extent', scope)) ?? 250,
        crossAxisSpacing:
            _asDouble(_prop(node, 'cross_axis_spacing', scope)) ?? 10,
        mainAxisSpacing:
            _asDouble(_prop(node, 'main_axis_spacing', scope)) ?? 10,
      ),
      itemCount: selected.length,
      itemBuilder: (context, index) {
        final itemScope = {...scope, 'item': selected[index]};
        return _buildNode(context, template, itemScope);
      },
    );
  }

  Widget _buildList(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
  ) {
    final items = _prop(node, 'items', scope);
    final list = items is List ? items : const [];
    final selected = _selectItems(node, scope, list);
    if (selected.isEmpty) {
      return _buildEmptyState(context, node, scope);
    }

    final template = node.template;
    if (template == null) return const SizedBox.shrink();

    final spacing = _asDouble(_prop(node, 'spacing', scope)) ?? 8;
    final children = <Widget>[];
    for (var i = 0; i < selected.length; i++) {
      if (i > 0 && spacing > 0) {
        children.add(SizedBox(height: spacing));
      }
      final itemScope = {...scope, 'item': selected[i]};
      children.add(_buildNode(context, template, itemScope));
    }

    return Padding(
      padding: _asEdgeInsets(_prop(node, 'padding', scope)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _buildListTile(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
  ) {
    final title = _asText(_prop(node, 'title', scope));
    final subtitle = _asText(_prop(node, 'subtitle', scope));
    final leading = _prop(node, 'leading', scope);
    final trailing = _asText(_prop(node, 'trailing', scope));
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    Widget? leadingWidget;
    if (leading != null) {
      leadingWidget = ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 48,
          height: 64,
          child: _buildImage(context, leading),
        ),
      );
    }

    return Material(
      color: colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: leadingWidget,
        title: Text(
          title ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
        subtitle: subtitle == null || subtitle.isEmpty
            ? null
            : Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
        trailing: trailing == null || trailing.isEmpty
            ? null
            : Text(trailing, style: textTheme.labelSmall),
        onTap: node.on['tap'] == null
            ? null
            : () => _dispatch(context, node.on['tap'], scope),
      ),
    );
  }

  Widget _buildEmptyState(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
  ) {
    final emptyText = _asText(_prop(node, 'empty_text', scope)) ?? '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Center(
        child: Text(
          emptyText,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  List<dynamic> _selectItems(
    SduiNode node,
    Map<String, dynamic> scope,
    List<dynamic> items,
  ) {
    final filter = _prop(node, 'filter', scope);
    var result = items;

    if (filter is Map) {
      result = items
          .where((item) {
            if (item is! Map) return false;
            for (final entry in filter.entries) {
              final actual = _resolvePointer(
                Map<String, dynamic>.from(item),
                '/${entry.key}',
              );
              if (!_matchesFilter(actual, entry.value)) return false;
            }
            return true;
          })
          .toList(growable: false);
    }

    final sort = _prop(node, 'sort', scope);
    if (sort is List && sort.isNotEmpty) {
      result = _sortItems(result, sort);
    }

    final limit = _asInt(_prop(node, 'limit', scope));
    if (limit != null && limit >= 0 && result.length > limit) {
      result = result.take(limit).toList(growable: false);
    }
    return result;
  }

  Widget _buildPagination(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
  ) {
    final current = _asInt(_prop(node, 'current', scope)) ?? 1;
    final total = _asInt(_prop(node, 'total', scope)) ?? 1;
    final safeTotal = total < 1 ? 1 : total;
    final safeCurrent = current < 1
        ? 1
        : (current > safeTotal ? safeTotal : current);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: PageSwitcher(
          currentPage: safeCurrent,
          totalPages: safeTotal,
          onPageChanged: (page) {
            final eventScope = {
              ...scope,
              'event': {'page': page},
            };
            _dispatch(context, node.on['change'], eventScope);
          },
        ),
      ),
    );
  }

  Widget _buildAlphabetIndex(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
  ) {
    final letters = _prop(node, 'letters', scope);
    final list = letters is List
        ? letters.whereType<String>().toList(growable: false)
        : const <String>[];
    final direction = _asText(_prop(node, 'direction', scope)) ?? 'vertical';
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final children = list
        .map((letter) {
          return Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _dispatch(context, node.on['tap'], {
                ...scope,
                'event': {'letter': letter},
              }),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(
                  letter,
                  style: textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    height: 1.0,
                  ),
                ),
              ),
            ),
          );
        })
        .toList(growable: false);

    if (direction == 'horizontal') {
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: 2,
        runSpacing: 2,
        children: children,
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(20),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }

  void _dispatch(
    BuildContext context,
    SduiAction? action,
    Map<String, dynamic> scope,
  ) {
    if (action == null) return;
    switch (action.action) {
      case 'open_resource':
        final rid = action.arg('rid', scope);
        if (rid is BigInt) {
          callbacks.onOpenResource(rid);
        } else if (rid is int) {
          callbacks.onOpenResource(BigInt.from(rid));
        }
        break;
      case 'change_page':
        final page = action.arg('page', scope);
        if (page is num) callbacks.onPageChanged(page.toInt());
        break;
      case 'refresh':
        callbacks.onRefresh?.call();
        break;
      case 'open_external_url':
        final url = action.arg('url', scope);
        if (url is String && url.startsWith('https://')) {
          launchUrl(Uri.parse(url));
        }
        break;
      case 'invoke_command':
        final command = action.arg('command', scope);
        final args = action.arg('args', scope);
        if (command is String) {
          callbacks.onInvokeCommand?.call(
            command,
            args is Map
                ? Map<String, dynamic>.from(args)
                : const <String, dynamic>{},
          );
        }
        break;
    }
  }

  dynamic _prop(SduiNode node, String name, Map<String, dynamic> scope) {
    return node.props[name]?.resolve(scope);
  }
}

bool _matchesFilter(dynamic actual, dynamic expected) {
  if (expected is Map) {
    if (expected.containsKey('exists')) {
      final want = expected['exists'] == true;
      return (actual != null) == want;
    }
    if (expected.containsKey('prefix')) {
      final prefix = expected['prefix'];
      return prefix is String && actual is String && actual.startsWith(prefix);
    }
    if (expected.containsKey('eq')) return actual == expected['eq'];
    if (expected.containsKey('ne')) return actual != expected['ne'];
    if (expected.containsKey('contains')) {
      final needle = expected['contains'];
      if (actual is String && needle is String) {
        return actual.contains(needle);
      }
      if (actual is List) return actual.contains(needle);
      return false;
    }
    if (expected.containsKey('in')) {
      final candidates = expected['in'];
      return candidates is List && candidates.contains(actual);
    }
  }
  return actual == expected;
}

List<dynamic> _sortItems(List<dynamic> items, List<dynamic> specs) {
  final indexed = List.generate(
    items.length,
    (index) => (index: index, value: items[index]),
  );
  indexed.sort((left, right) {
    for (final spec in specs) {
      if (spec is! Map) continue;
      final path = spec['path'];
      if (path is! String) continue;
      final leftValue = _resolvePointer(left.value, '/$path');
      final rightValue = _resolvePointer(right.value, '/$path');
      final comparison = _compareSortValues(
        leftValue,
        rightValue,
        spec['type'],
      );
      if (comparison != 0) {
        return spec['order'] == 'desc' ? -comparison : comparison;
      }
    }
    return left.index.compareTo(right.index);
  });
  return indexed.map((entry) => entry.value).toList(growable: false);
}

int _compareSortValues(dynamic left, dynamic right, dynamic type) {
  if (type == 'number') {
    final leftNumber = _asDouble(left);
    final rightNumber = _asDouble(right);
    if (leftNumber == null && rightNumber == null) return 0;
    if (leftNumber == null) return 1;
    if (rightNumber == null) return -1;
    return leftNumber.compareTo(rightNumber);
  }
  final leftText = _asText(left) ?? '';
  final rightText = _asText(right) ?? '';
  return leftText.compareTo(rightText);
}

dynamic _resolveNested(dynamic value, Map<String, dynamic> scope) {
  if (value is Map) {
    if (value.length == 1 && value['bind'] is String) {
      return _resolvePointer(scope, value['bind'] as String);
    }
    final resolved = <String, dynamic>{};
    value.forEach((key, item) {
      resolved[key.toString()] = _resolveNested(item, scope);
    });
    return resolved;
  }
  if (value is List) {
    return value
        .map((item) => _resolveNested(item, scope))
        .toList(growable: false);
  }
  return value;
}

dynamic _resolvePointer(Map<String, dynamic> scope, String pointer) {
  final parts = pointer.split('/').where((part) => part.isNotEmpty).toList();
  dynamic current = scope;
  for (final part in parts) {
    if (current is Map) {
      current = current[part];
    } else if (current is List) {
      final index = int.tryParse(part);
      if (index == null || index < 0 || index >= current.length) return null;
      current = current[index];
    } else {
      return null;
    }
    if (current == null) return null;
  }
  return current;
}

Map<String, dynamic> _asMap(dynamic value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return const <String, dynamic>{};
}

String? _asText(dynamic value) {
  if (value == null) return null;
  if (value is String) return value;
  return value.toString();
}

int? _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is BigInt) return value.toInt();
  return null;
}

double? _asDouble(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

EdgeInsets _asEdgeInsets(dynamic value, {double fallback = 0}) {
  if (value is num) return EdgeInsets.all(value.toDouble());
  if (value is List) {
    final values = <double>[];
    for (final item in value) {
      if (item is num) {
        values.add(item.toDouble());
      } else if (item is String) {
        final parsed = double.tryParse(item);
        if (parsed == null) return EdgeInsets.all(fallback);
        values.add(parsed);
      } else {
        return EdgeInsets.all(fallback);
      }
    }
    if (values.length == 2) {
      return EdgeInsets.symmetric(horizontal: values[0], vertical: values[1]);
    }
    if (values.length == 4) {
      return EdgeInsets.fromLTRB(values[0], values[1], values[2], values[3]);
    }
  }
  return EdgeInsets.all(fallback);
}

MainAxisAlignment _mainAxisAlignment(dynamic value) {
  switch (value) {
    case 'center':
      return MainAxisAlignment.center;
    case 'end':
      return MainAxisAlignment.end;
    case 'space_between':
      return MainAxisAlignment.spaceBetween;
    case 'space_around':
      return MainAxisAlignment.spaceAround;
    case 'space_evenly':
      return MainAxisAlignment.spaceEvenly;
    default:
      return MainAxisAlignment.start;
  }
}

CrossAxisAlignment _crossAxisAlignment(
  dynamic value, {
  CrossAxisAlignment fallback = CrossAxisAlignment.start,
}) {
  switch (value) {
    case 'start':
      return CrossAxisAlignment.start;
    case 'center':
      return CrossAxisAlignment.center;
    case 'end':
      return CrossAxisAlignment.end;
    case 'stretch':
      return CrossAxisAlignment.stretch;
    default:
      return fallback;
  }
}

TextAlign? _textAlign(dynamic value) {
  switch (value) {
    case 'start':
      return TextAlign.start;
    case 'center':
      return TextAlign.center;
    case 'end':
      return TextAlign.end;
    case 'justify':
      return TextAlign.justify;
    default:
      return null;
  }
}

BoxFit _boxFit(dynamic value) {
  switch (value) {
    case 'contain':
      return BoxFit.contain;
    case 'fill':
      return BoxFit.fill;
    case 'fitWidth':
      return BoxFit.fitWidth;
    case 'fitHeight':
      return BoxFit.fitHeight;
    case 'none':
      return BoxFit.none;
    case 'scaleDown':
      return BoxFit.scaleDown;
    default:
      return BoxFit.cover;
  }
}
