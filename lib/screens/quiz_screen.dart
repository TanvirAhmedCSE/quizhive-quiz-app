import 'package:flutter/material.dart';
import '../models/quiz_models.dart';
import '../data/hive_service.dart';
import '../data/firebase_service.dart';
import 'home_screen.dart';

class QuizScreen extends StatefulWidget {
  final QuizCategory category;
  final QuizProgress? resumeProgress;
  final bool isViewMode;

  // The filtered & ordered list of questions to actually show.
  // If null, falls back to category.questions (backward-compat).
  final List<QuizQuestion>? filteredQuestions;

  // Total number of questions the user chose to take (for progress tracking).
  final int takenTotal;

  const QuizScreen({
    super.key,
    required this.category,
    this.resumeProgress,
    this.isViewMode = false,
    this.filteredQuestions,
    this.takenTotal = 0,
  });

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  late int _currentIndex;

  // questionIndex -> selectedOptionIndex (-1 = skipped)
  late Map<int, int> _answers;

  // Indices where "See Result" was tapped (no answer chosen)
  late Set<int> _revealedSet;

  // Indices navigated to but NOT answered/revealed — locked from answering
  late Set<int> _seenSet;

  // Ordered history of visited indices for Previous/Next
  late List<int> _history;

  bool _seeResultTappedNow = false;

  final Color _primaryBlue = const Color(0xFF1A3A6B);
  final Color _accentBlue = const Color(0xFF2D5BE3);

  @override
  void initState() {
    super.initState();
    if (widget.resumeProgress != null) {
      _answers = Map<int, int>.from(widget.resumeProgress!.answers);
      _currentIndex =
          widget.isViewMode ? 0 : widget.resumeProgress!.currentIndex;
      _revealedSet = Set<int>.from(widget.resumeProgress!.revealedIndices);
      _seenSet = Set<int>.from(widget.resumeProgress!.seenIndices);

      if (!widget.isViewMode) {
        for (final entry in _answers.entries) {
          final idx = entry.key;
          final ans = entry.value;
          if (ans == -1 &&
              !_seenSet.contains(idx) &&
              !_revealedSet.contains(idx)) {
            _seenSet.add(idx);
          }
        }
      }
    } else {
      _answers = {};
      _currentIndex = 0;
      _revealedSet = {};
      _seenSet = {};
    }
    _history = _buildHistory();
    _seeResultTappedNow = false;
  }

  // Computes per-difficulty correct/total counts from _answers and _questions.
  // Returns map with keys: easyCorrect, easyTotal, mediumCorrect, mediumTotal,
  // hardCorrect, hardTotal.
  Map<String, int> _computeDifficultyBreakdown() {
    int eC = 0, eT = 0, mC = 0, mT = 0, hC = 0, hT = 0;
    for (int i = 0; i < _questions.length; i++) {
      final q = _questions[i];
      final ans = _answers[i];
      final diff = q.difficulty.toLowerCase();

      // Count as answered (not skipped, not just seen)
      final isAnswered = ans != null && ans != -1;
      final isRevealed = _revealedSet.contains(i);

      if (isAnswered || isRevealed) {
        // Count toward total for this difficulty
        if (diff == 'easy')
          eT++;
        else if (diff == 'medium')
          mT++;
        else
          hT++;

        // Count correct: only if user chose the correct option
        if (isAnswered && ans == q.correctIndex) {
          if (diff == 'easy')
            eC++;
          else if (diff == 'medium')
            mC++;
          else
            hC++;
        }
      }
    }
    return {
      'easyCorrect': eC,
      'easyTotal': eT,
      'mediumCorrect': mC,
      'mediumTotal': mT,
      'hardCorrect': hC,
      'hardTotal': hT,
    };
  }

  List<int> _buildHistory() {
    if (widget.resumeProgress == null) return [0];
    if (widget.isViewMode) return [0];
    final List<int> hist = [];
    for (int i = 0; i <= _currentIndex; i++) {
      hist.add(i);
    }
    return hist;
  }

  List<QuizQuestion> get _questions =>
      widget.filteredQuestions ?? widget.category.questions;
  int get _total => _questions.length;

  //  Difficulty helpers

  // Count of questions per difficulty in _questions
  int _countByDifficulty(String d) =>
      _questions.where((q) => q.difficulty == d).length;

  // Which difficulty group does index [i] belong to?
  // Questions are sorted easy→medium→hard, so we can derive this by offset.
  String _difficultyAt(int index) => _questions[index].difficulty;

  // The difficulty of the current question
  String get _currentDifficulty => _difficultyAt(_currentIndex);

  // Is the current question the LAST one of its difficulty group,
  // and there are still more questions after it?
  bool get _isLastOfDifficultyGroup {
    if (_currentIndex >= _total - 1) return false;
    final cur = _difficultyAt(_currentIndex);
    final next = _difficultyAt(_currentIndex + 1);
    return cur != next;
  }

  String get _nextDifficultyLabel {
    final next = _difficultyAt(_currentIndex + 1);
    switch (next) {
      case 'easy':
        return 'Easy';
      case 'hard':
        return 'Hard';
      default:
        return 'Medium';
    }
  }

  // AppBar subtitle: e.g. "Easy (3)" or "Medium (4)" colored
  Widget _buildDifficultySubtitle() {
    final easyCount = _countByDifficulty('easy');
    final mediumCount = _countByDifficulty('medium');
    final hardCount = _countByDifficulty('hard');

    // Only show difficulty groups that exist
    final List<Widget> chips = [];

    void addChip(String label, int count, Color color) {
      if (count == 0) return;
      final isCurrent = _currentDifficulty == label.toLowerCase();
      chips.add(
        AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 200),
          style: TextStyle(
            color: color,
            fontSize: isCurrent ? 12 : 11,
            fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
          ),
          child: Text('$label ($count)'),
        ),
      );
    }

    addChip('Easy', easyCount, const Color(0xFF2D5BE3));
    addChip('Medium', mediumCount, Colors.green.shade600);
    addChip('Hard', hardCount, Colors.red.shade600);

    if (chips.isEmpty) {
      return Text(
        '$_total Questions',
        style: const TextStyle(color: Colors.grey, fontSize: 12),
      );
    }

    // Interleave with separators
    final List<Widget> row = [];
    for (int i = 0; i < chips.length; i++) {
      row.add(chips[i]);
      if (i < chips.length - 1) {
        row.add(const Text(
          '  ·  ',
          style: TextStyle(color: Colors.grey, fontSize: 11),
        ));
      }
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: row,
    );
  }

  //  State helpers ─

  bool get _isCurrentAnswered => _answers.containsKey(_currentIndex);
  bool get _isCurrentSkipped =>
      _answers.containsKey(_currentIndex) && _answers[_currentIndex] == -1;
  bool get _isCurrentRevealed =>
      _revealedSet.contains(_currentIndex) || _seeResultTappedNow;

  bool get _isCurrentSeenOnly =>
      _seenSet.contains(_currentIndex) &&
      !(_isCurrentAnswered && !_isCurrentSkipped) &&
      !_isCurrentRevealed;

  bool get _canPressNext =>
      _isCurrentAnswered || _isCurrentRevealed || _isCurrentSeenOnly;

  bool get _showBackButton =>
      _currentIndex == 0 &&
      !_isCurrentAnswered &&
      !_isCurrentRevealed &&
      !_isCurrentSeenOnly;

  //  Mark current as seen

  void _markCurrentAsSeen() {
    if (widget.isViewMode) return;
    if (_isCurrentRevealed) return;
    if (_isCurrentAnswered && !_isCurrentSkipped) return;
    if (_isCurrentSkipped) return;
    if (_seenSet.contains(_currentIndex)) return;
    _seenSet.add(_currentIndex);
    _saveProgress();
  }

  //  Actions ─

  void _onOptionTap(int optionIndex) {
    if (widget.isViewMode) return;
    if (_isCurrentRevealed) return;

    if (_isCurrentSeenOnly) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text(
            'Already Seen',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
            textAlign: TextAlign.center,
          ),
          content: const Text(
            'You saw this question, but you can see the result by tapping the See Result button.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey, fontSize: 14),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2D5BE3),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Ok', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
      return;
    }

    if (_isCurrentAnswered && !_isCurrentSkipped) return;

    setState(() {
      _answers[_currentIndex] = optionIndex;
      _seeResultTappedNow = false;
      _seenSet.remove(_currentIndex);
    });
    _saveProgress();
  }

  void _onSeeResultTap() {
    if (widget.isViewMode) return;
    if (_isCurrentAnswered && !_isCurrentSkipped) return;
    if (_isCurrentRevealed) return;

    setState(() {
      _seeResultTappedNow = true;
      _revealedSet.add(_currentIndex);
      _seenSet.remove(_currentIndex);
    });
    _saveProgress();
  }

  void _onNext() {
    if (!_canPressNext && !widget.isViewMode) return;

    if (_currentIndex >= _total - 1) {
      if (!widget.isViewMode) _finishQuiz(doneManually: false);
      return;
    }

    _markCurrentAsSeen();

    final nextIndex = _currentIndex + 1;
    if (!_history.contains(nextIndex)) {
      _history.add(nextIndex);
    }

    setState(() {
      _currentIndex = nextIndex;
      _seeResultTappedNow = _revealedSet.contains(_currentIndex);
    });
  }

  void _onPrevious() {
    final myPos = _history.indexOf(_currentIndex);
    if (myPos <= 0) return;

    setState(() {
      _currentIndex = _history[myPos - 1];
      _seeResultTappedNow = _revealedSet.contains(_currentIndex);
    });
  }

  void _onSkip() {
    if (widget.isViewMode) return;
    if (_isCurrentSeenOnly) return;
    if (_isCurrentAnswered && !_isCurrentSkipped) return;
    if (_isCurrentRevealed) return;

    if (_currentIndex >= _total - 1) {
      showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            'Do you want to skip the final question?',
            style: TextStyle(
              color: _primaryBlue,
              fontWeight: FontWeight.bold,
              fontSize: 17,
            ),
            textAlign: TextAlign.center,
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: _accentBlue),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => Navigator.pop(ctx, 'skip_only'),
                    child: Text(
                      'Skip this question only',
                      style: TextStyle(color: _accentBlue),
                    ),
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
                    onPressed: () => Navigator.pop(ctx, 'skip_finish'),
                    child: const Text(
                      'Skip & Finish Quiz',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
              ],
            ),
          ],
        ),
      ).then((action) {
        if (action == null) return;

        setState(() {
          _answers[_currentIndex] = -1;
          _seenSet.remove(_currentIndex);
        });

        if (action == 'skip_only') {
          _saveProgress();
        } else if (action == 'skip_finish') {
          _finishQuiz(doneManually: true);
        }
      });
      return;
    }

    // Normal skip (not last question)
    _answers[_currentIndex] = -1;
    _seenSet.remove(_currentIndex);

    final nextIndex = _currentIndex + 1;
    if (!_history.contains(nextIndex)) {
      _history.add(nextIndex);
    }

    setState(() {
      _currentIndex = nextIndex;
      _seeResultTappedNow = _revealedSet.contains(_currentIndex);
    });

    _saveProgress();
  }

  void _saveProgress() async {
    final progress = QuizProgress()
      ..categoryId = widget.category.id
      ..answers = Map<int, int>.from(_answers)
      ..currentIndex = _currentIndex
      ..isCompleted = false
      ..score = _computeScore()
      ..revealedIndices = _revealedSet.toList()
      ..seenIndices = _seenSet.toList()
      ..takenTotal = widget.takenTotal > 0
          ? widget.takenTotal
          : (widget.filteredQuestions?.length ??
              widget.category.questions.length)
      ..takenQuestionIds = _questions.map((q) => q.id).toList();
    await HiveService.saveProgress(progress);
  }

  int _computeScore() {
    int score = 0;
    for (final entry in _answers.entries) {
      if (entry.value == -1) continue;
      final q = _questions[entry.key];
      if (entry.value == q.correctIndex) score++;
    }
    return score;
  }

  Future<void> _saveAndQuit() async {
    for (final idx in _history) {
      final isAnswered = _answers.containsKey(idx);
      final isSkipped = isAnswered && _answers[idx] == -1;
      final isProperlyAnswered = isAnswered && !isSkipped;
      final isRevealed = _revealedSet.contains(idx);
      if (!isProperlyAnswered &&
          !isRevealed &&
          !isSkipped &&
          !_seenSet.contains(idx)) {
        _seenSet.add(idx);
      }
    }

    _markCurrentAsSeen();

    if (_answers.isNotEmpty || _revealedSet.isNotEmpty || _seenSet.isNotEmpty) {
      int highestVisited = -1;
      for (final idx in _history) {
        if (idx > highestVisited) highestVisited = idx;
      }
      for (final idx in _answers.keys) {
        if (idx > highestVisited) highestVisited = idx;
      }
      for (final idx in _revealedSet) {
        if (idx > highestVisited) highestVisited = idx;
      }
      for (final idx in _seenSet) {
        if (idx > highestVisited) highestVisited = idx;
      }

      final resumeIndex =
          highestVisited + 1 < _total ? highestVisited + 1 : _total - 1;

      final progress = QuizProgress()
        ..categoryId = widget.category.id
        ..answers = Map<int, int>.from(_answers)
        ..currentIndex = resumeIndex
        ..isCompleted = false
        ..score = _computeScore()
        ..revealedIndices = _revealedSet.toList()
        ..seenIndices = _seenSet.toList()
        ..takenTotal = widget.takenTotal > 0
            ? widget.takenTotal
            : (widget.filteredQuestions?.length ??
                widget.category.questions.length)
        ..takenQuestionIds = _questions.map((q) => q.id).toList();
      await HiveService.saveProgress(progress);
    }
  }

  //  Shared Quit Dialog

  Future<void> _showQuitDialog() async {
    if (_currentIndex >= _total - 1) {
      final result = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            'Do you want to quit here?',
            style: TextStyle(
              color: _primaryBlue,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
            textAlign: TextAlign.center,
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
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Yes',
                        style: TextStyle(color: Colors.white)),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: _primaryBlue),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => Navigator.pop(ctx, false),
                    child: Text(
                      'No (If any previous question was skipped, answer them first)',
                      style: TextStyle(color: _primaryBlue, fontSize: 12),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
              ],
            ),
          ],
        ),
      );

      if (result == true) {
        _finishQuiz(doneManually: true);
      }
      return;
    }
    final action = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Do you want to quit?',
          style: TextStyle(
            color: _primaryBlue,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: _accentBlue),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => Navigator.pop(ctx, 'yes'),
                      child: Text('Yes', style: TextStyle(color: _accentBlue)),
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
                      onPressed: () => Navigator.pop(ctx, 'no'),
                      child: const Text('No',
                          style: TextStyle(color: Colors.grey)),
                    ),
                  ),
                ],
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

    if (action == 'yes') {
      await _saveAndQuit();
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const HomeScreen()),
          (route) => false,
        );
      }
    } else if (action == 'done') {
      _finishQuiz(doneManually: true);
    }
  }

  Future<void> _finishQuiz({required bool doneManually}) async {
    for (final idx in _history) {
      final isAnswered = _answers.containsKey(idx);
      final isSkipped = isAnswered && _answers[idx] == -1;
      final isProperlyAnswered = isAnswered && !isSkipped;
      final isRevealed = _revealedSet.contains(idx);
      if (!isProperlyAnswered &&
          !isRevealed &&
          !isSkipped &&
          !_seenSet.contains(idx)) {
        _seenSet.add(idx);
      }
    }
    _markCurrentAsSeen();

    final score = _computeScore();

    //  Compute difficulty breakdown before saving
    final diffBreakdown = _computeDifficultyBreakdown();

    final progress = QuizProgress()
      ..categoryId = widget.category.id
      ..answers = Map<int, int>.from(_answers)
      ..currentIndex = _currentIndex
      ..isCompleted = true
      ..score = score
      ..revealedIndices = _revealedSet.toList()
      ..seenIndices = _seenSet.toList()
      ..takenTotal = widget.takenTotal > 0
          ? widget.takenTotal
          : (widget.filteredQuestions?.length ??
              widget.category.questions.length)
      ..takenQuestionIds = _questions.map((q) => q.id).toList();
    await HiveService.saveProgress(progress);
    await HiveService.addToTotalScore(score);
    await HiveService.deleteActivityForCategory(widget.category.id);
    await HiveService.saveActivity(
      categoryId: widget.category.id,
      categoryName: widget.category.name,
      colorIndex: widget.category.colorIndex,
      score: score,
      total: _total,
      easyCorrect: diffBreakdown['easyCorrect']!,
      easyTotal: diffBreakdown['easyTotal']!,
      mediumCorrect: diffBreakdown['mediumCorrect']!,
      mediumTotal: diffBreakdown['mediumTotal']!,
      hardCorrect: diffBreakdown['hardCorrect']!,
      hardTotal: diffBreakdown['hardTotal']!,
    );

    //  Firebase sync (fire-and-forget)
    _syncCompletionToFirebase(progress, score, diffBreakdown);

    // Mark as locally completed (removes cloud-restored flag so
    // "See My Answer Records" becomes visible again).
    HiveService.markLocallyCompleted(widget.category.id);

    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ScoreScreen(
          category: widget.category,
          score: score,
          total: _total,
          userName: HiveService.getUser().name,
        ),
      ),
    );
  }

  // Syncs a just-completed quiz to Firebase asynchronously.
  void _syncCompletionToFirebase(
      QuizProgress progress, int score, Map<String, int> diffBreakdown) {
    final uid = FirebaseService.currentUid;
    if (uid == null) return;

    // 1. Save completed progress document (full answers map for future restore)
    FirebaseService.saveCompletedProgress(
      uid: uid,
      categoryId: progress.categoryId,
      categoryName: widget.category.name,
      colorIndex: widget.category.colorIndex,
      score: progress.score,
      takenTotal: progress.takenTotal,
      takenQuestionIds: progress.takenQuestionIds,
      answers: progress.answers,
      revealedIndices: progress.revealedIndices,
      seenIndices: progress.seenIndices,
      currentIndex: progress.currentIndex,
    ).catchError((e) => // ignore: avoid_print
        print('FB saveCompletedProgress error: \$e'));

    // 2. Delete old activities for this category, then add the new one
    //    with full difficulty breakdown.
    final activities = HiveService.getActivityLog()
        .where((a) => a.categoryId == progress.categoryId)
        .toList();
    FirebaseService.deleteActivitiesForCategory(
      uid: uid,
      categoryId: progress.categoryId,
    ).then((_) async {
      for (final a in activities) {
        await FirebaseService.addActivity(
          uid: uid,
          categoryId: a.categoryId,
          categoryName: a.categoryName,
          colorIndex: a.colorIndex,
          score: a.score,
          total: a.total,
          timestampMs: a.timestampMs,
          // Pass difficulty breakdown so re-install restore gets correct data
          easyCorrect: a.easyCorrect,
          easyTotal: a.easyTotal,
          mediumCorrect: a.mediumCorrect,
          mediumTotal: a.mediumTotal,
          hardCorrect: a.hardCorrect,
          hardTotal: a.hardTotal,
        );
      }
    }).catchError((e) => // ignore: avoid_print
        print('FB activity sync error: \$e'));

    // 3. Save updated total score
    final user = HiveService.getUser();
    FirebaseService.saveTotalScore(uid: uid, totalScore: user.totalScore)
        .catchError((e) => // ignore: avoid_print
            print('FB saveTotalScore error: \$e'));
  }

  //  Next-difficulty banner

  Widget? _buildNextDifficultyBanner() {
    if (!_isLastOfDifficultyGroup) return null;

    final nextLabel = _nextDifficultyLabel;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        border: Border.all(color: Colors.amber.shade300),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Icons.arrow_forward_rounded,
              size: 16, color: Colors.amber.shade700),
          const SizedBox(width: 8),
          Text(
            '$nextLabel difficulty questions are next',
            style: TextStyle(
              color: Colors.amber.shade800,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  //  Build

  @override
  Widget build(BuildContext context) {
    final question = _questions[_currentIndex];
    final selectedOption = _answers[_currentIndex];
    final isSkipped = selectedOption == -1;

    final isRevealed = (selectedOption != null && !isSkipped) ||
        _revealedSet.contains(_currentIndex) ||
        _seeResultTappedNow;

    final bool prevEnabled = _history.indexOf(_currentIndex) > 0;
    final bool nextEnabled =
        widget.isViewMode ? _currentIndex < _total - 1 : _canPressNext;

    final bool skipEnabled = !widget.isViewMode &&
        !_isCurrentSeenOnly &&
        !(_isCurrentAnswered && !_isCurrentSkipped) &&
        !_isCurrentRevealed &&
        !(_isCurrentSkipped && _revealedSet.contains(_currentIndex));

    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) async {
        if (didPop) return;
        if (widget.isViewMode) {
          Navigator.pop(context, true);
          return;
        }
        await _showQuitDialog();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFE8EDF5),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          automaticallyImplyLeading: false,
          leading: (_showBackButton || widget.isViewMode)
              ? IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.black),
                  onPressed: () {
                    if (widget.isViewMode) {
                      Navigator.pop(context, true);
                    } else {
                      _showQuitDialog();
                    }
                  },
                )
              : null,
          title: Column(
            children: [
              Text(
                widget.category.name,
                style: const TextStyle(
                    color: Colors.black,
                    fontWeight: FontWeight.bold,
                    fontSize: 17),
              ),
              const SizedBox(height: 2),
              _buildDifficultySubtitle(),
            ],
          ),
          centerTitle: true,
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: (() {
                          // View mode — never-visited question
                          if (widget.isViewMode) {
                            final neverVisited =
                                !_answers.containsKey(_currentIndex) &&
                                    !_revealedSet.contains(_currentIndex) &&
                                    !_seenSet.contains(_currentIndex);

                            if (neverVisited) {
                              return SizedBox(
                                height: 300,
                                child: Center(
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(24),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF1A3A6B),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Text(
                                      "You didn't open the Question-${_currentIndex + 1}\nYou may start quiz again",
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        height: 1.6,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }
                          }

                          // Normal question content
                          final banner = _buildNextDifficultyBanner();

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Question: ${_currentIndex + 1}/$_total',
                                    style: TextStyle(
                                      color: _accentBlue,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  ),
                                  if (!widget.isViewMode)
                                    GestureDetector(
                                      onTap: _showQuitDialog,
                                      child: const Text(
                                        'Quit',
                                        style: TextStyle(
                                          color: Colors.red,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    )
                                  else
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: Colors.blue.shade50,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                            color: Colors.blue.shade200),
                                      ),
                                      child: Text(
                                        'View Mode',
                                        style: TextStyle(
                                            color: Colors.blue.shade700,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Text(
                                question.question,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: Colors.black87,
                                ),
                              ),
                              const SizedBox(height: 20),
                              ...List.generate(question.options.length, (i) {
                                return _buildOption(
                                  question,
                                  i,
                                  selectedOption,
                                  isRevealed,
                                  isSkipped,
                                );
                              }),
                              const SizedBox(height: 12),
                              _buildSeeResultRow(
                                question,
                                selectedOption,
                                isRevealed,
                                isSkipped,
                              ),
                              if (banner != null) ...[
                                const SizedBox(height: 12),
                                banner,
                              ],
                            ],
                          );
                        })(),
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                color: const Color(0xFFE8EDF5),
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 25),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.star_rounded,
                              color: Colors.amber.shade600, size: 18),
                          const SizedBox(width: 6),
                          Text(
                            'Score: ${_computeScore()}/${widget.takenTotal > 0 ? widget.takenTotal : _total}',
                            style: TextStyle(
                              color: _primaryBlue,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                color: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          side: BorderSide(
                              color: prevEnabled ? _primaryBlue : Colors.grey),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: prevEnabled ? _onPrevious : null,
                        child: Text(
                          'Previous',
                          style: TextStyle(
                            color: prevEnabled ? _primaryBlue : Colors.grey,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (!widget.isViewMode)
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            side: BorderSide(
                                color: skipEnabled
                                    ? Colors.orange.shade400
                                    : Colors.grey.shade300),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: skipEnabled ? _onSkip : null,
                          child: Text(
                            'Skip',
                            style: TextStyle(
                              color: skipEnabled
                                  ? Colors.orange.shade600
                                  : Colors.grey,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    if (!widget.isViewMode) const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              nextEnabled ? _primaryBlue : Colors.grey.shade300,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          elevation: nextEnabled ? 2 : 0,
                        ),
                        onPressed: nextEnabled ? _onNext : null,
                        child: Text(
                          (!widget.isViewMode && _currentIndex >= _total - 1)
                              ? 'Finish'
                              : 'Next',
                          style: TextStyle(
                            color: nextEnabled ? Colors.white : Colors.grey,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOption(
    QuizQuestion question,
    int optionIndex,
    int? selectedOption,
    bool isRevealed,
    bool isSkipped,
  ) {
    final isSelected = selectedOption == optionIndex;
    final isCorrect = question.correctIndex == optionIndex;

    Color borderColor = Colors.grey.shade300;
    Color bgColor = Colors.white;
    Color textColor = Colors.black87;

    if (isRevealed && !isSkipped) {
      if (isCorrect) {
        borderColor = Colors.green;
        bgColor = Colors.green.withValues(alpha: 0.06);
        textColor = Colors.green.shade800;
      }
      if (isSelected && !isCorrect) {
        borderColor = Colors.red;
        bgColor = Colors.red.withValues(alpha: 0.06);
        textColor = Colors.red.shade800;
      }
    }

    if (isSkipped) {
      borderColor = Colors.grey.shade300;
      bgColor = Colors.white;
      textColor = Colors.black87;
    }

    return GestureDetector(
      onTap: () => _onOptionTap(optionIndex),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: bgColor,
          border: Border.all(color: borderColor, width: 1.5),
          borderRadius: BorderRadius.circular(12),
          boxShadow: (!isRevealed || (isRevealed && !isCorrect && !isSelected))
              ? [
                  BoxShadow(
                    color: Colors.grey.withValues(alpha: 0.25),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : [],
        ),
        child: Text(
          question.options[optionIndex],
          style: TextStyle(
            color: textColor,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildSeeResultRow(
    QuizQuestion question,
    int? selectedOption,
    bool isRevealed,
    bool isSkipped,
  ) {
    // SEEN CHECK first
    if (_isCurrentSeenOnly && !isRevealed) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade400),
            ),
            child: Text(
              'Seen Question',
              style: TextStyle(
                  color: Colors.grey.shade700,
                  fontWeight: FontWeight.w600,
                  fontSize: 12),
            ),
          ),
          if (!widget.isViewMode)
            GestureDetector(
              onTap: _onSeeResultTap,
              child: Row(
                children: [
                  Text('See Result',
                      style: TextStyle(
                          color: _accentBlue,
                          fontWeight: FontWeight.w600,
                          fontSize: 13)),
                  Icon(Icons.keyboard_arrow_down, color: _accentBlue, size: 18),
                ],
              ),
            ),
        ],
      );
    }

    // SEEN + REVEALED
    if (_seenSet.contains(_currentIndex) &&
        !(_isCurrentAnswered && !_isCurrentSkipped)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade400),
              ),
              child: Text(
                'Seen Question',
                style: TextStyle(
                    color: Colors.grey.shade700,
                    fontWeight: FontWeight.w600,
                    fontSize: 12),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Answer Revealed:',
                  style: TextStyle(color: Colors.grey, fontSize: 12)),
              const SizedBox(height: 2),
              Text(
                'Correct Answer: ${question.options[question.correctIndex]}',
                style: const TextStyle(
                    color: Colors.green,
                    fontWeight: FontWeight.w600,
                    fontSize: 13),
                softWrap: true,
              ),
            ],
          ),
        ],
      );
    }

    // Skipped + NOT yet revealed
    if (isSkipped && !_isCurrentRevealed) {
      if (widget.isViewMode) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.shade300),
              ),
              child: Text(
                'Skipped!',
                style: TextStyle(
                    color: Colors.orange.shade700,
                    fontWeight: FontWeight.w600,
                    fontSize: 13),
              ),
            ),
          ],
        );
      }
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          GestureDetector(
            onTap: _onSeeResultTap,
            child: Row(
              children: [
                Text(
                  'See Result',
                  style: TextStyle(
                      color: _accentBlue,
                      fontWeight: FontWeight.w600,
                      fontSize: 13),
                ),
                Icon(Icons.keyboard_arrow_down, color: _accentBlue, size: 18),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.orange.shade300),
            ),
            child: Text(
              'Skipped!',
              style: TextStyle(
                  color: Colors.orange.shade700,
                  fontWeight: FontWeight.w600,
                  fontSize: 13),
            ),
          ),
        ],
      );
    }

    // Skipped + Revealed
    if (isSkipped && _isCurrentRevealed) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Answer Revealed:',
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
          const SizedBox(height: 2),
          Text(
            'Correct Answer: ${question.options[question.correctIndex]}',
            style: const TextStyle(
                color: Colors.green, fontWeight: FontWeight.w600, fontSize: 13),
            softWrap: true,
          ),
        ],
      );
    }

    // Seen-only, not yet revealed
    if (_isCurrentSeenOnly && !isRevealed) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade400),
            ),
            child: Text(
              'Seen Question',
              style: TextStyle(
                  color: Colors.grey.shade700,
                  fontWeight: FontWeight.w600,
                  fontSize: 12),
            ),
          ),
          if (!widget.isViewMode)
            GestureDetector(
              onTap: _onSeeResultTap,
              child: Row(
                children: [
                  Text(
                    'See Result',
                    style: TextStyle(
                        color: _accentBlue,
                        fontWeight: FontWeight.w600,
                        fontSize: 13),
                  ),
                  Icon(Icons.keyboard_arrow_down, color: _accentBlue, size: 18),
                ],
              ),
            ),
        ],
      );
    }

    // Seen-only, revealed
    if (_seenSet.contains(_currentIndex) && !_isCurrentAnswered) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade400),
              ),
              child: Text(
                'Seen Question',
                style: TextStyle(
                    color: Colors.grey.shade700,
                    fontWeight: FontWeight.w600,
                    fontSize: 12),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Answer Revealed:',
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
              const SizedBox(height: 2),
              Text(
                'Correct Answer: ${question.options[question.correctIndex]}',
                style: const TextStyle(
                    color: Colors.green,
                    fontWeight: FontWeight.w600,
                    fontSize: 13),
                softWrap: true,
              ),
            ],
          ),
        ],
      );
    }

    // Normal fresh question, not yet revealed
    if (!isRevealed) {
      if (widget.isViewMode) return const SizedBox.shrink();
      return GestureDetector(
        onTap: _onSeeResultTap,
        child: Row(
          children: [
            Text(
              'See Result',
              style: TextStyle(
                  color: _accentBlue,
                  fontWeight: FontWeight.w600,
                  fontSize: 13),
            ),
            Icon(Icons.keyboard_arrow_down, color: _accentBlue, size: 18),
          ],
        ),
      );
    }

    // Normal question, See Result tapped
    if (_isCurrentRevealed && !_isCurrentAnswered && !_isCurrentSeenOnly) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Answer Revealed:',
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
          const SizedBox(height: 2),
          Text(
            'Correct Answer: ${question.options[question.correctIndex]}',
            style: const TextStyle(
                color: Colors.green, fontWeight: FontWeight.w600, fontSize: 13),
            softWrap: true,
          ),
        ],
      );
    }

    // Option chosen (answered)
    final isCorrect = selectedOption == question.correctIndex;
    if (isCorrect) {
      return const Text(
        'Correct Answer!',
        style: TextStyle(
            color: Colors.green, fontWeight: FontWeight.w600, fontSize: 13),
      );
    } else {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Wrong Answer!',
            style: TextStyle(
                color: Colors.red, fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 2),
          Text(
            'Correct Answer: ${question.options[question.correctIndex]}',
            style: const TextStyle(
                color: Colors.green, fontWeight: FontWeight.w600, fontSize: 13),
            softWrap: true,
          ),
        ],
      );
    }
  }
}
