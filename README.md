# NetSight

HTTP network inspector and logger for Flutter, with a built-in Dio interceptor.

> Use only in debug/staging builds. NetSight shows full request and response
> headers and bodies, including auth tokens.

## Install

```yaml
dependencies:
  netsight:
    git:
      url: https://github.com/kevinrisqi/netsight.git
      ref: v1.0.0
```

## Usage

```dart
import 'package:dio/dio.dart';
import 'package:netsight/netsight.dart';

final netsight = NetSight(
  configuration: NetSightConfiguration(navigatorKey: navigatorKey),
);
final dioAdapter = NetSightDioAdapter();
netsight.addAdapter(dioAdapter);

final dio = Dio()..interceptors.add(dioAdapter);
```

## Logger

`NetSightLogger` keeps logs sorted by timestamp. Adding a log appends quickly
when it is newer than the last entry and uses a binary search for out-of-order
timestamps; every change emits a new unmodifiable list. `maximumSize` still
rotates the oldest entry when the limit is reached.

Use the level helpers instead of constructing `NetSightLog` manually:

```dart
final logger = netsight.core.configuration.netsightLogger;
logger.d('Cache miss', tag: 'cache');
logger.i('Signed in', tag: 'auth');
logger.w('Slow response', tag: 'http', error: '1.8s');
logger.e('Request failed', tag: 'dio', error: error, stackTrace: stackTrace);
```

`d`, `i`, `w` and `e` map to `DiagnosticLevel.debug`, `info`, `warning` and
`error`. All of them accept an optional `tag`, `error` and `stackTrace`; the tag
is shown as a chip in the Logger tab.

The Logger tab supports multi-select level chips (debug, info, warning, error;
all selected by default), case-insensitive search across message, tag and error
text with highlighted matches, a visible/total count, clear, copy all visible,
share visible, auto-scroll, and per-entry copy. Long-press copy is preserved.

## Console logging

Console printing is off by default. Opt in through `NetSightConsoleLogConfig`;
it prints the redacted call after the response is recorded, so secrets already
covered by NetSight redaction never reach the console:

```dart
final netsight = NetSight(
  configuration: NetSightConfiguration(
    navigatorKey: navigatorKey,
    consoleLogging: NetSightConsoleLogConfig(
      enabled: true,
      printRequestHeaders: true,
      printRequestBody: true,
      printResponseHeaders: true,
      printResponseBody: true,
      maxBodyLength: 2000,
    ),
    redactedHeaders: {'authorization', 'cookie'},
    redactedBodyKeys: {'password', 'token'},
  ),
);
```

Each completed call is printed through `debugPrint` in a boxed format with the
method, URL, status, duration, and the enabled header/body sections. JSON
bodies are pretty-printed and truncated at `maxBodyLength` characters (a value
of `0` or less prints the whole body).

## License

Apache License 2.0 — see [LICENSE](LICENSE).

Derived from [Alice](https://github.com/jhomlala/alice) and alice_dio by
Jakub Homlala (Apache-2.0). All files have been modified: the package, public
API, and UI strings were renamed, and the Dio adapter was merged into this
package.
