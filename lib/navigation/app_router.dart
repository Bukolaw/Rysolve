
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:rysolve/habits/edit_habit_screen.dart';
import 'package:rysolve/habits/habits_manager.dart';
import 'package:rysolve/habits/habits_screen.dart';
import 'package:rysolve/navigation/app_state_manager.dart';
import 'package:rysolve/navigation/routes.dart';
import 'package:rysolve/onboarding/onboarding_screen.dart';
import 'package:rysolve/settings/settings_manager.dart';
import 'package:rysolve/settings/settings_screen.dart';
import 'package:rysolve/splash_screen.dart';
import 'package:rysolve/goals/goals_screen.dart';
import 'package:rysolve/statistics/statistics_screen.dart';
import 'package:rysolve/auth/guest_manager.dart';
import 'package:rysolve/auth/auth_choice_screen.dart';
import 'package:rysolve/goals/goals_manager.dart';

class AppRouter extends RouterDelegate
    with ChangeNotifier, PopNavigatorRouterDelegateMixin {
  @override
  final GlobalKey<NavigatorState> navigatorKey;

  final AppStateManager appStateManager;
  final SettingsManager settingsManager;
  final HabitsManager habitsManager;
  final GuestManager guestManager;
  final GoalsManager goalsManager;

  late final StreamSubscription<User?> _authSubscription;

  AppRouter({
    required this.appStateManager,
    required this.settingsManager,
    required this.habitsManager,
    required this.guestManager,
    required this.goalsManager,
  }) : navigatorKey = GlobalKey<NavigatorState>() {
    appStateManager.addListener(notifyListeners);
    settingsManager.addListener(notifyListeners);
    habitsManager.addListener(notifyListeners);
    guestManager.addListener(notifyListeners);

    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) async {
      if (habitsManager.isInitialized && guestManager.isInitialized) {
        final ownerId = user?.uid ?? guestManager.guestId;
        if (ownerId != null && ownerId.isNotEmpty) {
          await habitsManager.switchOwner(ownerId);
          await goalsManager.loadGoals();
        }
      }
      notifyListeners();
    });

    settingsManager.getSeenOnboarding;
  }

  @override
  void dispose() {
    appStateManager.removeListener(notifyListeners);
    settingsManager.removeListener(notifyListeners);
    habitsManager.removeListener(notifyListeners);
    guestManager.removeListener(notifyListeners);
    _authSubscription.cancel();
    super.dispose();
  }

  bool hasAccess() {
    return FirebaseAuth.instance.currentUser != null ||
        guestManager.isGuest;
  }

  @override
  Widget build(BuildContext context) {
    return Navigator(
      key: navigatorKey,
      onPopPage: _handlePopPage,
      pages: [
        if (!allInitialized() || !guestManager.isInitialized)
          SplashScreen.page(),

        if (allInitialized() &&
            guestManager.isInitialized &&
            !settingsManager.getSeenOnboarding)
          OnboardingScreen.page(),

        if (allInitialized() &&
            guestManager.isInitialized &&
            settingsManager.getSeenOnboarding &&
            !hasAccess())
          AuthChoiceScreen.page(),

        if (allInitialized() &&
            guestManager.isInitialized &&
            hasAccess())
          HabitsScreen.page(),

        if (hasAccess() && appStateManager.getGoals)
          GoalsScreen.page(),

        if (hasAccess() && appStateManager.getStatistics)
          StatisticsScreen.page(),

        if (hasAccess() && appStateManager.getSettings)
          SettingsScreen.page(),

        if (hasAccess() && appStateManager.getCreateHabit)
          EditHabitScreen.page(null),

        if (hasAccess() && appStateManager.getEditHabit != null)
          EditHabitScreen.page(appStateManager.getEditHabit!),
      ],
    );
  }

  bool allInitialized() {
    return settingsManager.isInitialized && habitsManager.isInitialized;
  }

  bool _handlePopPage(Route<dynamic> route, result) {
    if (!route.didPop(result)) {
      return false;
    }

    if (route.settings.name == Routes.statisticsPath) {
      appStateManager.goStatistics(false);
    }

    if (route.settings.name == Routes.goalsPath) {
      appStateManager.goGoals(false);
    }

    if (route.settings.name == Routes.settingsPath) {
      appStateManager.goSettings(false);
    }

    if (route.settings.name == Routes.onboardingPath) {
      appStateManager.goOnboarding(false);
    }

    if (route.settings.name == Routes.createHabitPath) {
      appStateManager.goCreateHabit(false);
    }

    if (route.settings.name == Routes.editHabitPath) {
      appStateManager.goEditHabit(null);
    }

    return false;
  }

  @override
  Future<void> setNewRoutePath(configuration) async {}
}
