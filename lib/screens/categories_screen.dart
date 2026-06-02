import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_sliders/sliders.dart';
import '../data/hive_service.dart';
import '../data/firebase_service.dart';
import '../models/quiz_models.dart';
import '../widgets/category_icon_painter.dart';
import 'quiz_screen.dart';
import 'analytics_screen.dart';
import 'rankings_screen.dart';
import 'home_screen.dart';

class CategoriesScreen extends StatefulWidget {
  final List<QuizCategory> categories;

  // Whether the HomeScreen is still fetching more categories.
  final bool isLoadingMore;

  // Total number of categories expected (for placeholder count).
  final int totalExpected;

  const CategoriesScreen({
    super.key,
    required this.categories,
    this.isLoadingMore = false,
    this.totalExpected = 24,
  });

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  static const Color _primaryBlue = Color(0xFF1A3A6B);
  static const Color _accentBlue = Color(0xFF2D5BE3);
  static const Color _bgColor = Color(0xFFE8EDF5);

  late List<QuizCategory> _categories;
  late bool _isLoadingMore;

  @override
  void initState() {
    super.initState();
    _categories = List<QuizCategory>.from(widget.categories);
    _isLoadingMore = widget.isLoadingMore;
  }

  //  Navigation helpers

  void _bumpToTop(String categoryId) {
    final order = HiveService.getRecentOrder();
    order.remove(categoryId);
    order.insert(0, categoryId);
    HiveService.saveRecentOrder(order);
  }

  void _bumpToTopIfHasProgress(String categoryId) {
    final progress = HiveService.getProgress(categoryId);
    if (progress != null) _bumpToTop(categoryId);
  }

  Future<void> _navigateToQuiz(QuizCategory category) async {
    final progress = HiveService.getProgress(category.id);

    if (progress != null && progress.isCompleted) {
      await _showCompletedDialog(category, progress);
      return;
    }

    if (progress != null && !progress.isCompleted) {
      final action = await _showResumeDialog(category);
      if (action == null) return;

      _bumpToTop(category.id);

      if (action == 'fresh') {
        await HiveService.deleteProgress(category.id);
        final selectedQuestions = await _showDifficultyDialog(category);
        if (selectedQuestions == null) return;
        await _goToQuiz(category, null, filteredQuestions: selectedQuestions);
      } else if (action == 'resume') {
        final List<QuizQuestion> resumeQuestions;
        if (progress.takenQuestionIds.isNotEmpty) {
          final idMap = {for (final q in category.questions) q.id: q};
          resumeQuestions = progress.takenQuestionIds
              .map((id) => idMap[id])
              .whereType<QuizQuestion>()
              .toList();
        } else {
          final taken = progress.takenTotal > 0
              ? progress.takenTotal
              : category.questions.length;
          resumeQuestions = category.questions.length > taken
              ? category.questions.sublist(0, taken)
              : List<QuizQuestion>.from(category.questions);
        }
        await _goToQuiz(category, progress, filteredQuestions: resumeQuestions);
      } else if (action == 'done') {
        progress.isCompleted = true;
        await HiveService.saveProgress(progress);
        await HiveService.addToTotalScore(progress.score);
        if (!mounted) return;
        setState(() {});
        _showScoreScreen(category, progress.score, category.questions.length);
      }
      return;
    }

    final selectedQuestions = await _showDifficultyDialog(category);
    if (selectedQuestions == null) return;
    await _goToQuiz(category, null, filteredQuestions: selectedQuestions);
  }

  Future<List<QuizQuestion>?> _showDifficultyDialog(
      QuizCategory category) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await Future.delayed(const Duration(milliseconds: 150));

    return showDialog<List<QuizQuestion>>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _DifficultyDialog(
        category: category,
        accentBlue: _accentBlue,
        primaryBlue: _primaryBlue,
      ),
    );
  }

  Future<void> _goToQuiz(
    QuizCategory category,
    QuizProgress? resumeProgress, {
    List<QuizQuestion>? filteredQuestions,
  }) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => QuizScreen(
          category: category,
          resumeProgress: resumeProgress,
          filteredQuestions: filteredQuestions,
          takenTotal: filteredQuestions?.length ??
              (resumeProgress?.takenTotal ?? category.questions.length),
        ),
      ),
    );
    if (mounted) {
      final progress = HiveService.getProgress(category.id);
      if (progress != null) {
        final order = HiveService.getRecentOrder();
        order.remove(category.id);
        order.insert(0, category.id);
        await HiveService.saveRecentOrder(order);
      }
      setState(() {});
    }
  }

  void _showScoreScreen(QuizCategory category, int score, int total) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ScoreScreen(
          category: category,
          score: score,
          total: total,
          userName: HiveService.getUser().name,
        ),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  //  Dialogs

  Future<String?> _showResumeDialog(QuizCategory category) async {
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'What do you want?',
          style: TextStyle(
              color: _primaryBlue, fontWeight: FontWeight.bold, fontSize: 18),
          textAlign: TextAlign.center,
        ),
        content: Text(
          'You have an unfinished quiz for ${category.name}.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.grey),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          Column(
            children: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accentBlue,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => Navigator.pop(ctx, 'resume'),
                  child: const Text('Resume Quiz',
                      style: TextStyle(color: Colors.white)),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => Navigator.pop(ctx, 'fresh'),
                  child: const Text('Fresh Start',
                      style: TextStyle(color: Colors.white)),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => Navigator.pop(ctx, 'done'),
                  child: const Text('Done Quiz!',
                      style: TextStyle(color: Colors.white)),
                ),
              ),
              const SizedBox(height: 4),
            ],
          ),
        ],
      ),
    );
  }

  //  Difficulty stats
  Map<String, List<int>> _getDifficultyStats(
      QuizCategory category, QuizProgress progress) {
    final activityLogs = HiveService.getActivityLog();
    ActivityLog? latestActivity;
    for (final log in activityLogs.reversed) {
      if (log.categoryId == category.id) {
        latestActivity = log;
        break;
      }
    }

    if (latestActivity != null &&
        (latestActivity.easyTotal > 0 ||
            latestActivity.mediumTotal > 0 ||
            latestActivity.hardTotal > 0)) {
      return {
        'easy': [latestActivity.easyCorrect, latestActivity.easyTotal],
        'medium': [latestActivity.mediumCorrect, latestActivity.mediumTotal],
        'hard': [latestActivity.hardCorrect, latestActivity.hardTotal],
      };
    }

    // Fallback: compute from progress.answers
    final List<QuizQuestion> qList;
    if (progress.takenQuestionIds.isNotEmpty) {
      final idMap = {for (final q in category.questions) q.id: q};
      qList = progress.takenQuestionIds
          .map((id) => idMap[id])
          .whereType<QuizQuestion>()
          .toList();
    } else {
      final taken = progress.takenTotal > 0
          ? progress.takenTotal
          : category.questions.length;
      qList = category.questions.length > taken
          ? category.questions.sublist(0, taken)
          : List<QuizQuestion>.from(category.questions);
    }

    int eC = 0, eT = 0, mC = 0, mT = 0, hC = 0, hT = 0;
    for (int i = 0; i < qList.length; i++) {
      final q = qList[i];
      final ans = progress.answers[i];
      final diff = q.difficulty.toLowerCase();
      if (diff == 'easy')
        eT++;
      else if (diff == 'medium')
        mT++;
      else
        hT++;
      if (ans != null && ans != -1 && ans == q.correctIndex) {
        if (diff == 'easy')
          eC++;
        else if (diff == 'medium')
          mC++;
        else
          hC++;
      }
    }
    return {
      'easy': [eC, eT],
      'medium': [mC, mT],
      'hard': [hC, hT],
    };
  }

  Future<void> _showCompletedDialog(
      QuizCategory category, QuizProgress progress) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await Future.delayed(const Duration(milliseconds: 150));
    final diffStats = _getDifficultyStats(category, progress);
    final action = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'What do you want?',
          style: TextStyle(
              color: _primaryBlue, fontWeight: FontWeight.bold, fontSize: 18),
          textAlign: TextAlign.center,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'You already completed ${category.name} quiz.\nYour score: ${progress.score}/${progress.takenTotal > 0 ? progress.takenTotal : category.questions.length}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _DifficultyCircle(
                  label: 'Easy',
                  correct: diffStats['easy']![0],
                  total: diffStats['easy']![1],
                  color: const Color(0xFF2D5BE3),
                ),
                _DifficultyCircle(
                  label: 'Medium',
                  correct: diffStats['medium']![0],
                  total: diffStats['medium']![1],
                  color: const Color(0xFF43A047),
                ),
                _DifficultyCircle(
                  label: 'Hard',
                  correct: diffStats['hard']![0],
                  total: diffStats['hard']![1],
                  color: const Color(0xFFE53935),
                ),
              ],
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          Column(
            children: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accentBlue,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => Navigator.pop(ctx, 'again'),
                  child: const Text('Take Quiz Again',
                      style: TextStyle(color: Colors.white)),
                ),
              ),
              const SizedBox(height: 8),
              if (!HiveService.isCloudRestored(category.id))
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.deepPurple,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => Navigator.pop(ctx, 'records'),
                    child: const Text('See My Answer Records',
                        style: TextStyle(color: Colors.white)),
                  ),
                ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => Navigator.pop(ctx, null),
                  child: const Text('Cancel',
                      style: TextStyle(color: Colors.white)),
                ),
              ),
              const SizedBox(height: 4),
            ],
          ),
        ],
      ),
    );

    if (action == null) return;

    if (action == 'again') {
      _bumpToTop(category.id);
      await HiveService.subtractFromTotalScore(progress.score);
      await HiveService.deleteProgress(category.id);
      await HiveService.deleteActivityForCategory(category.id);

      final uid = FirebaseService.currentUid;
      if (uid != null) {
        FirebaseService.deleteCompletedProgress(
                uid: uid, categoryId: category.id)
            .catchError((e) => print('FB deleteCompletedProgress: $e'));
        FirebaseService.deleteActivitiesForCategory(
                uid: uid, categoryId: category.id)
            .catchError((e) => print('FB deleteActivities: $e'));
        final user = HiveService.getUser();
        FirebaseService.saveTotalScore(uid: uid, totalScore: user.totalScore)
            .catchError((e) => print('FB saveTotalScore: $e'));
      }

      HiveService.markLocallyCompleted(category.id);
      if (mounted) setState(() {});
      final selectedQuestions = await _showDifficultyDialog(category);
      if (selectedQuestions == null) return;
      await _goToQuiz(category, null, filteredQuestions: selectedQuestions);
      if (mounted) _bumpToTopIfHasProgress(category.id);
    } else if (action == 'records') {
      final List<QuizQuestion> recordQuestions;
      if (progress.takenQuestionIds.isNotEmpty) {
        final idMap = {for (final q in category.questions) q.id: q};
        recordQuestions = progress.takenQuestionIds
            .map((id) => idMap[id])
            .whereType<QuizQuestion>()
            .toList();
      } else {
        final taken = progress.takenTotal > 0
            ? progress.takenTotal
            : category.questions.length;
        recordQuestions = category.questions.length > taken
            ? category.questions.sublist(0, taken)
            : List<QuizQuestion>.from(category.questions);
      }
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => QuizScreen(
            category: category,
            resumeProgress: progress,
            isViewMode: true,
            filteredQuestions: recordQuestions,
            takenTotal: recordQuestions.length,
          ),
        ),
      );
      if (mounted) setState(() {});
    }
  }

  //  Progress helpers

  String _getScoreText(String categoryId, int total) {
    final progress = HiveService.getProgress(categoryId);
    if (progress == null) return '0/$total';
    final taken = progress.takenTotal > 0 ? progress.takenTotal : total;
    return '${progress.score}/$taken';
  }

  bool _isCompleted(String categoryId) {
    final progress = HiveService.getProgress(categoryId);
    return progress?.isCompleted ?? false;
  }

  bool _isInProgress(String categoryId) {
    final progress = HiveService.getProgress(categoryId);
    return progress != null && !progress.isCompleted;
  }

  //  Build

  @override
  Widget build(BuildContext context) {
    final loadedCount = _categories.length;
    final placeholderCount = _isLoadingMore
        ? (widget.totalExpected - loadedCount).clamp(0, widget.totalExpected)
        : 0;
    final totalItems = loadedCount + placeholderCount;

    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _accentBlue.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.grid_view_rounded,
                        color: _accentBlue, size: 22),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'All Categories',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                        color: _primaryBlue),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      if (_isLoadingMore) ...[
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.grey.shade500),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: _accentBlue.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _isLoadingMore
                              ? '$loadedCount / ${widget.totalExpected} topics'
                              : '${_categories.length} topics',
                          style: const TextStyle(
                              color: _accentBlue,
                              fontSize: 12,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Grid
            Expanded(
              child: totalItems == 0
                  ? const Center(
                      child: Text(
                        'No categories available',
                        style: TextStyle(color: Colors.grey, fontSize: 14),
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      physics: const BouncingScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 0.89,
                      ),
                      itemCount: totalItems,
                      itemBuilder: (_, i) {
                        if (i >= loadedCount) {
                          return _buildPlaceholderCard();
                        }

                        final cat = _categories[i];
                        final completed = _isCompleted(cat.id);
                        final inProgress = _isInProgress(cat.id);

                        return GestureDetector(
                          onTap: () async {
                            await _navigateToQuiz(cat);
                            if (mounted) setState(() {});
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.06),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                              border: completed
                                  ? Border.all(
                                      color: const Color(0xFF43A047)
                                          .withValues(alpha: 0.5),
                                      width: 1.5)
                                  : inProgress
                                      ? Border.all(
                                          color: Colors.orange
                                              .withValues(alpha: 0.5),
                                          width: 1.5)
                                      : null,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (completed || inProgress)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: completed
                                            ? const Color(0xFF43A047)
                                                .withValues(alpha: 0.12)
                                            : Colors.orange
                                                .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        completed ? '✓ Done' : '▶ Resume',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          color: completed
                                              ? const Color(0xFF43A047)
                                              : Colors.orange,
                                        ),
                                      ),
                                    ),
                                  ),
                                CategoryIconPainter.buildIcon(cat, 44),
                                const SizedBox(height: 8),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 25),
                                  child: Text(
                                    cat.name,
                                    textAlign: TextAlign.center,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: _primaryBlue,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _getScoreText(cat.id, cat.questions.length),
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNav(context),
    );
  }

  Widget _buildPlaceholderCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.grey.shade400,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor:
                      AlwaysStoppedAnimation<Color>(Colors.grey.shade500),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            height: 8,
            width: 64,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            height: 7,
            width: 40,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNav(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.07),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HomeScreen()),
                ),
                child: const Icon(Icons.home_outlined,
                    color: Colors.grey, size: 28),
              ),
              const Icon(Icons.grid_view_outlined,
                  color: Color(0xFF2D5BE3), size: 24),
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AnalyticsScreen(
                      categories: HiveService.getCachedCategories(),
                    ),
                  ),
                ).then((_) {
                  if (mounted) setState(() {});
                }),
                child:
                    const Icon(Icons.query_stats, color: Colors.grey, size: 26),
              ),
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const RankingsScreen()),
                ).then((_) {
                  if (mounted) setState(() {});
                }),
                child: const Icon(Icons.people, color: Colors.grey, size: 26),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

//  Difficulty Dialog

class _DifficultyDialog extends StatefulWidget {
  final QuizCategory category;
  final Color accentBlue;
  final Color primaryBlue;

  const _DifficultyDialog({
    required this.category,
    required this.accentBlue,
    required this.primaryBlue,
  });

  @override
  State<_DifficultyDialog> createState() => _DifficultyDialogState();
}

class _DifficultyDialogState extends State<_DifficultyDialog> {
  late double _easyCount;
  late double _mediumCount;
  late double _hardCount;

  late int _maxEasy;
  late int _maxMedium;
  late int _maxHard;

  @override
  void initState() {
    super.initState();
    final questions = widget.category.questions;
    _maxEasy = questions.where((q) => q.difficulty == 'easy').length;
    _maxMedium = questions.where((q) => q.difficulty == 'medium').length;
    _maxHard = questions.where((q) => q.difficulty == 'hard').length;

    _easyCount = _maxEasy.toDouble();
    _mediumCount = _maxMedium.toDouble();
    _hardCount = _maxHard.toDouble();
  }

  int get _totalSelected =>
      _easyCount.round() + _mediumCount.round() + _hardCount.round();

  List<QuizQuestion> _buildFilteredQuestions() {
    final all = widget.category.questions;
    final List<QuizQuestion> result = [];

    final easyQs = all.where((q) => q.difficulty == 'easy').toList();
    final mediumQs = all.where((q) => q.difficulty == 'medium').toList();
    final hardQs = all.where((q) => q.difficulty == 'hard').toList();

    final easyTake = _easyCount.round();
    final mediumTake = _mediumCount.round();
    final hardTake = _hardCount.round();

    if (easyTake == _maxEasy) {
      result.addAll(easyQs);
    } else {
      final shuffled = [...easyQs]..shuffle();
      result.addAll(shuffled.take(easyTake));
    }

    if (mediumTake == _maxMedium) {
      result.addAll(mediumQs);
    } else {
      final shuffled = [...mediumQs]..shuffle();
      result.addAll(shuffled.take(mediumTake));
    }

    if (hardTake == _maxHard) {
      result.addAll(hardQs);
    } else {
      final shuffled = [...hardQs]..shuffle();
      result.addAll(shuffled.take(hardTake));
    }

    return result;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Column(
        children: [
          Text(
            'Are you ready?',
            style: TextStyle(
                color: widget.primaryBlue,
                fontWeight: FontWeight.bold,
                fontSize: 18),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            'Ready to give quiz on ${widget.category.name}?',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey, fontSize: 13),
          ),
          const SizedBox(height: 4),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Choose Difficulty:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: widget.accentBlue.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Total: $_totalSelected',
                  style: TextStyle(
                    color: widget.accentBlue,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          if (_maxEasy > 0)
            _DifficultySliderRow(
              label: 'Easy',
              max: _maxEasy.toDouble(),
              value: _easyCount,
              activeColor: const Color(0xFF2D5BE3),
              onChanged: (double v) => setState(() => _easyCount = v),
            ),
          if (_maxMedium > 0)
            _DifficultySliderRow(
              label: 'Medium',
              max: _maxMedium.toDouble(),
              value: _mediumCount,
              activeColor: Colors.green.shade600,
              onChanged: (double v) => setState(() => _mediumCount = v),
            ),
          if (_maxHard > 0)
            _DifficultySliderRow(
              label: 'Hard',
              max: _maxHard.toDouble(),
              value: _hardCount,
              activeColor: Colors.red.shade600,
              onChanged: (double v) => setState(() => _hardCount = v),
              isLast: true,
            ),
        ],
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        Row(
          children: [
            Expanded(
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _totalSelected > 0
                      ? widget.accentBlue
                      : Colors.grey.shade300,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  elevation: _totalSelected > 0 ? 2 : 0,
                ),
                onPressed: _totalSelected > 0
                    ? () {
                        final questions = _buildFilteredQuestions();
                        Navigator.pop(context, questions);
                      }
                    : null,
                child: Text(
                  'Go',
                  style: TextStyle(
                    color: _totalSelected > 0 ? Colors.white : Colors.grey,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.grey),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => Navigator.pop(context, null),
                child:
                    const Text('Cancel', style: TextStyle(color: Colors.grey)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
      ],
    );
  }
}

//  Difficulty Slider Row

class _DifficultySliderRow extends StatelessWidget {
  final String label;
  final double max;
  final double value;
  final Color activeColor;
  final void Function(double) onChanged;
  final bool isLast;

  const _DifficultySliderRow({
    required this.label,
    required this.max,
    required this.value,
    required this.activeColor,
    required this.onChanged,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    final current = value.round();
    final total = max.round();

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: activeColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: activeColor,
                    ),
                  ),
                ],
              ),
              Text(
                '$current / $total',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: activeColor,
                ),
              ),
            ],
          ),
          SfSlider(
            min: 1.0,
            max: max,
            value: value,
            interval: 1,
            showLabels: true,
            showTicks: false,
            minorTicksPerInterval: 0,
            activeColor: activeColor,
            inactiveColor: activeColor.withValues(alpha: 0.2),
            thumbIcon: Container(
              decoration: BoxDecoration(
                color: activeColor,
                shape: BoxShape.circle,
              ),
            ),
            labelFormatterCallback: (actualValue, formattedText) {
              final v = (actualValue as double).round();
              if (v == 1) return '1';
              if (v == max.round()) return '${max.round()}';
              return '';
            },
            tooltipShape: const SfRectangularTooltipShape(),
            enableTooltip: true,
            tooltipTextFormatterCallback: (actualValue, formattedText) =>
                '${(actualValue as double).round()}',
            stepSize: 1,
            onChanged: (dynamic v) => onChanged((v as double)),
          ),
          SizedBox(height: isLast ? 7 : 30),
        ],
      ),
    );
  }
}

//  Score Screen

class ScoreScreen extends StatelessWidget {
  final QuizCategory category;
  final int score;
  final int total;
  final String userName;
  final VoidCallback? onGoHome;

  const ScoreScreen({
    super.key,
    required this.category,
    required this.score,
    required this.total,
    required this.userName,
    this.onGoHome,
  });

  @override
  Widget build(BuildContext context) {
    const Color primaryBlue = Color(0xFF1A3A6B);
    const Color accentBlue = Color(0xFF2D5BE3);

    return Scaffold(
      backgroundColor: const Color(0xFFE8EDF5),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 170,
                    height: 170,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accentBlue.withValues(alpha: 0.15),
                    ),
                    child: Center(
                      child: Container(
                        width: 145,
                        height: 145,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: accentBlue,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text(
                              'Your Score',
                              style: TextStyle(
                                  color: Colors.white70, fontSize: 14),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$score/$total',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 32,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  const Text(
                    'Congratulation',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 24),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Great job, $userName! You Did It',
                    style: const TextStyle(color: Colors.grey, fontSize: 14),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryBlue,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Share feature coming soon!')),
                        );
                      },
                      child: const Text(
                        'Share',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryBlue,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () {
                        if (onGoHome != null) {
                          onGoHome!();
                        } else {
                          Navigator.popUntil(context, (route) => route.isFirst);
                        }
                      },
                      child: const Text(
                        'Back to Home',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

//  Difficulty Circle Widget

class _DifficultyCircle extends StatelessWidget {
  final String label;
  final int correct;
  final int total;
  final Color color;

  const _DifficultyCircle({
    required this.label,
    required this.correct,
    required this.total,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final percent = total > 0 ? correct / total : 0.0;

    return Column(
      children: [
        SizedBox(
          width: 54,
          height: 54,
          child: CustomPaint(
            painter: _CircleArcPainter(
              percent: percent,
              arcColor: color,
              trackColor: color.withValues(alpha: 0.15),
              strokeWidth: 3.5,
            ),
            child: Center(
              child: Text(
                '$correct/$total',
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _CircleArcPainter extends CustomPainter {
  final double percent;
  final Color arcColor;
  final Color trackColor;
  final double strokeWidth;

  const _CircleArcPainter({
    required this.percent,
    required this.arcColor,
    required this.trackColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
    );

    if (percent <= 0) return;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * percent.clamp(0.0, 1.0),
      false,
      Paint()
        ..color = arcColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_CircleArcPainter old) =>
      old.percent != percent || old.arcColor != arcColor;
}
