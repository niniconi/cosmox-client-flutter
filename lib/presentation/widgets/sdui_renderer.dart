import 'dart:ui' show ImageFilter;

import 'package:cosmox_client_flutter/core/sdk_proxy.dart';
import 'package:cosmox_client_flutter/presentation/pages/resource_detail/metadata_parser.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class SduiValue {
  const SduiValue._({this.literal, this.pointer, this.escaped = false});

  final dynamic literal;
  final String? pointer;
  final bool escaped;

  factory SduiValue.fromJson(dynamic json) {
    if (json is Map && json.length == 1) {
      if (json['\$bind'] is String) {
        return SduiValue._(pointer: json['\$bind'] as String);
      }
      if (json.containsKey('\$literal')) {
        return SduiValue._(literal: json['\$literal'], escaped: true);
      }
    }
    return SduiValue._(literal: json);
  }

  dynamic resolve(Map<String, dynamic> scope) {
    final path = pointer;
    if (path != null) return _resolvePointer(scope, path);
    if (escaped) return literal;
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
    required this.style,
    required this.slots,
    required this.children,
    required this.on,
    this.id,
    this.template,
    this.visible,
  });

  final String? id;
  final String type;
  final Map<String, SduiValue> props;
  final Map<String, dynamic> style;
  final Map<String, List<SduiNode>> slots;
  final List<SduiNode> children;
  final SduiNode? template;
  final Map<String, SduiAction> on;
  final SduiValue? visible;

  factory SduiNode.fromJson(Map<String, dynamic> json) {
    final props = <String, SduiValue>{};
    final rawProps = json['props'];
    if (rawProps is Map) {
      rawProps.forEach((key, value) {
        props[key.toString()] = SduiValue.fromJson(value);
      });
    }

    final style = <String, dynamic>{};
    final rawStyle = json['style'];
    if (rawStyle is Map) {
      style.addAll(Map<String, dynamic>.from(rawStyle));
    }

    final slots = <String, List<SduiNode>>{};
    final rawSlots = json['slots'];
    if (rawSlots is Map) {
      rawSlots.forEach((key, value) {
        final nodes = <SduiNode>[];
        if (value is List) {
          for (final item in value) {
            if (item is Map) {
              nodes.add(SduiNode.fromJson(Map<String, dynamic>.from(item)));
            }
          }
        } else if (value is Map) {
          nodes.add(SduiNode.fromJson(Map<String, dynamic>.from(value)));
        }
        slots[key.toString()] = nodes;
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

    final rawVisible = json['visible'];
    final visible = rawVisible == null ? null : SduiValue.fromJson(rawVisible);

    return SduiNode(
      id: json['id'] as String?,
      type: json['type'] as String? ?? '',
      props: props,
      style: style,
      slots: slots,
      children: children,
      template: template,
      on: on,
      visible: visible,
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
    this.contributions,
  });

  final String slot;
  final Map<String, dynamic> context;
  final Widget fallback;
  final SduiActionCallbacks callbacks;
  final int revision;
  final bool fill;
  final List<Map<String, dynamic>>? contributions;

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
        oldWidget.revision != widget.revision ||
        oldWidget.contributions != widget.contributions) {
      _future = _load();
    }
  }

  Future<List<Map<String, dynamic>>> _load() {
    final preloaded = widget.contributions;
    if (preloaded != null) return Future.value(preloaded);
    return SdkProxy.instance.uiContributions(slot: widget.slot);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          // Only show the fallback once the request settles; showing it while
          // loading flashes the native page before the slot content arrives.
          return snapshot.connectionState == ConnectionState.done
              ? widget.fallback
              : const SizedBox.shrink();
        }
        if (snapshot.data!.isEmpty) {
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

  static List<String> tabLabels(
    SduiDocument document,
    Map<String, dynamic> context,
  ) {
    if (document.root.type != 'tabs') return const [];
    final value = document.root.props['labels']?.resolve({'context': context});
    if (value is List) {
      return value.map((label) => _asText(label) ?? '').toList(growable: false);
    }
    return const [];
  }

  Widget _buildNode(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
  ) {
    final visible = node.visible;
    if (visible != null && !_isTruthy(visible.resolve(scope))) {
      return const SizedBox.shrink();
    }

    final style = _style(node, scope);
    switch (node.type) {
      case 'box':
        return _buildBox(context, node, scope, style);
      case 'flex':
        return _buildFlex(context, node, scope, style);
      case 'grid':
        return _buildGrid(context, node, scope, style);
      case 'stack':
        return _buildStack(context, node, scope, style);
      case 'scroll':
        return _buildScroll(context, node, scope, style);
      case 'text':
        return _buildText(context, node, scope, style);
      case 'media':
        return _buildMedia(context, node, scope, style);
      case 'icon':
        return _buildIcon(context, node, scope, style);
      case 'button':
        return _buildButton(context, node, scope, style);
      case 'spacer':
        return _buildSpacer(context, style);
      case 'divider':
        return _buildDivider(context, style);
      case 'page_header':
        return _buildPageHeader(context, node, scope, style);
      case 'tabs':
        return _buildTabs(context, node, scope, style);
      case 'section':
        return _buildSection(context, node, scope, style);
      case 'collection':
        return _buildCollection(context, node, scope, style);
      case 'item':
        return _buildItem(context, node, scope, style);
      case 'definition_list':
        return _buildDefinitionList(context, node, scope, style);
      case 'badge':
        return _buildBadge(context, node, scope, style);
      case 'action':
        return _buildAction(context, node, scope, style);
      case 'alphabet_index':
        return _buildAlphabetIndex(context, node, scope, style);
      default:
        return const SizedBox.shrink();
    }
  }

  Map<String, dynamic> _style(SduiNode node, Map<String, dynamic> scope) {
    final resolved = _resolveNested(node.style, scope);
    if (resolved is Map) return Map<String, dynamic>.from(resolved);
    return const <String, dynamic>{};
  }

  Widget _buildBox(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
    Map<String, dynamic> style,
  ) {
    final children = node.children
        .map((child) => _buildNode(context, child, scope))
        .toList(growable: false);
    Widget child;
    if (children.isEmpty) {
      child = const SizedBox.shrink();
    } else if (children.length == 1) {
      child = children.first;
    } else {
      child = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _withGap(children, _asDouble(style['gap']) ?? 0),
      );
    }
    final onTap = node.on['tap'];
    if (onTap != null) {
      child = InkWell(
        onTap: () => _dispatch(context, onTap, scope),
        child: child,
      );
    }
    return _applyStyle(context, child, style);
  }

  Widget _buildFlex(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
    Map<String, dynamic> style,
  ) {
    final direction = _asText(_prop(node, 'direction', scope)) ?? 'vertical';
    final horizontal = direction == 'horizontal';
    final gap = _asDouble(style['gap']) ?? 0;
    final wrap = style['wrap'] == true;
    final children = <Widget>[];
    for (final child in node.children) {
      final childStyle = _style(child, scope);
      Widget widget = _buildNode(context, child, scope);
      if (!wrap) {
        final flex = _asInt(childStyle['flex']);
        if (flex != null && flex > 0) {
          widget = Expanded(flex: flex, child: widget);
        }
      }
      children.add(widget);
    }

    if (wrap) {
      final wrapped = Wrap(
        direction: horizontal ? Axis.horizontal : Axis.vertical,
        spacing: gap,
        runSpacing: gap,
        alignment: _wrapAlignment(style['justify']),
        crossAxisAlignment: _wrapCrossAlignment(style['align']),
        children: children,
      );
      return _applyStyle(context, wrapped, style);
    }

    final spaced = _withGap(children, gap, horizontal: horizontal);
    final flex = horizontal
        ? Row(
            mainAxisAlignment: _justify(style['justify']),
            crossAxisAlignment: _align(
              style['align'],
              fallback: CrossAxisAlignment.center,
            ),
            children: spaced,
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: _justify(style['justify']),
            crossAxisAlignment: _align(
              style['align'],
              fallback: CrossAxisAlignment.start,
            ),
            children: spaced,
          );
    return _applyStyle(context, flex, style);
  }

  Widget _buildGrid(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
    Map<String, dynamic> style,
  ) {
    final columns = _asInt(_prop(node, 'columns', scope)) ?? 2;
    final gap = _asDouble(style['gap']) ?? 8;
    final children = node.children
        .map((child) => _buildNode(context, child, scope))
        .toList(growable: false);
    final grid = GridView.count(
      crossAxisCount: columns < 1 ? 1 : columns,
      crossAxisSpacing: gap,
      mainAxisSpacing: gap,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      children: children,
    );
    return _applyStyle(context, grid, style);
  }

  Widget _buildStack(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
    Map<String, dynamic> style,
  ) {
    if (node.children.isEmpty) return const SizedBox.shrink();
    final first = _buildNode(context, node.children.first, scope);
    if (node.children.length == 1) return _applyStyle(context, first, style);

    final stack = Stack(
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
    return _applyStyle(context, stack, style);
  }

  Widget _buildScroll(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
    Map<String, dynamic> style,
  ) {
    final children = node.children
        .map((child) => _buildNode(context, child, scope))
        .toList(growable: false);
    final column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: _withGap(children, _asDouble(style['gap']) ?? 0),
    );
    return _applyStyle(context, SingleChildScrollView(child: column), style);
  }

  Widget _buildText(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
    Map<String, dynamic> style,
  ) {
    final value = _asText(_prop(node, 'value', scope)) ?? '';
    if (value.isEmpty) return const SizedBox.shrink();
    final maxLines = _asInt(style['max_lines']);
    final text = Text(
      value,
      style: _textStyle(context, style),
      maxLines: maxLines,
      overflow: maxLines == null
          ? _textOverflow(style['overflow']) ?? TextOverflow.visible
          : _textOverflow(style['overflow']) ?? TextOverflow.ellipsis,
      textAlign: _textAlign(style['text_align']),
    );
    return _applyStyle(context, text, style);
  }

  Widget _buildMedia(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
    Map<String, dynamic> style,
  ) {
    final source = _prop(node, 'source', scope);
    final fit = _boxFit(style['media_fit']);
    final width = _asDouble(style['width']);
    final height = _asDouble(style['height']);
    Widget image = _imageWidget(
      context,
      source,
      width: width,
      height: height,
      fit: fit,
    );
    final shape = _asText(style['media_shape']);
    final radius = _resolveRadius(style['radius']);
    if (shape == 'circle') {
      image = ClipOval(child: image);
    } else if (radius != null) {
      image = ClipRRect(borderRadius: radius, child: image);
    }
    final aspect = _asDouble(style['aspect_ratio']);
    if (aspect != null && aspect > 0) {
      image = AspectRatio(aspectRatio: aspect, child: image);
    }
    return _applyStyle(context, image, style, applySize: false);
  }

  Widget _buildIcon(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
    Map<String, dynamic> style,
  ) {
    final name = _asText(_prop(node, 'name', scope)) ?? '';
    final size =
        _asDouble(style['width']) ??
        _asDouble(style['height']) ??
        _asDouble(style['font_size']) ??
        24;
    final icon = Icon(
      _iconData(name),
      size: size,
      color: _resolveColor(context, style['color']),
    );
    return _applyStyle(context, icon, style, applySize: false);
  }

  Widget _buildButton(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
    Map<String, dynamic> style,
  ) {
    final label = _asText(_prop(node, 'label', scope)) ?? '';
    final variant = _asText(_prop(node, 'variant', scope)) ?? 'filled';
    final onTap = node.on['tap'];
    final onPressed = onTap == null
        ? null
        : () => _dispatch(context, onTap, scope);
    final buttonStyle = _buttonStyle(context, style);
    final child = Text(label);

    switch (variant) {
      case 'tonal':
        return FilledButton.tonal(
          onPressed: onPressed,
          style: buttonStyle,
          child: child,
        );
      case 'outlined':
        return OutlinedButton(
          onPressed: onPressed,
          style: buttonStyle,
          child: child,
        );
      case 'text':
        return TextButton(
          onPressed: onPressed,
          style: buttonStyle,
          child: child,
        );
      default:
        return FilledButton(
          onPressed: onPressed,
          style: buttonStyle,
          child: child,
        );
    }
  }

  Widget _buildSpacer(BuildContext context, Map<String, dynamic> style) {
    final width = _asDouble(style['width']);
    final height = _asDouble(style['height']);
    return SizedBox(width: width, height: height);
  }

  Widget _buildDivider(BuildContext context, Map<String, dynamic> style) {
    final divider = Divider(color: _resolveColor(context, style['color']));
    return _applyStyle(context, divider, style);
  }

  Widget _buildPageHeader(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
    Map<String, dynamic> style,
  ) {
    final media = _slotWidget(context, node, 'media', scope);
    final title = _slotWidget(context, node, 'title', scope);
    final subtitle = _slotWidget(context, node, 'subtitle', scope);
    final badges = _slotWidgets(context, node, 'badges', scope);
    final actions = _slotWidgets(context, node, 'actions', scope);
    final colorScheme = Theme.of(context).colorScheme;
    final padding = style['padding'] != null
        ? _asEdgeInsets(style['padding'])
        : EdgeInsets.only(
            top: MediaQuery.of(context).padding.top + 10,
            left: 20,
            right: 20,
            bottom: 20,
          );

    final background = _pageHeaderBackground(context, style);
    final settings = context
        .dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
    final isCollapsed =
        settings != null && settings.currentExtent <= settings.minExtent + 20;
    final mediaWidget = media == null
        ? null
        : AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: isCollapsed ? 0 : 1,
            child: Container(
              height: 160,
              decoration: BoxDecoration(
                boxShadow: [
                  BoxShadow(
                    color: colorScheme.outline.withAlpha(66),
                    blurRadius: 10,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: AspectRatio(
                aspectRatio: 3 / 4,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox.expand(child: media),
                ),
              ),
            ),
          );

    final content = Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (mediaWidget != null) ...[mediaWidget, const SizedBox(width: 15)],
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null)
                  AnimatedScale(
                    duration: const Duration(milliseconds: 200),
                    scale: isCollapsed ? 0.77 : 1,
                    alignment: Alignment.centerLeft,
                    child: title,
                  ),
                if (!isCollapsed && badges.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 4, children: badges),
                ],
                if (!isCollapsed && subtitle != null) ...[
                  const SizedBox(height: 8),
                  subtitle,
                ],
                if (!isCollapsed && actions.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 4, children: actions),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    final header = Stack(
      fit: StackFit.expand,
      children: [
        if (background != null)
          background
        else
          Container(color: colorScheme.surface),
        content,
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.hasBoundedHeight) return header;
        final height = _asDouble(style['height']) ?? 320.0;
        return SizedBox(height: height, child: header);
      },
    );
  }

  Widget? _pageHeaderBackground(
    BuildContext context,
    Map<String, dynamic> style,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final background = _resolveColor(context, style['background']);
    final gradientColors = _gradientColors(context, style['gradient']);
    final blur = _asDouble(style['blur']) ?? 60;
    Widget? widget;
    if (gradientColors != null) {
      widget = Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: gradientColors,
          ),
        ),
      );
    } else if (background != null) {
      widget = Container(color: background);
    } else {
      widget = Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [colorScheme.shadow.withAlpha(75), colorScheme.surface],
          ),
        ),
      );
    }
    if (blur > 0) {
      widget = ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: widget,
        ),
      );
    }
    return widget;
  }

  Widget _buildTabs(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
    Map<String, dynamic> style,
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
    final tabsWidget = DefaultTabController(
      length: count,
      child: Column(
        children: [
          TabBar(
            tabAlignment: TabAlignment.center,
            isScrollable: count > 3,
            indicatorSize: TabBarIndicatorSize.label,
            dividerColor: Colors.transparent,
            tabs: tabs,
          ),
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final widget = _applyStyle(context, tabsWidget, style);
        if (constraints.hasBoundedHeight || style['height'] != null) {
          return widget;
        }
        return SizedBox(height: 400, child: widget);
      },
    );
  }

  Widget _buildSection(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
    Map<String, dynamic> style,
  ) {
    final title = _asText(_prop(node, 'title', scope));
    final subtitle = _asText(_prop(node, 'subtitle', scope));
    final collapsible = _prop(node, 'collapsible', scope) == true;
    final defaultExpanded = _prop(node, 'default_expanded', scope) == true;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final gap = _asDouble(style['gap']) ?? 12;
    final children = node.children
        .map((child) => _buildNode(context, child, scope))
        .toList(growable: false);

    final titleWidget = title == null || title.isEmpty
        ? null
        : Text(
            title,
            style: textTheme.titleMedium?.copyWith(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          );
    final subtitleWidget = subtitle == null || subtitle.isEmpty
        ? null
        : Text(
            subtitle,
            style: textTheme.bodySmall?.copyWith(
              fontSize: 13,
              color: colorScheme.onSurfaceVariant,
              height: 1.5,
            ),
          );
    final iconName = _asText(_prop(node, 'icon', scope));

    Widget content;
    if (collapsible) {
      content = ExpansionTile(
        maintainState: true,
        initiallyExpanded: defaultExpanded,
        leading: iconName == null || iconName.isEmpty
            ? null
            : Icon(_iconData(iconName), color: colorScheme.primary),
        title: titleWidget ?? const SizedBox.shrink(),
        subtitle: subtitleWidget,
        childrenPadding: EdgeInsets.only(top: gap),
        children: children,
      );
    } else {
      final items = <Widget>[];
      if (titleWidget != null) items.add(titleWidget);
      if (subtitleWidget != null) {
        if (items.isNotEmpty) items.add(const SizedBox(height: 6));
        items.add(subtitleWidget);
      }
      if (children.isNotEmpty) {
        if (items.isNotEmpty) items.add(SizedBox(height: gap));
        items.addAll(_withGap(children, gap));
      }
      content = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: items,
      );
    }

    final onTap = node.on['tap'];
    if (onTap != null) {
      content = InkWell(
        onTap: () => _dispatch(context, onTap, scope),
        child: content,
      );
    }
    return _applyStyle(context, content, style);
  }

  Widget _buildCollection(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
    Map<String, dynamic> style,
  ) {
    final items = _prop(node, 'items', scope);
    final list = items is List ? items : const [];
    final selected = _selectItems(node, scope, list);
    final emptyText = _asText(_prop(node, 'empty_text', scope)) ?? '';
    if (selected.isEmpty) {
      return _buildEmptyState(context, emptyText);
    }

    final template = node.template;
    if (template == null) return const SizedBox.shrink();

    final layout = _asText(_prop(node, 'layout', scope)) ?? 'list';
    final variant = _asText(_prop(node, 'variant', scope)) ?? 'row';
    final gap = _asDouble(style['gap']) ?? (layout == 'grid' ? 12 : 8);
    final widgets = selected
        .map(
          (item) => _buildNode(context, template, {
            ...scope,
            'item': item,
            '__variant': variant,
          }),
        )
        .toList(growable: false);

    Widget content;
    if (layout == 'grid') {
      final columns = _asInt(_prop(node, 'columns', scope));
      final mainAxisExtent = variant == 'card'
          ? 280.0
          : variant == 'avatar'
          ? 170.0
          : 80.0;
      content = GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        gridDelegate: columns != null && columns > 0
            ? SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: gap,
                mainAxisSpacing: gap,
                mainAxisExtent: mainAxisExtent,
              )
            : SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: variant == 'avatar' ? 120 : 200,
                crossAxisSpacing: gap,
                mainAxisSpacing: gap,
                mainAxisExtent: mainAxisExtent,
              ),
        itemCount: widgets.length,
        itemBuilder: (context, index) => widgets[index],
      );
    } else if (layout == 'wrap') {
      content = Wrap(spacing: gap, runSpacing: gap, children: widgets);
    } else {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _withGap(widgets, gap),
      );
    }
    return _applyStyle(context, content, style);
  }

  Widget _buildItem(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
    Map<String, dynamic> style,
  ) {
    final variant =
        _asText(_prop(node, 'variant', scope)) ??
        _asText(scope['__variant']) ??
        'row';
    final media = _prop(node, 'media', scope);
    final iconName = _asText(_prop(node, 'icon', scope));
    final title = _asText(_prop(node, 'title', scope)) ?? '';
    final subtitle = _asText(_prop(node, 'subtitle', scope));
    final trailing = _asText(_prop(node, 'trailing', scope));
    final children = node.children
        .map((child) => _buildNode(context, child, scope))
        .toList(growable: false);
    final onTap = node.on['tap'];
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    if (variant == 'card') {
      final radius =
          _resolveRadius(style['radius']) ?? BorderRadius.circular(12);
      final background =
          _resolveColor(context, style['background']) ??
          colorScheme.surfaceContainerLow;
      final border = _resolveBorder(context, style['border']);
      final mediaWidget = media == null
          ? null
          : SizedBox(
              height: 190,
              child: _imageWidget(
                context,
                media,
                width: double.infinity,
                height: 190,
                fit: BoxFit.cover,
              ),
            );
      final cardPadding = style['padding'] == null
          ? const EdgeInsets.all(8)
          : _asEdgeInsets(style['padding']);
      return Padding(
        padding: _asEdgeInsets(style['margin']),
        child: Material(
          color: background,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: border?.top ?? BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap == null
                ? null
                : () => _dispatch(context, onTap, scope),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ?mediaWidget,
                Padding(
                  padding: cardPadding,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title.isEmpty ? 'Unknown name' : title,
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
                      ..._withGap(children, 6),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (variant == 'avatar') {
      final mediaWidget = media == null
          ? CircleAvatar(
              radius: 30,
              backgroundColor: colorScheme.surfaceContainerHighest,
              child: Icon(Icons.person, color: colorScheme.onSurfaceVariant),
            )
          : ClipOval(
              child: SizedBox(
                width: 60,
                height: 60,
                child: _imageWidget(
                  context,
                  media,
                  width: 60,
                  height: 60,
                  fit: BoxFit.cover,
                ),
              ),
            );
      final content = InkWell(
        onTap: onTap == null ? null : () => _dispatch(context, onTap, scope),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            mediaWidget,
            const SizedBox(height: 6),
            Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall,
            ),
            if (subtitle != null && subtitle.isNotEmpty)
              Text(
                subtitle,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ..._withGap(children, 4),
          ],
        ),
      );
      return _applyStyle(context, content, style);
    }

    final leading = media != null
        ? ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 48,
              height: 64,
              child: _imageWidget(
                context,
                media,
                width: 48,
                height: 64,
                fit: BoxFit.cover,
              ),
            ),
          )
        : iconName != null && iconName.isNotEmpty
        ? Icon(_iconData(iconName), color: colorScheme.primary)
        : null;
    final tile = ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      leading: leading,
      title: Text(
        title,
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
      onTap: onTap == null ? null : () => _dispatch(context, onTap, scope),
    );
    final content = children.isEmpty
        ? tile
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [tile, ..._withGap(children, 6)],
          );
    return _applyStyle(context, content, style);
  }

  Widget _buildDefinitionList(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
    Map<String, dynamic> style,
  ) {
    final raw = _prop(node, 'items', scope);
    final entries = <Map<String, dynamic>>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) entries.add(Map<String, dynamic>.from(item));
      }
    } else if (raw is Map) {
      raw.forEach((key, value) {
        entries.add({'label': key.toString(), 'value': value});
      });
    }
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final gap = _asDouble(style['gap']) ?? 8;
    final rows = entries
        .map(
          (entry) => Padding(
            padding: EdgeInsets.only(bottom: gap),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 130,
                  child: Text(
                    _asText(entry['label']) ?? '',
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    _asText(entry['value']) ?? '',
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 13,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        )
        .toList(growable: false);
    return _applyStyle(
      context,
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: rows,
      ),
      style,
    );
  }

  Widget _buildBadge(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
    Map<String, dynamic> style,
  ) {
    final label = _asText(_prop(node, 'label', scope)) ?? '';
    if (label.isEmpty) return const SizedBox.shrink();
    final tone = _asText(_prop(node, 'tone', scope));
    final colorScheme = Theme.of(context).colorScheme;
    final background =
        _resolveColor(context, style['background']) ??
        (tone == 'warning'
            ? colorScheme.tertiary
            : tone == 'accent'
            ? colorScheme.primaryContainer
            : colorScheme.surfaceContainerHighest);
    final foreground =
        _resolveColor(context, style['color']) ??
        (tone == 'warning'
            ? colorScheme.onPrimary
            : tone == 'accent'
            ? colorScheme.onPrimaryContainer
            : colorScheme.onSurface);
    final radius =
        _resolveRadius(style['radius']) ??
        (tone == 'warning'
            ? BorderRadius.circular(4)
            : BorderRadius.circular(8));
    final padding = style['padding'] == null
        ? (tone == 'warning'
              ? const EdgeInsets.symmetric(horizontal: 8, vertical: 2)
              : const EdgeInsets.symmetric(horizontal: 10, vertical: 4))
        : _asEdgeInsets(style['padding']);
    final badge = Container(
      padding: padding,
      decoration: BoxDecoration(color: background, borderRadius: radius),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: foreground,
          fontWeight: tone == 'warning' ? FontWeight.w700 : FontWeight.w600,
        ),
      ),
    );
    return _applyStyle(context, badge, style);
  }

  Widget _buildAction(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
    Map<String, dynamic> style,
  ) {
    final label = _asText(_prop(node, 'label', scope)) ?? '';
    final iconName = _asText(_prop(node, 'icon', scope));
    final variant = _asText(_prop(node, 'variant', scope)) ?? 'filled';
    final onTap = node.on['tap'];
    final onPressed = onTap == null
        ? null
        : () => _dispatch(context, onTap, scope);
    final icon = iconName == null || iconName.isEmpty
        ? null
        : Icon(_iconData(iconName));
    final buttonStyle = _buttonStyle(context, style);

    if (variant == 'icon' || (label.isEmpty && icon != null)) {
      return IconButton(
        onPressed: onPressed,
        icon: icon ?? const Icon(Icons.circle),
        style: buttonStyle,
      );
    }

    if (icon == null) {
      switch (variant) {
        case 'tonal':
          return FilledButton.tonal(
            onPressed: onPressed,
            style: buttonStyle,
            child: Text(label),
          );
        case 'outlined':
          return OutlinedButton(
            onPressed: onPressed,
            style: buttonStyle,
            child: Text(label),
          );
        case 'text':
          return TextButton(
            onPressed: onPressed,
            style: buttonStyle,
            child: Text(label),
          );
        default:
          return FilledButton(
            onPressed: onPressed,
            style: buttonStyle,
            child: Text(label),
          );
      }
    }

    switch (variant) {
      case 'tonal':
        return FilledButton.tonalIcon(
          onPressed: onPressed,
          style: buttonStyle,
          icon: icon,
          label: Text(label),
        );
      case 'outlined':
        return OutlinedButton.icon(
          onPressed: onPressed,
          style: buttonStyle,
          icon: icon,
          label: Text(label),
        );
      case 'text':
        return TextButton.icon(
          onPressed: onPressed,
          style: buttonStyle,
          icon: icon,
          label: Text(label),
        );
      default:
        return FilledButton.icon(
          onPressed: onPressed,
          style: buttonStyle,
          icon: icon,
          label: Text(label),
        );
    }
  }

  Widget _buildAlphabetIndex(
    BuildContext context,
    SduiNode node,
    Map<String, dynamic> scope,
    Map<String, dynamic> style,
  ) {
    final letters = _prop(node, 'letters', scope);
    final list = letters is List
        ? letters.whereType<String>().toList(growable: false)
        : const <String>[];
    final direction = _asText(_prop(node, 'direction', scope)) ?? 'vertical';
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final children = list
        .map(
          (letter) => Material(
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
          ),
        )
        .toList(growable: false);

    if (direction == 'horizontal') {
      return _applyStyle(
        context,
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 2,
          runSpacing: 2,
          children: children,
        ),
        style,
      );
    }

    final index = Container(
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
    return _applyStyle(context, index, style);
  }

  Widget _buildEmptyState(BuildContext context, String emptyText) {
    if (emptyText.isEmpty) return const SizedBox.shrink();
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

  Widget? _slotWidget(
    BuildContext context,
    SduiNode node,
    String name,
    Map<String, dynamic> scope,
  ) {
    final widgets = _slotWidgets(context, node, name, scope);
    return widgets.isEmpty ? null : widgets.first;
  }

  List<Widget> _slotWidgets(
    BuildContext context,
    SduiNode node,
    String name,
    Map<String, dynamic> scope,
  ) {
    final nodes = node.slots[name] ?? const <SduiNode>[];
    return nodes
        .map((child) => _buildNode(context, child, scope))
        .toList(growable: false);
  }

  List<Widget> _withGap(
    List<Widget> children,
    double gap, {
    bool horizontal = false,
  }) {
    if (children.isEmpty || gap <= 0) return children;
    final spaced = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        spaced.add(horizontal ? SizedBox(width: gap) : SizedBox(height: gap));
      }
      spaced.add(children[i]);
    }
    return spaced;
  }

  Widget _applyStyle(
    BuildContext context,
    Widget child,
    Map<String, dynamic> style, {
    bool applySize = true,
  }) {
    final decoration = _decoration(context, style);
    final padding = _asEdgeInsets(style['padding']);
    final margin = _asEdgeInsets(style['margin']);
    final width = applySize ? _asDouble(style['width']) : null;
    final height = applySize ? _asDouble(style['height']) : null;
    final minWidth = _asDouble(style['min_width']);
    final maxWidth = _asDouble(style['max_width']);
    final minHeight = _asDouble(style['min_height']);
    final maxHeight = _asDouble(style['max_height']);
    BoxConstraints? constraints;
    if (minWidth != null ||
        maxWidth != null ||
        minHeight != null ||
        maxHeight != null) {
      constraints = BoxConstraints(
        minWidth: minWidth ?? 0,
        maxWidth: maxWidth ?? double.infinity,
        minHeight: minHeight ?? 0,
        maxHeight: maxHeight ?? double.infinity,
      );
    }
    final clip = style['clip'] == true && decoration != null;
    Widget result = Container(
      width: width,
      height: height,
      constraints: constraints,
      margin: margin,
      padding: padding,
      decoration: decoration,
      clipBehavior: clip ? Clip.antiAlias : Clip.none,
      child: child,
    );
    final opacity = _asDouble(style['opacity']);
    if (opacity != null && opacity < 1) {
      result = Opacity(
        opacity: opacity.clamp(0.0, 1.0).toDouble(),
        child: result,
      );
    }
    final blur = _asDouble(style['blur']);
    if (blur != null && blur > 0) {
      result = ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: result,
        ),
      );
    }
    return result;
  }

  BoxDecoration? _decoration(BuildContext context, Map<String, dynamic> style) {
    final background = _resolveColor(context, style['background']);
    final gradientColors = _gradientColors(context, style['gradient']);
    final border = _resolveBorder(context, style['border']);
    final radius = _resolveRadius(style['radius']);
    final shadows = _resolveShadows(context, style['shadow']);
    if (background == null &&
        gradientColors == null &&
        border == null &&
        radius == null &&
        shadows == null) {
      return null;
    }
    return BoxDecoration(
      color: gradientColors == null ? background : null,
      gradient: gradientColors == null
          ? null
          : LinearGradient(colors: gradientColors),
      border: border,
      borderRadius: radius,
      boxShadow: shadows,
    );
  }

  List<Color>? _gradientColors(BuildContext context, dynamic value) {
    if (value is List) {
      final colors = value
          .map((item) => _resolveColor(context, item))
          .whereType<Color>()
          .toList(growable: false);
      return colors.length >= 2 ? colors : null;
    }
    if (value is Map) {
      return _gradientColors(context, value['colors']);
    }
    return null;
  }

  Border? _resolveBorder(BuildContext context, dynamic value) {
    if (value == null) return null;
    if (value is Map) {
      final color = _resolveColor(context, value['color']);
      final width = _asDouble(value['width']) ?? 1;
      if (color == null) return null;
      return Border.all(color: color, width: width);
    }
    final color = _resolveColor(context, value);
    return color == null ? null : Border.all(color: color);
  }

  List<BoxShadow>? _resolveShadows(BuildContext context, dynamic value) {
    if (value == null) return null;
    if (value is String) {
      final colorScheme = Theme.of(context).colorScheme;
      final blur = switch (value) {
        'low' => 8.0,
        'medium' => 16.0,
        'high' => 32.0,
        _ => 0.0,
      };
      if (blur == 0) return null;
      return [
        BoxShadow(
          color: colorScheme.shadow.withAlpha(40),
          blurRadius: blur,
          offset: const Offset(0, 2),
        ),
      ];
    }
    if (value is Map) {
      final color = _resolveColor(context, value['color']) ?? Colors.black26;
      return [
        BoxShadow(
          color: color,
          blurRadius: _asDouble(value['blur']) ?? 8,
          offset: Offset(
            _asDouble(value['x']) ?? 0,
            _asDouble(value['y']) ?? 2,
          ),
        ),
      ];
    }
    return null;
  }

  Color? _resolveColor(BuildContext context, dynamic value) {
    if (value == null) return null;
    if (value is Color) return value;
    if (value is int) return Color(value);
    if (value is String) {
      final scheme = Theme.of(context).colorScheme;
      final token = value;
      switch (token) {
        case 'primary':
          return scheme.primary;
        case 'on_primary':
          return scheme.onPrimary;
        case 'primary_container':
          return scheme.primaryContainer;
        case 'on_primary_container':
          return scheme.onPrimaryContainer;
        case 'secondary':
          return scheme.secondary;
        case 'on_secondary':
          return scheme.onSecondary;
        case 'secondary_container':
          return scheme.secondaryContainer;
        case 'on_secondary_container':
          return scheme.onSecondaryContainer;
        case 'tertiary':
          return scheme.tertiary;
        case 'on_tertiary':
          return scheme.onTertiary;
        case 'tertiary_container':
          return scheme.tertiaryContainer;
        case 'on_tertiary_container':
          return scheme.onTertiaryContainer;
        case 'surface':
          return scheme.surface;
        case 'on_surface':
          return scheme.onSurface;
        case 'surface_variant':
          return scheme.surfaceContainerHighest;
        case 'on_surface_variant':
          return scheme.onSurfaceVariant;
        case 'surface_container':
          return scheme.surfaceContainer;
        case 'surface_container_low':
          return scheme.surfaceContainerLow;
        case 'surface_container_high':
          return scheme.surfaceContainerHigh;
        case 'surface_container_highest':
          return scheme.surfaceContainerHighest;
        case 'outline':
          return scheme.outline;
        case 'outline_variant':
          return scheme.outlineVariant;
        case 'error':
          return scheme.error;
        case 'on_error':
          return scheme.onError;
        case 'shadow':
          return scheme.shadow;
        case 'scrim':
          return scheme.scrim;
        case 'background':
          return scheme.surface;
        case 'on_background':
          return scheme.onSurface;
      }
      if (token.startsWith('#')) {
        final hex = token.substring(1);
        if (hex.length == 6) return Color(int.parse('FF$hex', radix: 16));
        if (hex.length == 8) return Color(int.parse(hex, radix: 16));
      }
    }
    return null;
  }

  BorderRadius? _resolveRadius(dynamic value) {
    if (value == null) return null;
    if (value is num) return BorderRadius.circular(value.toDouble());
    if (value is String) {
      final radius = switch (value) {
        'sm' => 8.0,
        'md' => 12.0,
        'lg' => 20.0,
        'pill' => 999.0,
        _ => double.tryParse(value),
      };
      if (radius != null) return BorderRadius.circular(radius);
    }
    return null;
  }

  TextStyle? _textStyle(BuildContext context, Map<String, dynamic> style) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final role = _asText(style['typography']) ?? 'body';
    TextStyle? base = switch (role) {
      'headline' => textTheme.headlineSmall?.copyWith(
        fontSize: 26,
        fontWeight: FontWeight.w700,
      ),
      'title' => textTheme.titleLarge,
      'subtitle' => textTheme.titleMedium,
      'caption' => textTheme.bodySmall?.copyWith(
        color: colorScheme.onSurfaceVariant,
      ),
      'label' => textTheme.labelLarge,
      _ => textTheme.bodyMedium,
    };
    final color = _resolveColor(context, style['color']);
    if (color != null) base = base?.copyWith(color: color);
    final fontSize = _asDouble(style['font_size']);
    if (fontSize != null) base = base?.copyWith(fontSize: fontSize);
    final fontWeight = _fontWeight(style['font_weight']);
    if (fontWeight != null) base = base?.copyWith(fontWeight: fontWeight);
    final lineHeight = _asDouble(style['line_height']);
    if (lineHeight != null) base = base?.copyWith(height: lineHeight);
    return base;
  }

  ButtonStyle? _buttonStyle(BuildContext context, Map<String, dynamic> style) {
    final background = _resolveColor(context, style['background']);
    final foreground = _resolveColor(context, style['color']);
    final padding = style['padding'] == null
        ? null
        : _asEdgeInsets(style['padding']);
    final radius = _resolveRadius(style['radius']);
    if (background == null &&
        foreground == null &&
        padding == null &&
        radius == null) {
      return null;
    }
    return ButtonStyle(
      backgroundColor: background == null
          ? null
          : WidgetStatePropertyAll(background),
      foregroundColor: foreground == null
          ? null
          : WidgetStatePropertyAll(foreground),
      padding: padding == null ? null : WidgetStatePropertyAll(padding),
      shape: radius == null
          ? null
          : WidgetStatePropertyAll(
              RoundedRectangleBorder(borderRadius: radius),
            ),
    );
  }

  Widget _imageWidget(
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
      return _imageWidget(
        context,
        BigInt.from(source),
        width: width,
        height: height,
        fit: fit,
      );
    }
    return Container(
      width: width,
      height: height,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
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

class SduiTabsBody extends StatelessWidget {
  const SduiTabsBody({
    super.key,
    required this.document,
    required this.sduiContext,
    required this.callbacks,
  });

  final SduiDocument document;
  final Map<String, dynamic> sduiContext;
  final SduiActionCallbacks callbacks;

  @override
  Widget build(BuildContext context) {
    final tabs = document.root;
    return TabBarView(
      children: tabs.children
          .map(
            (child) => SingleChildScrollView(
              child: SduiRenderer(
                document: SduiDocument(
                  schemaVersion: document.schemaVersion,
                  root: child,
                ),
                context: sduiContext,
                callbacks: callbacks,
              ),
            ),
          )
          .toList(growable: false),
    );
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
    if (value.length == 1 && value['\$bind'] is String) {
      return _resolvePointer(scope, value['\$bind'] as String);
    }
    if (value.length == 1 && value.containsKey('\$literal')) {
      return _resolveNested(value['\$literal'], scope);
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

bool _isTruthy(dynamic value) {
  if (value == null) return false;
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) return value.isNotEmpty;
  if (value is Iterable) return value.isNotEmpty;
  if (value is Map) return value.isNotEmpty;
  return true;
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

MainAxisAlignment _justify(dynamic value) {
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

CrossAxisAlignment _align(
  dynamic value, {
  required CrossAxisAlignment fallback,
}) {
  switch (value) {
    case 'center':
      return CrossAxisAlignment.center;
    case 'end':
      return CrossAxisAlignment.end;
    case 'stretch':
      return CrossAxisAlignment.stretch;
    case 'start':
      return CrossAxisAlignment.start;
    default:
      return fallback;
  }
}

WrapAlignment _wrapAlignment(dynamic value) {
  switch (value) {
    case 'center':
      return WrapAlignment.center;
    case 'end':
      return WrapAlignment.end;
    case 'space_between':
      return WrapAlignment.spaceBetween;
    case 'space_around':
      return WrapAlignment.spaceAround;
    case 'space_evenly':
      return WrapAlignment.spaceEvenly;
    default:
      return WrapAlignment.start;
  }
}

WrapCrossAlignment _wrapCrossAlignment(dynamic value) {
  switch (value) {
    case 'center':
      return WrapCrossAlignment.center;
    case 'end':
      return WrapCrossAlignment.end;
    default:
      return WrapCrossAlignment.start;
  }
}

TextAlign? _textAlign(dynamic value) {
  switch (value) {
    case 'center':
      return TextAlign.center;
    case 'end':
      return TextAlign.end;
    case 'justify':
      return TextAlign.justify;
    case 'start':
      return TextAlign.start;
    default:
      return null;
  }
}

TextOverflow? _textOverflow(dynamic value) {
  switch (value) {
    case 'clip':
      return TextOverflow.clip;
    case 'ellipsis':
      return TextOverflow.ellipsis;
    case 'visible':
      return TextOverflow.visible;
    case 'fade':
      return TextOverflow.fade;
    default:
      return null;
  }
}

FontWeight? _fontWeight(dynamic value) {
  if (value is String) {
    switch (value) {
      case 'normal':
        return FontWeight.normal;
      case 'bold':
        return FontWeight.bold;
    }
    final parsed = int.tryParse(value.replaceFirst('w', ''));
    if (parsed != null) return _fontWeight(parsed);
    return null;
  }
  if (value is num) {
    final index = ((value.toInt() / 100).round() - 1).clamp(0, 8);
    return FontWeight.values[index];
  }
  return null;
}

BoxFit _boxFit(dynamic value) {
  switch (value) {
    case 'contain':
      return BoxFit.contain;
    case 'fill':
      return BoxFit.fill;
    case 'fit_width':
      return BoxFit.fitWidth;
    case 'fit_height':
      return BoxFit.fitHeight;
    case 'none':
      return BoxFit.none;
    case 'scale_down':
      return BoxFit.scaleDown;
    default:
      return BoxFit.cover;
  }
}

IconData _iconData(String name) {
  switch (name) {
    case 'play':
    case 'play_arrow':
      return Icons.play_arrow;
    case 'play_circle':
      return Icons.play_circle_outline;
    case 'video':
      return Icons.video_library_outlined;
    case 'person':
      return Icons.person;
    case 'star':
      return Icons.star;
    case 'image':
      return Icons.image;
    case 'more':
      return Icons.more_vert;
    case 'share':
      return Icons.share;
    case 'close':
      return Icons.close;
    case 'search':
      return Icons.search;
    default:
      return Icons.circle;
  }
}
