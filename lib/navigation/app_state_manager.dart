import 'package:flutter/material.dart';
import 'package:rysolve/model/habit_data.dart';

class AppStateManager extends ChangeNotifier {
  bool _statistics = false;
  bool _settings = false;
  bool _onboarding = false;
  bool _createHabit = false;
  bool _goals = false;
  HabitData? _editHabit;

  bool get getStatistics => _statistics;
  bool get getSettings => _settings;
  bool get getOnboarding => _onboarding;
  bool get getCreateHabit => _createHabit;
  bool get getGoals => _goals;
  HabitData? get getEditHabit => _editHabit;

  void goStatistics(bool state) {
    _statistics = state;
    notifyListeners();
  }

  void goSettings(bool state) {
    _settings = state;
    notifyListeners();
  }

  void goOnboarding(bool state) {
    _onboarding = state;
    notifyListeners();
  }

  void goCreateHabit(bool state) {
    _createHabit = state;
    notifyListeners();
  }

  void goGoals(bool state) {
    _goals = state;
    notifyListeners();
  }

  void goEditHabit(HabitData? state) {
    _editHabit = state;
    notifyListeners();
  }
}
