import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/hive_service.dart';
import '../data/api_service.dart';
import '../models/quiz_models.dart';
import '../widgets/category_icon_painter.dart';
import '../data/firebase_service.dart';
import 'rankings_screen.dart';
import 'home_screen.dart';
import 'categories_screen.dart';

//  Entry point

class AnalyticsScreen extends StatefulWidget {
  final List<QuizCategory> categories;

  const AnalyticsScreen({super.key, required this.categories});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  static const Color _primaryBlue = Color(0xFF1A3A6B);
  static const Color _accentBlue = Color(0xFF2D5BE3);
  static const Color _bgColor = Color(0xFFE8EDF5);

  //  Computed analytics

  List<_CategoryStat> _stats = [];
  int _totalAnswered = 0;
  int _totalCorrect = 0;
  int _totalQuestions = 0;
  int _totalScore = 0;
  int _completedCategories = 0;
  int _inProgressCategories = 0;

  int _easyCorrect = 0, _easyTotal = 0;
  int _mediumCorrect = 0, _mediumTotal = 0;
  int _hardCorrect = 0, _hardTotal = 0;

  List<ActivityLog> _activities = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _compute();
    _syncToFirestore();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _compute() {
    _stats = [];
    _totalAnswered = 0;
    _totalCorrect = 0;
    _totalQuestions = 0;
    _completedCategories = 0;
    _inProgressCategories = 0;
    _easyCorrect = 0;
    _easyTotal = 0;
    _mediumCorrect = 0;
    _mediumTotal = 0;
    _hardCorrect = 0;
    _hardTotal = 0;
    _activities = HiveService.getActivityLog();

    final user = HiveService.getUser();
    _totalScore = user.totalScore;

    // Build a map of latest ActivityLog per category for quick lookup
    final latestActivityByCategory = <String, ActivityLog>{};
    for (final act in _activities) {
      final existing = latestActivityByCategory[act.categoryId];
      if (existing == null || act.timestampMs > existing.timestampMs) {
        latestActivityByCategory[act.categoryId] = act;
      }
    }

    for (final cat in widget.categories) {
      final progress = HiveService.getProgress(cat.id);
      if (progress == null) continue;

      final List<QuizQuestion> qList;
      if (progress.takenQuestionIds.isNotEmpty) {
        final idMap = {for (final q in cat.questions) q.id: q};
        qList = progress.takenQuestionIds
            .map((id) => idMap[id])
            .whereType<QuizQuestion>()
            .toList();
      } else {
        final taken = progress.takenTotal > 0
            ? progress.takenTotal
            : cat.questions.length;
        qList = cat.questions.length > taken
            ? cat.questions.sublist(0, taken)
            : List<QuizQuestion>.from(cat.questions);
      }

      int answered = 0, correct = 0;
      int eC = 0, eT = 0, mC = 0, mT = 0, hC = 0, hT = 0;
      int skipped = 0;

      //  Check if ActivityLog has precomputed difficulty data
      final latestAct = latestActivityByCategory[cat.id];
      final hasActivityBreakdown = latestAct != null &&
          (latestAct.easyTotal > 0 ||
              latestAct.mediumTotal > 0 ||
              latestAct.hardTotal > 0);

      if (hasActivityBreakdown) {
        // Use precomputed data from ActivityLog (accurate, from quiz_screen finish)
        eC = latestAct!.easyCorrect;
        eT = latestAct.easyTotal;
        mC = latestAct.mediumCorrect;
        mT = latestAct.mediumTotal;
        hC = latestAct.hardCorrect;
        hT = latestAct.hardTotal;
        correct = latestAct.score;
        answered = eT + mT + hT;
        // Skipped = total taken - answered
        final totalTaken =
            progress.takenTotal > 0 ? progress.takenTotal : qList.length;
        skipped = totalTaken - answered;
        if (skipped < 0) skipped = 0;
      } else {
        //  Fallback: compute from progress.answers
        // Used for local quizzes (takenQuestionIds available) or old entries.
        for (int i = 0; i < qList.length; i++) {
          final q = qList[i];
          final ans = progress.answers[i];
          final diff = q.difficulty.toLowerCase();

          if (ans != null && ans != -1) {
            answered++;
            final isCorrect = ans == q.correctIndex;
            if (isCorrect) {
              correct++;
              if (diff == 'easy')
                eC++;
              else if (diff == 'medium')
                mC++;
              else
                hC++;
            }
            if (diff == 'easy')
              eT++;
            else if (diff == 'medium')
              mT++;
            else
              hT++;
          } else if (progress.revealedIndices.contains(i)) {
            answered++;
            if (diff == 'easy')
              eT++;
            else if (diff == 'medium')
              mT++;
            else
              hT++;
          } else if (ans == -1) {
            skipped++;
          }
        }
      }

      _totalAnswered += answered;
      _totalCorrect += correct;
      _totalQuestions += qList.length;
      _easyCorrect += eC;
      _easyTotal += eT;
      _mediumCorrect += mC;
      _mediumTotal += mT;
      _hardCorrect += hC;
      _hardTotal += hT;

      if (progress.isCompleted)
        _completedCategories++;
      else
        _inProgressCategories++;

      _stats.add(_CategoryStat(
        category: cat,
        progress: progress,
        questions: qList,
        answered: answered,
        correct: correct,
        skipped: skipped,
        total: qList.length,
        easyCorrect: eC,
        easyTotal: eT,
        mediumCorrect: mC,
        mediumTotal: mT,
        hardCorrect: hC,
        hardTotal: hT,
      ));
    }

    _stats.sort((a, b) => b.accuracy.compareTo(a.accuracy));
  }

  Future<void> _syncToFirestore() async {
    final uid = FirebaseService.currentUid;
    if (uid == null) return;

    final user = HiveService.getUser();

    final categoryStats = <String, Map<String, dynamic>>{};
    for (final stat in _stats) {
      categoryStats[stat.category.id] = {
        'categoryId': stat.category.id,
        'categoryName': stat.category.name,
        'colorIndex': stat.category.colorIndex,
        'answered': stat.answered,
        'correct': stat.correct,
        'total': stat.total,
        'skipped': stat.skipped,
        'accuracy': stat.total > 0 ? stat.correct / stat.total : 0.0,
        'easyCorrect': stat.easyCorrect,
        'easyTotal': stat.easyTotal,
        'mediumCorrect': stat.mediumCorrect,
        'mediumTotal': stat.mediumTotal,
        'hardCorrect': stat.hardCorrect,
        'hardTotal': stat.hardTotal,
        'isCompleted': stat.progress.isCompleted,
      };
    }

    final activities = _activities
        .map((a) => {
              'categoryId': a.categoryId,
              'categoryName': a.categoryName,
              'colorIndex': a.colorIndex,
              'score': a.score,
              'total': a.total,
              'timestampMs': a.timestampMs,
              'accuracy': a.total > 0 ? a.score / a.total : 0.0,
              'dateKey': a.dateKey,
            })
        .toList();

    final streak = _computeStreak(_activities);
    final perfectScores = _stats
        .where((s) =>
            s.progress.isCompleted && s.correct == s.total && s.total > 0)
        .length;
    final goodAccuracyCompleted = _stats
        .where((s) =>
            s.progress.isCompleted && s.total > 0 && s.correct / s.total >= 0.7)
        .length;

    final data = {
      'uid': uid,
      'name': user.name,
      'username': user.userId,
      'avatarPath': user.effectiveAvatarPath,
      'totalScore': _totalScore,
      'totalAnswered': _totalAnswered,
      'totalCorrect': _totalCorrect,
      'totalQuestions': _totalQuestions,
      'completedCategories': _completedCategories,
      'inProgressCategories': _inProgressCategories,
      'overallAccuracy':
          _totalAnswered > 0 ? _totalCorrect / _totalAnswered : 0.0,
      'brainScore': _brainScore,
      'easyCorrect': _easyCorrect,
      'easyTotal': _easyTotal,
      'mediumCorrect': _mediumCorrect,
      'mediumTotal': _mediumTotal,
      'hardCorrect': _hardCorrect,
      'hardTotal': _hardTotal,
      'hardModeAccuracy': _hardTotal > 0 ? _hardCorrect / _hardTotal : 0.0,
      'perfectScores': perfectScores,
      'currentStreak': streak['current'] ?? 0,
      'longestStreak': streak['longest'] ?? 0,
      'lastActiveDate':
          activities.isNotEmpty ? activities.last['dateKey'] : null,
      'todayQuizCount': _countTodayQuizzes(_activities),
      'weeklyScore': _computeWeeklyScore(_activities),
      'goodAccuracyCompleted': goodAccuracyCompleted,
      'categoryStats': categoryStats,
      'activities': activities,
      'syncedAt': DateTime.now().millisecondsSinceEpoch,
    };

    try {
      await FirebaseService.saveAnalytics(uid: uid, data: data);
    } catch (e) {
      // ignore: avoid_print
      print('Analytics sync failed: $e');
    }
  }

  Map<String, int> _computeStreak(List<ActivityLog> activities) {
    if (activities.isEmpty) return {'current': 0, 'longest': 0};

    final days = activities.map((a) => a.dateKey).toSet().toList()..sort();

    int longest = 1, streak = 1;
    for (int i = 1; i < days.length; i++) {
      final prev = DateTime.parse(days[i - 1]);
      final curr = DateTime.parse(days[i]);
      if (curr.difference(prev).inDays == 1) {
        streak++;
        if (streak > longest) longest = streak;
      } else {
        streak = 1;
      }
    }

    // current streak counting back from today
    final today = DateTime.now();
    int current = 0;
    for (int i = days.length - 1; i >= 0; i--) {
      final expected = today.subtract(Duration(days: current));
      final eKey =
          '${expected.year}-${expected.month.toString().padLeft(2, '0')}-${expected.day.toString().padLeft(2, '0')}';
      if (days[i] == eKey) {
        current++;
      } else {
        break;
      }
    }

    return {'current': current, 'longest': longest};
  }

  int _countTodayQuizzes(List<ActivityLog> activities) {
    final today = DateTime.now();
    final todayKey =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    return activities.where((a) => a.dateKey == todayKey).length;
  }

  int _computeWeeklyScore(List<ActivityLog> activities) {
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    return activities
        .where((a) =>
            DateTime.fromMillisecondsSinceEpoch(a.timestampMs).isAfter(weekAgo))
        .fold(0, (sum, a) => sum + a.score);
  }

  //  Brain Score

  int get _brainScore {
    if (_totalQuestions == 0) return 0;
    double accuracy = _totalCorrect / math.max(_totalAnswered, 1);
    double coverage = _totalAnswered / math.max(_totalQuestions, 1);
    double hardBonus = _hardTotal > 0 ? (_hardCorrect / _hardTotal) * 0.2 : 0;
    double raw = accuracy * 0.6 + coverage * 0.25 + hardBonus;
    return (raw * 100).clamp(0, 100).round();
  }

  String get _brainLabel {
    final s = _brainScore;
    if (s >= 90) return 'Genius 🧠';
    if (s >= 75) return 'Expert 🌟';
    if (s >= 60) return 'Advanced 📚';
    if (s >= 45) return 'Intermediate 💡';
    if (s >= 25) return 'Learner 🌱';
    return 'Beginner 🐣';
  }

  Color get _brainColor {
    final s = _brainScore;
    if (s >= 75) return const Color(0xFF43A047);
    if (s >= 50) return const Color(0xFF2D5BE3);
    if (s >= 25) return const Color(0xFFFF7043);
    return const Color(0xFFE91E63);
  }

  int _pct(int part, int total) => total > 0 ? (part / total * 100).round() : 0;

  //  Build

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            _buildTabBar(),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _OverviewTab(screen: this),
                  _CategoriesTab(screen: this),
                  _ActivityTab(screen: this),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNav(context),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _accentBlue.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.query_stats, color: _accentBlue, size: 22),
          ),
          const SizedBox(width: 10),
          const Text(
            'Analytics',
            style: TextStyle(
                fontWeight: FontWeight.bold, fontSize: 20, color: _primaryBlue),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _brainColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _brainColor.withValues(alpha: 0.3)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.psychology_outlined, color: _brainColor, size: 16),
                const SizedBox(width: 4),
                Text(
                  '$_brainScore',
                  style: TextStyle(
                      color: _brainColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 15),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: TabBar(
        controller: _tabController,
        labelColor: _accentBlue,
        unselectedLabelColor: Colors.grey,
        indicator: BoxDecoration(
          color: _accentBlue.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
        unselectedLabelStyle:
            const TextStyle(fontWeight: FontWeight.w500, fontSize: 12),
        tabs: const [
          Tab(text: 'Overview'),
          Tab(text: 'Categories'),
          Tab(text: 'Activity'),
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
              offset: const Offset(0, -2))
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
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CategoriesScreen(
                      categories: widget.categories,
                    ),
                  ),
                ).then((_) {
                  if (mounted) setState(() {});
                }),
                child: const Icon(Icons.grid_view_outlined,
                    color: Colors.grey, size: 24),
              ),
              const Icon(Icons.query_stats, color: Color(0xFF2D5BE3), size: 26),
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const RankingsScreen()),
                ),
                child: const Icon(Icons.people, color: Colors.grey, size: 26),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

//  Overview Tab

class _OverviewTab extends StatelessWidget {
  final _AnalyticsScreenState screen;
  const _OverviewTab({required this.screen});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
      physics: const BouncingScrollPhysics(),
      children: [
        _buildBrainCard(),
        const SizedBox(height: 14),
        _buildStatsRow(),
        const SizedBox(height: 14),
        _buildAccuracyCard(),
        const SizedBox(height: 14),
        _buildDifficultyCard(),
        const SizedBox(height: 14),
        _buildKnowledgeStrengthCard(),
        const SizedBox(height: 14),
        _buildTopCategoriesCard(),
      ],
    );
  }

  Widget _buildBrainCard() {
    final score = screen._brainScore;
    final label = screen._brainLabel;
    final color = screen._brainColor;

    return _Card(
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.psychology_outlined, color: color, size: 20),
              const SizedBox(width: 6),
              const Text('Brain Score',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: _AnalyticsScreenState._primaryBlue)),
              const Spacer(),
              Text(label,
                  style: TextStyle(
                      color: color, fontWeight: FontWeight.w600, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              SizedBox(
                width: 90,
                height: 90,
                child: CustomPaint(
                  painter: _RadialGaugePainter(
                    value: score / 100.0,
                    color: color,
                    trackColor: color.withValues(alpha: 0.12),
                    strokeWidth: 9,
                  ),
                  child: Center(
                    child: Text(
                      '$score',
                      style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.bold,
                          fontSize: 26),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _brainFactRow(
                        Icons.check_circle_outline,
                        'Accuracy',
                        '${screen._pct(screen._totalCorrect, screen._totalAnswered)}%',
                        color),
                    const SizedBox(height: 8),
                    _brainFactRow(
                        Icons.layers_outlined,
                        'Coverage',
                        '${screen._pct(screen._totalAnswered, screen._totalQuestions)}%',
                        _AnalyticsScreenState._accentBlue),
                    const SizedBox(height: 8),
                    _brainFactRow(
                        Icons.trending_up_outlined,
                        'Hard Mastery',
                        '${screen._pct(screen._hardCorrect, screen._hardTotal)}%',
                        const Color(0xFF9C27B0)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: score / 100.0,
              backgroundColor: color.withValues(alpha: 0.12),
              valueColor: AlwaysStoppedAnimation(color),
              minHeight: 8,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('0',
                  style: TextStyle(color: Colors.grey, fontSize: 11)),
              Text('$score / 100',
                  style: TextStyle(
                      color: color, fontSize: 11, fontWeight: FontWeight.w600)),
              const Text('100',
                  style: TextStyle(color: Colors.grey, fontSize: 11)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _brainFactRow(IconData icon, String label, String value, Color color) {
    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),
        const Spacer(),
        Text(value,
            style: TextStyle(
                color: color, fontWeight: FontWeight.bold, fontSize: 12)),
      ],
    );
  }

  Widget _buildStatsRow() {
    return Row(
      children: [
        Expanded(
          child: _MiniStatCard(
            icon: Icons.emoji_events_outlined,
            label: 'Total Score',
            value: '${screen._totalScore}',
            color: const Color(0xFFFF7043),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _MiniStatCard(
            icon: Icons.task_alt_outlined,
            label: 'Completed',
            value: '${screen._completedCategories}',
            color: const Color(0xFF43A047),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _MiniStatCard(
            icon: Icons.pending_outlined,
            label: 'In Progress',
            value: '${screen._inProgressCategories}',
            color: const Color(0xFF2D5BE3),
          ),
        ),
      ],
    );
  }

  Widget _buildAccuracyCard() {
    final correct = screen._totalCorrect;
    final wrong = screen._totalAnswered - correct;
    final unanswered = screen._totalQuestions - screen._totalAnswered;
    final total = screen._totalQuestions;

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardTitle(Icons.analytics_outlined, 'Overall Performance'),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _donutSegment('Correct', correct, total, const Color(0xFF43A047)),
              _donutSegment('Wrong', wrong, total, const Color(0xFFE44D26)),
              _donutSegment('Skipped', unanswered, total, Colors.grey.shade300),
            ],
          ),
          const SizedBox(height: 14),
          _segmentBar([
            _Segment('Correct', correct, const Color(0xFF43A047)),
            _Segment('Wrong', wrong, const Color(0xFFE44D26)),
            _Segment('Skipped', unanswered, Colors.grey.shade300),
          ], total),
          const SizedBox(height: 10),
          Text(
            'Out of $total total questions across ${screen._stats.length} attempted categories',
            style: const TextStyle(color: Colors.grey, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _donutSegment(String label, int count, int total, Color color) {
    final pct = total > 0 ? (count / total * 100).round() : 0;
    return Column(
      children: [
        SizedBox(
          width: 64,
          height: 64,
          child: CustomPaint(
            painter: _ArcPainter(
              percent: total > 0 ? count / total : 0,
              arcColor: color,
              trackColor: color.withValues(alpha: 0.1),
              strokeWidth: 7,
            ),
            child: Center(
              child: Text('$pct%',
                  style: TextStyle(
                      color: color, fontWeight: FontWeight.bold, fontSize: 12)),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 11)),
        Text('$count',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
      ],
    );
  }

  Widget _segmentBar(List<_Segment> segments, int total) {
    if (total == 0) return const SizedBox.shrink();
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Row(
        children: segments.map((s) {
          final flex = math.max(s.value, 0);
          if (flex == 0) return const SizedBox.shrink();
          return Expanded(
            flex: flex,
            child: Container(height: 10, color: s.color),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildDifficultyCard() {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardTitle(Icons.bar_chart_outlined, 'Difficulty Breakdown'),
          const SizedBox(height: 16),
          _diffRow('Easy', screen._easyCorrect, screen._easyTotal,
              const Color(0xFF43A047)),
          const SizedBox(height: 12),
          _diffRow('Medium', screen._mediumCorrect, screen._mediumTotal,
              const Color(0xFFFF7043)),
          const SizedBox(height: 12),
          _diffRow('Hard', screen._hardCorrect, screen._hardTotal,
              const Color(0xFFE44D26)),
        ],
      ),
    );
  }

  Widget _diffRow(String label, int correct, int total, Color color) {
    final pct = screen._pct(correct, total);
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 52,
          child: Text(label,
              style:
                  const TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: total > 0 ? correct / total : 0,
              backgroundColor: color.withValues(alpha: 0.12),
              valueColor: AlwaysStoppedAnimation(color),
              minHeight: 10,
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 62,
          child: Text('$correct/$total ($pct%)',
              style: TextStyle(
                  color: color, fontWeight: FontWeight.bold, fontSize: 11)),
        ),
      ],
    );
  }

  Widget _buildKnowledgeStrengthCard() {
    if (screen._stats.isEmpty) return const SizedBox.shrink();
    final sorted = List<_CategoryStat>.from(screen._stats)
      ..sort((a, b) => b.accuracy.compareTo(a.accuracy));
    final strengths = sorted.take(5).toList();
    final weaknesses = sorted.reversed.take(3).toList().reversed.toList();

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardTitle(Icons.insights_outlined, 'Knowledge Strength'),
          const SizedBox(height: 4),
          const Text('Your strongest and weakest topics',
              style: TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 14),
          const _SectionLabel(label: '💪 Strengths', color: Color(0xFF43A047)),
          const SizedBox(height: 8),
          ...strengths.map((s) => _strengthRow(s, isStrength: true)),
          const SizedBox(height: 10),
          const _SectionLabel(label: '🎯 Needs Work', color: Color(0xFFE44D26)),
          const SizedBox(height: 8),
          ...weaknesses.map((s) => _strengthRow(s, isStrength: false)),
        ],
      ),
    );
  }

  Widget _strengthRow(_CategoryStat stat, {required bool isStrength}) {
    final color =
        isStrength ? const Color(0xFF43A047) : const Color(0xFFE44D26);
    final pct = stat.accuracy;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          CategoryIconPainter.buildIcon(stat.category, 30),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(stat.category.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w500)),
                const SizedBox(height: 3),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: pct / 100,
                    backgroundColor: color.withValues(alpha: 0.1),
                    valueColor: AlwaysStoppedAnimation(color),
                    minHeight: 6,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text('$pct%',
              style: TextStyle(
                  color: color, fontWeight: FontWeight.bold, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildTopCategoriesCard() {
    if (screen._stats.isEmpty) return const SizedBox.shrink();
    final top = screen._stats.take(5).toList();

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardTitle(Icons.leaderboard_outlined, 'Top Performers'),
          const SizedBox(height: 14),
          ...top.asMap().entries.map((e) {
            final rank = e.key + 1;
            final stat = e.value;
            final color = Color(
                CategoryColorPalette.colorValue(stat.category.colorIndex));
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: rank == 1
                          ? const Color(0xFFFFD700).withValues(alpha: 0.15)
                          : rank == 2
                              ? Colors.grey.shade200
                              : const Color(0xFFCD7F32).withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$rank',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: rank == 1
                              ? const Color(0xFFD4A017)
                              : Colors.grey.shade600),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CategoryIconPainter.buildIcon(stat.category, 34),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(stat.category.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w500)),
                  ),
                  Text('${stat.correct}/${stat.total}',
                      style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.bold,
                          fontSize: 12)),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text('${stat.accuracy}%',
                        style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.bold,
                            fontSize: 11)),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _cardTitle(IconData icon, String title) {
    return Row(
      children: [
        Icon(icon, color: _AnalyticsScreenState._accentBlue, size: 18),
        const SizedBox(width: 7),
        Text(title,
            style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: _AnalyticsScreenState._primaryBlue)),
      ],
    );
  }
}

//  Categories Tab

class _CategoriesTab extends StatelessWidget {
  final _AnalyticsScreenState screen;
  const _CategoriesTab({required this.screen});

  @override
  Widget build(BuildContext context) {
    if (screen._stats.isEmpty) {
      return const _EmptyState(
        icon: Icons.category_outlined,
        message: 'No quiz results yet.',
        sub: 'Complete a quiz to see category analytics.',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
      physics: const BouncingScrollPhysics(),
      itemCount: screen._stats.length,
      itemBuilder: (context, index) =>
          _CategoryDetailCard(stat: screen._stats[index]),
    );
  }
}

class _CategoryDetailCard extends StatelessWidget {
  final _CategoryStat stat;
  const _CategoryDetailCard({required this.stat});

  @override
  Widget build(BuildContext context) {
    final color =
        Color(CategoryColorPalette.colorValue(stat.category.colorIndex));
    final accuracy = stat.accuracy;
    final isCompleted = stat.progress.isCompleted;

    return _Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CategoryIconPainter.buildIcon(stat.category, 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(stat.category.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: isCompleted
                                ? const Color(0xFF43A047)
                                    .withValues(alpha: 0.12)
                                : Colors.orange.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isCompleted ? 'Completed' : 'In Progress',
                            style: TextStyle(
                                color: isCompleted
                                    ? const Color(0xFF43A047)
                                    : Colors.orange,
                                fontSize: 10,
                                fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text('${stat.total} Qs taken',
                            style: const TextStyle(
                                color: Colors.grey, fontSize: 11)),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 56,
                height: 56,
                child: CustomPaint(
                  painter: _ArcPainter(
                    percent: accuracy / 100,
                    arcColor: color,
                    trackColor: color.withValues(alpha: 0.1),
                    strokeWidth: 5,
                  ),
                  child: Center(
                    child: Text('$accuracy%',
                        style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.bold,
                            fontSize: 11)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _statRowBar(
              'Correct', stat.correct, stat.total, const Color(0xFF43A047)),
          const SizedBox(height: 6),
          _statRowBar('Wrong', stat.answered - stat.correct, stat.total,
              const Color(0xFFE44D26)),
          const SizedBox(height: 6),
          _statRowBar(
              'Skipped', stat.skipped, stat.total, Colors.grey.shade400),
          const SizedBox(height: 12),
          Row(
            children: [
              _diffChip('Easy', stat.easyCorrect, stat.easyTotal,
                  const Color(0xFF43A047)),
              const SizedBox(width: 6),
              _diffChip('Med', stat.mediumCorrect, stat.mediumTotal,
                  const Color(0xFFFF7043)),
              const SizedBox(width: 6),
              _diffChip('Hard', stat.hardCorrect, stat.hardTotal,
                  const Color(0xFFE44D26)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statRowBar(String label, int value, int total, Color color) {
    return Row(
      children: [
        SizedBox(
          width: 52,
          child: Text(label,
              style: const TextStyle(color: Colors.grey, fontSize: 11)),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: total > 0 ? value / total : 0,
              backgroundColor: color.withValues(alpha: 0.08),
              valueColor: AlwaysStoppedAnimation(color),
              minHeight: 7,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text('$value',
            style: TextStyle(
                color: color, fontWeight: FontWeight.bold, fontSize: 12)),
      ],
    );
  }

  Widget _diffChip(String label, int correct, int total, Color color) {
    final pct = total > 0 ? (correct / total * 100).round() : 0;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Text(label,
                style: TextStyle(
                    color: color, fontSize: 10, fontWeight: FontWeight.w600)),
            Text('$correct/$total',
                style:
                    const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
            Text('$pct%', style: TextStyle(color: color, fontSize: 10)),
          ],
        ),
      ),
    );
  }
}

//  Activity Tab

class _ActivityTab extends StatelessWidget {
  final _AnalyticsScreenState screen;
  const _ActivityTab({required this.screen});

  @override
  Widget build(BuildContext context) {
    final activities = screen._activities;

    if (activities.isEmpty) {
      return const _EmptyState(
        icon: Icons.timeline_outlined,
        message: 'No activity recorded yet.',
        sub: 'Complete quizzes to see your progress timeline.',
      );
    }

    // Group by date key
    final Map<String, List<ActivityLog>> byDate = {};
    for (final a in activities.reversed) {
      byDate.putIfAbsent(a.dateKey, () => []).add(a);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
      physics: const BouncingScrollPhysics(),
      children: [
        _buildProgressGraph(activities),
        const SizedBox(height: 14),
        _buildScoreTimeline(activities),
        const SizedBox(height: 14),
        ...byDate.entries.map((e) => _buildDayGroup(e.key, e.value)),
      ],
    );
  }

  Widget _buildProgressGraph(List<ActivityLog> activities) {
    final recent = activities.length > 10
        ? activities.sublist(activities.length - 10)
        : activities;

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.show_chart,
                  color: _AnalyticsScreenState._accentBlue, size: 18),
              SizedBox(width: 7),
              Text('Score Trend',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: _AnalyticsScreenState._primaryBlue)),
            ],
          ),
          const SizedBox(height: 4),
          const Text('Last 10 quiz results',
              style: TextStyle(color: Colors.grey, fontSize: 11)),
          const SizedBox(height: 16),
          SizedBox(
            height: 120,
            child: CustomPaint(
              painter: _BarChartPainter(entries: recent),
              size: const Size(double.infinity, 120),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: recent.map((a) {
              return Expanded(
                child: Text(
                  a.shortLabel,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.grey, fontSize: 7),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildScoreTimeline(List<ActivityLog> activities) {
    int cumulative = 0;
    final points = <_ScorePoint>[];
    for (final a in activities) {
      cumulative += a.score;
      points.add(_ScorePoint(a.dateKey, cumulative));
    }
    final recent =
        points.length > 10 ? points.sublist(points.length - 10) : points;

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.timeline,
                  color: _AnalyticsScreenState._accentBlue, size: 18),
              SizedBox(width: 7),
              Text('Cumulative Score',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: _AnalyticsScreenState._primaryBlue)),
            ],
          ),
          const SizedBox(height: 4),
          const Text('Your score growth over time',
              style: TextStyle(color: Colors.grey, fontSize: 11)),
          const SizedBox(height: 16),
          SizedBox(
            height: 110,
            child: CustomPaint(
              painter: _LineChartPainter(points: recent),
              size: const Size(double.infinity, 110),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayGroup(String dateKey, List<ActivityLog> entries) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: _AnalyticsScreenState._accentBlue,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                dateKey,
                style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: _AnalyticsScreenState._primaryBlue),
              ),
            ],
          ),
        ),
        ...entries.map((a) => _buildActivityTile(a)),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildActivityTile(ActivityLog entry) {
    final color = Color(CategoryColorPalette.colorValue(entry.colorIndex));
    final accuracy =
        entry.total > 0 ? (entry.score / entry.total * 100).round() : 0;

    return Container(
      margin: const EdgeInsets.only(left: 16, bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 6,
              offset: const Offset(0, 2))
        ],
        border: Border(left: BorderSide(color: color, width: 3)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.categoryName,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 3),
                Text(entry.timeStr,
                    style: const TextStyle(color: Colors.grey, fontSize: 11)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${entry.score}/${entry.total}',
                  style: TextStyle(
                      color: color, fontWeight: FontWeight.bold, fontSize: 14)),
              Text('$accuracy%', style: TextStyle(color: color, fontSize: 11)),
            ],
          ),
        ],
      ),
    );
  }
}

//  Shared Widgets

class _Card extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry margin;

  const _Card({required this.child, this.margin = EdgeInsets.zero});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 3))
        ],
      ),
      child: child,
    );
  }
}

class _MiniStatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _MiniStatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(height: 8),
          Text(value,
              style: TextStyle(
                  color: color, fontWeight: FontWeight.bold, fontSize: 18)),
          const SizedBox(height: 2),
          Text(label,
              style: const TextStyle(color: Colors.grey, fontSize: 10),
              textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;
  final Color color;

  const _SectionLabel({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label,
          style: TextStyle(
              color: color, fontWeight: FontWeight.bold, fontSize: 12)),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final String sub;

  const _EmptyState(
      {required this.icon, required this.message, required this.sub});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 56, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text(message,
                style: const TextStyle(
                    color: Colors.grey,
                    fontWeight: FontWeight.bold,
                    fontSize: 15)),
            const SizedBox(height: 6),
            Text(sub,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

//  Data Models

class _CategoryStat {
  final QuizCategory category;
  final QuizProgress progress;
  final List<QuizQuestion> questions;
  final int answered;
  final int correct;
  final int skipped;
  final int total;
  final int easyCorrect, easyTotal;
  final int mediumCorrect, mediumTotal;
  final int hardCorrect, hardTotal;

  const _CategoryStat({
    required this.category,
    required this.progress,
    required this.questions,
    required this.answered,
    required this.correct,
    required this.skipped,
    required this.total,
    required this.easyCorrect,
    required this.easyTotal,
    required this.mediumCorrect,
    required this.mediumTotal,
    required this.hardCorrect,
    required this.hardTotal,
  });

  int get accuracy => total > 0 ? (correct / total * 100).round() : 0;
}

class _Segment {
  final String label;
  final int value;
  final Color color;
  const _Segment(this.label, this.value, this.color);
}

class _ScorePoint {
  final String date;
  final int cumulative;
  const _ScorePoint(this.date, this.cumulative);
}

//  Custom Painters

class _RadialGaugePainter extends CustomPainter {
  final double value;
  final Color color;
  final Color trackColor;
  final double strokeWidth;

  const _RadialGaugePainter({
    required this.value,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = trackColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round);

    if (value <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * value.clamp(0, 1),
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RadialGaugePainter old) =>
      old.value != value || old.color != color;
}

class _ArcPainter extends CustomPainter {
  final double percent;
  final Color arcColor;
  final Color trackColor;
  final double strokeWidth;

  const _ArcPainter({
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
          ..strokeCap = StrokeCap.round);

    if (percent <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * percent.clamp(0, 1),
      false,
      Paint()
        ..color = arcColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.percent != percent || old.arcColor != arcColor;
}

class _BarChartPainter extends CustomPainter {
  final List<ActivityLog> entries;
  const _BarChartPainter({required this.entries});

  @override
  void paint(Canvas canvas, Size size) {
    if (entries.isEmpty) return;
    final maxVal = entries.fold(0, (m, e) => math.max(m, e.total));
    if (maxVal == 0) return;

    final barW = size.width / (entries.length * 2);
    final gap = barW;
    final maxH = size.height - 14;

    for (int i = 0; i < entries.length; i++) {
      final e = entries[i];
      final x = i * (barW + gap) + gap / 2;
      final color = Color(CategoryColorPalette.colorValue(e.colorIndex));

      final totalH = (e.total / maxVal) * maxH;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, size.height - totalH - 14, barW, totalH),
          const Radius.circular(3),
        ),
        Paint()..color = color.withValues(alpha: 0.2),
      );

      final correctH = (e.score / maxVal) * maxH;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, size.height - correctH - 14, barW, correctH),
          const Radius.circular(3),
        ),
        Paint()..color = color,
      );

      final tp = TextPainter(
        text: TextSpan(
          text: '${e.score}',
          style:
              TextStyle(color: color, fontSize: 8, fontWeight: FontWeight.bold),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas,
          Offset(x + barW / 2 - tp.width / 2, size.height - correctH - 24));
    }
  }

  @override
  bool shouldRepaint(_BarChartPainter old) => old.entries != entries;
}

class _LineChartPainter extends CustomPainter {
  final List<_ScorePoint> points;
  const _LineChartPainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final maxVal = points.fold(0, (m, p) => math.max(m, p.cumulative));
    if (maxVal == 0) return;

    final stepX = size.width / (points.length - 1);
    final maxH = size.height - 20;

    final linePaint = Paint()
      ..color = _AnalyticsScreenState._accentBlue
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final fillPaint = Paint()
      ..color = _AnalyticsScreenState._accentBlue.withValues(alpha: 0.1)
      ..style = PaintingStyle.fill;

    final path = Path();
    final fillPath = Path();

    for (int i = 0; i < points.length; i++) {
      final x = i * stepX;
      final y = size.height - 10 - (points[i].cumulative / maxVal) * maxH;
      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, size.height - 10);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }
    fillPath.lineTo((points.length - 1) * stepX, size.height - 10);
    fillPath.close();

    canvas.drawPath(fillPath, fillPaint);
    canvas.drawPath(path, linePaint);

    for (int i = 0; i < points.length; i++) {
      final x = i * stepX;
      final y = size.height - 10 - (points[i].cumulative / maxVal) * maxH;
      canvas.drawCircle(Offset(x, y), 3.5,
          Paint()..color = _AnalyticsScreenState._accentBlue);
      canvas.drawCircle(Offset(x, y), 2, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_LineChartPainter old) => old.points != points;
}
