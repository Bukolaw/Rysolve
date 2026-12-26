// ignore_for_file: camel_case_types

import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:rysolve/constants.dart';
import 'package:rysolve/habits/habit.dart';
import 'package:rysolve/helpers.dart';
import 'package:rysolve/model/habit_data.dart';
import 'package:rysolve/goals/goal_task_data.dart';
import 'package:rysolve/goals/milestone_data.dart';
import 'package:rysolve/goals/goal_data.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class rysolveModel {
  late Database db;
  String activeOwnerId = 'legacy-guest';

  void setActiveOwner(String ownerId) {
    if (ownerId.trim().isEmpty) {
      throw ArgumentError.value(ownerId, 'ownerId', 'Must not be empty');
    }
    activeOwnerId = ownerId;
  }

  Future<void> transferGuestDataToAccount({
    required String guestId,
    required String accountId,
  }) async {
    if (guestId.isEmpty || accountId.isEmpty || guestId == accountId) return;
    await db.transaction((txn) async {
      await txn.update('habits', {'ownerId': accountId}, where: 'ownerId = ?', whereArgs: [guestId]);
      await txn.update('events', {'ownerId': accountId}, where: 'ownerId = ?', whereArgs: [guestId]);
      await txn.update('goals', {'ownerId': accountId}, where: 'ownerId = ?', whereArgs: [guestId]);
      await txn.update('milestones', {'ownerId': accountId}, where: 'ownerId = ?', whereArgs: [guestId]);
      await txn.update('goal_tasks', {'ownerId': accountId}, where: 'ownerId = ?', whereArgs: [guestId]);
    });
  }

  /// Deletes only rows owned by [ownerId], preserving guest and other accounts.
  Future<void> deleteAllDataForOwner(String ownerId) async {
    if (ownerId.trim().isEmpty) throw ArgumentError('ownerId must not be empty');
    await db.transaction((txn) async {
      await txn.delete('goal_tasks', where: 'ownerId = ?', whereArgs: [ownerId]);
      await txn.delete('milestones', where: 'ownerId = ?', whereArgs: [ownerId]);
      await txn.delete('goals', where: 'ownerId = ?', whereArgs: [ownerId]);
      await txn.delete('events', where: 'ownerId = ?', whereArgs: [ownerId]);
      await txn.delete('habits', where: 'ownerId = ?', whereArgs: [ownerId]);
    });
  }

  Future<void> deleteEvent(int id, DateTime dateTime) async {
    try {
      await db.delete("events",
          where: "id = ? AND dateTime = ? AND ownerId = ?",
          whereArgs: [id, dateTime.toString(), activeOwnerId]);
    } catch (_) {
      if (kDebugMode) {
        print(_);
      }
    }
  }

  Future<void> deleteHabit(int id) async {
    try {
      await db.delete("habits", where: "id = ? AND ownerId = ?", whereArgs: [id, activeOwnerId]);
      await db.delete("events", where: "id = ? AND ownerId = ?", whereArgs: [id, activeOwnerId]);
    } catch (_) {
      if (kDebugMode) {
        print(_);
      }
    }
  }

  Future<void> emptyTables() async {
    try {
      await db.delete("habits", where: "ownerId = ?", whereArgs: [activeOwnerId]);
      await db.delete("events", where: "ownerId = ?", whereArgs: [activeOwnerId]);
    } catch (_) {
      if (kDebugMode) {
        print(_);
      }
    }
  }

  Future<void> useBackup(List<Habit> habits) async {
    final restoredIds = <int>[];
    await db.transaction((txn) async {
      await txn.delete('habits', where: 'ownerId = ?', whereArgs: [activeOwnerId]);
      await txn.delete('events', where: 'ownerId = ?', whereArgs: [activeOwnerId]);
      for (final element in habits) {
        final values = Map<String, dynamic>.from(element.toMap())
          ..remove('id')
          ..['ownerId'] = activeOwnerId;
        final newId = await txn.insert('habits', values);
        restoredIds.add(newId);
        for (final entry in element.habitData.events.entries) {
          await txn.insert('events', {
            'id': newId,
            'dateTime': entry.key.toString(),
            'dayType': entry.value[0].index,
            'comment': entry.value[1],
            'ownerId': activeOwnerId,
          });
        }
      }
    });
    for (var index = 0; index < habits.length; index++) {
      habits[index].setId = restoredIds[index];
    }
  }

  Future<void> editHabit(Habit habit) async {
    try {
      await db.update(
        "habits",
        {...habit.toMap(), "ownerId": activeOwnerId},
        where: "id = ? AND ownerId = ?",
        whereArgs: [habit.habitData.id, activeOwnerId],
      );
    } catch (_) {
      if (kDebugMode) {
        print(_);
      }
    }
  }

  Future<List<Habit>> getAllHabits() async {
    final List<Map<String, dynamic>> habits =
        await db.query("habits", where: "ownerId = ?", whereArgs: [activeOwnerId], orderBy: "position");
    List<Habit> result = [];

    await Future.forEach(
      habits,
      (hab) async {
        int id = hab["id"];
        SplayTreeMap<DateTime, List> eventsMap = SplayTreeMap<DateTime, List>();
        await db.query("events", where: "id = ? AND ownerId = ?", whereArgs: [id, activeOwnerId]).then(
          (events) {
            for (var event in events) {
              eventsMap[DateTime.parse(event["dateTime"] as String)] = [
                DayType.values[event["dayType"] as int],
                event["comment"]
              ];
            }
            result.add(
              Habit(
                habitData: HabitData(
                  id: id,
                  position: hab["position"],
                  title: hab["title"],
                  twoDayRule: hab["twoDayRule"] == 0 ? false : true,
                  cue: hab["cue"] ?? "",
                  routine: hab["routine"] ?? "",
                  reward: hab["reward"] ?? "",
                  showReward: hab["showReward"] == 0 ? false : true,
                  advanced: hab["advanced"] == 0 ? false : true,
                  notification: hab["notification"] == 0 ? false : true,
                  notTime: parseTimeOfDay(hab["notTime"]),
                  events: eventsMap,
                  sanction: hab["sanction"] ?? "",
                  showSanction: (hab["showSanction"] ?? 0) == 0 ? false : true,
                  accountant: hab["accountant"] ?? "",
                ),
              ),
            );
          },
        );
      },
    );
    return result;
  }

  void _updateTableEventsV1toV2(Batch batch) {
    batch.execute('ALTER TABLE Events ADD comment TEXT DEFAULT ""');
  }

  void _updateTableHabitsV2toV3(Batch batch) {
    batch.execute('ALTER TABLE habits ADD sanction TEXT DEFAULT "" NOT NULL');
    batch.execute(
        'ALTER TABLE habits ADD showSanction INTEGER DEFAULT 0 NOT NULL');
    batch.execute('ALTER TABLE habits ADD accountant TEXT DEFAULT "" NOT NULL');
  }

  void _createTableEventsV3(Batch batch) {
    batch.execute('DROP TABLE IF EXISTS events');
    batch.execute('''CREATE TABLE events (
    id INTEGER,
    dateTime TEXT,
    dayType INTEGER,
    comment TEXT,
    ownerId TEXT NOT NULL DEFAULT 'legacy-guest',
    PRIMARY KEY(id, dateTime),
    FOREIGN KEY (id) REFERENCES habits(id) ON DELETE CASCADE
    )''');
  }

  void _createTableHabitsV3(Batch batch) {
    batch.execute('DROP TABLE IF EXISTS habits');
    batch.execute('''CREATE TABLE habits (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    position INTEGER,
    title TEXT,
    twoDayRule INTEGER,
    cue TEXT,
    routine TEXT,
    reward TEXT,
    showReward INTEGER,
    advanced INTEGER,
    notification INTEGER,
    notTime TEXT,
    sanction TEXT,
    showSanction INTEGER,
    accountant TEXT,
    ownerId TEXT NOT NULL DEFAULT 'legacy-guest'
    )''');
  }

  void _createGoalTables(Batch batch) {
    batch.execute('''
      CREATE TABLE IF NOT EXISTS goals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        description TEXT DEFAULT '',
        createdAt TEXT NOT NULL,
        targetDate TEXT NOT NULL,
        status TEXT DEFAULT 'active',
        progress REAL DEFAULT 0,
        ownerId TEXT NOT NULL DEFAULT 'legacy-guest'
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS milestones (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        goalId INTEGER NOT NULL,
        title TEXT NOT NULL,
        description TEXT DEFAULT '',
        position INTEGER NOT NULL,
        targetDate TEXT NOT NULL,
        status TEXT DEFAULT 'pending',
        ownerId TEXT NOT NULL DEFAULT 'legacy-guest',
        FOREIGN KEY (goalId) REFERENCES goals(id) ON DELETE CASCADE
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS goal_tasks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        goalId INTEGER NOT NULL,
        milestoneId INTEGER NOT NULL,
        title TEXT NOT NULL,
        description TEXT DEFAULT '',
        dueDate TEXT NOT NULL,
        priority TEXT DEFAULT 'medium',
        isCompleted INTEGER DEFAULT 0,
        ownerId TEXT NOT NULL DEFAULT 'legacy-guest',
        FOREIGN KEY (goalId) REFERENCES goals(id) ON DELETE CASCADE,
        FOREIGN KEY (milestoneId) REFERENCES milestones(id) ON DELETE CASCADE
      )
    ''');
  }

  Future onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> initDatabase({required String legacyOwnerId, required String initialOwnerId}) async {
    activeOwnerId = initialOwnerId;
    final path = join(await getDatabasesPath(), 'rysolve_db0.db');
    db = await openDatabase(
      path,
      version: 5,
      onConfigure: onConfigure,
      onCreate: (database, version) async {
        final batch = database.batch();
        _createTableHabitsV3(batch);
        _createTableEventsV3(batch);
        _createGoalTables(batch);
        await batch.commit(noResult: true);
      },
      onUpgrade: (database, oldVersion, newVersion) async {
        if (oldVersion == 1) {
          await database.execute('ALTER TABLE events ADD comment TEXT DEFAULT ""');
          await database.execute('ALTER TABLE habits ADD sanction TEXT DEFAULT "" NOT NULL');
          await database.execute('ALTER TABLE habits ADD showSanction INTEGER DEFAULT 0 NOT NULL');
          await database.execute('ALTER TABLE habits ADD accountant TEXT DEFAULT "" NOT NULL');
        } else if (oldVersion == 2) {
          await database.execute('ALTER TABLE habits ADD sanction TEXT DEFAULT "" NOT NULL');
          await database.execute('ALTER TABLE habits ADD showSanction INTEGER DEFAULT 0 NOT NULL');
          await database.execute('ALTER TABLE habits ADD accountant TEXT DEFAULT "" NOT NULL');
        }
        if (oldVersion < 4) {
          final batch = database.batch();
          _createGoalTables(batch);
          await batch.commit(noResult: true);
        }
        if (oldVersion < 5) {
          await database.execute("ALTER TABLE habits ADD COLUMN ownerId TEXT NOT NULL DEFAULT '${legacyOwnerId.replaceAll("'", "''")}'");
          await database.execute("ALTER TABLE events ADD COLUMN ownerId TEXT NOT NULL DEFAULT '${legacyOwnerId.replaceAll("'", "''")}'");
          await database.execute("ALTER TABLE goals ADD COLUMN ownerId TEXT NOT NULL DEFAULT '${legacyOwnerId.replaceAll("'", "''")}'");
          await database.execute("ALTER TABLE milestones ADD COLUMN ownerId TEXT NOT NULL DEFAULT '${legacyOwnerId.replaceAll("'", "''")}'");
          await database.execute("ALTER TABLE goal_tasks ADD COLUMN ownerId TEXT NOT NULL DEFAULT '${legacyOwnerId.replaceAll("'", "''")}'");
        }
      },
    );
  }

  Future<void> insertEvent(int id, DateTime date, List event) async {
    try {
      await db.insert(
          "events",
          {
            "id": id,
            "dateTime": date.toString(),
            "dayType": event[0].index,
            "comment": event[1],
            "ownerId": activeOwnerId,
          },
          conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (_) {
      if (kDebugMode) {
        print(_);
      }
    }
  }

  Future<int> insertHabit(Habit habit) async {
    try {
      var id = await db.insert("habits", {...habit.toMap(), "ownerId": activeOwnerId},
          conflictAlgorithm: ConflictAlgorithm.replace);
      return id;
    } catch (_) {
      if (kDebugMode) {
        print(_);
      }
    }
    return 0;
  }

  Future<void> updateOrder(List<Habit> habits) async {
    try {
      for (var habit in habits) {
        await db.update(
          "habits",
          {...habit.toMap(), "ownerId": activeOwnerId},
          where: "id = ? AND ownerId = ?",
          whereArgs: [habit.habitData.id, activeOwnerId],
        );
      }
    } catch (_) {
      if (kDebugMode) {
        print(_);
      }
    }
  }

  // GOAL OPERATIONS

  Future<int> insertGoal(GoalData goal) async {
    return await db.insert(
      "goals",
      {...goal.toMap(), 'ownerId': activeOwnerId},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<GoalData>> getGoals() async {
    final results = await db.query("goals", where: "ownerId = ?", whereArgs: [activeOwnerId], orderBy: "createdAt DESC");
    return results.map((row) => GoalData.fromMap(row)).toList();
  }

  Future<int> updateGoal(GoalData goal) async {
    return await db.update(
      "goals",
      {...goal.toMap(), 'ownerId': activeOwnerId},
      where: "id = ? AND ownerId = ?",
      whereArgs: [goal.id, activeOwnerId],
    );
  }

  Future<int> deleteGoal(int id) async {
    return await db.delete("goals", where: "id = ? AND ownerId = ?", whereArgs: [id, activeOwnerId]);
  }

  // MILESTONE OPERATIONS

  Future<int> insertMilestone(MilestoneData milestone) async {
    return await db.insert(
      "milestones",
      {...milestone.toMap(), 'ownerId': activeOwnerId},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<MilestoneData>> getMilestones(int goalId) async {
    final results = await db.query(
      "milestones",
      where: "goalId = ? AND ownerId = ?",
      whereArgs: [goalId, activeOwnerId],
      orderBy: "position ASC",
    );
    return results.map((row) => MilestoneData.fromMap(row)).toList();
  }

  Future<int> updateMilestone(MilestoneData milestone) async {
    return await db.update(
      "milestones",
      {...milestone.toMap(), 'ownerId': activeOwnerId},
      where: "id = ? AND ownerId = ?",
      whereArgs: [milestone.id, activeOwnerId],
    );
  }

  // GOAL TASK OPERATIONS

  Future<int> insertGoalTask(GoalTaskData task) async {
    return await db.insert(
      "goal_tasks",
      {...task.toMap(), 'ownerId': activeOwnerId},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<GoalTaskData>> getGoalTasks(int milestoneId) async {
    final results = await db.query(
      "goal_tasks",
      where: "milestoneId = ? AND ownerId = ?",
      whereArgs: [milestoneId, activeOwnerId],
      orderBy: "dueDate ASC",
    );
    return results.map((row) => GoalTaskData.fromMap(row)).toList();
  }

  Future<int> updateGoalTask(GoalTaskData task) async {
    return await db.update(
      "goal_tasks",
      {...task.toMap(), 'ownerId': activeOwnerId},
      where: "id = ? AND ownerId = ?",
      whereArgs: [task.id, activeOwnerId],
    );
  }

  Future<int> deleteGoalTask(int id) async {
    return await db.delete(
      "goal_tasks",
      where: "id = ? AND ownerId = ?",
      whereArgs: [id, activeOwnerId],
    );
  }
}
