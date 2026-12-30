import 'package:cosmox_client_flutter/presentation/widgets/sdui_renderer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SduiValue', () {
    test('resolves nested bindings in literal maps', () {
      final value = SduiValue.fromJson({
        'node_id': {'bind': '/item/id'},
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
          'node_id': {'bind': '/item/id'},
        },
      });

      final args = action.arg('args', {
        'item': {'id': 7},
      });

      expect(args, {'node_id': 7});
    });
  });
}
