import 'package:flutter_test/flutter_test.dart';
import 'package:netsight/netsight.dart';

import '../../mock/mocked_data.dart';

void main() {
  group('NetSightMemoryStorage', () {
    test('getCalls returns an unmodifiable snapshot', () {
      final storage = NetSightMemoryStorage(maxCallsCount: 2);
      storage.addCall(MockedData.getHttpCall(id: 1));

      final snapshot = storage.getCalls();

      expect(() => snapshot.add(MockedData.getHttpCall(id: 2)), throwsUnsupportedError);
      expect(() => snapshot.removeAt(0), throwsUnsupportedError);
    });

    test('emitted lists are not mutated when the limit is reached', () async {
      final storage = NetSightMemoryStorage(maxCallsCount: 2);
      final first = MockedData.getHttpCall(id: 1);
      final second = MockedData.getHttpCall(id: 2);
      final third = MockedData.getHttpCall(id: 3);
      storage.addCall(first);
      storage.addCall(second);
      final before = storage.getCalls();

      storage.addCall(third);

      expect(before, [first, second]);
      expect(storage.getCalls(), [second, third]);
      expect(identical(before, storage.getCalls()), isFalse);
    });

    test('responses and errors emit new list instances', () {
      final storage = NetSightMemoryStorage(maxCallsCount: 5);
      final call = MockedData.getLoadingHttpCall();
      storage.addCall(call);
      final before = storage.getCalls();

      storage.addResponse(NetSightHttpResponse(), call.id);
      final afterResponse = storage.getCalls();
      storage.addError(NetSightHttpError(), call.id);

      expect(identical(before, afterResponse), isFalse);
      expect(identical(afterResponse, storage.getCalls()), isFalse);
    });

    test('in-flight calls are not counted as errors', () {
      final storage = NetSightMemoryStorage(maxCallsCount: 10);
      // Mirrors what the adapters store before a response arrives: loading,
      // with the default status 0.
      storage.addCall(
        NetSightHttpCall(1)
          ..request = NetSightHttpRequest()
          ..response = NetSightHttpResponse(),
      );

      expect(storage.getStats(), (
        total: 1,
        successes: 0,
        redirects: 0,
        errors: 0,
        loading: 1,
      ));
    });

    test('calls with a hidden status only count towards the total', () {
      final storage = NetSightMemoryStorage(maxCallsCount: 10);
      final hidden = MockedData.getHttpCallWithResponseStatus(statusCode: 200);
      hidden.response!.status = null;
      storage.addCall(hidden);
      storage.addCall(MockedData.getHttpCallWithResponseStatus(statusCode: 200));

      expect(storage.getStats(), (
        total: 2,
        successes: 1,
        redirects: 0,
        errors: 0,
        loading: 0,
      ));
    });
  });
}
