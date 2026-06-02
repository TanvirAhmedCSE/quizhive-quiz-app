import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'models/quiz_models.dart';
import 'data/hive_service.dart';
import 'data/firebase_service.dart';
import 'screens/home_screen.dart';
import 'screens/setup_profile_screen.dart';
import 'screens/login_page.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Initialize Hive
  await Hive.initFlutter();

  // Register adapters
  Hive.registerAdapter(QuizQuestionAdapter());
  Hive.registerAdapter(QuizCategoryAdapter());
  Hive.registerAdapter(QuizProgressAdapter());
  Hive.registerAdapter(UserProfileAdapter());
  Hive.registerAdapter(ActivityLogAdapter());

  // Open boxes
  await HiveService.openBoxes();

  runApp(const QuizApp());
}

class QuizApp extends StatelessWidget {
  const QuizApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Quiz App',
      debugShowCheckedModeBanner: false,
      navigatorObservers: [homeRouteObserver],
      theme: ThemeData(
        fontFamily: 'Roboto',
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2D5BE3)),
        useMaterial3: true,
      ),
      home: const _AuthGate(),
    );
  }
}

// Listens to Firebase auth state, handles re-install detection by restoring Hive data from Firebase if needed, and routes the user accordingly.
class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  /// null = still deciding, true = restored or not needed, false = restoring
  bool _restoreDone = false;
  bool _isRestoring = false;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: FirebaseService.authStateChanges,
      builder: (context, snapshot) {
        // Still loading auth state
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _LoadingScaffold(message: 'Loading...');
        }

        // Not logged in → show login page
        if (!snapshot.hasData || snapshot.data == null) {
          // Reset restore flags for next login
          _restoreDone = false;
          _isRestoring = false;
          return const LoginPage();
        }

        final uid = snapshot.data!.uid;

        // Logged in — check if we need to restore from Firebase
        // Hive is empty = app was re-installed or first install
        if (!_restoreDone && !_isRestoring) {
          final hiveEmpty = HiveService.isHiveEmpty();
          if (hiveEmpty) {
            // Trigger restore asynchronously, show loading in the meantime
            _isRestoring = true;
            _doRestore(uid);
            return const _LoadingScaffold(message: 'Restoring your data...');
          } else {
            _restoreDone = true;
          }
        }

        if (_isRestoring) {
          return const _LoadingScaffold(message: 'Restoring your data...');
        }

        // Restore done (or not needed) — route normally
        final profileDone = HiveService.isProfileSetup();

        // If profile setup is incomplete after a restore attempt, the account is considered new and the user is routed to SetupProfileScreen.
        if (!profileDone) return const SetupProfileScreen();
        return const HomeScreen();
      },
    );
  }

  Future<void> _doRestore(String uid) async {
    try {
      await HiveService.restoreFromFirebase(uid);
    } catch (e) {
      // If restore fails, continue routing based on available local data: SetupProfileScreen when none exists, otherwise HomeScreen.
      // ignore: avoid_print
      print('Restore from Firebase failed: $e');
    }
    if (mounted) {
      setState(() {
        _isRestoring = false;
        _restoreDone = true;
      });
    }
  }
}

class _LoadingScaffold extends StatelessWidget {
  final String message;
  const _LoadingScaffold({required this.message});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FF),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: Color(0xFF2D5BE3)),
            const SizedBox(height: 20),
            Text(
              message,
              style: const TextStyle(
                color: Color(0xFF6B7280),
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
