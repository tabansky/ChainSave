import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/chats/chats_screen.dart';

GoRouter createRouter() => GoRouter(
  routes: [
    GoRoute(path: '/', builder: (context, state) => const ChatsScreen()),
    GoRoute(
      path: '/chats/:chatId',
      builder: (context, state) =>
          ChatsScreen(chatId: state.pathParameters['chatId']),
    ),
  ],
);

final routerProvider = Provider<GoRouter>((ref) {
  final router = createRouter();
  ref.onDispose(router.dispose);
  return router;
});
