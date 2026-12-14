import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/netsight_http_request.dart';
import 'package:netsight/src/services/duplicate/netsight_duplicate_detector.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NetSightDuplicateDetector', () {
    test('should flag duplicate calls', () {
      final window = const Duration(milliseconds: 500);
      final existingCall1 = NetSightHttpCall(1)
        ..method = 'GET'
        ..endpoint = '/api/data';

      // Ensure some small time has passed just in case, though they are sequential.

      final existingCall2 = NetSightHttpCall(2)
        ..method = 'POST'
        ..endpoint = '/api/data';

      final newCall = NetSightHttpCall(3)
        ..method = 'GET'
        ..endpoint = '/api/data';

      NetSightDuplicateDetector.inspect(
        newCall: newCall,
        existingCalls: [existingCall1, existingCall2],
        window: window,
      );

      expect(newCall.isDuplicate, isTrue);
      expect(existingCall1.isDuplicate, isTrue);
      expect(existingCall2.isDuplicate, isFalse);
    });

    test('should not flag duplicate calls if outside window', () async {
      final window = const Duration(milliseconds: 100);
      final existingCall = NetSightHttpCall(1)
        ..method = 'GET'
        ..endpoint = '/api/data';

      await Future.delayed(const Duration(milliseconds: 150));

      final newCall = NetSightHttpCall(2)
        ..method = 'GET'
        ..endpoint = '/api/data';

      NetSightDuplicateDetector.inspect(
        newCall: newCall,
        existingCalls: [existingCall],
        window: window,
      );

      expect(newCall.isDuplicate, isFalse);
      expect(existingCall.isDuplicate, isFalse);
    });

    test(
      'should not flag duplicate calls with different endpoints or methods',
      () {
        final window = const Duration(milliseconds: 500);
        final existingCall1 = NetSightHttpCall(1)
          ..method = 'GET'
          ..endpoint = '/api/data1';

        final existingCall2 = NetSightHttpCall(2)
          ..method = 'POST'
          ..endpoint = '/api/data2';

        final newCall = NetSightHttpCall(3)
          ..method = 'GET'
          ..endpoint = '/api/data2';

        NetSightDuplicateDetector.inspect(
          newCall: newCall,
          existingCalls: [existingCall1, existingCall2],
          window: window,
        );

        expect(newCall.isDuplicate, isFalse);
        expect(existingCall1.isDuplicate, isFalse);
        expect(existingCall2.isDuplicate, isFalse);
      },
    );

    test('should not flag calls to the same path with different queries', () {
      final existing = NetSightHttpCall(1)
        ..method = 'GET'
        ..endpoint = '/api/items'
        ..request = (NetSightHttpRequest()..queryParameters = {'page': '1'});
      final newCall = NetSightHttpCall(2)
        ..method = 'GET'
        ..endpoint = '/api/items'
        ..request = (NetSightHttpRequest()..queryParameters = {'page': '2'});

      NetSightDuplicateDetector.inspect(
        newCall: newCall,
        existingCalls: [existing],
        window: const Duration(milliseconds: 500),
      );

      expect(newCall.isDuplicate, isFalse);
      expect(existing.isDuplicate, isFalse);
    });

    test('should flag calls with the same path and the same query', () {
      NetSightHttpCall build(int id, Map<String, dynamic> query) =>
          NetSightHttpCall(id)
            ..method = 'GET'
            ..endpoint = '/api/items'
            ..request = (NetSightHttpRequest()..queryParameters = query);
      final existing = build(1, {'a': '1', 'b': '2'});
      final newCall = build(2, {'b': '2', 'a': '1'});

      NetSightDuplicateDetector.inspect(
        newCall: newCall,
        existingCalls: [existing],
        window: const Duration(milliseconds: 500),
      );

      expect(newCall.isDuplicate, isTrue);
    });

    test('should fall back to the uri query when there are no parameters', () {
      final existing = NetSightHttpCall(1)
        ..method = 'GET'
        ..endpoint = '/api/items'
        ..uri = 'https://x.com/api/items?page=1';
      final newCall = NetSightHttpCall(2)
        ..method = 'GET'
        ..endpoint = '/api/items'
        ..uri = 'https://x.com/api/items?page=2';

      NetSightDuplicateDetector.inspect(
        newCall: newCall,
        existingCalls: [existing],
        window: const Duration(milliseconds: 500),
      );

      expect(newCall.isDuplicate, isFalse);
    });
  });
}
