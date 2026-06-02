import 'dart:async';

class AppLoadingState {
  AppLoadingState._();
  static final AppLoadingState instance = AppLoadingState._();

  bool _isLoading = false;
  String? _error;

  // The actual Future from the loading work.
  Future<void>? _loadingFuture;

  // Stream controller that emits one QuizCategory at a time as they load.
  StreamController<dynamic>? _categoryStreamController;

  bool get isLoading => _isLoading;
  String? get error => _error;

  // Stream that emits a QuizCategory object each time one finishes loading.
  // Null if no loading has started yet.
  Stream<dynamic>? get categoryStream => _categoryStreamController?.stream;

  // Attach the loading Future. Call BEFORE starting async work.
  // Creates a fresh stream controller for category-by-category updates.
  void attachFuture(Future<void> future) {
    // Close any previous stream
    _categoryStreamController?.close();
    _categoryStreamController = StreamController<dynamic>.broadcast();

    _isLoading = true;
    _error = null;
    _loadingFuture = future.then((_) {
      _isLoading = false;
      _categoryStreamController?.close();
    }).catchError((e) {
      _isLoading = false;
      _error = e.toString();
      _categoryStreamController?.close();
    });
  }

  // Called by the fetch logic each time a single category finishes loading.
  void emitCategory(dynamic category) {
    if (_categoryStreamController != null &&
        !(_categoryStreamController!.isClosed)) {
      _categoryStreamController!.add(category);
    }
  }

  void setError(String? message) {
    _error = message;
  }

  // Returns a Future that completes when loading finishes.
  // If not currently loading, completes immediately.
  Future<void> waitUntilDone() {
    if (_loadingFuture == null || !_isLoading) return Future.value();
    return _loadingFuture!;
  }
}
