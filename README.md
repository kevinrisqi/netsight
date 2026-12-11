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

## Filtering calls

The NetSight UI follows the host app's light/dark theme mode (`themeMode`);
only the brightness is inherited — NetSight keeps its own fonts, colors, and
component themes.

The inspector's filter icon in the calls-list app bar opens a dialog with
multi-select HTTP method (including `Other`) and status groups
(`Pending`, `1xx`–`5xx`, `Error/no response`), plus an "Only duplicates"
switch. Filters combine with the search query and sort order; an active filter
is marked with a badge, summarised in a dismissible row above the list, and an
empty state is shown when nothing matches. An empty selection means no
filtering. The filter applies alongside search and sort in the inspector tab.

## Hiding sections

`NetSightVisibilityConfig` discards whole sections at capture time, so hidden
data never reaches storage, exports, sharing, or cURL commands. All flags
default to `false` (show everything):

```dart
final netsight = NetSight(
  configuration: NetSightConfiguration(
    navigatorKey: navigatorKey,
    visibility: const NetSightVisibilityConfig(
      hideRequestHeaders: true,
      hideRequestQueryParameters: true,
      hideRequestCookies: true,
      hideRequestFormData: true,
      hideRequestBody: true,
      hideResponseHeaders: true,
      hideResponseBody: true,
      hideResponseStatus: true,
      hideResponseSize: true,
      hideServer: true,
      hideClient: true,
      hideTag: true,
    ),
  ),
);
```

The inspector's settings page (gear icon in the calls-list app bar) also has
switches to hide sections in call details only. Those runtime switches keep the
data stored; switch values configured at capture time are locked and marked
`Hidden at capture time`.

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

## Simple view

The Request and Response tabs open in a **Simple** view by default, made for
QA checks: one compact summary line (method + endpoint for requests; status,
duration, and size for responses) above the pretty-printed body, with a
one-tap copy button in the header. The JSON is plain selectable text —
everything expanded, no tree to unfold — and the search icon searches inside
it. Requests without a body (e.g. GET) show their query parameters as a JSON
object instead. A **Simple | Detail** segmented toggle at the top of each tab
switches to the full sectioned view; the choice is shared by both tabs and
remembered while the inspector is open.

Non-JSON bodies (XML, plain text, form data, images, video, and oversized
bodies) fall back to the same body widget the Detail view renders. Hidden
sections behave exactly as in Detail: a hidden body shows the `Hidden` row
and the copy button is disabled, and hidden status/size values are left out
of the summary line.

Open in Detail by default when you prefer the full view:

```dart
final netsight = NetSight(
  configuration: NetSightConfiguration(
    navigatorKey: navigatorKey,
    detailsView: NetSightDetailsView.detail,
  ),
);
```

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

## Copy and search

Call details has per-section copy buttons and an app-bar Copy menu for the full
URL, base URL, endpoint, cURL command, request, response, and entire call.
Copied text omits sections hidden at capture time or from the Settings page.
The request and response tabs also have a search icon that highlights
case-insensitive matches across all visible fields (headers, query parameters,
cookies, form data, status, and JSON or plain-text bodies), with a match count
and next/previous navigation. Hidden sections are never searched.

## License

Apache License 2.0 — see [LICENSE](LICENSE).

Derived from [Alice](https://github.com/jhomlala/alice) and alice_dio by
Jakub Homlala (Apache-2.0). All files have been modified: the package, public
API, and UI strings were renamed, and the Dio adapter was merged into this
package.
