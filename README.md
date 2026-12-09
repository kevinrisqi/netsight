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

## License

Apache License 2.0 — see [LICENSE](LICENSE).

Derived from [Alice](https://github.com/jhomlala/alice) and alice_dio by
Jakub Homlala (Apache-2.0). All files have been modified: the package, public
API, and UI strings were renamed, and the Dio adapter was merged into this
package.
