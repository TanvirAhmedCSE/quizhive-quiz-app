import 'package:hive/hive.dart';

part 'quiz_models.g.dart';

@HiveType(typeId: 0)
class QuizQuestion {
  @HiveField(0)
  final String id;
  @HiveField(1)
  final String question;
  @HiveField(2)
  final List<String> options;
  @HiveField(3)
  final int correctIndex;
  @HiveField(4)
  final String difficulty; // 'easy', 'medium' and 'hard'

  QuizQuestion({
    required this.id,
    required this.question,
    required this.options,
    required this.correctIndex,
    this.difficulty = 'medium',
  });
}

@HiveType(typeId: 1)
class QuizCategory {
  @HiveField(0)
  final String id;
  @HiveField(1)
  final String name;
  @HiveField(2)
  final String iconAsset;
  @HiveField(3)
  final List<QuizQuestion> questions;
  @HiveField(4)
  final int colorIndex;

  QuizCategory({
    required this.id,
    required this.name,
    required this.iconAsset,
    required this.questions,
    this.colorIndex = 0,
  });

  // Generates a short label for the icon:
  // 1 word: first letter capitalised (e.g. "S")
  // 2+ words: first letters of first two words (e.g. "PA")
  String get iconLabel {
    final words = name.trim().split(RegExp(r'\s+'));
    if (words.isEmpty) return '?';
    if (words.length == 1) return words[0][0].toUpperCase();
    return (words[0][0] + words[1][0]).toUpperCase();
  }
}

@HiveType(typeId: 2)
class QuizProgress extends HiveObject {
  @HiveField(0)
  String categoryId = '';

  @HiveField(1)
  Map<int, int> answers = {};

  @HiveField(2)
  int currentIndex = 0;

  @HiveField(3)
  bool isCompleted = false;

  @HiveField(4)
  int score = 0;

  @HiveField(5)
  List<int> revealedIndices = [];

  @HiveField(6)
  List<int> seenIndices = [];

  // Total number of questions the user chose to take (sum of slider values).
  // 0 means not set (old data: fall back to category total).
  @HiveField(7)
  int takenTotal = 0;

  // The ids of questions in the filtered/taken set, in order.
  // Empty = old data, fall back to category.questions.
  @HiveField(8)
  List<String> takenQuestionIds = [];

  QuizProgress();
}

@HiveType(typeId: 3)
class UserProfile extends HiveObject {
  @HiveField(0)
  String name = '';

  @HiveField(1)
  String userId = '';

  @HiveField(2)
  int totalScore = 0;

  // Path to the selected avatar asset.
  // Empty string = use avatar_null_profile_picture.png
  @HiveField(3)
  String avatarPath = '';

  UserProfile();

  // Returns the effective avatar asset path to use in Image.asset().
  String get effectiveAvatarPath {
    if (avatarPath.isEmpty) {
      return 'assets/images/avatar_null_profile_picture.png';
    }
    return avatarPath;
  }
}

@HiveType(typeId: 4)
class ActivityLog extends HiveObject {
  // Category id (for cross-referencing)
  @HiveField(0)
  String categoryId = '';

  // Category display name
  @HiveField(1)
  String categoryName = '';

  // Category color index (for UI coloring)
  @HiveField(2)
  int colorIndex = 0;

  // Correct answers count (= score)
  @HiveField(3)
  int score = 0;

  // Total questions taken
  @HiveField(4)
  int total = 0;

  // Timestamp (milliseconds since epoch)
  @HiveField(5)
  int timestampMs = 0;

  @HiveField(6)
  int easyCorrect = 0;

  @HiveField(7)
  int easyTotal = 0;

  @HiveField(8)
  int mediumCorrect = 0;

  @HiveField(9)
  int mediumTotal = 0;

  @HiveField(10)
  int hardCorrect = 0;

  @HiveField(11)
  int hardTotal = 0;

  ActivityLog();

  factory ActivityLog.create({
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
  }) {
    return ActivityLog()
      ..categoryId = categoryId
      ..categoryName = categoryName
      ..colorIndex = colorIndex
      ..score = score
      ..total = total
      ..timestampMs = DateTime.now().millisecondsSinceEpoch
      ..easyCorrect = easyCorrect
      ..easyTotal = easyTotal
      ..mediumCorrect = mediumCorrect
      ..mediumTotal = mediumTotal
      ..hardCorrect = hardCorrect
      ..hardTotal = hardTotal;
  }

  DateTime get dateTime => DateTime.fromMillisecondsSinceEpoch(timestampMs);

  String get dateKey {
    final d = dateTime;
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  String get timeStr {
    final d = dateTime;
    final h = d.hour.toString().padLeft(2, '0');
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  // Short 2–3 char label for chart axis
  String get shortLabel {
    final words = categoryName.trim().split(RegExp(r'\s+'));
    if (words.isEmpty) return '?';
    if (words.length == 1)
      return words[0].substring(0, words[0].length.clamp(0, 3));
    return (words[0][0] + words[1][0]).toUpperCase();
  }
}
