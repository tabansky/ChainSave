import 'package:favourites/app/app.dart';
import 'package:favourites/core/crypto/key_manager.dart';
import 'package:favourites/core/store/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/test_database.dart';

void main() {
  Future<void> pumpApp(WidgetTester tester) async {
    final db = await createTestDatabase();
    await seedWidgetData(db);
    addTearDown(db.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWith((ref) async => db),
          keyManagerProvider.overrideWithValue(
            KeyManager(store: MemorySecretStore()),
          ),
        ],
        child: const FavouritesApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  void useWideWindow(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('sidebar lists chats with Saved first', (tester) async {
    await pumpApp(tester);

    for (final name in [
      'Saved',
      'Development',
      'Learning',
      'Ideas',
      'Shopping',
    ]) {
      expect(find.text(name), findsOneWidget);
    }
  });

  testWidgets('opening a chat shows its saved items', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    expect(
      find.text('SQLite + Drift for the local core. Encrypt with sqlite3mc.'),
      findsOneWidget,
    );
    expect(find.text('#db'), findsOneWidget);
  });

  testWidgets('composer saves a note', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('composer-input')),
      'Remember to measure before optimizing.',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('composer-save')));
    await tester.pumpAndSettle();

    expect(find.text('Remember to measure before optimizing.'), findsOneWidget);
  });

  testWidgets('composer saves a tag-only item', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Ideas'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, '#reading');
    await tester.pump();
    await tester.tap(find.byKey(const Key('composer-save')));
    await tester.pumpAndSettle();

    expect(find.text('#reading'), findsOneWidget);
  });

  testWidgets('composer disables Save when tags normalize to nothing', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Ideas'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, '##');
    await tester.pump();

    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('composer-save')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('pasted URL is saved as a link preview', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Ideas'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('composer-input')),
      'https://example.org/article',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('composer-save')));
    await tester.pumpAndSettle();

    expect(find.text('example.org'), findsOneWidget);
  });

  testWidgets('searching in a chat shows only matching items', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Search in chat'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('chat-search')), 'drift');
    await tester.pumpAndSettle();

    expect(
      find.text('SQLite + Drift for the local core. Encrypt with sqlite3mc.'),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(const Key('chat-search')), 'zzz');
    await tester.pumpAndSettle();

    expect(find.text('No matches'), findsOneWidget);
  });

  testWidgets('deleting a matched item removes it from the filtered list', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('composer-input')), 'Keep me');
    await tester.pump();
    await tester.tap(find.byKey(const Key('composer-save')));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Search in chat'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('chat-search')), 'drift');
    await tester.pumpAndSettle();

    final item = find.text(
      'SQLite + Drift for the local core. Encrypt with sqlite3mc.',
    );
    expect(item, findsOneWidget);

    await tester.tap(find.byTooltip('Delete item'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(item, findsNothing);
    expect(find.text('Keep me'), findsNothing);
  });

  testWidgets('clearing search returns the full list', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('composer-input')),
      'Second note',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('composer-save')));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Search in chat'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('chat-search')), 'drift');
    await tester.pumpAndSettle();
    expect(find.text('Second note'), findsNothing);

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();

    expect(find.text('Second note'), findsOneWidget);
    expect(
      find.text('SQLite + Drift for the local core. Encrypt with sqlite3mc.'),
      findsOneWidget,
    );
  });

  testWidgets('new chat is created and opened', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byTooltip('New chat'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Research');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(find.text('Research'), findsOneWidget);
    expect(find.text('Nothing saved yet'), findsOneWidget);
  });

  testWidgets('wide layout keeps sidebar visible next to the chat', (
    tester,
  ) async {
    useWideWindow(tester);
    await pumpApp(tester);

    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('Learning'), findsOneWidget);
    expect(find.text('Development'), findsNWidgets(2));
    expect(find.text('#db'), findsOneWidget);
  });

  testWidgets('narrow layout goes back to the chat list', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Learning'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.text('Shopping'), findsOneWidget);
  });

  testWidgets('sidebar can be resized by dragging the divider', (tester) async {
    useWideWindow(tester);
    await pumpApp(tester);

    expect(tester.getSize(find.byKey(const Key('sidebar-panel'))).width, 320);

    await tester.drag(
      find.byKey(const Key('sidebar-divider')),
      const Offset(80, 0),
    );
    await tester.pump();

    expect(tester.getSize(find.byKey(const Key('sidebar-panel'))).width, 400);
  });

  testWidgets('theme switches between light and dark', (tester) async {
    await pumpApp(tester);
    BuildContext context() => tester.element(find.text('Favourites'));

    expect(Theme.of(context()).brightness, Brightness.light);

    await tester.tap(find.byTooltip('Switch to dark theme'));
    await tester.pumpAndSettle();
    expect(Theme.of(context()).brightness, Brightness.dark);

    await tester.tap(find.byTooltip('Switch to light theme'));
    await tester.pumpAndSettle();
    expect(Theme.of(context()).brightness, Brightness.light);
  });
}
