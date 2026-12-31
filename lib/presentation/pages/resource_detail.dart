import 'dart:ui';

import 'package:cosmox_client_flutter/core/sdk_proxy.dart';
import 'package:cosmox_client_flutter/l10n/app_localizations.dart';
import 'package:cosmox_client_flutter/presentation/pages/error.dart';
import 'package:cosmox_client_flutter/presentation/pages/resource_detail/metadata_parser.dart';
import 'package:cosmox_client_flutter/presentation/pages/resource_detail/sdui_context.dart';
import 'package:cosmox_client_flutter/presentation/pages/resource_detail/media_playback.dart';
import 'package:cosmox_client_flutter/presentation/pages/resource_detail/metadata_detail_dialog.dart';
import 'package:cosmox_client_flutter/presentation/pages/resource_detail/metadata_tree_view.dart';
import 'package:cosmox_client_flutter/presentation/widgets/sdui_renderer.dart';
import 'package:cosmox_client_flutter/src/rust/api/cosmox.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:logging/logging.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// One resource's assembled detail view: the base [Resource] row plus its
/// metadata tree root ([MetadataNode], the same `rid`).
typedef Detail = ({Resource resource, MetadataNode metadata});

class ResourceDetailPage extends StatefulWidget {
  const ResourceDetailPage({super.key, required this.rid});
  final int rid;

  @override
  State<ResourceDetailPage> createState() => _ResourceDetailPageState();
}

class _ResourceDetailPageState extends State<ResourceDetailPage> {
  final Logger _logger = Logger('ResourceDetailPage');
  MetadataNode? _loadedMetadata;
  ResourceDetailSdui? _sdui;
  SduiDocument? _tabsDocument;
  List<Map<String, dynamic>> _contentContributions = const [];
  int _revision = 0;
  final Detail _dumpyData = (
    resource: Resource(
      rid: BigInt.zero,
      name: "    ",
      description: "",
      createDatetime: DateTime.now(),
      lastUpdateDatetime: DateTime.now(),
      level: BigInt.zero,
    ),
    metadata: _emptyMetadata(),
  );
  late Future<Detail?> _detailFuture;

  void _refresh() {
    setState(() {
      _revision++;
      _detailFuture = _fetchDetail();
    });
    _loadContent();
  }

  Future<void> _loadContent() async {
    try {
      final contributions = await SdkProxy.instance.uiContributions(
        slot: 'resource.detail.content',
      );
      SduiDocument? tabs;
      for (final contribution in contributions) {
        final rawDocument = contribution['document'];
        if (rawDocument is! Map) continue;
        final document = SduiDocument.fromJson(
          Map<String, dynamic>.from(rawDocument),
        );
        if (document.root.type == 'tabs') {
          tabs = document;
          break;
        }
      }
      if (!mounted) return;
      setState(() {
        _tabsDocument = tabs;
        _contentContributions = contributions;
      });
    } catch (error) {
      _logger.severe('Failed to load resource detail content', error);
    }
  }

  Future<Resource?> _fetchResource() async {
    try {
      return await SdkProxy.instance.resourceGet(rid: BigInt.from(widget.rid));
    } catch (error) {
      _logger.severe('Failed to fetch resource', error);
      return null;
    }
  }

  Future<MetadataNode?> _fetchMetadata() async {
    try {
      return await SdkProxy.instance.metadataQuery(
        rootNode: BigInt.from(widget.rid),
        depth: BigInt.from(4),
      );
    } catch (error) {
      _logger.severe('Failed to fetch metadata', error);
      return null;
    }
  }

  Future<Detail?> _fetchDetail() async {
    final resource = await _fetchResource();
    final metadata = await _fetchMetadata();
    if (resource != null && metadata != null) {
      return (resource: resource, metadata: metadata);
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _detailFuture = _fetchDetail();
    _loadContent();
  }

  void _playNow() {
    final metadata = _loadedMetadata;
    if (metadata == null) return;
    openMediaPlayback(context, metadata);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _playNow,
        label: Text(AppLocalizations.of(context)!.playNow),
        icon: const Icon(Icons.play_arrow),
        backgroundColor: colorScheme.primaryContainer,
        foregroundColor: colorScheme.onPrimaryContainer,
      ),
      body: FutureBuilder(
        future: _detailFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return _buildContent(isLoading: true, data: _dumpyData);
          }
          if (snapshot.hasError || snapshot.data == null) {
            return ErrorBlock(
              message: snapshot.hasError
                  ? '${snapshot.error}'
                  : 'Resource not found',
              onRetry: _refresh,
            );
          }
          return _buildContent(isLoading: false, data: snapshot.data!);
        },
      ),
    );
  }

  Widget _buildContent({required bool isLoading, required Detail data}) {
    final resource = data.resource;
    final metadata = data.metadata;
    _loadedMetadata = metadata;
    final sdui = ResourceDetailSdui.build(
      resource: resource,
      metadata: metadata,
      loc: AppLocalizations.of(context)!,
      statusBarTop: MediaQuery.of(context).padding.top,
    );
    _sdui = sdui;
    final callbacks = SduiActionCallbacks(
      onOpenResource: _onOpenResource,
      onPageChanged: (_) {},
      onRefresh: _refresh,
      onInvokeCommand: _onInvokeCommand,
    );
    final coverFuture = coverUrl(metadata.coverFileMapId);
    final tabsDocument = _tabsDocument;
    final tabLabels = tabsDocument == null
        ? const <String>[]
        : SduiRenderer.tabLabels(tabsDocument, sdui.context);
    final hasTabs =
        tabsDocument != null &&
        tabLabels.isNotEmpty &&
        tabLabels.length == tabsDocument.root.children.length;

    final scrollView = CustomScrollView(
      slivers: [
        SliverAppBar(
          expandedHeight: 320.0,
          pinned: true,
          actions: [
            IconButton(
              onPressed: null,
              icon: Icon(
                Icons.share,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            IconButton(
              onPressed: null,
              icon: Icon(
                Icons.more_vert,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
          bottom: hasTabs
              ? TabBar(
                  tabAlignment: TabAlignment.center,
                  isScrollable: false,
                  indicatorSize: TabBarIndicatorSize.label,
                  dividerColor: Theme.of(
                    context,
                  ).colorScheme.outline.withAlpha(0),
                  tabs: tabLabels
                      .map((label) => Tab(text: label))
                      .toList(growable: false),
                )
              : null,
          flexibleSpace: FlexibleSpaceBar(
            collapseMode: CollapseMode.parallax,
            background: LayoutBuilder(
              builder: (context, constraints) {
                final top = constraints.biggest.height;
                final statusBarHeight = MediaQuery.of(context).padding.top;
                final isCollapsed =
                    top <= (statusBarHeight + kToolbarHeight + 20);
                return SduiSlot(
                  slot: 'resource.detail.header',
                  context: sdui.context,
                  fallback: _buildNativeHeader(
                    isCollapsed: isCollapsed,
                    resource: resource,
                    coverFuture: coverFuture,
                  ),
                  callbacks: callbacks,
                  revision: _revision,
                  fill: true,
                );
              },
            ),
          ),
        ),
        SliverFillRemaining(
          hasScrollBody: true,
          child: hasTabs
              ? SduiTabsBody(
                  document: tabsDocument,
                  sduiContext: sdui.context,
                  callbacks: callbacks,
                )
              : SduiSlot(
                  slot: 'resource.detail.content',
                  context: sdui.context,
                  fallback: MetadataTreeView(metadata: metadata),
                  callbacks: callbacks,
                  revision: _revision,
                  fill: true,
                  contributions: _contentContributions,
                ),
        ),
      ],
    );

    return Skeletonizer(
      enabled: isLoading,
      child: hasTabs
          ? DefaultTabController(length: tabLabels.length, child: scrollView)
          : scrollView,
    );
  }

  Widget _buildNativeHeader({
    required bool isCollapsed,
    required Resource resource,
    required Future<String?> coverFuture,
  }) {
    final statusBarHeight = MediaQuery.of(context).padding.top;
    final colorScheme = Theme.of(context).colorScheme;

    return Stack(
      fit: StackFit.expand,
      children: [
        const SizedBox.shrink(),
        BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [colorScheme.shadow.withAlpha(75), colorScheme.surface],
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(top: statusBarHeight + 10, left: 20),
          child: Row(
            children: [
              AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: isCollapsed ? 0 : 1,
                child: _buildPoster(coverFuture),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 200),
                      style: TextStyle(
                        fontSize: isCollapsed ? 20 : 26,
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onSurface,
                      ),
                      child: Text(resource.name ?? ''),
                    ),
                    if (!isCollapsed &&
                        (resource.description ?? '').isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        resource.description ?? '',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _onOpenResource(BigInt rid) {
    context.push('/resource/$rid');
  }

  void _onInvokeCommand(String command, Map<String, dynamic> args) {
    final sdui = _sdui;
    if (sdui == null) return;
    switch (command) {
      case 'play_media':
        final id = _intArg(args['node_id']);
        final node = id == null ? null : sdui.node(id);
        final metadata = _loadedMetadata;
        if (node == null || metadata == null) return;
        openMediaPlayback(context, metadata, startAt: node);
        break;
      case 'open_metadata':
        final id = _intArg(args['node_id']);
        final node = id == null ? null : sdui.node(id);
        if (node == null) return;
        showMetadataDetailDialog(context, node);
        break;
    }
  }

  int? _intArg(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is BigInt) return value.toInt();
    return null;
  }

  Widget _buildPoster(Future<String?> coverUrl) {
    return Container(
      height: 160,
      decoration: BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.outline.withAlpha(66),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: AspectRatio(
        aspectRatio: 3 / 4,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: FutureBuilder<String?>(
            future: coverUrl,
            builder: (context, snapshot) {
              final url = snapshot.hasData ? snapshot.data : null;
              if (url == null) {
                return Container(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                );
              }
              return SdkProxy.instance.authImage(url, context: context);
            },
          ),
        ),
      ),
    );
  }
}

MetadataNode _emptyMetadata() {
  return MetadataNode(
    lid: BigInt.zero,
    rid: BigInt.zero,
    fileSize: BigInt.zero,
    fileCnt: BigInt.zero,
    name: "",
    aliasName: const [],
    originName: "",
    description: "",
    flags: 0,
    metadataType: MetadataType.virtual,
    origin: "",
    dataFileMapId: null,
    coverFileMapId: null,
    subMetadatas: const [],
    url: "",
    checksum: "",
    extend: const {},
  );
}
