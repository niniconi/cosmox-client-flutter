import 'package:cosmox_client_flutter/core/sdk_proxy.dart';
import 'package:cosmox_client_flutter/presentation/pages/error.dart';
import 'package:cosmox_client_flutter/presentation/pages/resource_detail/metadata_parser.dart';
import 'package:cosmox_client_flutter/presentation/widgets/page_switcher.dart';
import 'package:cosmox_client_flutter/presentation/widgets/sdui_renderer.dart';
import 'package:cosmox_client_flutter/src/rust/api/cosmox.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:logging/logging.dart';

class LibraryViewPage extends StatefulWidget {
  const LibraryViewPage({super.key, required this.lid});
  final int lid;

  @override
  State<LibraryViewPage> createState() => _LibraryViewerPageState();
}

class _LibraryViewerPageState extends State<LibraryViewPage> {
  final Logger _logger = Logger('LibraryViewPage');
  static const int _pageSize = 20;

  int _page = 1;
  int _revision = 0;
  bool _loading = true;
  String? _error;
  Library? _library;
  List<Resource> _resources = [];

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch({bool showLoading = true}) async {
    if (showLoading && !_loading) {
      setState(() {
        _loading = true;
        _error = null;
      });
    } else {
      _error = null;
    }

    try {
      final library = await SdkProxy.instance.libraryGet(
        lid: BigInt.from(widget.lid),
      );
      final resources = await SdkProxy.instance.resourceQuery(
        lid: BigInt.from(widget.lid),
      );
      if (!mounted) return;
      setState(() {
        _library = library;
        _resources = resources;
        _page = 1;
        _loading = false;
      });
    } catch (error) {
      _logger.severe('Failed to fetch library view', error);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$error';
      });
    }
  }

  int get _pageCount {
    final pages = (_resources.length / _pageSize).ceil();
    return pages < 1 ? 1 : pages;
  }

  List<Resource> get _visibleResources {
    final start = (_page - 1) * _pageSize;
    if (start >= _resources.length) return const [];
    var end = start + _pageSize;
    if (end > _resources.length) end = _resources.length;
    return _resources.sublist(start, end);
  }

  void _onPageChanged(int page) {
    setState(() => _page = page);
  }

  void _onOpenResource(BigInt rid) {
    context.push('/resource/$rid');
  }

  void _onRefresh() {
    setState(() => _revision++);
    _fetch(showLoading: false);
  }

  Map<String, dynamic> _resourceContext(Resource resource) {
    return {
      'rid': resource.rid,
      'name': resource.name,
      'description': resource.description,
      'lid': resource.lid,
      'level': resource.level.toInt(),
      'cover': resource.cover,
    };
  }

  Map<String, dynamic> _sduiContext() {
    final library = _library;
    return {
      'library': {
        'lid': library?.lid,
        'name': library?.name,
        'description': library?.description,
        'type': library?.type,
      },
      'resources': _visibleResources
          .map(_resourceContext)
          .toList(growable: false),
      'all_resources': _resources.map(_resourceContext).toList(growable: false),
      'pagination': {'current_page': _page, 'total_pages': _pageCount},
      'labels': {'empty': 'No resources'},
    };
  }

  Widget _buildNativeContent(Map<String, dynamic> context) {
    final resources = _visibleResources;
    if (resources.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text('No resources'),
        ),
      );
    }

    return Column(
      children: [
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 150,
            mainAxisExtent: 250,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
          ),
          itemCount: resources.length,
          itemBuilder: (context, index) {
            final resource = resources[index];
            return Column(
              children: [
                Material(
                  color: Theme.of(context).colorScheme.surface,
                  clipBehavior: Clip.antiAlias,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    onTap: () => _onOpenResource(resource.rid),
                    child: SizedBox(
                      height: 200,
                      width: 150,
                      child: FutureBuilder<String?>(
                        future: coverUrl(resource.cover),
                        builder: (context, snapshot) {
                          return SdkProxy.instance.authImage(
                            snapshot.hasData ? snapshot.data : null,
                            context: context,
                            width: 150,
                            height: 200,
                          );
                        },
                      ),
                    ),
                  ),
                ),
                Text(
                  resource.name ?? 'Unknown name',
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            );
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: PageSwitcher(
            currentPage: _page,
            totalPages: _pageCount,
            onPageChanged: _onPageChanged,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final library = _library;

    if (_loading) {
      return Scaffold(
        appBar: AppBar(
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
          title: const Text(''),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null || library == null) {
      return Scaffold(
        appBar: AppBar(
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
          title: const Text(''),
        ),
        body: ErrorBlock(
          message: _error ?? 'Library not found',
          onRetry: _fetch,
        ),
      );
    }

    final sduiContext = _sduiContext();
    final callbacks = SduiActionCallbacks(
      onOpenResource: _onOpenResource,
      onPageChanged: _onPageChanged,
      onRefresh: _onRefresh,
    );

    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(library.name ?? ''),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SduiSlot(
              slot: 'library.view.header',
              context: sduiContext,
              fallback: const SizedBox.shrink(),
              callbacks: callbacks,
              revision: _revision,
            ),
            const SizedBox(height: 12),
            SduiSlot(
              slot: 'library.view.toolbar',
              context: sduiContext,
              fallback: const SizedBox.shrink(),
              callbacks: callbacks,
              revision: _revision,
            ),
            const SizedBox(height: 12),
            SduiSlot(
              slot: 'library.view.content',
              context: sduiContext,
              fallback: _buildNativeContent(sduiContext),
              callbacks: callbacks,
              revision: _revision,
            ),
            const SizedBox(height: 12),
            SduiSlot(
              slot: 'library.view.footer',
              context: sduiContext,
              fallback: const SizedBox.shrink(),
              callbacks: callbacks,
              revision: _revision,
            ),
          ],
        ),
      ),
    );
  }
}
