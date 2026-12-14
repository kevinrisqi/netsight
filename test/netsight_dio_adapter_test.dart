import 'package:netsight/netsight.dart';

import 'dart:io';

import 'support/support.dart';
import 'package:dio/dio.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart' as http_mock_adapter;
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

void main() {
  late NetSightCore netsightCore;
  late NetSightDioAdapter netsightDioAdapter;
  late Dio dio;
  late http_mock_adapter.DioAdapter dioAdapter;
  setUp(() {
    registerFallbackValue(NetSightHttpCall(0));
    registerFallbackValue(NetSightHttpResponse());
    registerFallbackValue(NetSightHttpError());
    registerFallbackValue(NetSightLog(message: ''));

    netsightCore = NetSightCoreMock();
    when(() => netsightCore.addCall(any())).thenAnswer((_) => {});
    when(() => netsightCore.addResponse(any(), any())).thenAnswer((_) => {});
    when(() => netsightCore.addError(any(), any())).thenAnswer((_) => {});
    when(() => netsightCore.addLog(any())).thenAnswer((_) => {});

    netsightDioAdapter = NetSightDioAdapter();
    netsightDioAdapter.injectCore(netsightCore);

    dio = Dio(BaseOptions(followRedirects: false))
      ..interceptors.add(netsightDioAdapter);
    dioAdapter = http_mock_adapter.DioAdapter(dio: dio);
  });

  group("NetSightDioAdapter", () {
    test("should handle GET call with json response", () async {
      dioAdapter.onGet(
        'https://test.com/json',
        (server) => server.reply(
          200,
          '{"result": "ok"}',
          headers: {
            "content-type": ["application/json"],
          },
        ),
        headers: {"content-type": "application/json"},
      );

      await dio.get<void>(
        'https://test.com/json',
        options: Options(headers: {"content-type": "application/json"}),
      );

      final requestMatcher = buildRequestMatcher(
        checkTime: true,
        headers: {"content-type": "application/json"},
        contentType: "application/json",
        queryParameters: {},
      );

      final responseMatcher = buildResponseMatcher(checkTime: true);

      final callMatcher = buildCallMatcher(
        checkId: true,
        checkTime: true,
        secured: true,
        loading: true,
        client: 'Dio',
        method: 'GET',
        endpoint: '/json',
        server: 'test.com',
        uri: 'https://test.com/json',
        duration: 0,
        request: requestMatcher,
        response: responseMatcher,
      );

      verify(() => netsightCore.addCall(any(that: callMatcher)));

      final nextResponseMatcher = buildResponseMatcher(
        status: 200,
        size: 16,
        checkTime: true,
        body: '{"result": "ok"}',
        headers: {'content-type': 'application/json'},
      );

      verify(
        () => netsightCore.addResponse(any(that: nextResponseMatcher), any()),
      );
    });

    test("should handle POST call with json response", () async {
      dioAdapter.onPost(
        'https://test.com/json',
        (server) => server.reply(
          200,
          '{"result": "ok"}',
          headers: {
            "content-type": ["application/json"],
          },
        ),
        data: '{"data":"test"}',
        headers: {"content-type": "application/json"},
        queryParameters: {"sort": "asc"},
      );

      await dio.post<void>(
        'https://test.com/json',
        data: '{"data":"test"}',
        queryParameters: {"sort": "asc"},
        options: Options(headers: {"content-type": "application/json"}),
      );

      final requestMatcher = buildRequestMatcher(
        checkTime: true,
        headers: {"content-type": "application/json"},
        contentType: "application/json",
        body: '{"data":"test"}',
        queryParameters: {"sort": "asc"},
      );

      final responseMatcher = buildResponseMatcher(checkTime: true);

      final callMatcher = buildCallMatcher(
        checkId: true,
        checkTime: true,
        secured: true,
        loading: true,
        client: 'Dio',
        method: 'POST',
        endpoint: '/json',
        server: 'test.com',
        uri: 'https://test.com/json?sort=asc',
        duration: 0,
        request: requestMatcher,
        response: responseMatcher,
      );

      verify(() => netsightCore.addCall(any(that: callMatcher)));

      final nextResponseMatcher = buildResponseMatcher(
        status: 200,
        size: 16,
        checkTime: true,
        body: '{"result": "ok"}',
        headers: {'content-type': 'application/json'},
      );

      verify(
        () => netsightCore.addResponse(any(that: nextResponseMatcher), any()),
      );
    });

    test("should handle form data", () async {
      final name = '${DateTime.now().microsecondsSinceEpoch}.png';
      final file = File(name);
      file.createSync();

      var formData = FormData.fromMap({
        'name': 'NetSight',
        'surname': 'test',
        'image': MultipartFile.fromFileSync(file.path),
      });

      dioAdapter.onPost(
        'https://test.com/form',
        (server) => server.reply(200, '{"result": "ok"}'),
        data: formData,
      );

      await dio.post<void>('https://test.com/form', data: formData);

      final requestMatcher = buildRequestMatcher(
        checkTime: true,
        formDataFields: [
          const NetSightFormDataField('name', 'NetSight'),
          const NetSightFormDataField('surname', 'test'),
        ],
        formDataFiles: [
          NetSightFormDataFile(name, "image/png", file.lengthSync()),
        ],
        body: '',
        headers: {'content-type': 'multipart/form-data'},
      );
      final responseMatcher = buildResponseMatcher(checkTime: true);

      final callMatcher = buildCallMatcher(
        checkId: true,
        checkTime: true,
        secured: true,
        loading: true,
        client: 'Dio',
        method: 'POST',
        endpoint: '/form',
        server: 'test.com',
        uri: 'https://test.com/form',
        duration: 0,
        request: requestMatcher,
        response: responseMatcher,
      );

      verify(() => netsightCore.addCall(any(that: callMatcher)));

      final nextResponseMatcher = buildResponseMatcher(
        status: 200,
        size: 16,
        checkTime: true,
        body: '{"result": "ok"}',
        headers: {'content-type': 'application/json'},
      );

      verify(
        () => netsightCore.addResponse(any(that: nextResponseMatcher), any()),
      );
      try {
        file.deleteSync();
      } catch (_) {}
    });
  });

  test("should handle call with empty response", () async {
    dioAdapter.onGet(
      'https://test.com/json',
      (server) => server.reply(200, null),
      headers: {"content-type": "application/json"},
    );

    await dio.get<void>(
      'https://test.com/json',
      options: Options(headers: {"content-type": "application/json"}),
    );

    final requestMatcher = buildRequestMatcher(
      checkTime: true,
      headers: {"content-type": "application/json"},
      contentType: "application/json",
      queryParameters: {},
    );

    final responseMatcher = buildResponseMatcher(checkTime: true);

    final callMatcher = buildCallMatcher(
      checkId: true,
      checkTime: true,
      secured: true,
      loading: true,
      client: 'Dio',
      method: 'GET',
      endpoint: '/json',
      server: 'test.com',
      uri: 'https://test.com/json',
      duration: 0,
      request: requestMatcher,
      response: responseMatcher,
    );

    verify(() => netsightCore.addCall(any(that: callMatcher)));

    final nextResponseMatcher = buildResponseMatcher(
      status: 200,
      size: 0,
      checkTime: true,
      body: '',
    );

    verify(() => netsightCore.addResponse(any(that: nextResponseMatcher), any()));
  });

  test("should handle call with error", () async {
    dioAdapter.onGet(
      'https://test.com/json',
      (server) => server.reply(500, ''),
      headers: {"content-type": "application/json"},
    );

    try {
      await dio.get<void>(
        'https://test.com/json',
        options: Options(headers: {"content-type": "application/json"}),
      );
    } catch (_) {}

    final requestMatcher = buildRequestMatcher(
      checkTime: true,
      headers: {"content-type": "application/json"},
      contentType: "application/json",
      queryParameters: {},
    );

    final responseMatcher = buildResponseMatcher(checkTime: true);

    final callMatcher = buildCallMatcher(
      checkId: true,
      checkTime: true,
      secured: true,
      loading: true,
      client: 'Dio',
      method: 'GET',
      endpoint: '/json',
      server: 'test.com',
      uri: 'https://test.com/json',
      duration: 0,
      request: requestMatcher,
      response: responseMatcher,
    );

    verify(() => netsightCore.addCall(any(that: callMatcher)));

    final nextResponseMatcher = buildResponseMatcher(
      status: 500,
      size: 0,
      checkTime: true,
      headers: {'content-type': 'application/json'},
    );

    verify(() => netsightCore.addResponse(any(that: nextResponseMatcher), any()));

    final errorMatcher = buildErrorMatcher(
      checkError: true,
      checkStacktrace: true,
    );

    verify(() => netsightCore.addError(any(that: errorMatcher), any()));

    final logMatcher = buildLogMatcher(
      checkMessage: true,
      checkError: true,
      checkStacktrace: true,
      checkTime: true,
    );
    verify(() => netsightCore.addLog(any(that: logMatcher)));
  });

  test("should handle call with error where response is null", () async {
    dio.httpClientAdapter = _ThrowingAdapter(
      (options) => DioException(requestOptions: options),
    );

    try {
      await dio.get<void>('https://test.com/json');
    } catch (_) {}

    final nextResponseMatcher = buildResponseMatcher(
      status: -1,
      size: 0,
      checkTime: true,
    );

    verify(() => netsightCore.addResponse(any(that: nextResponseMatcher), any()));
  });

  test("should handle call with error where response is not null", () async {
    dio.httpClientAdapter = _ThrowingAdapter(
      (options) => DioException(
        requestOptions: options,
        response: Response(requestOptions: options, data: "{}"),
      ),
    );

    try {
      await dio.get<void>('https://test.com/json');
    } catch (_) {}

    final nextResponseMatcher = buildResponseMatcher(
      size: 2,
      body: '{}',
      checkTime: true,
    );

    verify(() => netsightCore.addResponse(any(that: nextResponseMatcher), any()));
  });
}

/// Adapter that fails every request with the exception built by [_build].
class _ThrowingAdapter implements HttpClientAdapter {
  _ThrowingAdapter(this._build);

  final DioException Function(RequestOptions options) _build;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async => throw _build(options);

  @override
  void close({bool force = false}) {}
}
