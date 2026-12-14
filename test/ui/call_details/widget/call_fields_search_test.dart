import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netsight/src/ui/call_details/widget/call_fields_search.dart';

Widget _app(Widget child, {ThemeData? theme}) => MaterialApp(
  theme: theme,
  localizationsDelegates: const [
    DefaultMaterialLocalizations.delegate,
    DefaultWidgetsLocalizations.delegate,
  ],
  supportedLocales: const [Locale('en', 'US')],
  home: Scaffold(body: child),
);

class _Harness extends StatelessWidget {
  const _Harness({required this.fields});

  final List<CallSearchField> fields;

  @override
  Widget build(BuildContext context) {
    return CallFieldsSearch(
      fields: fields,
      searchKey: const ValueKey('search'),
      countKey: const ValueKey('count'),
      builder: (context, scope) => ListView(
        children: [
          for (final field in fields)
            scope.highlight(field.text, fieldId: field.id),
        ],
      ),
    );
  }
}

Future<void> _search(WidgetTester tester, String query) async {
  await tester.tap(find.byKey(const ValueKey('search')));
  await tester.pump();
  await tester.enterText(find.byType(TextField).first, query);
  await tester.pump();
}

String _count(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const ValueKey('count'))).data!;

Iterable<InlineSpan> _flatten(InlineSpan span) sync* {
  yield span;
  if (span is TextSpan) {
    for (final child in span.children ?? const <InlineSpan>[]) {
      yield* _flatten(child);
    }
  }
}

List<InlineSpan> _allSpans(WidgetTester tester) => [
  for (final rich in tester.widgetList<RichText>(find.byType(RichText)))
    ..._flatten(rich.text),
];

void main() {
  testWidgets('highlighted rows inherit the ambient text colour in dark mode', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const _Harness(fields: [CallSearchField('a', 'hello world world')]),
        theme: ThemeData.dark(),
      ),
    );
    await _search(tester, 'world');

    final rich = tester.widget<RichText>(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().startsWith('hello '),
      ),
    );
    // Root span carries the DefaultTextStyle (light text on a dark surface)
    // rather than falling back to RichText's black default.
    final root = rich.text as TextSpan;
    final colour = root.style?.color;
    expect(colour, isNotNull);
    expect(colour!.computeLuminance(), greaterThan(0.5));

    final matched = _allSpans(tester).whereType<TextSpan>().where(
      (s) =>
          s.text == 'world' &&
          s.style?.backgroundColor == kSearchMatchBackground,
    );
    expect(matched, hasLength(1));
    expect(matched.single.style?.backgroundColor, kSearchMatchBackground);
    expect(matched.single.style?.color, kSearchMatchForeground);
  });

  testWidgets('match count is capped and reported with a plus sign', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_Harness(fields: [CallSearchField('a', 'a' * 5000)])),
    );
    await _search(tester, 'a');

    expect(_count(tester), '1 / $kMaxSearchMatches+');
    final highlighted = _allSpans(tester).where(
      (s) =>
          (s is TextSpan &&
              s.style?.backgroundColor == kSearchMatchBackground) ||
          s is WidgetSpan,
    );
    expect(highlighted.length, kMaxSearchMatches);
  });

  testWidgets('only the current match is a widget and next moves it', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const _Harness(
          fields: [
            CallSearchField('a', 'abc abc'),
            CallSearchField('b', 'xabcx'),
          ],
        ),
      ),
    );
    await _search(tester, 'abc');
    expect(_count(tester), '1 / 3');

    int widgetSpans() => _allSpans(tester).whereType<WidgetSpan>().length;
    expect(widgetSpans(), 1);

    await tester.tap(find.byIcon(Icons.keyboard_arrow_down));
    await tester.pump();
    expect(_count(tester), '2 / 3');
    expect(widgetSpans(), 1);

    await tester.tap(find.byIcon(Icons.keyboard_arrow_down));
    await tester.pumpAndSettle();
    expect(_count(tester), '3 / 3');
    expect(widgetSpans(), 1);

    // Wraps around.
    await tester.tap(find.byIcon(Icons.keyboard_arrow_down));
    await tester.pumpAndSettle();
    expect(_count(tester), '1 / 3');
  });

  testWidgets('equal-content parent rebuilds do not recompute matches', (
    tester,
  ) async {
    Widget build() => _app(
      _Harness(
        fields: [
          CallSearchField('a', 'abc ${DateTime(2024).year} abc'),
          CallSearchField('b', 'x' * 10),
        ],
      ),
    );

    await tester.pumpWidget(build());
    await _search(tester, 'abc');
    final before = CallFieldsSearch.debugRecomputeCount;

    for (var i = 0; i < 3; i++) {
      await tester.pumpWidget(build());
    }
    expect(CallFieldsSearch.debugRecomputeCount, before);

    // Changed content does recompute.
    await tester.pumpWidget(
      _app(const _Harness(fields: [CallSearchField('a', 'abc abc abc')])),
    );
    expect(CallFieldsSearch.debugRecomputeCount, before + 1);
    expect(_count(tester), '1 / 3');
  });
}
