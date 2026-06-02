import 'package:hive_flutter/hive_flutter.dart';
import '../models/quiz_models.dart';
import 'firebase_service.dart';

class HiveService {
  static const String _progressBox = 'quiz_progress';

  // Tracks cloud restored categories in memory and persistent storage, hiding My Answer Records until user completes quiz again locally
  static final Set<String> _cloudRestoredCategoryIds = {};
  static const String _cloudRestoredBox = 'cloud_restored';

  // Returns true if this category progress was restored from Firebase
  // Checks both in memory and Hive across app restarts
  static bool isCloudRestored(String categoryId) {
    if (_cloudRestoredCategoryIds.contains(categoryId)) return true;
    final box = Hive.box(_cloudRestoredBox);
    return box.get(categoryId) == true;
  }

  // Marks category as locally completed and clears cloud restore flags from memory and Hive to re-enable See My Answer Records visibility
  static void markLocallyCompleted(String categoryId) {
    _cloudRestoredCategoryIds.remove(categoryId);
    Hive.box(_cloudRestoredBox).delete(categoryId);
  }

  static const String _userBox = 'user_profile';
  static const String _recentBox = 'recent_order';
  static const String _categoryBox = 'category_cache';
  static const String _activityBox = 'activity_log';

  // Save and Get Progress

  static Future<void> saveProgress(QuizProgress progress) async {
    final box = Hive.box<QuizProgress>(_progressBox);
    await box.put(progress.categoryId, progress);
  }

  static QuizProgress? getProgress(String categoryId) {
    final box = Hive.box<QuizProgress>(_progressBox);
    return box.get(categoryId);
  }

  static Future<void> deleteProgress(String categoryId) async {
    final box = Hive.box<QuizProgress>(_progressBox);
    await box.delete(categoryId);
  }

  // User Profile

  static UserProfile getUser() {
    final box = Hive.box<UserProfile>(_userBox);
    if (box.isEmpty) {
      final user = UserProfile();
      box.put('user', user);
      return user;
    }
    return box.get('user')!;
  }

  // Returns true if user completed setup name and user id are not empty
  static bool isProfileSetup() {
    final box = Hive.box<UserProfile>(_userBox);
    if (box.isEmpty) return false;
    final user = box.get('user');
    if (user == null) return false;
    return user.name.trim().isNotEmpty && user.userId.trim().isNotEmpty;
  }

  static Future<void> addToTotalScore(int score) async {
    final box = Hive.box<UserProfile>(_userBox);
    final user = getUser();
    user.totalScore += score;
    await user.save();
  }

  static Future<void> subtractFromTotalScore(int score) async {
    final user = getUser();
    user.totalScore -= score;
    if (user.totalScore < 0) user.totalScore = 0;
    await user.save();
  }

  static Future<void> saveUser(UserProfile user) async {
    await user.save();
  }

  // Recent Order

  static Future<void> saveRecentOrder(List<String> order) async {
    final box = Hive.box(_recentBox);
    await box.put('order', order);
  }

  static List<String> getRecentOrder() {
    final box = Hive.box(_recentBox);
    final data = box.get('order');
    if (data == null) return [];
    return List<String>.from(data);
  }

  // Category Cache

  static Future<void> saveCategories(List<QuizCategory> categories) async {
    final box = Hive.box<QuizCategory>(_categoryBox);
    await box.clear();
    final Map<String, QuizCategory> entries = {
      for (final cat in categories) cat.id: cat,
    };
    await box.putAll(entries);
  }

  static List<QuizCategory> getCachedCategories() {
    final box = Hive.box<QuizCategory>(_categoryBox);
    if (box.isEmpty) return [];
    final list = box.values.toList();
    list.sort((a, b) => a.name.compareTo(b.name));
    return list;
  }

  static bool hasCachedCategories() {
    final box = Hive.box<QuizCategory>(_categoryBox);
    return box.isNotEmpty;
  }

  static Future<void> clearCategoryCache() async {
    final box = Hive.box<QuizCategory>(_categoryBox);
    await box.clear();
  }

  // Activity Log

  // Saves a completed quiz as activity entry with full difficulty breakdown
  // Call this when quiz is marked completed
  static Future<void> saveActivity({
    required String categoryId,
    required String categoryName,
    required int colorIndex,
    required int score,
    required int total,
    int easyCorrect = 0,
    int easyTotal = 0,
    int mediumCorrect = 0,
    int mediumTotal = 0,
    int hardCorrect = 0,
    int hardTotal = 0,
  }) async {
    final box = Hive.box<ActivityLog>(_activityBox);
    final entry = ActivityLog.create(
      categoryId: categoryId,
      categoryName: categoryName,
      colorIndex: colorIndex,
      score: score,
      total: total,
      easyCorrect: easyCorrect,
      easyTotal: easyTotal,
      mediumCorrect: mediumCorrect,
      mediumTotal: mediumTotal,
      hardCorrect: hardCorrect,
      hardTotal: hardTotal,
    );

    // Use timestamp as key so entries are ordered
    await box.put('${entry.timestampMs}', entry);
  }

  // Returns all activity log entries sorted oldest to newest
  static List<ActivityLog> getActivityLog() {
    final box = Hive.box<ActivityLog>(_activityBox);
    if (box.isEmpty) return [];
    final list = box.values.toList();
    list.sort((a, b) => a.timestampMs.compareTo(b.timestampMs));
    return list;
  }

  // Deletes all activity entries for a specific category
  // Call this when user retakes quiz
  static Future<void> deleteActivityForCategory(String categoryId) async {
    final box = Hive.box<ActivityLog>(_activityBox);
    final keysToDelete =
        box.keys.where((k) => box.get(k)?.categoryId == categoryId).toList();
    for (final key in keysToDelete) {
      await box.delete(key);
    }
  }

  // Open all boxes

  static Future<void> openBoxes() async {
    await Hive.openBox<QuizProgress>(_progressBox);
    await Hive.openBox<UserProfile>(_userBox);
    await Hive.openBox(_recentBox);
    await Hive.openBox(_cloudRestoredBox);
    await Hive.openBox<QuizCategory>(_categoryBox);
    await Hive.openBox<ActivityLog>(_activityBox);
  }

  // Firebase restore reinstall recovery

  // Restores all user data from Firebase into Hive after reinstall, returns true if data is restored otherwise false
  static Future<bool> restoreFromFirebase(String uid) async {
    final data = await FirebaseService.fetchRestoreData(uid);
    if (data == null || !data.hasAnyData) return false;

    // Restore user profile
    if (data.name.isNotEmpty || data.username.isNotEmpty) {
      final box = Hive.box<UserProfile>(_userBox);
      final user = UserProfile()
        ..name = data.name
        ..userId = data.username
        ..avatarPath = data.avatarPath
        ..totalScore = data.totalScore;
      await box.put('user', user);
    }

    // Restore completed quiz progress records
    final progressBox = Hive.box<QuizProgress>(_progressBox);
    final cloudRestoredBox = Hive.box(_cloudRestoredBox);

    if (data.completedProgress.isNotEmpty) {
      for (final map in data.completedProgress) {
        final categoryId = (map['categoryId'] as String?) ?? '';
        if (categoryId.isEmpty) continue;

        final rawAnswers = map['answers'] as Map<dynamic, dynamic>? ?? {};
        final answers = <int, int>{};
        rawAnswers.forEach((k, v) {
          final ki = int.tryParse(k.toString());
          final vi = v as int?;
          if (ki != null && vi != null) answers[ki] = vi;
        });

        final progress = QuizProgress()
          ..categoryId = categoryId
          ..answers = answers
          ..currentIndex = (map['currentIndex'] as int?) ?? 0
          ..isCompleted = true
          ..score = (map['score'] as int?) ?? 0
          ..revealedIndices =
              List<int>.from((map['revealedIndices'] as List?) ?? [])
          ..seenIndices = List<int>.from((map['seenIndices'] as List?) ?? [])
          ..takenTotal = (map['takenTotal'] as int?) ?? 0
          ..takenQuestionIds =
              List<String>.from((map['takenQuestionIds'] as List?) ?? []);

        await progressBox.put(categoryId, progress);
        _cloudRestoredCategoryIds.add(categoryId);
        await cloudRestoredBox.put(categoryId, true);
      }
    } else if (data.activities.isNotEmpty) {
      // Fallback rebuild from activities older data
      final latestByCategory = <String, Map<String, dynamic>>{};
      for (final act in data.activities) {
        final catId = (act['categoryId'] as String?) ?? '';
        if (catId.isEmpty) continue;
        final existing = latestByCategory[catId];
        final ts = (act['timestampMs'] as int?) ?? 0;
        final existingTs =
            existing != null ? (existing['timestampMs'] as int?) ?? 0 : -1;
        if (ts > existingTs) latestByCategory[catId] = act;
      }

      final categoryStats = <String, Map<String, dynamic>>{};
      final analyticsDoc = data.analyticsDoc;
      if (analyticsDoc != null) {
        final rawStats = analyticsDoc['categoryStats'];
        if (rawStats is Map) {
          rawStats.forEach((k, v) {
            if (v is Map) {
              categoryStats[k.toString()] = Map<String, dynamic>.from(v);
            }
          });
        }
      }

      for (final entry in latestByCategory.entries) {
        final categoryId = entry.key;
        final act = entry.value;
        final score = (act['score'] as int?) ?? 0;
        final total = (act['total'] as int?) ?? 0;

        final catStat = categoryStats[categoryId];
        final correct =
            catStat != null ? (catStat['correct'] as int?) ?? score : score;
        final answered =
            catStat != null ? (catStat['answered'] as int?) ?? score : score;
        final skipped = catStat != null ? (catStat['skipped'] as int?) ?? 0 : 0;
        final easyTotal =
            catStat != null ? (catStat['easyTotal'] as int?) ?? 0 : 0;
        final mediumTotal =
            catStat != null ? (catStat['mediumTotal'] as int?) ?? 0 : 0;
        final hardTotal =
            catStat != null ? (catStat['hardTotal'] as int?) ?? 0 : 0;

        final answers = <int, int>{};
        for (int i = 0; i < correct; i++) {
          answers[i] = -2;
        }
        for (int i = correct; i < answered - skipped; i++) {
          answers[i] = -3;
        }

        final totalTaken = easyTotal + mediumTotal + hardTotal > 0
            ? easyTotal + mediumTotal + hardTotal
            : total;

        final progress = QuizProgress()
          ..categoryId = categoryId
          ..answers = answers
          ..currentIndex = 0
          ..isCompleted = true
          ..score = score
          ..revealedIndices = []
          ..seenIndices = []
          ..takenTotal = totalTaken > 0 ? totalTaken : total
          ..takenQuestionIds = [];

        await progressBox.put(categoryId, progress);
        _cloudRestoredCategoryIds.add(categoryId);
        await cloudRestoredBox.put(categoryId, true);
      }
    }

    // Restore activity log difficulty breakdown
    if (data.activities.isNotEmpty) {
      final box = Hive.box<ActivityLog>(_activityBox);
      for (final map in data.activities) {
        final tsMs = (map['timestampMs'] as int?) ?? 0;
        if (tsMs == 0) continue;
        final entry = ActivityLog()
          ..categoryId = (map['categoryId'] as String?) ?? ''
          ..categoryName = (map['categoryName'] as String?) ?? ''
          ..colorIndex = (map['colorIndex'] as int?) ?? 0
          ..score = (map['score'] as int?) ?? 0
          ..total = (map['total'] as int?) ?? 0
          ..timestampMs = tsMs
          ..easyCorrect = (map['easyCorrect'] as int?) ?? 0
          ..easyTotal = (map['easyTotal'] as int?) ?? 0
          ..mediumCorrect = (map['mediumCorrect'] as int?) ?? 0
          ..mediumTotal = (map['mediumTotal'] as int?) ?? 0
          ..hardCorrect = (map['hardCorrect'] as int?) ?? 0
          ..hardTotal = (map['hardTotal'] as int?) ?? 0;
        await box.put('$tsMs', entry);
      }
    }

    // Restore recent order
    final recentBox = Hive.box(_recentBox);
    if (data.recentOrder.isNotEmpty) {
      await recentBox.put('order', data.recentOrder);
    } else if (data.activities.isNotEmpty) {
      final latestTs = <String, int>{};
      for (final act in data.activities) {
        final catId = (act['categoryId'] as String?) ?? '';
        if (catId.isEmpty) continue;
        final ts = (act['timestampMs'] as int?) ?? 0;
        if (ts > (latestTs[catId] ?? 0)) latestTs[catId] = ts;
      }
      final sorted = latestTs.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final order = sorted.map((e) => e.key).toList();
      if (order.isNotEmpty) await recentBox.put('order', order);
    }

    return true;
  }

  // Helpers

  // Returns true if Hive has no user data indicating fresh install or reinstall
  static bool isHiveEmpty() {
    final progressBox = Hive.box<QuizProgress>(_progressBox);
    final userBox = Hive.box<UserProfile>(_userBox);
    final activityBox = Hive.box<ActivityLog>(_activityBox);
    return progressBox.isEmpty && userBox.isEmpty && activityBox.isEmpty;
  }
}
