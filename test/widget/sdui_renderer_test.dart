import 'package:cosmox_client_flutter/presentation/widgets/sdui_renderer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

SduiActionCallbacks _callbacks() {
  return SduiActionCallbacks(onOpenResource: (_) {}, onPageChanged: (_) {});
}

Widget _host(SduiDocument document) {
  return MaterialApp(
    home: Scaffold(
      body: SizedBox(
        height: 400,
        child: SduiRenderer(
          document: document,
          context: const {},
          callbacks: _callbacks(),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('renders tabs and switches content', (tester) async {
    final document = SduiDocument.fromJson({
      'schema_version': 1,
      'root': {
        'type': 'tabs',
        'props': {
          'labels': ['One', 'Two'],
        },
        'children': [
          {
            'type': 'text',
            'props': {'value': 'first'},
          },
          {
            'type': 'text',
            'props': {'value': 'second'},
          },
        ],
      },
    });

    await tester.pumpWidget(_host(document));
    expect(find.text('One'), findsOneWidget);
    expect(find.text('Two'), findsOneWidget);
    expect(find.text('first'), findsOneWidget);

    await tester.tap(find.text('Two'));
    await tester.pumpAndSettle();
    expect(find.text('second'), findsOneWidget);
  });

  testWidgets('renders page header inside FlexibleSpaceBar', (tester) async {
    final document = SduiDocument.fromJson({
      'schema_version': 1,
      'root': {
        'type': 'page_header',
        'style': {
          'padding': [20, 30, 20, 20],
        },
        'slots': {
          'title': [
            {
              'type': 'text',
              'props': {'value': 'Header'},
            },
          ],
          'media': [
            {
              'type': 'media',
              'props': {'source': null},
            },
          ],
        },
      },
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 320,
                flexibleSpace: FlexibleSpaceBar(
                  background: SduiRenderer(
                    document: document,
                    context: const {},
                    callbacks: _callbacks(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Header'), findsOneWidget);
    expect(find.byType(BackdropFilter), findsWidgets);
  });

  testWidgets('renders hoisted tabs body with shared controller', (
    tester,
  ) async {
    final document = SduiDocument.fromJson({
      'schema_version': 1,
      'root': {
        'type': 'tabs',
        'props': {
          'labels': ['One', 'Two'],
        },
        'children': [
          {
            'type': 'text',
            'props': {'value': 'first'},
          },
          {
            'type': 'text',
            'props': {'value': 'second'},
          },
        ],
      },
    });
    final labels = SduiRenderer.tabLabels(document, const {});

    await tester.pumpWidget(
      MaterialApp(
        home: DefaultTabController(
          length: labels.length,
          child: Scaffold(
            body: Column(
              children: [
                TabBar(tabs: labels.map((label) => Tab(text: label)).toList()),
                Expanded(
                  child: SduiTabsBody(
                    document: document,
                    sduiContext: const {},
                    callbacks: _callbacks(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('first'), findsOneWidget);
    await tester.tap(find.text('Two'));
    await tester.pumpAndSettle();
    expect(find.text('second'), findsOneWidget);
  });
  testWidgets('filters and sorts list items by nested paths', (tester) async {
    final document = SduiDocument.fromJson({
      'schema_version': 1,
      'root': {
        'type': 'collection',
        'props': {
          'items': [
            {'name': 'b', 'kind': 'x', 'rank': 2},
            {'name': 'a', 'kind': 'x', 'rank': 1},
            {'name': 'c', 'kind': 'y', 'rank': 0},
          ],
          'filter': {'kind': 'x'},
          'sort': [
            {'path': 'rank', 'order': 'asc', 'type': 'number'},
          ],
        },
        'template': {
          'type': 'text',
          'props': {
            'value': {'\$bind': '/item/name'},
          },
        },
      },
    });

    await tester.pumpWidget(_host(document));
    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((text) => text.data)
        .toList();
    expect(texts, ['a', 'b']);
  });

  _registerLayoutRegressionTests();
}

void _registerLayoutRegressionTests() {
  testWidgets('page header fills a FlexibleSpaceBar through SduiSlot', (
    tester,
  ) async {
    final document = SduiDocument.fromJson({
      'schema_version': 1,
      'root': {
        'type': 'page_header',
        'slots': {
          'title': [
            {
              'type': 'text',
              'props': {'value': 'Header'},
            },
          ],
        },
      },
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 320,
                flexibleSpace: FlexibleSpaceBar(
                  background: SduiSlot(
                    slot: 'resource.detail.header',
                    context: const {},
                    fallback: const SizedBox.shrink(),
                    callbacks: _callbacks(),
                    fill: true,
                    contributions: [
                      {'document': documentToJson(document)},
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Header'), findsOneWidget);
  });

  testWidgets('page header degrades when the host height is unbounded', (
    tester,
  ) async {
    final document = SduiDocument.fromJson({
      'schema_version': 1,
      'root': {
        'type': 'page_header',
        'slots': {
          'title': [
            {
              'type': 'text',
              'props': {'value': 'Header'},
            },
          ],
        },
      },
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SduiRenderer(
                  document: document,
                  context: const {},
                  callbacks: _callbacks(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Header'), findsOneWidget);
  });

  testWidgets('tabs render inside a scrollable host', (tester) async {
    final document = SduiDocument.fromJson({
      'schema_version': 1,
      'root': {
        'type': 'tabs',
        'props': {
          'labels': ['One', 'Two'],
        },
        'children': [
          {
            'type': 'text',
            'props': {'value': 'first'},
          },
          {
            'type': 'text',
            'props': {'value': 'second'},
          },
        ],
      },
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SduiRenderer(
              document: document,
              context: const {},
              callbacks: _callbacks(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('first'), findsOneWidget);
  });

  testWidgets('SduiSlot uses preloaded contributions without fetching', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SduiSlot(
            slot: 'test.slot',
            context: const {},
            fallback: const Text('fallback'),
            callbacks: _callbacks(),
            contributions: const [
              {
                'document': {
                  'schema_version': 1,
                  'root': {
                    'type': 'text',
                    'props': {'value': 'contributed'},
                  },
                },
              },
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('contributed'), findsOneWidget);
    expect(find.text('fallback'), findsNothing);
  });

  testWidgets('SduiSlot hides the fallback while contributions load', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SduiSlot(
            slot: 'test.slot',
            context: const {},
            fallback: const Text('fallback'),
            callbacks: _callbacks(),
            contributions: const [
              {
                'document': {
                  'schema_version': 1,
                  'root': {
                    'type': 'text',
                    'props': {'value': 'contributed'},
                  },
                },
              },
            ],
          ),
        ),
      ),
    );
    expect(find.text('fallback'), findsNothing);
    expect(find.text('contributed'), findsNothing);
    await tester.pump();
    expect(find.text('contributed'), findsOneWidget);
  });
}

Map<String, dynamic> documentToJson(SduiDocument document) {
  return {
    'schema_version': document.schemaVersion,
    'root': nodeToJson(document.root),
  };
}

Map<String, dynamic> nodeToJson(SduiNode node) {
  return {
    'type': node.type,
    'props': {
      for (final entry in node.props.entries)
        entry.key: entry.value.pointer != null
            ? {'\$bind': entry.value.pointer}
            : entry.value.literal,
    },
    'children': node.children.map(nodeToJson).toList(growable: false),
    'slots': {
      for (final entry in node.slots.entries)
        entry.key: entry.value.map(nodeToJson).toList(growable: false),
    },
  };
}
