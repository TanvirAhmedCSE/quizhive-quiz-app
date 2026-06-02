import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../data/firebase_service.dart';
import 'login_page.dart';
import 'setup_profile_screen.dart';

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController confirmPasswordController =
      TextEditingController();

  String emailError = '';
  String passwordError = '';
  String confirmError = '';
  String generalError = '';

  bool passwordVisible = false;
  bool confirmVisible = false;
  bool isLoading = false;

  int passwordStrength = 0;
  String strengthLabel = '';

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  int _calcStrength(String password) {
    int score = 0;
    if (password.length >= 6) score++;
    if (password.length >= 10) score++;
    if (password.contains(RegExp(r'[A-Z]'))) score++;
    if (password.contains(RegExp(r'[0-9]'))) score++;
    if (password.contains(RegExp(r'[!@#\$%^&*(),.?":{}|<>]'))) score++;
    return score;
  }

  void _onPasswordChanged(String value) {
    int strength = _calcStrength(value);
    String label = '';
    if (value.isEmpty) {
      label = '';
      strength = 0;
    } else if (strength <= 1) {
      label = 'Weak — add uppercase, numbers & symbols';
    } else if (strength == 2) {
      label = 'Fair — getting better!';
    } else if (strength == 3) {
      label = 'Good — almost there!';
    } else {
      label = 'Strong password!';
    }
    setState(() {
      passwordStrength = strength;
      strengthLabel = label;
    });
  }

  Color _strengthColor(int barIndex) {
    if (passwordStrength == 0) return const Color(0xFFE5E7EB);
    if (passwordStrength <= 1) {
      return barIndex == 0 ? const Color(0xFFEF4444) : const Color(0xFFE5E7EB);
    } else if (passwordStrength == 2) {
      return barIndex <= 1 ? const Color(0xFFF59E0B) : const Color(0xFFE5E7EB);
    } else if (passwordStrength == 3) {
      return barIndex <= 2 ? const Color(0xFF10B981) : const Color(0xFFE5E7EB);
    } else {
      return const Color(0xFF10B981);
    }
  }

  bool _validate() {
    bool valid = true;
    setState(() {
      emailError = '';
      passwordError = '';
      confirmError = '';
      generalError = '';
    });

    if (emailController.text.trim().isEmpty) {
      setState(() => emailError = 'Email is required');
      valid = false;
    } else if (!RegExp(
      r'^[\w.-]+@[\w.-]+\.\w+$',
    ).hasMatch(emailController.text.trim())) {
      setState(() => emailError = 'Enter a valid email');
      valid = false;
    }

    if (passwordController.text.isEmpty) {
      setState(() => passwordError = 'Password is required');
      valid = false;
    } else if (passwordController.text.length < 6) {
      setState(() => passwordError = 'Minimum 6 characters');
      valid = false;
    }

    if (confirmPasswordController.text != passwordController.text) {
      setState(() => confirmError = 'Passwords do not match');
      valid = false;
    }

    return valid;
  }

  Future<void> _signUp() async {
    if (!_validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();

    setState(() => isLoading = true);

    final error = await FirebaseService.signUp(
      emailController.text.trim(),
      passwordController.text,
    );

    if (!mounted) return;
    setState(() => isLoading = false);

    if (error != null) {
      setState(() => generalError = error);
      return;
    }

    // Send verification email
    try {
      await FirebaseAuth.instance.currentUser?.sendEmailVerification();
    } catch (_) {}

    if (!mounted) return;

    // Go to verification screen
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const _EmailVerificationScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FF),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Icon
              Center(
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2D5BE3),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF2D5BE3).withValues(alpha: 0.35),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.person_add_rounded,
                    color: Colors.white,
                    size: 38,
                  ),
                ),
              ),

              const SizedBox(height: 32),

              const Center(
                child: Text(
                  'Create Account',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1A3A6B),
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              const Center(
                child: Text(
                  'Join the quiz community',
                  style: TextStyle(fontSize: 15, color: Color(0xFF6B7280)),
                ),
              ),

              const SizedBox(height: 36),

              // Card
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.07),
                      blurRadius: 30,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Email
                    const Text(
                      'Email',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: Color(0xFF374151),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildField(
                      controller: emailController,
                      hint: 'you@example.com',
                      icon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      error: emailError,
                    ),

                    const SizedBox(height: 20),

                    // Password
                    const Text(
                      'Password',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: Color(0xFF374151),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildPasswordField(
                      controller: passwordController,
                      hint: '••••••••',
                      visible: passwordVisible,
                      onToggle: () =>
                          setState(() => passwordVisible = !passwordVisible),
                      onChange: _onPasswordChanged,
                      error: passwordError,
                    ),

                    // Strength bar
                    if (passwordController.text.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: List.generate(
                          4,
                          (i) => Expanded(
                            child: Container(
                              margin: EdgeInsets.only(right: i < 3 ? 4 : 0),
                              height: 4,
                              decoration: BoxDecoration(
                                color: _strengthColor(i),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        strengthLabel,
                        style: TextStyle(
                          fontSize: 11,
                          color: passwordStrength <= 1
                              ? Colors.red
                              : passwordStrength <= 2
                              ? Colors.orange
                              : Colors.green,
                        ),
                      ),
                    ],

                    const SizedBox(height: 20),

                    // Confirm Password
                    const Text(
                      'Confirm Password',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: Color(0xFF374151),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildPasswordField(
                      controller: confirmPasswordController,
                      hint: '••••••••',
                      visible: confirmVisible,
                      onToggle: () =>
                          setState(() => confirmVisible = !confirmVisible),
                      error: confirmError,
                    ),

                    if (generalError.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.error_outline,
                              color: Colors.red.shade600,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                generalError,
                                style: TextStyle(
                                  color: Colors.red.shade700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 24),

                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: isLoading ? null : _signUp,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2D5BE3),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 0,
                        ),
                        child: isLoading
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.5,
                                ),
                              )
                            : const Text(
                                'Create Account',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              Center(
                child: GestureDetector(
                  onTap: () => Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginPage()),
                  ),
                  child: RichText(
                    text: const TextSpan(
                      text: 'Already have an account? ',
                      style: TextStyle(color: Color(0xFF6B7280), fontSize: 14),
                      children: [
                        TextSpan(
                          text: 'Sign In',
                          style: TextStyle(
                            color: Color(0xFF2D5BE3),
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    String error = '',
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF9FAFB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: error.isNotEmpty
                  ? Colors.red.shade400
                  : const Color(0xFFE5E7EB),
            ),
          ),
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            style: const TextStyle(fontSize: 15, color: Color(0xFF111827)),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(color: Color(0xFF9CA3AF)),
              prefixIcon: Icon(icon, color: const Color(0xFF9CA3AF), size: 20),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
            ),
          ),
        ),
        if (error.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(
              error,
              style: TextStyle(color: Colors.red.shade600, fontSize: 12),
            ),
          ),
      ],
    );
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required String hint,
    required bool visible,
    required VoidCallback onToggle,
    String error = '',
    void Function(String)? onChange,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF9FAFB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: error.isNotEmpty
                  ? Colors.red.shade400
                  : const Color(0xFFE5E7EB),
            ),
          ),
          child: TextField(
            controller: controller,
            obscureText: !visible,
            onChanged: onChange,
            style: const TextStyle(fontSize: 15, color: Color(0xFF111827)),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(color: Color(0xFF9CA3AF)),
              prefixIcon: const Icon(
                Icons.lock_outline,
                color: Color(0xFF9CA3AF),
                size: 20,
              ),
              suffixIcon: IconButton(
                icon: Icon(
                  visible
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: const Color(0xFF9CA3AF),
                  size: 20,
                ),
                onPressed: onToggle,
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
            ),
          ),
        ),
        if (error.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(
              error,
              style: TextStyle(color: Colors.red.shade600, fontSize: 12),
            ),
          ),
      ],
    );
  }
}

//  Email Verification Screen

class _EmailVerificationScreen extends StatefulWidget {
  const _EmailVerificationScreen();

  @override
  State<_EmailVerificationScreen> createState() =>
      _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<_EmailVerificationScreen>
    with SingleTickerProviderStateMixin {
  Timer? _pollTimer;
  Timer? _cooldownTimer;

  bool _isVerified = false;
  bool _isResending = false;
  bool _resendCooldown = false;
  int _cooldownSeconds = 0;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  String get _userEmail => FirebaseAuth.instance.currentUser?.email ?? '';

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Poll every 3 seconds to check verification
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      try {
        await FirebaseAuth.instance.currentUser?.reload();
        final verified =
            FirebaseAuth.instance.currentUser?.emailVerified ?? false;
        if (verified && mounted) {
          _pollTimer?.cancel();
          setState(() => _isVerified = true);
          await Future.delayed(const Duration(seconds: 2));
          if (mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const SetupProfileScreen()),
            );
          }
        }
      } catch (_) {
        // Network error: keep polling silently
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _cooldownTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _resendEmail() async {
    if (_resendCooldown || _isResending) return;
    setState(() => _isResending = true);
    try {
      await FirebaseAuth.instance.currentUser?.sendEmailVerification();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _isResending = false;
      _resendCooldown = true;
      _cooldownSeconds = 30;
    });
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _cooldownSeconds--);
      if (_cooldownSeconds <= 0) {
        t.cancel();
        if (mounted) setState(() => _resendCooldown = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FF),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // App Icon
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: const Color(0xFF2D5BE3),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF2D5BE3).withValues(alpha: 0.35),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.person_add_rounded,
                  color: Colors.white,
                  size: 38,
                ),
              ),

              const SizedBox(height: 32),

              Text(
                _isVerified ? "You're all set!" : 'Verify your email',
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1A3A6B),
                  letterSpacing: -0.5,
                ),
              ),

              if (!_isVerified) ...[
                const SizedBox(height: 8),
                Text(
                  _userEmail,
                  style: const TextStyle(
                    color: Color(0xFF2D5BE3),
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ],

              const SizedBox(height: 32),

              // Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 36,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.07),
                      blurRadius: 30,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // Animated circle icon
                    AnimatedBuilder(
                      animation: _pulseAnimation,
                      builder: (_, child) => Transform.scale(
                        scale: _isVerified ? 1.0 : _pulseAnimation.value,
                        child: child,
                      ),
                      child: Container(
                        width: 86,
                        height: 86,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _isVerified
                              ? const Color(0xFF1DB954).withValues(alpha: 0.15)
                              : const Color(0xFF2D5BE3).withValues(alpha: 0.1),
                        ),
                        child: Center(
                          child: _isVerified
                              ? const Icon(
                                  Icons.check_rounded,
                                  color: Color(0xFF1DB954),
                                  size: 42,
                                )
                              : const Icon(
                                  Icons.mark_email_unread_outlined,
                                  color: Color(0xFF2D5BE3),
                                  size: 40,
                                ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 22),

                    Text(
                      _isVerified
                          ? 'Successfully signed up!'
                          : 'Waiting for verification',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: _isVerified
                            ? const Color(0xFF1DB954)
                            : const Color(0xFF1A3A6B),
                      ),
                    ),

                    const SizedBox(height: 10),

                    Text(
                      _isVerified
                          ? 'Email verified. Setting up your profile...'
                          : 'Check your email and click the verification\nlink we sent you. This screen will update\nautomatically once verified.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFF6B7280),
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),

                    const SizedBox(height: 28),

                    if (_isVerified)
                      const SizedBox(
                        width: 26,
                        height: 26,
                        child: CircularProgressIndicator(
                          color: Color(0xFF1DB954),
                          strokeWidth: 2.5,
                        ),
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: OutlinedButton.icon(
                          onPressed: (_resendCooldown || _isResending)
                              ? null
                              : _resendEmail,
                          icon: _isResending
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Color(0xFF2D5BE3),
                                  ),
                                )
                              : Icon(
                                  Icons.refresh_rounded,
                                  color: _resendCooldown
                                      ? Colors.grey
                                      : const Color(0xFF2D5BE3),
                                  size: 18,
                                ),
                          label: Text(
                            _resendCooldown
                                ? 'Resend in ${_cooldownSeconds}s'
                                : 'Resend email',
                            style: TextStyle(
                              color: _resendCooldown
                                  ? Colors.grey
                                  : const Color(0xFF2D5BE3),
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: _resendCooldown
                                  ? Colors.grey.shade300
                                  : const Color(0xFF2D5BE3),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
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
}
