import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class FirebaseService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Auth

  static User? get currentUser => _auth.currentUser;
  static String? get currentUid => _auth.currentUser?.uid;

  static Stream<User?> get authStateChanges => _auth.authStateChanges();

  static Future<String?> signUp(String email, String password) async {
    try {
      await _auth.createUserWithEmailAndPassword(
          email: email, password: password);
      return null;
    } on FirebaseAuthException catch (e) {
      return _authError(e.code);
    } catch (e) {
      return e.toString();
    }
  }

  static Future<String?> signIn(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email, password: password);
      return null;
    } on FirebaseAuthException catch (e) {
      return _authError(e.code);
    } catch (e) {
      return e.toString();
    }
  }

  static Future<void> signOut() async {
    await _auth.signOut();
  }

  static String _authError(String code) {
    switch (code) {
      case 'invalid-credential':
        return 'Email or password is incorrect. Please try again.';
      case 'email-already-in-use':
        return 'An account already exists with this email.';
      case 'invalid-email':
        return 'Invalid email address.';
      case 'weak-password':
        return 'Password is too weak (minimum 6 characters).';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'network-request-failed':
        return 'Network error. Check your connection.';
      default:
        return 'Authentication failed. Please try again.';
    }
  }

  // User Profile Firestore

  static Future<void> saveUserProfile({
    required String uid,
    required String name,
    required String username,
    required String avatarPath,
  }) async {
    await _db.collection('users').doc(uid).set({
      'uid': uid,
      'name': name,
      'username': username,
      'avatarPath': avatarPath,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    // Save username in usernames collection for public lookup
    await _db.collection('usernames').doc(username.toLowerCase()).set({
      'uid': uid,
    });
  }

  static Future<Map<String, dynamic>?> getUserProfile(String uid) async {
    final doc = await _db.collection('users').doc(uid).get();
    return doc.data();
  }

  // analytics firestore

  static Future<void> saveAnalytics({
    required String uid,
    required Map<String, dynamic> data,
  }) async {
    await _db
        .collection('analytics')
        .doc(uid)
        .set(data, SetOptions(merge: true));
  }

  static Future<Map<String, dynamic>?> getAnalytics(String uid) async {
    final doc = await _db.collection('analytics').doc(uid).get();
    return doc.data();
  }

  static Future<List<Map<String, dynamic>>> getAllAnalytics() async {
    final snap = await _db.collection('analytics').get();
    return snap.docs.map((d) => d.data()).toList();
  }

  // Gets all user profiles from analytics collection public readable
  static Future<Map<String, Map<String, dynamic>>> getAllUserProfiles() async {
    final snap = await _db.collection('analytics').get();
    final map = <String, Map<String, dynamic>>{};
    for (final doc in snap.docs) {
      final data = doc.data();
      map[doc.id] = {
        'uid': doc.id,
        'name': data['name'] ?? '',
        'username': data['username'] ?? '',
        'avatarPath': data['avatarPath'] ?? '',
        'totalScore': data['totalScore'] ?? 0,
      };
    }
    return map;
  }

  // activity log sync

  // Adds a single activity entry to Firestore under analytics uid activities timestampMs
  // Includes difficulty breakdown fields for analytics restore
  static Future<void> addActivity({
    required String uid,
    required String categoryId,
    required String categoryName,
    required int colorIndex,
    required int score,
    required int total,
    required int timestampMs,
    int easyCorrect = 0,
    int easyTotal = 0,
    int mediumCorrect = 0,
    int mediumTotal = 0,
    int hardCorrect = 0,
    int hardTotal = 0,
  }) async {
    await _db
        .collection('analytics')
        .doc(uid)
        .collection('activities')
        .doc('$timestampMs')
        .set({
      'categoryId': categoryId,
      'categoryName': categoryName,
      'colorIndex': colorIndex,
      'score': score,
      'total': total,
      'timestampMs': timestampMs,
      'accuracy': total > 0 ? score / total : 0.0,
      'easyCorrect': easyCorrect,
      'easyTotal': easyTotal,
      'mediumCorrect': mediumCorrect,
      'mediumTotal': mediumTotal,
      'hardCorrect': hardCorrect,
      'hardTotal': hardTotal,
    });
  }

  // Deletes all activity entries for a category when user retakes quiz
  static Future<void> deleteActivitiesForCategory({
    required String uid,
    required String categoryId,
  }) async {
    final snap = await _db
        .collection('analytics')
        .doc(uid)
        .collection('activities')
        .where('categoryId', isEqualTo: categoryId)
        .get();
    for (final doc in snap.docs) {
      await doc.reference.delete();
    }
  }

  // Completed quiz progress sync

  static Future<void> saveCompletedProgress({
    required String uid,
    required String categoryId,
    required String categoryName,
    required int colorIndex,
    required int score,
    required int takenTotal,
    required List<String> takenQuestionIds,
    required Map<int, int> answers,
    required List<int> revealedIndices,
    required List<int> seenIndices,
    required int currentIndex,
  }) async {
    final answersStr = <String, int>{};
    answers.forEach((k, v) => answersStr['$k'] = v);

    await _db
        .collection('users')
        .doc(uid)
        .collection('completedProgress')
        .doc(categoryId)
        .set({
      'categoryId': categoryId,
      'categoryName': categoryName,
      'colorIndex': colorIndex,
      'score': score,
      'takenTotal': takenTotal,
      'takenQuestionIds': takenQuestionIds,
      'answers': answersStr,
      'revealedIndices': revealedIndices,
      'seenIndices': seenIndices,
      'currentIndex': currentIndex,
      'isCompleted': true,
      'savedAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> deleteCompletedProgress({
    required String uid,
    required String categoryId,
  }) async {
    await _db
        .collection('users')
        .doc(uid)
        .collection('completedProgress')
        .doc(categoryId)
        .delete();
  }

  static Future<List<Map<String, dynamic>>> getAllCompletedProgress(
      String uid) async {
    final snap = await _db
        .collection('users')
        .doc(uid)
        .collection('completedProgress')
        .get();
    return snap.docs.map((d) => d.data()).toList();
  }

  // Recent order sync

  static Future<void> saveRecentOrder({
    required String uid,
    required List<String> order,
  }) async {
    await _db
        .collection('users')
        .doc(uid)
        .collection('meta')
        .doc('recentOrder')
        .set({
      'order': order,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<List<String>> getRecentOrder(String uid) async {
    final doc = await _db
        .collection('users')
        .doc(uid)
        .collection('meta')
        .doc('recentOrder')
        .get();
    if (!doc.exists) return [];
    final data = doc.data();
    if (data == null) return [];
    final raw = data['order'];
    if (raw == null) return [];
    return List<String>.from(raw as List);
  }

  // Total score sync

  static Future<void> saveTotalScore({
    required String uid,
    required int totalScore,
  }) async {
    await _db.collection('users').doc(uid).set(
      {'totalScore': totalScore, 'updatedAt': FieldValue.serverTimestamp()},
      SetOptions(merge: true),
    );
  }

  static Future<int> getTotalScore(String uid) async {
    final doc = await _db.collection('users').doc(uid).get();
    if (!doc.exists) return 0;
    final data = doc.data();
    return (data?['totalScore'] as int?) ?? 0;
  }

  // Full restore on reinstall

  static Future<FirebaseRestoreData?> fetchRestoreData(String uid) async {
    try {
      final results = await Future.wait([
        getUserProfile(uid),
        getAllCompletedProgress(uid),
        _getAllActivities(uid),
        getRecentOrder(uid),
        getAnalytics(uid),
      ]);

      final profile = results[0] as Map<String, dynamic>?;
      final completedProgress = results[1] as List<Map<String, dynamic>>;
      final activities = results[2] as List<Map<String, dynamic>>;
      final recentOrder = results[3] as List<String>;
      final analyticsDoc = results[4] as Map<String, dynamic>?;

      if (profile == null && activities.isEmpty) return null;

      return FirebaseRestoreData(
        name: (profile?['name'] as String?) ?? '',
        username: (profile?['username'] as String?) ?? '',
        avatarPath: (profile?['avatarPath'] as String?) ?? '',
        totalScore: (profile?['totalScore'] as int?) ?? 0,
        completedProgress: completedProgress,
        activities: activities,
        recentOrder: recentOrder,
        analyticsDoc: analyticsDoc,
      );
    } catch (e) {
      print('FirebaseService.fetchRestoreData error: $e');
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>> _getAllActivities(
      String uid) async {
    final snap = await _db
        .collection('analytics')
        .doc(uid)
        .collection('activities')
        .get();
    return snap.docs.map((d) => d.data()).toList();
  }
}

// Holds all data fetched from Firebase for restoring app state after reinstall
class FirebaseRestoreData {
  final String name;
  final String username;
  final String avatarPath;
  final int totalScore;
  final List<Map<String, dynamic>> completedProgress;
  final List<Map<String, dynamic>> activities;
  final List<String> recentOrder;
  final Map<String, dynamic>? analyticsDoc;

  const FirebaseRestoreData({
    required this.name,
    required this.username,
    required this.avatarPath,
    required this.totalScore,
    required this.completedProgress,
    required this.activities,
    required this.recentOrder,
    this.analyticsDoc,
  });

  bool get hasAnyData =>
      name.isNotEmpty ||
      username.isNotEmpty ||
      completedProgress.isNotEmpty ||
      activities.isNotEmpty;
}
