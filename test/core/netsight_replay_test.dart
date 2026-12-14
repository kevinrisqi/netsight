import 'dart:convert';
import 'dart:io';

import 'package:netsight/src/core/netsight_core.dart';
import 'package:netsight/src/services/replay/replay_service.dart';
import 'package:netsight/src/core/netsight_id_generator.dart';
import 'package:netsight/src/model/netsight_configuration.dart';
import 'package:netsight/src/model/netsight_form_data_field.dart';
import 'package:netsight/src/model/netsight_visibility_config.dart';
import 'package:netsight/src/model/netsight_form_data_file.dart';
import 'package:netsight/src/model/netsight_http_call.dart';
import 'package:netsight/src/model/netsight_http_request.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('NetSightHttpCall has isReplay default false and can be set to true', () {
    final call = NetSightHttpCall(1);
    expect(call.isReplay, false);
    call.isReplay = true;
    expect(call.isReplay, true);
  });

  testWidgets('ReplayService blocks multipart requests and shows dialog', (
    WidgetTester tester,
  ) async {
    final core = NetSightCore(configuration: NetSightConfiguration());
    final service = ReplayService(core);

    final call = NetSightHttpCall(1);
    call.request = NetSightHttpRequest()
      ..formDataFiles = [NetSightFormDataFile('file.txt', 'text/plain', 10)];

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(splashFactory: InkRipple.splashFactory),
        home: Builder(
          builder: (context) {
            return ElevatedButton(
              onPressed: () {
                service.replayCall(originalCall: call, context: context);
              },
              child: const Text('Replay'),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('Replay'));
    await tester.pumpAndSettle();

    // Should show an error dialog
    expect(find.text('Error'), findsOneWidget);
    expect(
      find.text('Multipart/FormData replays are not yet supported.'),
      findsOneWidget,
    );
  });

  group('replay data', () {
    late NetSightCore core;
    HttpServer? server;
    HttpOverrides? previousOverrides;
    final received = <Map<String, dynamic>>[];

    setUp(() {
      received.clear();
      core = NetSightCore(
        configuration: NetSightConfiguration(
          showInspectorOnShake: false,
          detectDuplicates: false,
          redactedHeaders: {'authorization'},
          redactedBodyKeys: {'password'},
        ),
      );
      previousOverrides = HttpOverrides.current;
    });

    tearDown(() async {
      HttpOverrides.global = previousOverrides;
      await server?.close(force: true);
      server = null;
      core.dispose();
    });

    Future<Uri> startServer() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server!.listen((request) async {
        final body = await utf8.decodeStream(request);
        received.add({
          'method': request.method,
          'authorization': request.headers.value('authorization'),
          'contentType': request.headers.value('content-type'),
          'body': body,
          'path': request.uri.toString(),
        });
        request.response
          ..statusCode = 200
          ..write('ok');
        await request.response.close();
      });
      return Uri.parse('http://127.0.0.1:${server!.port}/login?q=1');
    }

    NetSightHttpCall rawCall(Uri uri, {dynamic body, String? contentType}) =>
        NetSightHttpCall(NetSightIdGenerator.next())
          ..method = 'POST'
          ..endpoint = uri.path
          ..server = uri.host
          ..uri = uri.toString()
          ..request = (NetSightHttpRequest()
            ..headers = {'authorization': 'Bearer top-secret'}
            ..contentType = contentType
            ..body = body);

    Future<void> replay(
      WidgetTester tester,
      NetSightHttpCall call,
      Future<void> Function({
        required NetSightHttpCall originalCall,
        required BuildContext context,
      })
      run,
    ) async {
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.runAsync(() async {
        HttpOverrides.global = null;
        await run(originalCall: call, context: context);
      });
      await tester.pumpAndSettle();
    }

    testWidgets('sends the raw request, not the redacted copy', (tester) async {
      final uri = await tester.runAsync(startServer) as Uri;
      final call = rawCall(
        uri,
        body: {'user': 'kev', 'password': 'hunter2'},
      );
      core.addCall(call);
      // The stored call is masked ...
      expect(call.request!.headers['authorization'], '[REDACTED]');

      await replay(tester, call, core.replayCall);

      // ... but the replay carries the original data.
      expect(received, hasLength(1));
      expect(received.single['authorization'], 'Bearer top-secret');
      expect(
        jsonDecode(received.single['body'] as String),
        {'user': 'kev', 'password': 'hunter2'},
      );
      expect(received.single['contentType'], contains('application/json'));
      expect(received.single['path'], '/login?q=1');
      expect(find.text('Success'), findsOneWidget);
    });

    testWidgets('encodes form urlencoded maps as a query string', (
      tester,
    ) async {
      final uri = await tester.runAsync(startServer) as Uri;
      final call = rawCall(
        uri,
        body: {'user': 'kev', 'note': 'a b'},
        contentType: 'application/x-www-form-urlencoded',
      );
      call.request!.headers['content-type'] =
          'application/x-www-form-urlencoded';
      core.addCall(call);

      await replay(tester, call, core.replayCall);

      expect(received.single['body'], 'user=kev&note=a+b');
    });

    testWidgets('refuses stored calls that carry redaction placeholders', (
      tester,
    ) async {
      final uri = await tester.runAsync(startServer) as Uri;
      final call = rawCall(uri, body: '{}');
      core.addCall(call);

      // No snapshot store: only the redacted stored call is available.
      await replay(tester, call, ReplayService(core).replayCall);

      expect(received, isEmpty);
      expect(find.textContaining("can't be replayed"), findsOneWidget);
    });

    testWidgets('refuses calls whose server was hidden', (tester) async {
      final hiddenCore = NetSightCore(
        configuration: NetSightConfiguration(
          showInspectorOnShake: false,
          visibility: const NetSightVisibilityConfig(hideServer: true),
        ),
      );
      addTearDown(hiddenCore.dispose);
      final uri = await tester.runAsync(startServer) as Uri;
      final call = rawCall(uri);
      hiddenCore.addCall(call);
      expect(call.uri, '');

      await replay(tester, call, ReplayService(hiddenCore).replayCall);

      expect(received, isEmpty);
      expect(find.textContaining("can't be replayed"), findsOneWidget);
    });

    testWidgets('replays calls whose server was hidden from the snapshot', (
      tester,
    ) async {
      final hiddenCore = NetSightCore(
        configuration: NetSightConfiguration(
          showInspectorOnShake: false,
          visibility: const NetSightVisibilityConfig(hideServer: true),
        ),
      );
      addTearDown(hiddenCore.dispose);
      final uri = await tester.runAsync(startServer) as Uri;
      final call = rawCall(uri);
      hiddenCore.addCall(call);

      await replay(tester, call, hiddenCore.replayCall);

      expect(received, hasLength(1));
    });

    testWidgets('clearing calls drops the raw snapshots', (tester) async {
      final uri = await tester.runAsync(startServer) as Uri;
      final call = rawCall(uri);
      core.addCall(call);
      await core.removeCalls();
      // Put the (redacted) call back, as a custom storage might.
      core.configuration.netsightStorage.addCall(call);

      await replay(tester, call, core.replayCall);

      expect(received, isEmpty);
      expect(find.textContaining("can't be replayed"), findsOneWidget);
    });

    testWidgets('blocks form data requests that only have fields', (
      tester,
    ) async {
      final uri = await tester.runAsync(startServer) as Uri;
      final call = rawCall(uri);
      call.request!.formDataFields = [const NetSightFormDataField('a', 'b')];

      await replay(tester, call, ReplayService(core).replayCall);

      expect(received, isEmpty);
      expect(
        find.text('Multipart/FormData replays are not yet supported.'),
        findsOneWidget,
      );
    });
  });
}
