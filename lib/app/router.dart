import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/chats/chats_screen.dart';
import '../features/pairing/add_device_page.dart';
import '../features/pairing/join_space_page.dart';
import '../features/settings/settings_screen.dart';

GoRouter createRouter() => GoRouter(
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) =>
          ChatsScreen(chatId: state.uri.queryParameters['chat']),
    ),
    GoRoute(
      path: '/settings',
      builder: (context, state) => const SettingsScreen(),
    ),
    GoRoute(
      path: '/settings/pairing/add',
      builder: (context, state) => const AddDevicePage(),
    ),
    GoRoute(
      path: '/settings/pairing/join',
      builder: (context, state) => const JoinSpacePage(),
    ),
  ],
);

final routerProvider = Provider<GoRouter>((ref) {
  final router = createRouter();
  ref.onDispose(router.dispose);
  return router;
});
