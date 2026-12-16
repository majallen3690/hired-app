import 'package:flutter_test/flutter_test.dart';
import 'package:hired/core/ai/structured.dart';

void main() {
  test('a busy server is not blamed on the user\'s connection', () {
    expect(friendlyAiMessage('Server Error [503]: {"error": {"status": "UNAVAILABLE"}}'), contains('busy'));
    expect(friendlyAiMessage('Gemini Developer API is overloaded. Please try again later.'), contains('busy'));
  });

  test('quota, setup and network keep their own messages', () {
    expect(friendlyAiMessage('429 Resource has been exhausted (e.g. check quota).'), contains('quota'));
    expect(friendlyAiMessage('Firebase AI Logic API has not been used in project'), contains('not switched on'));
    expect(friendlyAiMessage('SocketException: Failed host lookup'), contains('No connection'));
  });
}
