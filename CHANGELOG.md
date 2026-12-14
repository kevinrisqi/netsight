## Unreleased

### Fixed — capture & replay
- Each request gets its own call id (stored in `RequestOptions.extra`), so
  retry interceptors and `copyWith` no longer merge calls or leave them
  stuck loading.
- Capture can never fail the host app's request: all interceptor work is
  guarded, and an adapter used before `addAdapter` is a no-op.
- Replay sends the original (pre-redaction) request, encodes Map/List
  bodies as JSON, refuses form-data and incomplete/redacted calls, closes
  its HttpClient and times out after 30 s.
- Response header values are stored as `a, b` instead of `[a, b]`; body
  sizes are real byte counts; captured Map/List bodies are snapshotted.
- In-flight calls are no longer counted as errors; error and log text is
  scrubbed by the redaction rules; storage hands out immutable lists.

### Fixed — copy, cURL & export
- Share call, Share cURL and TXT/HAR export honour the visibility toggles.
- cURL: safe shell quoting everywhere, real URL with port and encoded
  query, `-F` for multipart (with field names), urlencoded/JSON content
  types, `--compressed` for gzip/deflate/br, `-I` for HEAD.
- HAR 1.2: no null `postData`, form `params`, full status texts, base64
  binary content, correct sizes and MIME types.
- JSON pretty-printing is lossless (big integers, `1e2`, key order kept).
- Binary bodies show `<binary data, N bytes>` instead of int arrays.
- Large exports are generated off the UI thread.

### Fixed — inspector UI
- Sorting the calls list no longer crashes (response time, pending calls).
- Simple/Detail bodies are formatted once, off the UI thread, and are no
  longer re-formatted on every network event; tab state survives switching.
- Field search is fast on large bodies and readable in dark mode.
- Request Simple view shows form data and plain text correctly.
- Timeline pauses when hidden and its canvas is bounded.
- Better contrast in light/dark mode, translated strings and tooltips,
  remembered overlay bubble position, 48 dp tap targets, and fixes for
  setState-after-dispose and hero tag assertions.

### API
- `Exporter`, `HarExporter`, `TextExporter`, `ExportFormat` and
  `ExportResult` are now exported from `package:netsight/netsight.dart`.
- `NetSightFormDataFile` has an optional `fieldName`.

## 1.3.4

- Simple view now pretty-prints request/response bodies that Dio has
  already decoded into a `Map`/`List`. Previously they were shown as one
  unformatted line of Dart map syntax (`{data: [{id: ...`).
- Copied cURL commands encode `Map`/`List` request bodies as JSON instead
  of Dart map syntax, escape single quotes and backslashes in `--data`,
  and no longer emit `--data $'null'` for a null body.

## 1.3.3

- Simple view JSON bodies are now syntax-highlighted like the Racoon
  formatter: purple bold keys, green strings, blue numbers, orange bold
  booleans/null, and grey punctuation, rendered as selectable monospace
  text.

## 1.3.2

- Request and response JSON bodies are now always pretty-printed with a
  two-space indent, regardless of content-type (including `text/plain`,
  missing, already-multiline, or `+json` bodies). Display, search, copy
  payloads, console logging, and exports share one simple formatter.

## 1.3.1

- NetSight UI now follows the host app's light/dark theme mode instead of the
  OS setting; only brightness is inherited.

## 1.3.0

- Added a Simple view as the default presentation of the Request and Response
  tabs: a compact summary line above the pretty-printed, fully expanded JSON
  body with a one-tap copy button and search inside the displayed text.
  Requests without a body show their query parameters as a JSON object.
  Non-JSON bodies fall back to the existing body widgets, and hidden sections
  keep the existing `Hidden` row and disabled copy behaviour. The full
  sectioned view remains available via the `Simple | Detail` toggle; the
  choice is shared by both tabs and remembered while the inspector is open.
  Set `NetSightConfiguration.detailsView` to
  `NetSightDetailsView.detail` to open in Detail by default.

## 1.2.0

- Added `NetSightVisibilityConfig` to discard request, response, and overview
  sections at capture time, before calls reach storage, exports, sharing, or
  cURL output.
- Added an inspector Settings page with runtime visibility switches; capture
  time hidden sections are locked.
- Added calls-list filtering by HTTP method, status group, and duplicates.
  Filters combine with search and sort, show an active summary with a clear
  action, and display an empty state when nothing matches.
- Logger inserts logs in timestamp order without re-sorting, emits a new
  unmodifiable list on every change, and gained `d`/`i`/`w`/`e` helpers plus an
  optional `tag` on `NetSightLog`.
- Logger tab gained multi-select level chips, case-insensitive search with
  highlighted matches, a visible/total count, clear/copy/share/auto-scroll
  actions, tag labels and per-entry copy buttons.
- Added opt-in `NetSightConsoleLogConfig` (`consoleLogging`) that prints
  redacted completed HTTP calls to the debug console in a boxed format.
- Added per-section copy buttons and an app-bar Copy menu in call details;
  copied text omits hidden sections. Request and response tabs gained
  case-insensitive search across all visible fields with match counts and
  next/previous navigation; hidden sections are not searched.
- Query strings are now stripped from stored URLs/endpoints when query
  parameters are hidden at capture time.

## 1.1.1

- Widened `equatable` to `>=2.0.7 <4.0.0` so apps that pin generators on
  equatable 2 (for example `envied_generator`) can resolve.

## 1.1.0

- Added `NetSightOverlayButton`, a draggable floating button to place in a
  `Stack` above the app. It is visible before the first call and hides while
  the inspector is open.
- Added `NetSight.core` and `NetSightCore.inspectorOpenedListenable`.
- `NetSightOverlayBubble` gained `showWhenEmpty`.

## 1.0.0

- Initial release, derived from Alice 2.0.0 and alice_dio 1.4.0 (Apache-2.0).
- Renamed package, public API, and UI strings to NetSight.
- Bundled the Dio interceptor (`NetSightDioAdapter`) into the main package.
