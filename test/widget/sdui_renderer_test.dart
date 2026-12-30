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

  testWidgets('filters and sorts list items by nested paths', (tester) async {
    final document = SduiDocument.fromJson({
      'schema_version': 1,
      'root': {
        'type': 'list',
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
            'value': {'bind': '/item/name'},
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
}
