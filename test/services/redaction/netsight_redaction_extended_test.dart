import 'dart:convert';

import 'package:netsight/netsight.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NetSightRedactionService Extended', () {
    test('redacts x-www-form-urlencoded string body', () {
      final config = NetSightConfiguration(
        redactedBodyKeys: {'password', 'client_secret', 'refresh_token'},
      );
      final service = NetSightRedactionService(configuration: config);

      final request = NetSightHttpRequest()
        ..body =
            'grant_type=password&username=netsight_dev&password=my_secret_123&client_secret=top_secret_xyz';

      service.redactRequest(request);

      expect(
        request.body,
        'grant_type=password&username=netsight_dev&password=%5BREDACTED%5D&client_secret=%5BREDACTED%5D',
      );
    });

    test('redacts deeply nested mixed JSON array and objects', () {
      final config = NetSightConfiguration(
        redactedHeaders: {'x-custom-token'},
        redactedBodyKeys: {'apiKey', 'ssn'},
      );
      final service = NetSightRedactionService(configuration: config);

      final payload = {
        'items': [
          {
            'user': {
              'ssn': '000-11-2222',
              'profiles': [
                {'apiKey': 'api_val_1'},
                {'apiKey': 'api_val_2'},
              ],
            },
          },
        ],
      };

      final response = NetSightHttpResponse()
        ..headers = {'X-Custom-Token': 'token_999'}
        ..body = jsonEncode(payload);

      service.redactResponse(response);

      expect(response.headers?['X-Custom-Token'], '[REDACTED]');
      final decoded =
          jsonDecode(response.body as String) as Map<String, dynamic>;
      final user =
          (decoded['items'] as List)[0]['user'] as Map<String, dynamic>;
      expect(user['ssn'], '[REDACTED]');
      final profiles = user['profiles'] as List;
      expect(profiles[0]['apiKey'], '[REDACTED]');
      expect(profiles[1]['apiKey'], '[REDACTED]');
    });

    test('ignores non-json and non-form-urlencoded raw strings safely', () {
      final config = NetSightConfiguration(redactedBodyKeys: {'password'});
      final service = NetSightRedactionService(configuration: config);

      final request = NetSightHttpRequest()
        ..body = '<html><body>Hello World</body></html>';
      service.redactRequest(request);

      expect(request.body, '<html><body>Hello World</body></html>');
    });

    test('scrubs urls and headers embedded in free text', () {
      final service = NetSightRedactionService(
        configuration: NetSightConfiguration(
          redactedBodyKeys: {'token'},
          redactedHeaders: {'authorization'},
        ),
      );

      final text = service.redactText(
        'HttpException: Connection closed, uri = '
        'https://api.test.com/v1?id=7&token=abc123&x=1\n'
        'Authorization: Bearer secret-value',
      );

      expect(text, isNot(contains('abc123')));
      expect(text, isNot(contains('secret-value')));
      expect(text, contains('id=7'));
      expect(text, contains('x=1'));
      expect(text, contains('token=%5BREDACTED%5D'));
    });

    test('leaves text alone when redaction is not configured', () {
      final service = NetSightRedactionService(
        configuration: NetSightConfiguration(),
      );

      expect(service.redactText('x?token=abc'), 'x?token=abc');
    });

    test('redactLog scrubs message and error but keeps untouched logs', () {
      final service = NetSightRedactionService(
        configuration: NetSightConfiguration(redactedBodyKeys: {'token'}),
      );
      final dirty = NetSightLog(
        message: 'failed https://a.com/?token=abc',
        error: Exception('https://a.com/?token=def'),
      );
      final clean = NetSightLog(message: 'fine', error: Exception('fine'));

      final redacted = service.redactLog(dirty);

      expect(redacted.message, isNot(contains('abc')));
      expect(redacted.error.toString(), isNot(contains('def')));
      expect(identical(service.redactLog(clean), clean), isTrue);
    });
  });
}
