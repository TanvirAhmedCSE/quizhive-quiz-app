import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/quiz_models.dart';

class CategoryColorPalette {
  static const List<int> palette = [
    0xFF2D5BE3, // blue
    0xFFE44D26, // orange-red
    0xFF00B4AB, // teal
    0xFF9C27B0, // purple
    0xFF43A047, // green
    0xFFE91E63, // pink
    0xFF00897B, // dark teal
    0xFFFF7043, // deep orange
    0xFF3949AB, // indigo
    0xFF8D6E63, // brown
  ];

  static int colorValue(int index) => palette[index % palette.length];
}

// All 24 OpenTDB categories, sorted alphabetically by name,
// mapped to their API numeric IDs.
const List<Map<String, dynamic>> kCategoryDefs = [
  {'id': 27, 'name': 'Animals', 'colorIndex': 0},
  {'id': 25, 'name': 'Art', 'colorIndex': 1},
  {'id': 26, 'name': 'Celebrities', 'colorIndex': 2},
  {'id': 16, 'name': 'Entertainment: Board Games', 'colorIndex': 3},
  {'id': 10, 'name': 'Entertainment: Books', 'colorIndex': 4},
  {'id': 32, 'name': 'Entertainment: Cartoon & Animations', 'colorIndex': 5},
  {'id': 29, 'name': 'Entertainment: Comics', 'colorIndex': 6},
  {'id': 11, 'name': 'Entertainment: Film', 'colorIndex': 7},
  {'id': 31, 'name': 'Entertainment: Japanese Anime & Manga', 'colorIndex': 8},
  {'id': 12, 'name': 'Entertainment: Music', 'colorIndex': 9},
  {'id': 13, 'name': 'Entertainment: Musicals & Theatres', 'colorIndex': 0},
  {'id': 14, 'name': 'Entertainment: Television', 'colorIndex': 1},
  {'id': 15, 'name': 'Entertainment: Video Games', 'colorIndex': 2},
  {'id': 9, 'name': 'General Knowledge', 'colorIndex': 3},
  {'id': 22, 'name': 'Geography', 'colorIndex': 4},
  {'id': 23, 'name': 'History', 'colorIndex': 5},
  {'id': 20, 'name': 'Mythology', 'colorIndex': 6},
  {'id': 24, 'name': 'Politics', 'colorIndex': 7},
  {'id': 18, 'name': 'Science: Computers', 'colorIndex': 8},
  {'id': 30, 'name': 'Science: Gadgets', 'colorIndex': 9},
  {'id': 19, 'name': 'Science: Mathematics', 'colorIndex': 0},
  {'id': 17, 'name': 'Science & Nature', 'colorIndex': 1},
  {'id': 21, 'name': 'Sports', 'colorIndex': 2},
  {'id': 28, 'name': 'Vehicles', 'colorIndex': 3},
];

class ApiService {
  // Total number of categories we expect to load.
  static int get totalCategoryCount => kCategoryDefs.length;

  // Fetches all categories sequentially in alphabetical order, calling onCategoryLoaded after each category loads.
  // So, UI updates incrementally without waiting for all 24, and returns the full list when complete.
  static Future<List<QuizCategory>> fetchCategories({
    void Function(QuizCategory category)? onCategoryLoaded,
  }) async {
    final List<QuizCategory> result = [];

    for (int i = 0; i < kCategoryDefs.length; i++) {
      final def = kCategoryDefs[i];
      final categoryId = def['id'] as int;
      final categoryName = def['name'] as String;
      final colorIndex = def['colorIndex'] as int;

      // Polite delay between calls (except the first one)
      if (i > 0) {
        await Future.delayed(const Duration(seconds: 7));
      }

      try {
        final category = await _fetchSingleCategory(
          apiId: categoryId,
          name: categoryName,
          colorIndex: colorIndex,
          listIndex: i,
        );
        result.add(category);
        onCategoryLoaded?.call(category);
      } catch (_) {
        // Non-fatal: if one category fails, continue with the rest.
        // We skip adding it to results so it simply won't appear.
      }
    }

    if (result.isEmpty) {
      throw Exception('No questions received from the API.');
    }

    return result;
  }

  // Single-category fetch

  // Amount fallback ladder: start with 50, step down if the API returns
  // no results (response_code 1 = "No Results") for a given amount.
  static const List<int> _amountLadder = [50, 40, 30, 20, 10];

  static Future<QuizCategory> _fetchSingleCategory({
    required int apiId,
    required String name,
    required int colorIndex,
    required int listIndex,
  }) async {
    for (int amountIndex = 0;
        amountIndex < _amountLadder.length;
        amountIndex++) {
      final amount = _amountLadder[amountIndex];

      // 7-second gap before each amount-fallback retry (not before the first attempt
      // the inter-category delay in fetchCategories already covers that).
      if (amountIndex > 0) {
        await Future.delayed(const Duration(seconds: 7));
      }

      final url = Uri.parse(
        'https://opentdb.com/api.php?amount=$amount&category=$apiId&type=multiple',
      );

      // One rate-limit retry per amount attempt
      for (int attempt = 0; attempt < 2; attempt++) {
        if (attempt > 0) {
          await Future.delayed(const Duration(seconds: 7));
        }

        final response = await http.get(url);
        if (response.statusCode != 200) {
          throw Exception(
              'HTTP ${response.statusCode} for category $name (id=$apiId)');
        }

        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final code = data['response_code'] as int;

        // Rate-limited: retry once with the same amount
        if (code == 5 && attempt == 0) continue;

        // No results for this amount: break inner loop, try next smaller amount
        if (code == 1) break;

        // Any other non-zero code is a hard error
        if (code != 0) {
          throw Exception(
              'API response_code $code for category $name (id=$apiId)');
        }

        final results = data['results'] as List<dynamic>;
        if (results.isEmpty) break; // treat as "no results", try smaller amount

        return _buildCategory(
          name: name,
          colorIndex: colorIndex,
          items: results,
        );
      }
      // Reached here: no data at this amount, fall through to next smaller amount
    }

    throw Exception(
        'Failed to fetch category $name (id=$apiId) even at amount=10');
  }

  // Build helpers
  static QuizCategory _buildCategory({
    required String name,
    required int colorIndex,
    required List<dynamic> items,
  }) {
    final List<QuizQuestion> questions = [];
    int qIdx = 0;

    for (final item in items) {
      final correctAnswer = _decodeHtml(item['correct_answer'] as String);
      final incorrectAnswers = (item['incorrect_answers'] as List<dynamic>)
          .map((e) => _decodeHtml(e as String))
          .toList();

      final allOptions = [...incorrectAnswers, correctAnswer]..shuffle();
      final correctIndex = allOptions.indexOf(correctAnswer);
      final difficulty =
          (item['difficulty'] as String?)?.toLowerCase() ?? 'medium';

      questions.add(
        QuizQuestion(
          id: '${name}_$qIdx',
          question: _decodeHtml(item['question'] as String),
          options: allOptions,
          correctIndex: correctIndex,
          difficulty: difficulty,
        ),
      );
      qIdx++;
    }

    // Sort: easy -> medium -> hard
    questions.sort((a, b) {
      const order = {'easy': 0, 'medium': 1, 'hard': 2};
      return (order[a.difficulty] ?? 1).compareTo(order[b.difficulty] ?? 1);
    });

    final catId = name.toLowerCase().replaceAll(RegExp(r'\s+'), '_');

    return QuizCategory(
      id: catId,
      name: name,
      iconAsset: catId,
      questions: questions,
      colorIndex: colorIndex,
    );
  }

  static String _decodeHtml(String input) {
    return input
        .replaceAll('&amp;', '&')
        .replaceAll('&#039;', "'")
        .replaceAll('&quot;', '"')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&ldquo;', '\u201C')
        .replaceAll('&rdquo;', '\u201D')
        .replaceAll('&lsquo;', '\u2018')
        .replaceAll('&rsquo;', '\u2019')
        .replaceAll('&ndash;', '\u2013')
        .replaceAll('&mdash;', '\u2014')
        .replaceAll('&eacute;', '\u00e9')
        .replaceAll('&egrave;', '\u00e8')
        .replaceAll('&oacute;', '\u00f3')
        .replaceAll('&uuml;', '\u00fc')
        .replaceAll('&auml;', '\u00e4')
        .replaceAll('&ouml;', '\u00f6')
        .replaceAll('&szlig;', '\u00df')
        .replaceAll('&ntilde;', '\u00f1')
        .replaceAll('&ccedil;', '\u00e7')
        .replaceAll('&iuml;', '\u00ef')
        .replaceAll('&hellip;', '\u2026')
        .replaceAll('&pi;', '\u03c0')
        .replaceAll('&Ntilde;', 'Ñ');
  }
}
