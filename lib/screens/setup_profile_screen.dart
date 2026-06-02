import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../data/hive_service.dart';
import '../data/firebase_service.dart';
import 'home_screen.dart';

class SetupProfileScreen extends StatefulWidget {
  const SetupProfileScreen({super.key});

  @override
  State<SetupProfileScreen> createState() => _SetupProfileScreenState();
}

class _SetupProfileScreenState extends State<SetupProfileScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();

  final FocusNode _nameFocus = FocusNode();
  final FocusNode _usernameFocus = FocusNode();

  int? _selectedAvatar; // null = avatar_null selected (default)
  bool _nameError = false;
  bool _usernameError = false;
  String _nameErrorText = '';
  String _usernameErrorText = '';
  bool _isSaving = false;

  bool _isCheckingUsername = false;
  bool _usernameAvailable = false;

  Timer? _usernameDebounce;

  final Color _primaryBlue = const Color(0xFF1A3A6B);
  final Color _accentBlue = const Color(0xFF2D5BE3);
  final Color _bgColor = const Color(0xFFE8EDF5);

  @override
  void initState() {
    super.initState();
    // API loading intentionally NOT started here.
    // It starts in HomeScreen after navigation completes.
  }

  @override
  void dispose() {
    _usernameDebounce?.cancel();
    _nameController.dispose();
    _usernameController.dispose();
    _nameFocus.dispose();
    _usernameFocus.dispose();
    super.dispose();
  }

  String _getAvatarAsset(int? index) {
    if (index == null) return 'assets/images/avatar_null_profile_picture.png';
    return 'assets/images/avatar_profile_picture_$index.png';
  }

  Future<void> _onUsernameChanged(String value) async {
    _usernameDebounce?.cancel();
    final trimmed = value.trim();

    setState(() {
      _isCheckingUsername = true;
      _usernameAvailable = false;
      _usernameError = false;
      _usernameErrorText = '';
    });

    if (trimmed.isEmpty) {
      setState(() => _isCheckingUsername = false);
      return;
    }

    _usernameDebounce = Timer(const Duration(milliseconds: 600), () async {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('usernames')
            .doc(trimmed.toLowerCase())
            .get();

        if (!mounted) return;

        final currentUid = FirebaseService.currentUid;

        final isTaken = doc.exists && doc.data()?['uid'] != currentUid;

        setState(() {
          _isCheckingUsername = false;
          _usernameAvailable = !isTaken;
          if (isTaken) {
            _usernameError = true;
            _usernameErrorText = 'This username has already been taken';
          }
        });
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _isCheckingUsername = false;
          _usernameAvailable = true;
        });
      }
    });
  }

  bool _validate() {
    bool valid = true;

    final name = _nameController.text.trim();
    final username = _usernameController.text.trim();

    if (name.isEmpty) {
      valid = false;
    } else if (name.length > 30) {
      setState(() {
        _nameError = true;
        _nameErrorText = 'Name cannot exceed 30 characters';
      });
      valid = false;
    } else {
      setState(() {
        _nameError = false;
        _nameErrorText = '';
      });
    }

    if (username.isEmpty) {
      valid = false;
    } else if (username.length > 15) {
      setState(() {
        _usernameError = true;
        _usernameErrorText = 'Username cannot exceed 15 characters';
      });
      valid = false;
    } else if (!_usernameAvailable) {
      valid = false;
    } else {
      setState(() {
        _usernameError = false;
        _usernameErrorText = '';
      });
    }

    return valid;
  }

  Future<void> _onDone() async {
    FocusManager.instance.primaryFocus?.unfocus();

    if (_isCheckingUsername || !_usernameAvailable) return;
    if (!_validate()) return;

    setState(() => _isSaving = true);

    final name = _nameController.text.trim();
    final username = _usernameController.text.trim();
    final avatarPath = _getAvatarAsset(_selectedAvatar);

    // 1. Save to Hive (local, fast) — await this
    final user = HiveService.getUser();
    user.name = name;
    user.userId = username;
    user.avatarPath = avatarPath;
    await HiveService.saveUser(user);

    // 2. Save to Firestore (remote) — fire and forget, don't block navigation
    final uid = FirebaseService.currentUid;
    if (uid != null) {
      FirebaseService.saveUserProfile(
        uid: uid,
        name: name,
        username: username,
        avatarPath: avatarPath,
      ).catchError((_) {
        // Non-fatal — will be synced when analytics runs or next launch
      });
    }

    if (!mounted) return;
    setState(() => _isSaving = false);

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: Column(
          children: [
            //  Top bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Text(
                    'Setup Profile',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: _primaryBlue,
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 10),

                    //  Avatar picker
                    Center(
                      child: Column(
                        children: [
                          GestureDetector(
                            onTap: () => _showAvatarPicker(),
                            child: Stack(
                              children: [
                                Container(
                                  width: 96,
                                  height: 96,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: _accentBlue, width: 2.5),
                                  ),
                                  child: ClipOval(
                                    child: Image.asset(
                                      _getAvatarAsset(_selectedAvatar),
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Icon(
                                          Icons.person,
                                          size: 48,
                                          color: _accentBlue),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  bottom: 0,
                                  right: 0,
                                  child: Container(
                                    padding: const EdgeInsets.all(5),
                                    decoration: BoxDecoration(
                                      color: _accentBlue,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: Colors.white, width: 2),
                                    ),
                                    child: const Icon(Icons.edit,
                                        color: Colors.white, size: 14),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Tap to choose avatar',
                            style: TextStyle(
                                color: Colors.grey.shade500, fontSize: 12),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 30),

                    //  Name field
                    Text('Display Name',
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: _primaryBlue)),
                    const SizedBox(height: 8),
                    _buildTextField(
                      controller: _nameController,
                      focusNode: _nameFocus,
                      hint: 'Your name',
                      maxLength: 30,
                      hasError: _nameError,
                      errorText: _nameErrorText,
                      icon: Icons.person_outline,
                    ),

                    const SizedBox(height: 20),

                    //  Username field
                    Text('Username',
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: _primaryBlue)),
                    const SizedBox(height: 8),
                    _buildTextField(
                      controller: _usernameController,
                      focusNode: _usernameFocus,
                      hint: '@username',
                      maxLength: 15,
                      hasError: _usernameError,
                      errorText: _usernameErrorText,
                      showAvailable: _usernameAvailable && !_isCheckingUsername,
                      icon: Icons.alternate_email,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                            RegExp(r'[a-zA-Z0-9_]')),
                      ],
                      onChanged: _onUsernameChanged,
                      suffixWidget: _isCheckingUsername
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: Padding(
                                padding: EdgeInsets.all(14),
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : null,
                    ),

                    const SizedBox(height: 40),

                    //  Done button
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: (_isSaving ||
                                _isCheckingUsername ||
                                !_usernameAvailable)
                            ? null
                            : _onDone,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _accentBlue,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          elevation: 0,
                        ),
                        child: _isSaving
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                    color: Colors.white, strokeWidth: 2.5),
                              )
                            : const Text(
                                'Get Started',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold),
                              ),
                      ),
                    ),

                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String hint,
    required int maxLength,
    required bool hasError,
    required String errorText,
    required IconData icon,
    List<TextInputFormatter>? inputFormatters,
    ValueChanged<String>? onChanged,
    Widget? suffixWidget,
    bool showAvailable = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: hasError ? Colors.red.shade400 : const Color(0xFFE5E7EB),
            ),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2)),
            ],
          ),
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            maxLength: maxLength,
            inputFormatters: inputFormatters,
            onChanged: onChanged,
            style: const TextStyle(fontSize: 15, color: Color(0xFF111827)),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(color: Color(0xFF9CA3AF)),
              prefixIcon: Icon(icon, color: const Color(0xFF9CA3AF), size: 20),
              suffixIcon: suffixWidget,
              border: InputBorder.none,
              counterText: '',
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Row(
              children: [
                Icon(Icons.cancel_outlined,
                    color: Colors.red.shade600, size: 14),
                const SizedBox(width: 4),
                Text(errorText,
                    style: TextStyle(color: Colors.red.shade600, fontSize: 12)),
              ],
            ),
          )
        else if (showAvailable)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Row(
              children: [
                Icon(Icons.check_circle_outline,
                    color: Colors.green.shade600, size: 14),
                const SizedBox(width: 4),
                Text(
                  'This username is available',
                  style: TextStyle(color: Colors.green.shade600, fontSize: 12),
                ),
              ],
            ),
          ),
      ],
    );
  }

  void _showAvatarPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.85,
        expand: false,
        builder: (_, scrollController) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Choose Avatar',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: _primaryBlue)),
              const SizedBox(height: 16),
              Expanded(
                child: GridView.builder(
                  controller: scrollController,
                  itemCount: 25,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 5,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                  ),
                  itemBuilder: (_, i) {
                    final idx = i == 0 ? null : i;
                    final path = _getAvatarAsset(idx);
                    final isSelected = _selectedAvatar == idx;
                    return GestureDetector(
                      onTap: () {
                        setState(() => _selectedAvatar = idx);
                        Navigator.pop(ctx);
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color:
                                isSelected ? _accentBlue : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: ClipOval(
                          child: Image.asset(path,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Icon(Icons.person,
                                  color: _accentBlue, size: 30)),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
