import 'package:cosmox_client_flutter/presentation/widgets/sdui_renderer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SduiValue', () {
    test('resolves nested bindings in literal maps', () {
      final value = SduiValue.fromJson({
        'node_id': {'\$bind': '/item/id'},
        'meta': {'label': 'E1'},
      });

      final resolved = value.resolve({
        'item': {'id': 7},
      });

      expect(resolved, {
        'node_id': 7,
        'meta': {'label': 'E1'},
      });
    });

    test('resolves invoke_command argument bindings', () {
      final action = SduiAction.fromJson({
        'action': 'invoke_command',
        'command': 'play_media',
        'args': {
          'node_id': {'\$bind': '/item/id'},
        },
      });

      final args = action.arg('args', {
        'item': {'id': 7},
      });

      expect(args, {'node_id': 7});
    });

    test('unwraps explicit literal values', () {
      final value = SduiValue.fromJson({
        '\$literal': {'\$bind': 'not-a-binding'},
      });

      expect(value.resolve(const {}), {'\$bind': 'not-a-binding'});
    });

    test('parses style, slots and visibility', () {
      final node = SduiNode.fromJson({
        'type': 'page_header',
        'style': {'height': 320},
        'slots': {
          'title': [
            {
              'type': 'text',
              'props': {'value': 'Title'},
            },
          ],
        },
        'visible': false,
      });

      expect(node.style['height'], 320);
      expect(node.slots['title']!.first.type, 'text');
      expect(node.visible!.resolve(const {}), false);
    });
  });
}
