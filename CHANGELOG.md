## Unreleased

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
