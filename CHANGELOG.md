## Unreleased

- Added `NetSightVisibilityConfig` to discard request, response, and overview
  sections at capture time, before calls reach storage, exports, sharing, or
  cURL output.
- Added an inspector Settings page with runtime visibility switches; capture
  time hidden sections are locked.
- Added calls-list filtering by HTTP method, status group, and duplicates.
  Filters combine with search and sort, show an active summary with a clear
  action, and display an empty state when nothing matches.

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
