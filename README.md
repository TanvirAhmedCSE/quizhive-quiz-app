<div align="center">

<br/>

<img src="https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white" />
<img src="https://img.shields.io/badge/Dart-0175C2?style=for-the-badge&logo=dart&logoColor=white" />
<img src="https://img.shields.io/badge/Hive-FFB300?style=for-the-badge&logo=hive&logoColor=white" />
<img src="https://img.shields.io/badge/Firebase-FFCA28?style=for-the-badge&logo=firebase&logoColor=black" />
<img src="https://img.shields.io/badge/OpenTDB_API-6A0DAD?style=for-the-badge&logo=data&logoColor=white" />

<br/><br/>

</div>

# QuizHive

A beautifully crafted, feature-rich Flutter quiz app powered by the **Open Trivia Database (OpenTDB) API**. Featuring Firebase authentication, cloud sync, offline-first architecture, detailed analytics, global leaderboards, and 24 topic categories — all wrapped in a polished, production-grade UI.

---

## Features

**Authentication & Profile**
- Email/password sign-up with email verification flow
- Secure sign-in with Firebase Authentication
- Profile setup with 25 customizable avatars
- Username uniqueness validation (real-time Firestore check)
- Password strength meter on sign-up
- Auto-restore profile and all quiz data on reinstall via Firestore

**Quiz Experience**
- 24 topic categories from the OpenTDB API (Animals, History, Science, Film, Music, and more)
- Questions sorted by difficulty: Easy → Medium → Hard
- Difficulty-based sliders to choose exactly how many of each difficulty to attempt
- Resume, Fresh Start, or mark quiz as Done for in-progress quizzes
- Skip, See Result, and Previous/Next navigation
- Seen-question tracking (prevents answering seen questions)
- Quit mid-quiz with progress auto-saved
- View Mode — review all your past answers after completing a quiz

**Analytics**
- Brain Score: a composite metric combining accuracy, coverage, and hard-mode mastery
- Per-category breakdown: correct, wrong, skipped, difficulty split
- Cumulative score growth line chart and per-session bar chart
- Knowledge Strength — top 5 strongest and 3 weakest topics
- Daily streak, activity timeline grouped by date

**Rankings / Leaderboard**
- Global leaderboard synced to Firestore
- 9 ranking categories: Top Scorers, Highest Accuracy, Brain Score, Fastest Player, Hard Mode King, Perfect Scores, Daily Streak, Most Active Today, Weekly Champion
- Podium display (🥇🥈🥉) for top-3 in each category
- Per-category Expert leaderboard with scrollable topic selector

**Offline-First & Cloud Sync**
- All progress saved locally to Hive immediately (instant UI)
- Firebase sync runs in the background (fire-and-forget)
- Full data restore on reinstall: profile, scores, activity log, quiz progress, recent order

---

## Screenshots

<table>
  <tr>
    <td align="center"><img src="app screenshots/1.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/2.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/3.jpg" width="220"/></td>
  </tr>
  <tr>
    <td align="center"><img src="app screenshots/4.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/4a.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/5.jpg" width="220"/></td>
  </tr>
  <tr>
    <td align="center"><img src="app screenshots/6.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/8.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/9.jpg" width="220"/><br/><sub><b>See Result: Answer Revealed</b></sub></td>
  </tr>
  <tr>
    <td align="center"><img src="app screenshots/10.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/11.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/12.jpg" width="220"/><br/><sub><b>Seen Question after Quit and Resume</b></sub></td>
  </tr>
  <tr>
    <td align="center"><img src="app screenshots/13.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/14.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/15.jpg" width="220"/><br/><sub><b>Skipped Question: Seen Question after Quit and Resume</b></sub></td>
  </tr>
  <tr>
    <td align="center"><img src="app screenshots/16.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/17.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/18.jpg" width="220"/><br/><sub><b>See My Answer Records</b></sub></td>
  </tr>
  <tr>
    <td align="center"><img src="app screenshots/19.jpg" width="220"/><br/><sub><b>Never Seen Questions: Hidden</b></sub></td>
    <td align="center"><img src="app screenshots/19a.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/19b.jpg" width="220"/></td>
  </tr>
  <tr>
    <td align="center"><img src="app screenshots/19c.jpg" width="220"/><br/><sub><b>Search Quiz Categories</b></sub></td>
    <td align="center"><img src="app screenshots/20.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/21.jpg" width="220"/></td>
  </tr>
  <tr>
    <td align="center"><img src="app screenshots/22.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/23.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/24.jpg" width="220"/></td>
  </tr>
  <tr>
    <td align="center"><img src="app screenshots/25.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/26.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/27.jpg" width="220"/></td>
  </tr>
  <tr>
    <td align="center"><img src="app screenshots/28.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/29.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/30.jpg" width="220"/></td>
  </tr>
  <tr>
    <td align="center"><img src="app screenshots/31.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/32.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/33.jpg" width="220"/></td>
  </tr>
  <tr>
    <td align="center"><img src="app screenshots/34.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/35.jpg" width="220"/></td>
    <td align="center"><img src="app screenshots/36.jpg" width="220"/></td>
  </tr>
</table>

---

## Tech Stack

| Layer | Technology |
|---|---|
| Framework | Flutter (Dart) |
| Auth & Cloud | Firebase Authentication + Cloud Firestore |
| Local Storage | Hive (hive_flutter) |
| Quiz Data | OpenTDB API |
| Difficulty Sliders | syncfusion_flutter_sliders |
| HTTP | http |

---

## Architecture

```
lib/
├── data/
│   ├── api_service.dart         # OpenTDB API fetch + progressive loading
│   ├── firebase_service.dart    # Firebase Auth + Firestore CRUD + restore
│   └── hive_service.dart        # Local cache: progress, profile, activity, restore
├── models/
│   ├── quiz_models.dart         # Hive data models
│   └── quiz_models.g.dart       # Generated Hive adapters
├── screens/
│   ├── home_screen.dart         # Main screen with search, categories, recent activity
│   ├── categories_screen.dart   # Full 2-col grid with difficulty dialog & resume flow
│   ├── quiz_screen.dart         # Quiz engine: answer, skip, reveal, view-mode
│   ├── analytics_screen.dart    # Analytics: Brain Score, charts, difficulty breakdown
│   ├── rankings_screen.dart     # Global leaderboard with 4 tabs
│   ├── login_page.dart          # Sign-in with Hive restore on re-install
│   ├── signup_page.dart         # Sign-up + email verification polling
│   └── setup_profile_screen.dart
├── utils/
│   └── app_loading_state.dart   # Singleton managing progressive category fetch stream
├── widgets/
│   ├── category_icon_painter.dart
│   ├── category_icon_widget.dart
│   └── recent_activity_card.dart
└── main.dart                    # Firebase init, Hive adapters, _AuthGate
```

**Data Flow**

```
App Launch
    └── FirebaseAuth.authStateChanges()
            ├── Not logged in  →  LoginPage
            └── Logged in
                    ├── Hive has data  →  HomeScreen (fast path)
                    └── Hive empty     →  Firestore restore
                                               ├── Profile found  →  Hive restore  →  HomeScreen
                                               └── No profile     →  SetupProfileScreen
```

**Category Loading (Progressive)**

```
HomeScreen._loadCategories()
    ├── Cache hit      →  render immediately, no fetch
    ├── Already fetching (AppLoadingState)  →  subscribe to stream, await done
    └── Fresh fetch    →  ApiService.fetchCategories()
                                └── for each of 24 categories:
                                        fetch → emitCategory() → stream update → UI renders
```

**Quiz Sync**

Every answer/skip/reveal writes to Hive immediately. On quiz completion, Firestore receives: completed progress (full answers map), activity log entry with difficulty breakdown, and updated total score — all fire-and-forget so the UI never waits.

---

## Getting Started

### Prerequisites

- Flutter SDK ≥ 3.x
- A Firebase project with **Authentication** (Email/Password) and **Firestore** enabled

### Setup

1. **Clone the repository**

```bash
git clone https://github.com/TanvirAhmedCSE/quizhive-trivia-and-quiz-master-app.git
cd quizhive-trivia-and-quiz-master-app
```

2. **Install dependencies**

```bash
flutter pub get
```

3. **Firebase setup**

   - Create a Firebase project at [console.firebase.google.com](https://console.firebase.google.com)
   - Enable Email/Password authentication
   - Enable Cloud Firestore
   - Download `google-services.json` (Android) and/or `GoogleService-Info.plist` (iOS) and place them in the correct platform directories
   - Run `flutterfire configure` or manually add `firebase_options.dart`

4. **Avatar assets**

   Place your avatar images in `assets/images/`:
   - `avatar_null_profile_picture.png` — default avatar
   - `avatar_profile_picture_1.png` through `avatar_profile_picture_24.png` — 24 selectable avatars
   - `banner-image.png` — home screen banner background

   Declare them in `pubspec.yaml`:

   ```yaml
   flutter:
     assets:
       - assets/images/
   ```

5. **Run the app**

```bash
flutter run
```

---

## Key Dependencies

```yaml
dependencies:
  hive: ^2.2.3
  hive_flutter: ^1.1.0
  http: ^1.6.0
  syncfusion_flutter_sliders: ^33.2.5
  firebase_core: ^3.6.0
  firebase_auth: ^5.3.1
  cloud_firestore: ^5.4.3

dev_dependencies:
  hive_generator: ^2.0.1
  build_runner: ^2.4.6
```

---

## Firestore Rules

```js
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    // Users collection
    match /users/{userId} {
      allow read, write: if request.auth != null && request.auth.uid == userId;

      // Subcollections under users
      match /{subcollection}/{docId} {
        allow read, write: if request.auth != null && request.auth.uid == userId;
      }
    }

    // Analytics collection
    match /analytics/{userId} {
      allow read: if request.auth != null;
      allow write: if request.auth != null && request.auth.uid == userId;

      match /activities/{activityId} {
        allow read: if request.auth != null;
        allow write: if request.auth != null && request.auth.uid == userId;
      }
    }
    
    // Usernames collection — publicly readable for uniqueness check
    match /usernames/{username} {
      allow read: if request.auth != null;
      allow write: if request.auth != null;
    }
  }
}
```

---

## Security Notes

- Firebase security rules must be configured before production deployment.
- **Get your own `firebase_options.dart`, `google-services.json`, and `firebase.json` files.** Never commit these to a public repository.

---

## Credits

- Quiz data provided by [Open Trivia Database (OpenTDB)](https://opentdb.com/)
- This product uses the OpenTDB API but is not endorsed or certified by OpenTDB.

---

## License

This project is open-source and available under the [MIT License](LICENSE).

---

<div align="center">

Made with ❤️ and Flutter by **[TanvirAhmedCSE](https://github.com/TanvirAhmedCSE)**

*If you like this project, give it a ⭐ on GitHub!*

</div>
