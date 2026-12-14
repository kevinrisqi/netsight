import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/netsight_http_response.dart';
import 'package:netsight/src/ui/calls_list/model/calls_list_sort_option.dart';
import 'package:netsight/src/ui/calls_list/widget/calls_list_screen.dart';

// ignore: must_be_immutable
class _SortCall extends NetSightHttpCall {
  _SortCall(super.id, this._created);

  final DateTime _created;

  @override
  DateTime get createdTime => _created;
}

NetSightHttpCall _call(
  int id, {
  int? status,
  int size = 0,
  int responseOffsetMs = 0,
  bool pending = false,
  String endpoint = '/',
}) {
  final base = DateTime(2024, 1, 1, 12);
  final call = _SortCall(id, base.add(Duration(seconds: id)))
    ..endpoint = endpoint
    ..loading = pending;
  if (!pending) {
    call.response = NetSightHttpResponse()
      ..status = status
      ..size = size
      ..time = base.add(Duration(seconds: id, milliseconds: responseOffsetMs));
  }
  return call;
}

List<int> _ids(List<NetSightHttpCall> calls) =>
    calls.map((call) => call.id).toList();

void main() {
  // id 1: status 200, size 30, resp time offset 300
  // id 2: pending
  // id 3: status 500, size 10, resp time offset 100
  // id 4: status 404, size 20, resp time offset 200
  // id 5: response without status (status null)
  List<NetSightHttpCall> build() => [
    _call(1, status: 200, size: 30, responseOffsetMs: 300, endpoint: '/b'),
    _call(2, pending: true, endpoint: '/a'),
    _call(3, status: 500, size: 10, responseOffsetMs: 100, endpoint: '/d'),
    _call(4, status: 404, size: 20, responseOffsetMs: 200, endpoint: '/c'),
    _call(5, status: null, size: 5, responseOffsetMs: 50, endpoint: '/e'),
  ];

  group('CallsListScreen.sortCalls', () {
    test('time ascending/descending', () {
      expect(
        _ids(
          CallsListScreen.sortCalls(build(), CallsListSortOption.time, true),
        ),
        [1, 2, 3, 4, 5],
      );
      expect(
        _ids(
          CallsListScreen.sortCalls(build(), CallsListSortOption.time, false),
        ),
        [5, 4, 3, 2, 1],
      );
    });

    test('responseTime ascending does not throw and puts pending last', () {
      expect(
        _ids(
          CallsListScreen.sortCalls(
            build(),
            CallsListSortOption.responseTime,
            true,
          ),
        ),
        // Response times (ms since base): 1:1300 3:3100 4:4200 5:5050
        [1, 3, 4, 5, 2],
      );
    });

    test('responseTime descending puts pending last', () {
      expect(
        _ids(
          CallsListScreen.sortCalls(
            build(),
            CallsListSortOption.responseTime,
            false,
          ),
        ),
        [5, 4, 3, 1, 2],
      );
    });

    test('responseCode ascending: pending and null status last', () {
      final ids = _ids(
        CallsListScreen.sortCalls(
          build(),
          CallsListSortOption.responseCode,
          true,
        ),
      );
      expect(ids.take(3), [1, 4, 3]);
      // Both missing-status calls trail, ordered by creation time.
      expect(ids.skip(3), [2, 5]);
    });

    test('responseCode descending: pending and null status last', () {
      final ids = _ids(
        CallsListScreen.sortCalls(
          build(),
          CallsListSortOption.responseCode,
          false,
        ),
      );
      expect(ids.take(3), [3, 4, 1]);
      expect(ids.skip(3), [2, 5]);
    });

    test('responseSize ascending puts pending last', () {
      expect(
        _ids(
          CallsListScreen.sortCalls(
            build(),
            CallsListSortOption.responseSize,
            true,
          ),
        ),
        [5, 3, 4, 1, 2],
      );
    });

    test('responseSize descending puts pending last', () {
      expect(
        _ids(
          CallsListScreen.sortCalls(
            build(),
            CallsListSortOption.responseSize,
            false,
          ),
        ),
        [1, 4, 3, 5, 2],
      );
    });

    test('endpoint ascending/descending', () {
      expect(
        _ids(
          CallsListScreen.sortCalls(
            build(),
            CallsListSortOption.endpoint,
            true,
          ),
        ),
        [2, 1, 4, 3, 5],
      );
      expect(
        _ids(
          CallsListScreen.sortCalls(
            build(),
            CallsListSortOption.endpoint,
            false,
          ),
        ),
        [5, 3, 4, 1, 2],
      );
    });

    test('ties are broken by creation time', () {
      final calls = [
        _call(3, status: 200),
        _call(1, status: 200),
        _call(2, status: 200),
      ];
      for (final ascending in [true, false]) {
        expect(
          _ids(
            CallsListScreen.sortCalls(
              calls,
              CallsListSortOption.responseCode,
              ascending,
            ),
          ),
          [1, 2, 3],
        );
      }
    });

    test('does not mutate the source list and handles null option', () {
      final calls = build();
      final before = _ids(calls);
      CallsListScreen.sortCalls(calls, CallsListSortOption.endpoint, false);
      expect(_ids(calls), before);
      expect(_ids(CallsListScreen.sortCalls(calls, null, true)), before);
    });

    test('handles empty and single-element lists', () {
      for (final option in CallsListSortOption.values) {
        expect(CallsListScreen.sortCalls([], option, true), isEmpty);
        expect(
          _ids(
            CallsListScreen.sortCalls([_call(1, pending: true)], option, false),
          ),
          [1],
        );
      }
    });
  });

  testWidgets('CallsListScreen renders every sort option with a pending call', (
    tester,
  ) async {
    for (final option in CallsListSortOption.values) {
      for (final ascending in [true, false]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CallsListScreen(
                calls: build(),
                sortOption: option,
                sortAscending: ascending,
                onListItemClicked: (_) {},
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
      }
    }
  });
}
