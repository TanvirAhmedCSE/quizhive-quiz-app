import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:quiz_app/screens/analytics_screen.dart';
import 'package:quiz_app/screens/home_screen.dart';
import '../data/firebase_service.dart';
import '../data/hive_service.dart';
import 'categories_screen.dart';

class RankingsScreen extends StatefulWidget {
  const RankingsScreen({super.key});

  @override
  State<RankingsScreen> createState() => _RankingsScreenState();
}

class _RankingsScreenState extends State<RankingsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  static const Color _primaryBlue = Color(0xFF1A3A6B);
  static const Color _accentBlue = Color(0xFF2D5BE3);
  static const Color _bgColor = Color(0xFFE8EDF5);

  bool _isLoading = true;
  String? _error;

  List<Map<String, dynamic>> _allAnalytics = [];
  Map<String, Map<String, dynamic>> _userProfiles = {};

  // Computed rankings
  List<_RankEntry> _topScorers = [];
  List<_RankEntry> _highestAccuracy = [];
  List<_RankEntry> _brainScores = [];
  List<_RankEntry> _fastestPlayers = [];
  List<_RankEntry> _hardModeKings = [];
  List<_RankEntry> _perfectScores = [];
  List<_RankEntry> _dailyStreak = [];
  List<_RankEntry> _mostActiveToday = [];
  List<_RankEntry> _weeklyChampion = [];

  // Category experts: categoryId -> list
  Map<String, List<_RankEntry>> _categoryExperts = {};
  List<String> _categoryNames = [];
  String? _selectedCategory;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final analytics = await FirebaseService.getAllAnalytics();
      final profiles = await FirebaseService.getAllUserProfiles();
      _allAnalytics = analytics;
      _userProfiles = profiles;
      _computeRankings();
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
      return;
    }
    setState(() => _isLoading = false);
  }

  void _computeRankings() {
    final entries = _allAnalytics.map((a) {
      final uid = a['uid'] as String? ?? '';
      final profile = _userProfiles[uid] ?? {};
      final name = (a['name'] as String?)?.isNotEmpty == true
          ? a['name'] as String
          : (profile['name'] as String? ?? 'Unknown');
      final username = (a['username'] as String?)?.isNotEmpty == true
          ? a['username'] as String
          : (profile['username'] as String? ?? '?');
      final avatarPath = (a['avatarPath'] as String?)?.isNotEmpty == true
          ? a['avatarPath'] as String
          : (profile['avatarPath'] as String? ??
              'assets/images/avatar_null_profile_picture.png');
      return _RawEntry(
        uid: uid,
        name: name,
        username: username,
        avatarPath: avatarPath,
        data: a,
      );
    }).toList();

    _topScorers = _rank(entries,
        value: (e) => (e.data['totalScore'] as int? ?? 0).toDouble(),
        label: (e) => '${e.data['totalScore'] ?? 0} pts');

    _highestAccuracy = _rank(
      entries
          .where((e) => (e.data['totalAnswered'] as int? ?? 0) >= 5)
          .toList(),
      value: (e) => (e.data['overallAccuracy'] as num? ?? 0).toDouble(),
      label: (e) {
        final acc = (e.data['overallAccuracy'] as num? ?? 0) * 100;
        return '${acc.toStringAsFixed(1)}%';
      },
    );

    _brainScores = _rank(entries,
        value: (e) => (e.data['brainScore'] as int? ?? 0).toDouble(),
        label: (e) => '${e.data['brainScore'] ?? 0}/100');

    // Fastest player: most completed quizzes with good accuracy in fewest days
    _fastestPlayers = _rank(
      entries,
      value: (e) {
        final completed = e.data['goodAccuracyCompleted'] as int? ?? 0;
        final activities = e.data['activities'] as List<dynamic>? ?? [];
        if (activities.isEmpty || completed == 0) return 0.0;
        final timestamps = activities
            .map((a) => (a['timestampMs'] as int? ?? 0))
            .where((t) => t > 0)
            .toList()
          ..sort();
        if (timestamps.length < 2) return completed.toDouble();
        final spanDays = (timestamps.last - timestamps.first) /
            (1000 * 60 * 60 * 24).toDouble();
        final rate = spanDays > 0 ? completed / spanDays : completed.toDouble();
        return rate;
      },
      label: (e) => '${e.data['goodAccuracyCompleted'] ?? 0} quizzes',
    );

    _hardModeKings = _rank(
      entries.where((e) => (e.data['hardTotal'] as int? ?? 0) >= 5).toList(),
      value: (e) => (e.data['hardModeAccuracy'] as num? ?? 0).toDouble(),
      label: (e) {
        final acc = (e.data['hardModeAccuracy'] as num? ?? 0) * 100;
        return '${e.data['hardCorrect'] ?? 0}/${e.data['hardTotal'] ?? 0} (${acc.toStringAsFixed(0)}%)';
      },
    );

    _perfectScores = _rank(entries,
        value: (e) => (e.data['perfectScores'] as int? ?? 0).toDouble(),
        label: (e) => '${e.data['perfectScores'] ?? 0} perfect');

    _dailyStreak = _rank(entries,
        value: (e) => (e.data['currentStreak'] as int? ?? 0).toDouble(),
        label: (e) => '${e.data['currentStreak'] ?? 0} days');

    _mostActiveToday = _rank(entries,
        value: (e) => (e.data['todayQuizCount'] as int? ?? 0).toDouble(),
        label: (e) => '${e.data['todayQuizCount'] ?? 0} today');

    _weeklyChampion = _rank(entries,
        value: (e) => (e.data['weeklyScore'] as int? ?? 0).toDouble(),
        label: (e) => '${e.data['weeklyScore'] ?? 0} pts this week');

    // Category experts
    final categoryMap = <String, List<_RankEntry>>{};
    final categoryNameMap = <String, String>{};

    for (final e in entries) {
      final catStats = e.data['categoryStats'] as Map<String, dynamic>? ?? {};
      for (final catId in catStats.keys) {
        final stat = catStats[catId] as Map<String, dynamic>? ?? {};
        if (!stat['isCompleted'] == true) continue;
        final catName = stat['categoryName'] as String? ?? catId;
        categoryNameMap[catId] = catName;

        final acc = stat['total'] != null && (stat['total'] as int) > 0
            ? (stat['correct'] as int? ?? 0) / (stat['total'] as int)
            : 0.0;

        categoryMap.putIfAbsent(catId, () => []).add(
              _RankEntry(
                uid: e.uid,
                name: e.name,
                username: e.username,
                avatarPath: e.avatarPath,
                value: acc,
                label:
                    '${(acc * 100).toStringAsFixed(0)}% (${stat['correct'] ?? 0}/${stat['total'] ?? 0})',
                rank: 0,
              ),
            );
      }
    }

    _categoryExperts = {};
    for (final catId in categoryMap.keys) {
      final list = categoryMap[catId]!;
      list.sort((a, b) => b.value.compareTo(a.value));
      for (int i = 0; i < list.length; i++) {
        list[i] = list[i].copyWith(rank: i + 1);
      }
      _categoryExperts[catId] = list.take(10).toList();
    }

    _categoryNames = categoryNameMap.keys.toList()
      ..sort((a, b) =>
          (categoryNameMap[a] ?? a).compareTo(categoryNameMap[b] ?? b));
    _selectedCategory = _categoryNames.isNotEmpty ? _categoryNames.first : null;
  }

  List<_RankEntry> _rank(
    List<_RawEntry> entries, {
    required double Function(_RawEntry) value,
    required String Function(_RawEntry) label,
  }) {
    final list = entries.map((e) {
      return _RankEntry(
        uid: e.uid,
        name: e.name,
        username: e.username,
        avatarPath: e.avatarPath,
        value: value(e),
        label: label(e),
        rank: 0,
      );
    }).toList();
    list.sort((a, b) => b.value.compareTo(a.value));
    final result = <_RankEntry>[];
    for (int i = 0; i < math.min(list.length, 10); i++) {
      if (list[i].value > 0) {
        result.add(list[i].copyWith(rank: i + 1));
      }
    }
    return result;
  }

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
              child: _isLoading
                  ? _buildLoading()
                  : _error != null
                      ? _buildError()
                      : TabBarView(
                          controller: _tabController,
                          children: [
                            _buildTopTab(),
                            _buildPerformanceTab(),
                            _buildActivityTab(),
                            _buildCategoryTab(),
                          ],
                        ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNav(context),
    );
  }

  Widget _buildLoading() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: Color(0xFF2D5BE3)),
          SizedBox(height: 16),
          Text('Loading rankings...',
              style: TextStyle(color: Colors.grey, fontSize: 14)),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.wifi_off, size: 48, color: Colors.grey),
            const SizedBox(height: 16),
            const Text('Could not load rankings',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Colors.grey)),
            const SizedBox(height: 8),
            Text(_error ?? '',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey, fontSize: 12)),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _accentBlue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ),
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
            child: const Icon(Icons.leaderboard, color: _accentBlue, size: 22),
          ),
          const SizedBox(width: 10),
          const Text(
            'Rankings',
            style: TextStyle(
                fontWeight: FontWeight.bold, fontSize: 20, color: _primaryBlue),
          ),
          const Spacer(),
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.grey),
            onPressed: _load,
            tooltip: 'Refresh',
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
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
        labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
        unselectedLabelStyle:
            const TextStyle(fontWeight: FontWeight.w500, fontSize: 11),
        tabs: const [
          Tab(text: '🏆 Top'),
          Tab(text: '⚡ Perf.'),
          Tab(text: '📅 Activity'),
          Tab(text: '🎯 Expert'),
        ],
      ),
    );
  }

  //  Tab contents

  Widget _buildTopTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
      physics: const BouncingScrollPhysics(),
      children: [
        _RankSection(
          title: '🏆 Top Scorers',
          subtitle: 'Total quiz score',
          entries: _topScorers,
          color: const Color(0xFF2D5BE3),
          icon: Icons.diamond_outlined,
        ),
        const SizedBox(height: 16),
        _RankSection(
          title: '🎯 Highest Accuracy',
          subtitle: 'Overall correct answer rate (min. 5 answered)',
          entries: _highestAccuracy,
          color: const Color(0xFF43A047),
          icon: Icons.gps_fixed,
        ),
        const SizedBox(height: 16),
        _RankSection(
          title: '🧠 Brain Score',
          subtitle: 'Accuracy × coverage × hard-mode bonus',
          entries: _brainScores,
          color: const Color(0xFF9C27B0),
          icon: Icons.psychology_outlined,
        ),
      ],
    );
  }

  Widget _buildPerformanceTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
      physics: const BouncingScrollPhysics(),
      children: [
        _RankSection(
          title: '⚡ Fastest Player',
          subtitle: 'Most quizzes (≥70% accuracy) per day',
          entries: _fastestPlayers,
          color: const Color(0xFFFF7043),
          icon: Icons.bolt,
        ),
        const SizedBox(height: 16),
        _RankSection(
          title: '👑 Hard Mode King',
          subtitle: 'Best accuracy on Hard difficulty (min. 5 hard Qs)',
          entries: _hardModeKings,
          color: const Color(0xFFE53935),
          icon: Icons.whatshot,
        ),
        const SizedBox(height: 16),
        _RankSection(
          title: '💯 Perfect Scores',
          subtitle: 'Most completed quizzes with 100% accuracy',
          entries: _perfectScores,
          color: const Color(0xFF00897B),
          icon: Icons.stars,
        ),
      ],
    );
  }

  Widget _buildActivityTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
      physics: const BouncingScrollPhysics(),
      children: [
        _RankSection(
          title: '🔥 Daily Streak',
          subtitle: 'Most consecutive active days',
          entries: _dailyStreak,
          color: const Color(0xFFE91E63),
          icon: Icons.local_fire_department,
        ),
        const SizedBox(height: 16),
        _RankSection(
          title: '📊 Most Active Today',
          subtitle: 'Quizzes completed today',
          entries: _mostActiveToday,
          color: const Color(0xFF3949AB),
          icon: Icons.today,
        ),
        const SizedBox(height: 16),
        _RankSection(
          title: '🏅 Weekly Champion',
          subtitle: 'Highest score this week',
          entries: _weeklyChampion,
          color: const Color(0xFFFF9800),
          icon: Icons.emoji_events,
        ),
      ],
    );
  }

  Widget _buildCategoryTab() {
    if (_categoryNames.isEmpty) {
      return const Center(
        child:
            Text('No category data yet', style: TextStyle(color: Colors.grey)),
      );
    }

    return Column(
      children: [
        // Category selector chips
        SizedBox(
          height: 50,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            itemCount: _categoryNames.length,
            itemBuilder: (_, i) {
              final catId = _categoryNames[i];
              final catData = _allAnalytics.expand((a) {
                final cs = a['categoryStats'] as Map<String, dynamic>? ?? {};
                return cs.entries
                    .where((e) => e.key == catId)
                    .map((e) => e.value as Map<String, dynamic>);
              }).firstOrNull;
              final catName = catData?['categoryName'] as String? ?? catId;
              final isSelected = _selectedCategory == catId;

              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () => setState(() => _selectedCategory = catId),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: isSelected ? _accentBlue : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected ? _accentBlue : Colors.grey.shade300,
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                  color: _accentBlue.withValues(alpha: 0.3),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2))
                            ]
                          : null,
                    ),
                    child: Text(
                      catName,
                      style: TextStyle(
                        color: isSelected ? Colors.white : Colors.grey,
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.w500,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),

        // Expert list for selected category
        Expanded(
          child: _selectedCategory == null
              ? const SizedBox.shrink()
              : Builder(builder: (context) {
                  final catData = _allAnalytics.expand((a) {
                    final cs =
                        a['categoryStats'] as Map<String, dynamic>? ?? {};
                    return cs.entries
                        .where((e) => e.key == _selectedCategory)
                        .map((e) => e.value as Map<String, dynamic>);
                  }).firstOrNull;
                  final catName =
                      catData?['categoryName'] as String? ?? _selectedCategory!;

                  final entries = _categoryExperts[_selectedCategory] ?? [];

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                    physics: const BouncingScrollPhysics(),
                    children: [
                      _RankSection(
                        title: '🎯 $catName Expert',
                        subtitle: 'Highest accuracy in $catName',
                        entries: entries,
                        color: _accentBlue,
                        icon: Icons.military_tech,
                      ),
                    ],
                  );
                }),
        ),
      ],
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
                      categories: HiveService.getCachedCategories(),
                    ),
                  ),
                ).then((_) {
                  if (mounted) setState(() {});
                }),
                child: const Icon(Icons.grid_view_outlined,
                    color: Colors.grey, size: 24),
              ),
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AnalyticsScreen(
                      categories: HiveService.getCachedCategories(),
                    ),
                  ),
                ),
                child:
                    const Icon(Icons.query_stats, color: Colors.grey, size: 26),
              ),
              const Icon(Icons.people, color: Color(0xFF2D5BE3), size: 26),
            ],
          ),
        ),
      ),
    );
  }
}

//  Data models

class _RawEntry {
  final String uid;
  final String name;
  final String username;
  final String avatarPath;
  final Map<String, dynamic> data;

  const _RawEntry({
    required this.uid,
    required this.name,
    required this.username,
    required this.avatarPath,
    required this.data,
  });
}

class _RankEntry {
  final String uid;
  final String name;
  final String username;
  final String avatarPath;
  final double value;
  final String label;
  final int rank;

  const _RankEntry({
    required this.uid,
    required this.name,
    required this.username,
    required this.avatarPath,
    required this.value,
    required this.label,
    required this.rank,
  });

  _RankEntry copyWith({int? rank}) => _RankEntry(
        uid: uid,
        name: name,
        username: username,
        avatarPath: avatarPath,
        value: value,
        label: label,
        rank: rank ?? this.rank,
      );
}

//  RankSection Widget

class _RankSection extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<_RankEntry> entries;
  final Color color;
  final IconData icon;

  const _RankSection({
    required this.title,
    required this.subtitle,
    required this.entries,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 3))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.06),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(18)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: Color(0xFF1A3A6B)),
                      ),
                      Text(
                        subtitle,
                        style:
                            const TextStyle(color: Colors.grey, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Top 3 podium if enough entries
          if (entries.length >= 3)
            _Podium(entries: entries.take(3).toList(), color: color),

          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: Text('No data yet',
                    style:
                        TextStyle(color: Colors.grey.shade400, fontSize: 13)),
              ),
            )
          else
            ...entries.map((e) => _RankTile(entry: e, color: color)),

          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

//  Podium Widget

class _Podium extends StatelessWidget {
  final List<_RankEntry> entries;
  final Color color;

  const _Podium({required this.entries, required this.color});

  @override
  Widget build(BuildContext context) {
    final heights = [100.0, 130.0, 80.0]; // 2nd, 1st, 3rd
    final order = [1, 0, 2]; // display order: 2nd, 1st, 3rd

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: order.map((idx) {
          if (idx >= entries.length) return const SizedBox(width: 90);
          final e = entries[idx];
          final podiumColor = idx == 0
              ? const Color(0xFFFFD700)
              : idx == 1
                  ? const Color(0xFFC0C0C0)
                  : const Color(0xFFCD7F32);

          return Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              // Crown for 1st
              if (idx == 0) const Text('👑', style: TextStyle(fontSize: 18)),

              // Avatar
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: podiumColor, width: 2.5),
                  boxShadow: [
                    BoxShadow(
                        color: podiumColor.withValues(alpha: 0.4),
                        blurRadius: 8,
                        offset: const Offset(0, 2))
                  ],
                ),
                child: ClipOval(
                  child: Image.asset(
                    e.avatarPath,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: color.withValues(alpha: 0.2),
                      child: Icon(Icons.person, color: color, size: 24),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                e.name,
                style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                    color: Color(0xFF1A3A6B)),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  e.label,
                  style: TextStyle(
                      color: color, fontSize: 9, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 4),

              // Podium block
              Container(
                width: 80,
                height: heights[idx == 0
                    ? 1
                    : idx == 1
                        ? 0
                        : 2],
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [podiumColor.withValues(alpha: 0.7), podiumColor],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(10)),
                ),
                child: Center(
                  child: Text(
                    idx == 0
                        ? '1st'
                        : idx == 1
                            ? '2nd'
                            : '3rd',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }
}

//  Rank Tile

class _RankTile extends StatelessWidget {
  final _RankEntry entry;
  final Color color;

  const _RankTile({required this.entry, required this.color});

  @override
  Widget build(BuildContext context) {
    final isTop3 = entry.rank <= 3;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isTop3 ? color.withValues(alpha: 0.05) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border:
            isTop3 ? Border.all(color: color.withValues(alpha: 0.15)) : null,
      ),
      child: Row(
        children: [
          // Rank badge
          SizedBox(
            width: 32,
            child: _RankBadge(rank: entry.rank, color: color),
          ),
          const SizedBox(width: 10),

          // Avatar
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                  color: color.withValues(alpha: isTop3 ? 0.5 : 0.2),
                  width: 1.5),
            ),
            child: ClipOval(
              child: Image.asset(
                entry.avatarPath,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: color.withValues(alpha: 0.15),
                  child: Icon(Icons.person, color: color, size: 20),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),

          // Name & username
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.name,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: Color(0xFF1A3A6B)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '@${entry.username}',
                  style: const TextStyle(color: Colors.grey, fontSize: 11),
                ),
              ],
            ),
          ),

          // Score/label badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: color.withValues(alpha: 0.25)),
            ),
            child: Text(
              entry.label,
              style: TextStyle(
                  color: color, fontWeight: FontWeight.bold, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}

//  Rank Badge

class _RankBadge extends StatelessWidget {
  final int rank;
  final Color color;

  const _RankBadge({required this.rank, required this.color});

  @override
  Widget build(BuildContext context) {
    if (rank == 1) {
      return const Text('🥇', style: TextStyle(fontSize: 22));
    } else if (rank == 2) {
      return const Text('🥈', style: TextStyle(fontSize: 22));
    } else if (rank == 3) {
      return const Text('🥉', style: TextStyle(fontSize: 22));
    }
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Text(
          '$rank',
          style: TextStyle(
              color: color, fontWeight: FontWeight.bold, fontSize: 12),
        ),
      ),
    );
  }
}

// Extension for firstOrNull
extension _IterableExt<T> on Iterable<T> {
  T? get firstOrNull {
    final iter = iterator;
    if (iter.moveNext()) return iter.current;
    return null;
  }
}
