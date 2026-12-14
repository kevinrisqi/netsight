import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:netsight/netsight.dart';

/// Serves [handler]'s response for every request.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final ResponseBody Function(RequestOptions options, int attempt) handler;
  int attempts = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async => handler(options, attempts++);

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(
  String body,
  int status, {
  Map<String, List<String>> headers = const {},
}) => ResponseBody.fromString(
  body,
  status,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
    ...headers,
  },
);

class _FailingAsyncStorage extends NetSightMemoryStorage {
  _FailingAsyncStorage() : super(maxCallsCount: 10);

  @override
  Future<void> addCall(NetSightHttpCall call) async => throw StateError('boom');
}

void main() {
  late NetSightCore core;
  late NetSightDioAdapter adapter;
  late Dio dio;

  Dio buildDio(
    ResponseBody Function(RequestOptions options, int attempt) handler,
  ) => Dio()
    ..httpClientAdapter = _FakeAdapter(handler)
    ..interceptors.add(adapter);

  setUp(() {
    core = NetSightCore(
      configuration: NetSightConfiguration(showInspectorOnShake: false),
    );
    adapter = NetSightDioAdapter()..injectCore(core);
    dio = buildDio((options, attempt) => _json('{"ok":true}', 200));
  });

  tearDown(() => core.dispose());

  group('call ids', () {
    test('retrying with the same options creates a separate call', () async {
      dio = buildDio(
        (options, attempt) =>
            attempt == 0 ? _json('{"e":1}', 500) : _json('{"ok":true}', 200),
      );

      late DioException failure;
      try {
        await dio.get<void>('https://test.com/retry');
      } on DioException catch (error) {
        failure = error;
      }
      await dio.fetch<void>(failure.requestOptions);

      final calls = core.getCalls();
      expect(calls, hasLength(2));
      expect(calls[0].id, isNot(calls[1].id));
      expect(calls[0].loading, false);
      expect(calls[1].loading, false);
      expect(calls[0].response?.status, 500);
      expect(calls[1].response?.status, 200);
      expect(calls[0].error, isNotNull);
      expect(calls[1].error, isNull);
    });

    test('a copyWith of the options still reaches the same call', () async {
      final copyInterceptor = InterceptorsWrapper(
        onRequest: (options, handler) => handler.next(
          options.copyWith(path: options.path, headers: {'x-copy': '1'}),
        ),
      );
      dio.interceptors.add(copyInterceptor);

      await dio.get<void>('https://test.com/copy');

      final calls = core.getCalls();
      expect(calls, hasLength(1));
      expect(calls.single.loading, false);
      expect(calls.single.response?.status, 200);
    });

    test('ids are unique across requests', () async {
      await Future.wait([
        for (var i = 0; i < 20; i++) dio.get<void>('https://test.com/$i'),
      ]);

      final ids = core.getCalls().map((call) => call.id).toSet();
      expect(ids, hasLength(20));
    });
  });

  group('safety', () {
    test('adapter without a core does not break requests', () async {
      final detached = NetSightDioAdapter();
      final plain = Dio()
        ..httpClientAdapter = _FakeAdapter((o, a) => _json('{}', 200))
        ..interceptors.add(detached);

      final response = await plain.get<dynamic>('https://test.com/x');

      expect(response.statusCode, 200);
      expect(core.getCalls(), isEmpty);
    });

    test('a failing error response without a core still propagates', () async {
      final detached = NetSightDioAdapter();
      final plain = Dio()
        ..httpClientAdapter = _FakeAdapter((o, a) => _json('{}', 500))
        ..interceptors.add(detached);

      await expectLater(
        plain.get<dynamic>('https://test.com/x'),
        throwsA(isA<DioException>()),
      );
    });

    test('adding the same adapter twice does not throw', () {
      final netsight = NetSight(
        configuration: NetSightConfiguration(showInspectorOnShake: false),
      );
      final extra = NetSightDioAdapter();

      netsight.addAdapter(extra);
      expect(() => netsight.addAdapter(extra), returnsNormally);
      netsight.core.dispose();
    });

    test('capture errors never break the request', () async {
      final brokenCore = NetSightCore(
        configuration: NetSightConfiguration(
          showInspectorOnShake: false,
          storage: _ThrowingStorage(),
        ),
      );
      addTearDown(brokenCore.dispose);
      final broken = NetSightDioAdapter()..injectCore(brokenCore);
      final plain = Dio()
        ..httpClientAdapter = _FakeAdapter((o, a) => _json('{}', 200))
        ..interceptors.add(broken);

      final response = await plain.get<dynamic>('https://test.com/x');

      expect(response.statusCode, 200);
    });

    test('async storage failures are caught', () async {
      final asyncCore = NetSightCore(
        configuration: NetSightConfiguration(
          showInspectorOnShake: false,
          storage: _FailingAsyncStorage(),
        ),
      );
      addTearDown(asyncCore.dispose);
      final failing = NetSightDioAdapter()..injectCore(asyncCore);
      final plain = Dio()
        ..httpClientAdapter = _FakeAdapter((o, a) => _json('{}', 200))
        ..interceptors.add(failing);

      final response = await plain.get<dynamic>('https://test.com/x');
      await Future<void>.delayed(Duration.zero);

      // An unhandled async error would fail the test on its own.
      expect(response.statusCode, 200);
    });
  });

  group('captured data', () {
    test('multiple response header values are joined', () async {
      dio = buildDio(
        (options, attempt) => _json(
          '{}',
          200,
          headers: {
            'set-cookie': ['a=1', 'b=2'],
          },
        ),
      );

      await dio.get<void>('https://test.com/headers');

      final headers = core.getCalls().single.response!.headers!;
      expect(headers['content-type'], 'application/json');
      expect(headers['set-cookie'], 'a=1, b=2');
    });

    test('sizes use JSON encoding and content-length', () async {
      dio = buildDio(
        (options, attempt) => _json(
          '{"a":1}',
          200,
          headers: {
            Headers.contentLengthHeader: ['123'],
          },
        ),
      );

      await dio.post<void>(
        'https://test.com/size',
        data: {'name': 'é', 'n': 1},
      );

      final call = core.getCalls().single;
      // {"name":"é","n":1} is 19 bytes in UTF-8, not Dart's map syntax.
      expect(call.request!.size, 19);
      expect(call.response!.size, 123);
    });

    test('sizes of strings and bytes', () async {
      await dio.post<void>('https://test.com/a', data: 'héllo');
      await dio.post<void>(
        'https://test.com/b',
        data: Uint8List.fromList([1, 2, 3]),
        options: Options(contentType: 'application/octet-stream'),
      );

      final calls = core.getCalls();
      expect(calls[0].request!.size, 6);
      expect(calls[1].request!.size, 3);
    });

    test('form data keeps an empty body and its fields', () async {
      final form = FormData.fromMap({'name': 'netsight'});

      await dio.post<void>('https://test.com/form', data: form);

      final request = core.getCalls().single.request!;
      expect(request.body, '');
      expect(request.formDataFields, hasLength(1));
      expect(request.size, 'name'.length + 'netsight'.length);
    });

    test('error stack trace is kept', () async {
      dio = buildDio((options, attempt) => _json('{}', 500));

      try {
        await dio.get<void>('https://test.com/fail');
      } catch (_) {}

      expect(core.getCalls().single.error!.stackTrace, isNotNull);
    });

    test('request and response bodies are snapshots', () async {
      final nested = <String, dynamic>{
        'list': [1, 2],
      };
      final payload = <String, dynamic>{'nested': nested, 'a': 1};
      final reply = <String, dynamic>{'x': 1};
      dio = buildDio((options, attempt) => _json('{}', 200));
      dio.interceptors.insert(
        0,
        InterceptorsWrapper(
          onResponse: (response, handler) {
            response.data = reply;
            handler.next(response);
          },
        ),
      );

      await dio.post<void>('https://test.com/copy', data: payload);
      payload['a'] = 2;
      nested['list'] = [9];
      reply['x'] = 2;

      final call = core.getCalls().single;
      expect(call.request!.body, {
        'nested': {
          'list': [1, 2],
        },
        'a': 1,
      });
      expect(call.response!.body, {'x': 1});
    });

    test('failure logs do not keep the DioException', () async {
      dio = buildDio((options, attempt) => _json('{}', 500));
      final logs = <NetSightLog>[];
      final logging = NetSightCore(
        configuration: NetSightConfiguration(
          showInspectorOnShake: false,
          logger: NetSightLogger(maximumSize: 10),
        ),
      );
      addTearDown(logging.dispose);
      final loggingAdapter = NetSightDioAdapter()..injectCore(logging);
      dio.interceptors.clear();
      dio.interceptors.add(loggingAdapter);

      try {
        await dio.get<void>('https://test.com/fail');
      } catch (_) {}
      logs.addAll(logging.configuration.netsightLogger.logs);

      expect(logs, hasLength(1));
      expect(logs.single.error, isNot(isA<DioException>()));
      expect(logs.single.error, isA<String>());
    });
  });
}

class _ThrowingStorage extends NetSightMemoryStorage {
  _ThrowingStorage() : super(maxCallsCount: 10);

  @override
  void addCall(NetSightHttpCall call) => throw StateError('boom');

  @override
  void addResponse(NetSightHttpResponse response, int requestId) =>
      throw StateError('boom');

  @override
  void addError(NetSightHttpError error, int requestId) =>
      throw StateError('boom');
}
