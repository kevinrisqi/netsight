import 'package:flutter_test/flutter_test.dart';
import 'package:netsight/netsight.dart';
import 'package:netsight/src/services/replay/replay_snapshot_store.dart';

NetSightHttpCall _call(int id, {dynamic body = ''}) => NetSightHttpCall(id)
  ..method = 'POST'
  ..uri = 'https://example.com/$id?token=secret'
  ..request = (NetSightHttpRequest()
    ..headers = {'authorization': 'Bearer secret'}
    ..body = body);

void main() {
  group('NetSightReplaySnapshotStore', () {
    test('keeps the raw request', () {
      final store = NetSightReplaySnapshotStore();

      store.capture(_call(1, body: {'a': 1}), maxCalls: 10);

      final snapshot = store.get(1)!;
      expect(snapshot.method, 'POST');
      expect(snapshot.uri, 'https://example.com/1?token=secret');
      expect(snapshot.headers['authorization'], 'Bearer secret');
      expect(snapshot.body, {'a': 1});
      expect(snapshot.isFormData, isFalse);
    });

    test('is independent from later changes to the call', () {
      final store = NetSightReplaySnapshotStore();
      final body = {'a': 1};
      final call = _call(1, body: body);

      store.capture(call, maxCalls: 10);
      body['a'] = 2;
      call.request!.headers = {'authorization': '[REDACTED]'};
      call.uri = '';

      final snapshot = store.get(1)!;
      expect(snapshot.body, {'a': 1});
      expect(snapshot.headers['authorization'], 'Bearer secret');
      expect(snapshot.uri, isNotEmpty);
    });

    test('flags form data requests', () {
      final store = NetSightReplaySnapshotStore();
      final call = _call(1)
        ..request!.formDataFields = [const NetSightFormDataField('a', 'b')];

      store.capture(call, maxCalls: 10);

      expect(store.get(1)!.isFormData, isTrue);
    });

    test('evicts the oldest snapshots beyond the limit', () {
      final store = NetSightReplaySnapshotStore();

      for (var id = 1; id <= 4; id++) {
        store.capture(_call(id), maxCalls: 2);
      }

      expect(store.length, 2);
      expect(store.get(1), isNull);
      expect(store.get(2), isNull);
      expect(store.get(3), isNotNull);
      expect(store.get(4), isNotNull);
    });

    test('clear drops everything', () {
      final store = NetSightReplaySnapshotStore();
      store.capture(_call(1), maxCalls: 10);

      store.clear();

      expect(store.get(1), isNull);
      expect(store.length, 0);
    });
  });
}
