import 'package:favourites/app/app.dart';
import 'package:favourites/core/capture/attachment_picker.dart';
import 'package:favourites/core/models/item.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAttachmentPicker implements AttachmentPicker {
  @override
  Future<List<PickedAttachment>> pickFiles() async => const [
    PickedAttachment(
      fileName: 'photo.png',
      sizeBytes: 2048,
      kind: AttachmentKind.image,
    ),
  ];
}

void main() {
  Future<void> pumpApp(
    WidgetTester tester, {
    List<Object> overrides = const [],
  }) async {
    await tester.pumpWidget(
      ProviderScope(overrides: overrides.cast(), child: const FavouritesApp()),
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

  testWidgets('attaching a file saves it with the item', (tester) async {
    await pumpApp(
      tester,
      overrides: [
        attachmentPickerProvider.overrideWithValue(_FakeAttachmentPicker()),
      ],
    );
    await tester.tap(find.text('Development'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Attach file'));
    await tester.pumpAndSettle();
    expect(find.text('photo.png'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('composer-input')),
      'Screenshot of the bug',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('composer-save')));
    await tester.pumpAndSettle();

    expect(find.text('Screenshot of the bug'), findsOneWidget);
    expect(find.text('photo.png'), findsOneWidget);
  });
}
