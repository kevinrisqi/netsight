import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netsight/netsight.dart';
import 'package:netsight/src/export/export_service.dart';
import 'package:netsight/src/export/exporter.dart';
import 'package:netsight/src/export/text_exporter.dart';
import 'package:netsight/src/model/export_result.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../mock/build_context_mock.dart';

class _Unencodable {
  @override
  String toString() => 'unencodable-value';
}

class _ThrowingExporter implements Exporter {
  @override
  String get fileExtension => 'txt';

  @override
  Future<String> generate({
    required BuildContext? context,
    required List<NetSightHttpCall> calls,
    NetSightVisibilityConfig visibility = const NetSightVisibilityConfig(),
  }) async => throw StateError('boom');
}

NetSightHttpCall _call() {
  return NetSightHttpCall(3)
    ..loading = false
    ..method = 'POST'
    ..server = 'example.com'
    ..uri = 'https://example.com/api/items?token=abc'
    ..endpoint = '/api/items?token=abc'
    ..client = 'dio-client'
    ..secure = true
    ..request = (NetSightHttpRequest()
      ..headers = {
        'Authorization': 'Bearer top-secret',
        'Cookie': 'sid=cookie-secret',
      }
      ..cookies = [NetSightCookie('sid', 'cookie-secret')]
      ..queryParameters = {'token': 'abc'}
      ..contentType = 'application/json'
      ..body = '{"password":"request-body-secret"}')
    ..response = (NetSightHttpResponse()
      ..status = 200
      ..headers = {'Set-Cookie': 'response-header-secret'}
      ..body = '{"token":"response-body-secret"}');
}

void main() {
  late BuildContext context;

  setUp(() {
    context = BuildContextMock();
    PackageInfo.setMockInitialValues(
      appName: 'NetSight',
      packageName: 'pl.hasoft.netsight',
      version: '1.0',
      buildNumber: '1',
      buildSignature: 'sig',
    );
  });

  group('TextExporter', () {
    test('uses the version key for the version line', () async {
      final text = await TextExporter().generate(
        context: context,
        calls: [_call()],
      );

      expect(text, contains('TranslationKey.saveHeaderVersion 1.0\n'));
      expect(text, isNot(contains('TranslationKey.saveHeaderTitle 1.0')));
    });

    test('prints nothing for missing response headers', () async {
      final call = _call()..response!.headers = null;
      final text = await TextExporter().generate(
        context: context,
        calls: [call],
      );

      expect(text, contains('TranslationKey.saveLogResponseHeaders \n'));
      expect(text, isNot(contains('null\n--------')));
    });

    test('does not throw on non-encodable query parameter values', () async {
      final call = _call();
      call.request!.queryParameters = {'o': _Unencodable()};

      final text = await TextExporter().generate(
        context: context,
        calls: [call],
      );

      expect(text, contains('unencodable-value'));
    });

    test('hides every section turned off in the visibility config', () async {
      const hideAll = NetSightVisibilityConfig(
        hideRequestHeaders: true,
        hideRequestQueryParameters: true,
        hideRequestCookies: true,
        hideRequestBody: true,
        hideResponseHeaders: true,
        hideResponseBody: true,
        hideResponseStatus: true,
        hideServer: true,
        hideClient: true,
      );
      final text = await TextExporter().generate(
        context: context,
        calls: [_call()],
        visibility: hideAll,
      );

      for (final leaked in [
        'top-secret',
        'cookie-secret',
        'request-body-secret',
        'response-header-secret',
        'response-body-secret',
        'example.com',
        'token',
        'dio-client',
      ]) {
        expect(text, isNot(contains(leaked)), reason: leaked);
      }

      final visible = await TextExporter().generate(
        context: context,
        calls: [_call()],
      );
      for (final present in [
        'top-secret',
        'cookie-secret',
        'request-body-secret',
        'response-header-secret',
        'response-body-secret',
        'example.com',
      ]) {
        expect(visible, contains(present), reason: present);
      }
    });

    test('hides only the Authorization-bearing headers section', () async {
      final text = await TextExporter().generate(
        context: context,
        calls: [_call()],
        visibility: const NetSightVisibilityConfig(hideRequestHeaders: true),
      );

      expect(text, isNot(contains('top-secret')));
      expect(text, contains('request-body-secret'));
    });

    test('shows a placeholder for binary bodies', () async {
      final call = _call()
        ..request!.body = Uint8List.fromList([1, 2, 3])
        ..response!.body = Uint8List(2048);
      final text = await TextExporter().generate(
        context: context,
        calls: [call],
      );

      expect(text, contains('<binary data, 3 bytes>'));
      expect(text, contains('<binary data, 2048 bytes>'));
    });

    test('isolate and in-place generation agree', () async {
      final calls = [for (var i = 0; i < 4; i++) _call()];
      String stable(String s) => s
          .split('\n')
          .where(
            (l) => !l.contains('saveHeaderGenerated') && !l.contains('Time '),
          )
          .join('\n');

      final inIsolate = await TextExporter(isolateThreshold: 1)
          .generate(context: context, calls: calls);
      final inPlace = await TextExporter(isolateThreshold: 1000)
          .generate(context: context, calls: calls);

      expect(stable(inIsolate), stable(inPlace));
    });

    test('falls back to in-place generation when calls are not sendable', () {
      final call = _call();
      call.request!.body = () => 1; // closures cannot cross isolates

      expect(
        TextExporter(isolateThreshold: 0)
            .generate(context: context, calls: [call]),
        completion(contains('TranslationKey.saveLogId 3')),
      );
    });

    test('writes minimal info without a context', () async {
      final text = await TextExporter().generate(
        context: null,
        calls: [_call()],
        visibility: const NetSightVisibilityConfig(hideServer: true),
      );

      expect(text, contains('Method: POST'));
      expect(text, isNot(contains('Server:')));
    });
  });

  group('ExportService', () {
    test('returns logGenerate when the exporter throws', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      _setPathProvider();
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final result = await ExportService.exportCalls(
        context: context,
        calls: [_call()],
        exporter: _ThrowingExporter(),
      );

      expect(result.success, isFalse);
      expect(result.error, ExportResultError.logGenerate);
    });

    test('shareCall and shareCurlCommand honour visibility', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final shared = <String>[];
      _captureShare(shared);

      const visibility = NetSightVisibilityConfig(
        hideRequestHeaders: true,
        hideRequestBody: true,
        hideResponseBody: true,
        hideResponseHeaders: true,
      );

      await ExportService.shareCall(
        context: context,
        call: _call(),
        visibility: visibility,
      );
      await ExportService.shareCurlCommand(
        context: context,
        call: _call(),
        visibility: visibility,
      );
      await ExportService.shareCall(context: context, call: _call());
      await ExportService.shareCurlCommand(context: context, call: _call());

      expect(shared, hasLength(4));
      for (final hidden in shared.take(2)) {
        expect(hidden, isNot(contains('top-secret')));
        expect(hidden, isNot(contains('request-body-secret')));
        expect(hidden, isNot(contains('response-body-secret')));
      }
      expect(shared[2], contains('top-secret'));
      expect(shared[3], contains('Authorization: Bearer top-secret'));
    });
  });
}

void _setPathProvider() {
  const MethodChannel channel = MethodChannel(
    'plugins.flutter.io/path_provider',
  );
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (MethodCall methodCall) async => '.');
}

void _captureShare(List<String> sink) {
  const MethodChannel channel = MethodChannel(
    'dev.fluttercommunity.plus/share',
  );
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
        sink.add('${methodCall.arguments}');
        return '.';
      });
}
