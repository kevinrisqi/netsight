## Unreleased

- Added `NetSightVisibilityConfig` to discard request, response, and overview
  sections at capture time, before calls reach storage, exports, sharing, or
  cURL output.
- Added an inspector Settings page with runtime visibility switches; capture
  time hidden sections are locked.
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
