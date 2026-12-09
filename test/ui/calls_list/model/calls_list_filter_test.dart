import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/netsight_http_error.dart';
import 'package:netsight/src/model/netsight_http_response.dart';
import 'package:netsight/src/ui/calls_list/model/calls_list_filter.dart';
import 'package:flutter_test/flutter_test.dart';

NetSightHttpCall _call({int status = 200, String method = 'GET'}) {
  final call = NetSightHttpCall(1)
    ..loading = false
    ..method = method
    ..response = (NetSightHttpResponse()..status = status);
  return call;
}

void main() {
  group('CallsListFilter', () {
    test('empty selection does not filter and is not active', () {
      const filter = CallsListFilter();
      expect(filter.isActive, isFalse);
      expect(filter.matches(_call()), isTrue);
      expect(filter.matches(NetSightHttpCall(2)), isTrue);
    });

    test('uses value equality', () {
      expect(
        const CallsListFilter(selectedMethods: {CallsListMethod.get}),
        const CallsListFilter(selectedMethods: {CallsListMethod.get}),
      );
      expect(
        const CallsListFilter(selectedMethods: {CallsListMethod.get}),
        isNot(const CallsListFilter(selectedMethods: {CallsListMethod.post})),
      );
    });

    test('matches each status group', () {
      final pending = NetSightHttpCall(1);
      final information = _call(status: 101);
      final success = _call(status: 204);
      final redirection = _call(status: 302);
      final clientError = _call(status: 404);
      final serverError = _call(status: 503);
      final error = _call(status: -1)..error = NetSightHttpError();
      final noResponse = NetSightHttpCall(1)
        ..loading = false
        ..response = NetSightHttpResponse();

      final cases = <CallsListStatusGroup, List<NetSightHttpCall>>{
        CallsListStatusGroup.pending: [pending],
        CallsListStatusGroup.information: [information],
        CallsListStatusGroup.success: [success],
        CallsListStatusGroup.redirection: [redirection],
        CallsListStatusGroup.clientError: [clientError],
        CallsListStatusGroup.serverError: [serverError],
        CallsListStatusGroup.error: [error, noResponse],
      };

      for (final entry in cases.entries) {
        final filter = CallsListFilter(selectedStatusGroups: {entry.key});
        for (final call in entry.value) {
          expect(filter.matches(call), isTrue, reason: '${entry.key}');
        }
        for (final otherEntry in cases.entries) {
          if (otherEntry.key == entry.key) continue;
          for (final call in otherEntry.value) {
            expect(
              filter.matches(call),
              isFalse,
              reason: '${entry.key} should reject ${otherEntry.key}',
            );
          }
        }
      }
    });

    test('matches each method, case-insensitively', () {
      final methods = <CallsListMethod, String>{
        CallsListMethod.get: 'GET',
        CallsListMethod.post: 'POST',
        CallsListMethod.put: 'PUT',
        CallsListMethod.patch: 'PATCH',
        CallsListMethod.delete: 'DELETE',
        CallsListMethod.head: 'HEAD',
        CallsListMethod.options: 'OPTIONS',
        CallsListMethod.other: 'PROPFIND',
      };

      for (final entry in methods.entries) {
        final filter = CallsListFilter(selectedMethods: {entry.key});
        expect(filter.matches(_call(method: entry.value)), isTrue);
        expect(filter.matches(_call(method: entry.value.toLowerCase())), isTrue);
        expect(filter.matches(_call(method: 'TRACE')), entry.key == CallsListMethod.other);
      }
    });

    test('groups unknown methods as other', () {
      expect(
        CallsListFilter.methodOf(' custom '),
        CallsListMethod.other,
      );
      expect(
        CallsListFilter.methodOf('patch'),
        CallsListMethod.patch,
      );
    });

    test('filters only duplicates', () {
      final filter = const CallsListFilter(onlyDuplicates: true);
      final duplicate = _call()..isDuplicate = true;
      expect(filter.isActive, isTrue);
      expect(filter.matches(duplicate), isTrue);
      expect(filter.matches(_call()), isFalse);
    });

    test('combines method, status and duplicate criteria', () {
      final filter = CallsListFilter(
        selectedMethods: const {CallsListMethod.post},
        selectedStatusGroups: const {CallsListStatusGroup.success},
        onlyDuplicates: true,
      );
      expect(
        filter.matches(_call(method: 'POST')..isDuplicate = true),
        isTrue,
      );
      expect(filter.matches(_call(method: 'POST')), isFalse);
      expect(
        filter.matches(_call(method: 'GET')..isDuplicate = true),
        isFalse,
      );
      expect(
        filter.matches(
          _call(method: 'POST', status: 500)..isDuplicate = true,
        ),
        isFalse,
      );
    });
  });
}
