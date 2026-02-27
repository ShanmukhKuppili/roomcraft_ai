import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/ai_assistant/ai_assistant_screen.dart';
import '../features/ar/ar_screen.dart';
import '../features/furniture/furniture_screen.dart';
import '../features/room_analysis/room_analysis_screen.dart';
import '../features/redesign/redesign_tab.dart';
import 'widgets/home_shell.dart';

/// Centralized GoRouter configuration.
class AppRouter {
  AppRouter._();

  static final _rootNavigatorKey = GlobalKey<NavigatorState>();
  static final _shellNavigatorKey = GlobalKey<NavigatorState>();

  static final GoRouter router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/ar',
    routes: [
      // ── Bottom-nav shell ──────────────────────────────────
      ShellRoute(
        navigatorKey: _shellNavigatorKey,
        builder: (context, state, child) => HomeShell(child: child),
        routes: [
          GoRoute(
            path: '/ar',
            name: 'ar',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: ArScreen()),
          ),
          GoRoute(
            path: '/furniture',
            name: 'furniture',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: FurnitureScreen()),
          ),
          GoRoute(
            path: '/room-analysis',
            name: 'room_analysis',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: RoomAnalysisScreen()),
          ),
          GoRoute(
            path: '/redesign',
            name: 'redesign',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: RedesignTab()),
          ),
          GoRoute(
            path: '/ai-assistant',
            name: 'ai_assistant',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: AIAssistantScreen()),
          ),
        ],
      ),
    ],
  );
}
