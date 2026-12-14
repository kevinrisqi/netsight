import 'package:flutter_test/flutter_test.dart';
import 'package:netsight/netsight.dart';

NetSightCore _core({
  NetSightLogger? logger,
  NetSightStorage? storage,
  Set<String> redactedBodyKeys = const {},
  Set<String> redactedHeaders = const {},
}) => NetSightCore(
  configuration: NetSightConfiguration(
    showInspectorOnShake: false,
    detectDuplicates: false,
    logger: logger,
    storage: storage,
    redactedBodyKeys: redactedBodyKeys,
    redactedHeaders: redactedHeaders,
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('NetSightCore error redaction', () {
    test('scrubs secrets from stored error text', () {
      final core = _core(redactedBodyKeys: {'token'});
      addTearDown(core.dispose);
      core.addCall(NetSightHttpCall(1)..request = NetSightHttpRequest());

      core.addError(
        NetSightHttpError()
          ..error = 'HttpException: closed, uri = https://a.com/x?token=abc',
        1,
      );

      expect(core.getCalls().single.error!.error, isNot(contains('abc')));
    });

    test('scrubs secrets from logs', () {
      final logger = NetSightLogger(maximumSize: 10);
      final core = _core(logger: logger, redactedBodyKeys: {'token'});
      addTearDown(core.dispose);

      core.addLog(
        NetSightLog(
          message: 'failed https://a.com/x?token=abc',
          error: 'https://a.com/y?token=def',
        ),
      );
      core.addLogs([NetSightLog(message: 'https://a.com/z?token=ghi')]);

      final text = logger.logs
          .map((log) => '${log.message} ${log.error}')
          .join(' ');
      expect(text, isNot(contains('abc')));
      expect(text, isNot(contains('def')));
      expect(text, isNot(contains('ghi')));
    });

    test('keeps logs untouched without redaction', () {
      final logger = NetSightLogger(maximumSize: 10);
      final core = _core(logger: logger);
      addTearDown(core.dispose);
      final log = NetSightLog(message: 'https://a.com/x?token=abc');

      core.addLog(log);

      expect(logger.logs.single, same(log));
    });
  });

  group('NetSightCore.addCall', () {
    test('replays do not consume pending tags', () {
      final core = _core();
      addTearDown(core.dispose);
      core.tagService.tag(tag: 'flow', maxCalls: 1);

      core.addCall(NetSightHttpCall(1)..isReplay = true);
      core.addCall(NetSightHttpCall(2));

      final calls = core.getCalls();
      expect(calls[0].tag, isNull);
      expect(calls[1].tag, 'flow');
    });

    test('flags duplicates only for the same query', () {
      final core = NetSightCore(
        configuration: NetSightConfiguration(showInspectorOnShake: false),
      );
      addTearDown(core.dispose);
      NetSightHttpCall build(int id, String page) => NetSightHttpCall(id)
        ..method = 'GET'
        ..endpoint = '/items'
        ..request = (NetSightHttpRequest()..queryParameters = {'page': page});

      core.addCall(build(1, '1'));
      core.addCall(build(2, '2'));
      core.addCall(build(3, '2'));

      final calls = core.getCalls();
      expect(calls[0].isDuplicate, isFalse);
      expect(calls[1].isDuplicate, isTrue);
      expect(calls[2].isDuplicate, isTrue);
    });
  });

  group('NetSightCore lifecycle', () {
    test('dispose unregisters the core from the VM service and is idempotent',
        () {
      final core = _core();
      expect(NetSightVmService.activeCore, same(core));

      core.dispose();

      expect(NetSightVmService.activeCore, isNull);
      expect(core.dispose, returnsNormally);
    });

    test('dispose keeps a newer core registered', () {
      final first = _core();
      final second = _core();
      addTearDown(second.dispose);

      first.dispose();

      expect(NetSightVmService.activeCore, same(second));
    });

    test('opening the inspector after dispose does nothing', () async {
      final core = _core();
      core.dispose();

      await core.navigateToCallListScreen();

      expect(core.isInspectorOpened, isFalse);
    });

    test('exporters are part of the public API', () {
      final Exporter exporter = HarExporter();
      expect(exporter.fileExtension, 'har');
      expect(TextExporter().fileExtension, 'txt');
    });
  });

  group('NetSight.addHttpCall', () {
    test('fills in a missing request and response', () {
      final storage = NetSightMemoryStorage(maxCallsCount: 10);
      final netsight = NetSight(
        configuration: NetSightConfiguration(
          showInspectorOnShake: false,
          storage: storage,
        ),
      );
      addTearDown(netsight.core.dispose);

      expect(() => netsight.addHttpCall(NetSightHttpCall(1)), returnsNormally);

      final call = storage.getCalls().single;
      expect(call.request, isNotNull);
      expect(call.response, isNotNull);
    });
  });
}
