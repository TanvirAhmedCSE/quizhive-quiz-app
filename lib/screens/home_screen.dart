import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_sliders/sliders.dart';
import '../data/api_service.dart';
import '../utils/app_loading_state.dart';
import '../data/hive_service.dart';
import '../data/firebase_service.dart';
import '../models/quiz_models.dart';
import '../widgets/category_icon_widget.dart';
import '../widgets/recent_activity_card.dart';
import 'quiz_screen.dart';
import 'analytics_screen.dart';
import 'rankings_screen.dart';
import 'categories_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

final RouteObserver<ModalRoute<void>> homeRouteObserver =
    RouteObserver<ModalRoute<void>>();

class _HomeScreenState extends State<HomeScreen> with RouteAware {
  final TextEditingController _searchController = TextEditingController();
  List<QuizCategory> _filteredCategories = [];
  bool _isSearching = false;

  final Color _primaryBlue = const Color(0xFF1A3A6B);
  final Color _accentBlue = const Color(0xFF2D5BE3);
  final Color _bgColor = const Color(0xFFE8EDF5);

  List<String> _recentOrder = [];

  bool _isRecentLoading = false;

  // Category loading state
  // _categories: categories loaded so far (grows as each one arrives)
  List<QuizCategory> _categories = [];
  // _isFetchingCategories: true while background fetch is in progress
  bool _isFetchingCategories = false;
  // _loadError: set if fetch completely fails
  String? _loadError;

  StreamSubscription? _categoryStreamSub;

  @override
  void initState() {
    super.initState();
    ;
    _recentOrder = HiveService.getRecentOrder();
    _searchController.addListener(_onSearchChanged);
    _loadCategories();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    homeRouteObserver.subscribe(this, ModalRoute.of(context)!);
  }

  @override
  void didPopNext() {
    super.didPopNext();
    _refreshRecentActivity();
  }

  Future<void> _refreshRecentActivity() async {
    if (!mounted) return;
    setState(() => _isRecentLoading = true);
    await Future.microtask(() {
      _recentOrder = HiveService.getRecentOrder();
    });
    if (mounted) setState(() => _isRecentLoading = false);
  }

  Future<void> _loadCategories({bool forceRefresh = false}) async {
    // STEP 1: Cache check — show cached instantly, no placeholders needed
    if (!forceRefresh && HiveService.hasCachedCategories()) {
      final cached = HiveService.getCachedCategories();
      if (mounted) {
        setState(() {
          _categories = cached;
          _isFetchingCategories = false;
          _loadError = null;
        });
      }
      return;
    }

    // STEP 2: Check if background loading is already in progress
    // (started from a previous screen or a concurrent call)
    if (!forceRefresh && AppLoadingState.instance.isLoading) {
      setState(() {
        _isFetchingCategories = true;
        _loadError = null;
      });
      _subscribeToStream();

      await AppLoadingState.instance.waitUntilDone();
      _categoryStreamSub?.cancel();

      if (!mounted) return;

      // After done: pick up final cached result
      if (HiveService.hasCachedCategories()) {
        final cached = HiveService.getCachedCategories();
        if (mounted) {
          final totalQ = cached.fold(0, (sum, c) => sum + c.questions.length);
          setState(() {
            _categories = cached;
            _isFetchingCategories = false;
          });
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                      '✅ ${cached.length} categories, $totalQ questions saved!'),
                  duration: const Duration(seconds: 4),
                ),
              );
            }
          });
        }
        return;
      }

      if (mounted) {
        setState(() {
          _loadError = AppLoadingState.instance.error ??
              'Could not load questions. Please check your internet and retry.';
          _isFetchingCategories = false;
        });
      }
      return;
    }

    // STEP 3: Start fresh fetch now
    if (mounted) {
      setState(() {
        _isFetchingCategories = true;
        _loadError = null;
        if (forceRefresh) _categories = [];
      });
    }

    final loadFuture = _doFetch();
    AppLoadingState.instance.attachFuture(loadFuture);

    // Subscribe to stream for progressive UI updates
    _subscribeToStream();

    try {
      await loadFuture;
      _categoryStreamSub?.cancel();

      if (mounted) {
        final cached = HiveService.getCachedCategories();
        final totalQ = cached.fold(0, (sum, c) => sum + c.questions.length);
        setState(() {
          _categories = cached;
          _isFetchingCategories = false;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                    '${cached.length} categories, $totalQ questions saved!'),
                duration: const Duration(seconds: 4),
              ),
            );
          }
        });
      }
    } catch (e) {
      _categoryStreamSub?.cancel();
      if (mounted) {
        setState(() {
          _loadError = AppLoadingState.instance.error ?? e.toString();
          _isFetchingCategories = false;
        });
      }
    }
  }

  // Subscribe to the category stream so each category appears as it loads.
  void _subscribeToStream() {
    _categoryStreamSub?.cancel();
    final stream = AppLoadingState.instance.categoryStream;
    if (stream == null) return;
    _categoryStreamSub = stream.listen((cat) {
      if (mounted && cat is QuizCategory) {
        setState(() {
          // Replace if exists (re-fetch), otherwise add
          final idx = _categories.indexWhere((c) => c.id == cat.id);
          if (idx >= 0) {
            _categories[idx] = cat;
          } else {
            _categories.add(cat);
          }
        });
      }
    });
  }

  Future<void> _doFetch() async {
    final cats = await ApiService.fetchCategories(
      onCategoryLoaded: (cat) {
        AppLoadingState.instance.emitCategory(cat);
      },
    );
    await HiveService.saveCategories(cats);
  }

  @override
  void dispose() {
    homeRouteObserver.unsubscribe(this);
    _searchController.dispose();
    _categoryStreamSub?.cancel();
    super.dispose();
  }

  //  Helpers

  void _onSearchChanged() {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) {
      setState(() {
        _isSearching = false;
        _filteredCategories = [];
      });
    } else {
      setState(() {
        _isSearching = true;
        _filteredCategories = _categories
            .where((c) => c.name.toLowerCase().contains(query))
            .toList();
      });
    }
  }

  void _bumpToTop(String categoryId) {
    setState(() {
      _recentOrder.remove(categoryId);
      _recentOrder.insert(0, categoryId);
    });
    HiveService.saveRecentOrder(_recentOrder);
    // Also sync to Firebase so order survives reinstall
    final uid = FirebaseService.currentUid;
    if (uid != null) {
      FirebaseService.saveRecentOrder(uid: uid, order: _recentOrder)
          .catchError((e) => print('FB saveRecentOrder error: $e'));
    }
  }

  void _bumpToTopIfHasProgress(String categoryId) {
    final progress = HiveService.getProgress(categoryId);
    if (progress != null) {
      _bumpToTop(categoryId);
    }
  }

  List<QuizCategory> get _sortedCategories {
    final all = {for (final c in _categories) c.id: c};
    return _recentOrder.where(all.containsKey).map((id) => all[id]!).toList();
  }

  bool _showPlayIcon(String categoryId) {
    final progress = HiveService.getProgress(categoryId);
    if (progress == null) return false;
    return !progress.isCompleted;
  }

  String _getScoreText(String categoryId, int total) {
    final progress = HiveService.getProgress(categoryId);
    if (progress == null) return '0/$total';
    final taken = progress.takenTotal > 0 ? progress.takenTotal : total;
    return '${progress.score}/$taken';
  }

  int _getTakenTotal(String categoryId, int total) {
    final progress = HiveService.getProgress(categoryId);
    if (progress == null) return 0;
    return progress.takenTotal > 0 ? progress.takenTotal : 0;
  }

  //  Navigation

  void _navigateToQuiz(QuizCategory category) async {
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
        _recentOrder = HiveService.getRecentOrder();
        _recentOrder.remove(category.id);
        _recentOrder.insert(0, category.id);
        await HiveService.saveRecentOrder(_recentOrder);
      } else {
        _recentOrder = HiveService.getRecentOrder();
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
    ).then((_) async {
      if (mounted) {
        _recentOrder = HiveService.getRecentOrder();
        _recentOrder.remove(category.id);
        _recentOrder.insert(0, category.id);
        await HiveService.saveRecentOrder(_recentOrder);
        setState(() {});
      }
    });
  }

  //  Dialogs

  Future<String?> _showResumeDialog(QuizCategory category) async {
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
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

  Map<String, List<int>> _getDifficultyStats(
      QuizCategory category, QuizProgress progress) {
    final activityLogs = HiveService.getActivityLog();
    // Most recent activity for this category
    ActivityLog? latestActivity;
    for (final log in activityLogs.reversed) {
      if (log.categoryId == category.id) {
        latestActivity = log;
        break;
      }
    }

    // Use ActivityLog data if it has non-zero difficulty totals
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
        title: Text(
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
              // Only show "See My Answer Records" if progress was completed
              // locally this session (not restored from Firebase cloud).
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
      // Also delete from Firebase and clear cloud-restored flag
      final uid = FirebaseService.currentUid;
      if (uid != null) {
        FirebaseService.deleteCompletedProgress(
                uid: uid, categoryId: category.id)
            .catchError((e) => print('FB deleteCompletedProgress: $e'));
        FirebaseService.deleteActivitiesForCategory(
                uid: uid, categoryId: category.id)
            .catchError((e) => print('FB deleteActivities: $e'));
        // Update total score in Firebase
        final user = HiveService.getUser();
        FirebaseService.saveTotalScore(uid: uid, totalScore: user.totalScore)
            .catchError((e) => print('FB saveTotalScore: $e'));
      }
      // Remove cloud-restored flag so if user completes again, records will show
      HiveService.markLocallyCompleted(category.id);
      if (mounted) setState(() {});
      final selectedQuestions = await _showDifficultyDialog(category);
      if (selectedQuestions == null) return;
      await _goToQuiz(category, null, filteredQuestions: selectedQuestions);
      if (mounted) {
        _bumpToTopIfHasProgress(category.id);
        setState(() {
          _recentOrder = HiveService.getRecentOrder();
        });
      }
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

  //  Build

  @override
  Widget build(BuildContext context) {
    final user = HiveService.getUser();
    final sortedCategories = _sortedCategories;

    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: _primaryBlue,
                    child: ClipOval(
                      child: Image.asset(
                        user.effectiveAvatarPath,
                        width: 44,
                        height: 44,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return const Icon(Icons.person, color: Colors.white);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.name,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: _primaryBlue,
                        ),
                      ),
                      Text(
                        '@${user.userId}',
                        style:
                            const TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: _accentBlue,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.diamond_outlined,
                            color: Colors.white, size: 16),
                        const SizedBox(width: 5),
                        Text(
                          '${user.totalScore}',
                          style: const TextStyle(
                            color: Colors.white,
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
            Expanded(
              child: _loadError != null && _categories.isEmpty
                  ? _buildErrorState()
                  : SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            //  Banner
                            ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: Container(
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [_primaryBlue, _accentBlue],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                ),
                                child: Stack(
                                  children: [
                                    Positioned(
                                      right: 0,
                                      top: 0,
                                      bottom: 0,
                                      width: 430,
                                      child: Opacity(
                                        opacity: 0.18,
                                        child: Image.asset(
                                          'assets/images/banner-image.png',
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              const SizedBox.shrink(),
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                          18, 12, 20, 15),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          const Text(
                                            'Test Your Knowledge\nwith Quizzes',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 18,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          const Text(
                                            "You're looking for a playful way\nto learn new facts, our quizzes\nare designed to entertain and\neducate.",
                                            style: TextStyle(
                                                color: Colors.white70,
                                                fontSize: 11),
                                          ),
                                          const SizedBox(height: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 16, vertical: 7),
                                            decoration: BoxDecoration(
                                              color: Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              'Play Now',
                                              style: TextStyle(
                                                color: _primaryBlue,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 13,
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

                            const SizedBox(height: 16),

                            //  Search Bar
                            Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(14),
                                      boxShadow: [
                                        BoxShadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.05),
                                            blurRadius: 8,
                                            offset: const Offset(0, 2))
                                      ],
                                    ),
                                    child: TextField(
                                      controller: _searchController,
                                      decoration: const InputDecoration(
                                        hintText: 'Search',
                                        hintStyle:
                                            TextStyle(color: Colors.grey),
                                        suffixIcon: Icon(Icons.search,
                                            color: Colors.grey),
                                        border: InputBorder.none,
                                        contentPadding: EdgeInsets.symmetric(
                                            horizontal: 16, vertical: 14),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                GestureDetector(
                                  onTap: () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('FilterChip clicked'),
                                        duration: Duration(seconds: 1),
                                      ),
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(14.0),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(14),
                                      boxShadow: [
                                        BoxShadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.05),
                                            blurRadius: 8,
                                            offset: const Offset(0, 2))
                                      ],
                                    ),
                                    child: const Icon(Icons.tune,
                                        color: Colors.grey),
                                  ),
                                )
                              ],
                            ),

                            if (_isSearching) ...[
                              const SizedBox(height: 12),
                              if (_filteredCategories.isEmpty)
                                const Center(
                                  child: Padding(
                                    padding: EdgeInsets.all(16),
                                    child: Text('No categories found',
                                        style: TextStyle(color: Colors.grey)),
                                  ),
                                )
                              else
                                ...(_filteredCategories.map((cat) {
                                  return RecentActivityCard(
                                    category: cat,
                                    scoreText: _getScoreText(
                                        cat.id, cat.questions.length),
                                    showPlayIcon: _showPlayIcon(cat.id),
                                    takenTotal: _getTakenTotal(
                                        cat.id, cat.questions.length),
                                    onTap: () => _navigateToQuiz(cat),
                                  );
                                })),
                            ] else ...[
                              //  Categories
                              const SizedBox(height: 16),
                              const Text(
                                'Categories',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 17),
                              ),
                              const SizedBox(height: 12),
                              _buildCategoriesRow(),

                              //  Recent Activity
                              const SizedBox(height: 20),
                              const Text(
                                'Recent Activity',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 17),
                              ),
                              const SizedBox(height: 10),

                              if (_isRecentLoading)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 24),
                                  child: Center(
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2.5),
                                  ),
                                )
                              else if (sortedCategories.isEmpty)
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 32, horizontal: 16),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black
                                            .withValues(alpha: 0.04),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    children: [
                                      Icon(Icons.history,
                                          size: 40,
                                          color: Colors.grey.shade300),
                                      const SizedBox(height: 10),
                                      const Text(
                                        'No activities yet',
                                        style: TextStyle(
                                          color: Colors.grey,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      const Text(
                                        'Start a quiz to see your activity here',
                                        style: TextStyle(
                                            color: Colors.grey, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                )
                              else
                                ...sortedCategories.map((cat) {
                                  return RecentActivityCard(
                                    category: cat,
                                    scoreText: _getScoreText(
                                        cat.id, cat.questions.length),
                                    showPlayIcon: _showPlayIcon(cat.id),
                                    takenTotal: _getTakenTotal(
                                        cat.id, cat.questions.length),
                                    onTap: () => _navigateToQuiz(cat),
                                  );
                                }),

                              const SizedBox(height: 16),
                            ],
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  //  Categories horizontal row with loading placeholders

  Widget _buildCategoriesRow() {
    final total = ApiService.totalCategoryCount; // 24
    final loadedCount = _categories.length;
    // How many placeholders to show: remaining slots while fetching
    final placeholderCount = _isFetchingCategories ? (total - loadedCount) : 0;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(width: 4),
          // Loaded categories
          ..._categories.map((cat) {
            return Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GestureDetector(
                onTap: () => _navigateToQuiz(cat),
                child: CategoryIconWidget(category: cat),
              ),
            );
          }),
          // Grey loading placeholders for remaining slots
          ...List.generate(placeholderCount, (_) {
            return const Padding(
              padding: EdgeInsets.only(right: 12),
              child: _CategoryLoadingPlaceholder(),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.wifi_off, size: 48, color: Colors.grey),
            const SizedBox(height: 16),
            const Text(
              'Failed to load categories',
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Text(
              _loadError ?? '',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => _loadCategories(forceRefresh: true),
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2D5BE3),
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

  Widget _buildBottomNav() {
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
              _navItem(Icons.home_outlined, true, null),
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CategoriesScreen(
                      categories: _categories,
                      isLoadingMore: _isFetchingCategories,
                      totalExpected: ApiService.totalCategoryCount,
                    ),
                  ),
                ).then((_) {
                  if (mounted) setState(() {});
                }),
                child: const Icon(Icons.grid_view_outlined,
                    color: Colors.grey, size: 24),
              ),
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AnalyticsScreen(categories: _categories),
                    ),
                  ).then((_) {
                    if (mounted) setState(() {});
                  });
                },
                child:
                    const Icon(Icons.query_stats, color: Colors.grey, size: 26),
              ),
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const RankingsScreen()),
                  ).then((_) {
                    if (mounted) setState(() {});
                  });
                },
                child: const Icon(Icons.people, color: Colors.grey, size: 26),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navItem(IconData icon, bool isActive, VoidCallback? onTap) {
    final widget =
        Icon(icon, color: isActive ? _accentBlue : Colors.grey, size: 28);
    if (onTap == null) return widget;
    return GestureDetector(onTap: onTap, child: widget);
  }
}

//  Category Loading Placeholder

// Grey placeholder shown in the horizontal categories list while a
// category is still being fetched. Same size as CategoryIconWidget.
class _CategoryLoadingPlaceholder extends StatelessWidget {
  const _CategoryLoadingPlaceholder();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 64,
      child: Column(
        children: [
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.grey.shade400,
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    Colors.grey.shade500,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          // No name text — just a short grey line as placeholder
          Container(
            height: 7,
            width: 36,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ],
      ),
    );
  }
}

// Difficulty Dialog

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

// Score Screen

class ScoreScreen extends StatelessWidget {
  final QuizCategory category;
  final int score;
  final int total;
  final String userName;

  const ScoreScreen({
    super.key,
    required this.category,
    required this.score,
    required this.total,
    required this.userName,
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
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(builder: (_) => const HomeScreen()),
                          (route) => false,
                        );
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

// Difficulty Circle Widget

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
