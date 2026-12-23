import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/auth_service.dart';
import '../style/app_style.dart';
import '../utils/input_validators.dart';
import 'home_screen.dart';

/// Login / Sign Up screen with tab-based switching.
class LoginScreen extends StatefulWidget {
  final int initialTab;
  const LoginScreen({super.key, this.initialTab = 0});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _obscureLogin = true;
  bool _obscureSignup = true;
  bool _loading = false;

  // Login form
  final _loginFormKey = GlobalKey<FormState>();
  final _loginEmailCtrl = TextEditingController();
  final _loginPasswordCtrl = TextEditingController();

  // Sign up form
  final _signupFormKey = GlobalKey<FormState>();
  final _signupNameCtrl = TextEditingController();
  final _signupEmailCtrl = TextEditingController();
  final _signupPasswordCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _loginEmailCtrl.dispose();
    _loginPasswordCtrl.dispose();
    _signupNameCtrl.dispose();
    _signupEmailCtrl.dispose();
    _signupPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!(_loginFormKey.currentState?.validate() ?? false)) return;
    setState(() => _loading = true);
    final result = await AuthService().login(
      email: _loginEmailCtrl.text,
      password: _loginPasswordCtrl.text,
    );
    if (!mounted) return;
    if (result.success) {
      if (result.warning != null) {
        _showError(result.warning!);
      } else {
        _showSuccess(result.message);
      }
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomeScreen()),
        (_) => false,
      );
    } else {
      setState(() => _loading = false);
      _showError(result.message);
    }
  }

  Future<void> _signUp() async {
    if (!(_signupFormKey.currentState?.validate() ?? false)) return;
    setState(() => _loading = true);
    final result = await AuthService().signUp(
      fullName: _signupNameCtrl.text,
      email: _signupEmailCtrl.text,
      password: _signupPasswordCtrl.text,
    );
    if (!mounted) return;
    if (result.success) {
      if (result.warning != null) {
        _showError(result.warning!);
      } else {
        _showSuccess(result.message);
      }
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomeScreen()),
        (_) => false,
      );
    } else {
      setState(() => _loading = false);
      _showError(result.message);
    }
  }

  Future<void> _forgotPassword() async {
    final resetEmailCtrl = TextEditingController(
      text: _loginEmailCtrl.text.trim(),
    );
    final submittedEmail = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter your registered email address to receive password reset instructions.',
              style: AppStyle.captionStatic,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: resetEmailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: AppStyle.inputDecoration(
                label: 'Email Address',
                prefixIcon: Icons.email_outlined,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: AppStyle.primaryButton,
            onPressed: () => Navigator.of(ctx).pop(resetEmailCtrl.text.trim()),
            child: const Text('Send Link'),
          ),
        ],
      ),
    );
    resetEmailCtrl.dispose();
    if (submittedEmail == null || !mounted) return;

    setState(() => _loading = true);
    final result = await AuthService().sendPasswordResetEmail(submittedEmail);
    if (!mounted) return;
    setState(() => _loading = false);
    if (result.success) {
      _showSuccess(result.message);
    } else {
      _showError(result.message);
    }
  }

  void _showSuccess(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: GoogleFonts.lato(color: Colors.white)),
        backgroundColor: AppStyle.successGreen,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: GoogleFonts.lato(color: Colors.white)),
        backgroundColor: AppStyle.errorRed,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppStyle.warmCream,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 24),
                // Back button
                IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                  color: AppStyle.darkBrown,
                  padding: EdgeInsets.zero,
                ),
                const SizedBox(height: 16),
                // Header
                Text('Welcome\nBack!',
                    style: AppStyle.heading1Static.copyWith(height: 1.2)),
                const SizedBox(height: 8),
                Text(
                  'Sign in to your wardrobe or create a new account.',
                  style: AppStyle.captionStatic,
                ),
                const SizedBox(height: 28),
                // Tab bar
                Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppStyle.lightBorder,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    indicator: BoxDecoration(
                      color: AppStyle.dustyPink,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    indicatorSize: TabBarIndicatorSize.tab,
                    labelColor: Colors.white,
                    unselectedLabelColor: AppStyle.mutedGrey,
                    labelStyle: GoogleFonts.lato(
                        fontSize: 14, fontWeight: FontWeight.w700),
                    unselectedLabelStyle: GoogleFonts.lato(
                        fontSize: 14, fontWeight: FontWeight.w400),
                    dividerColor: Colors.transparent,
                    tabs: const [
                      Tab(text: 'Login'),
                      Tab(text: 'Sign Up'),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                // Forms
                SizedBox(
                  height: 410,
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildLoginForm(),
                      _buildSignupForm(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoginForm() {
    return Form(
      key: _loginFormKey,
      child: Column(
        children: [
          TextFormField(
            controller: _loginEmailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: AppStyle.inputDecoration(
              label: 'Email Address',
              prefixIcon: Icons.email_outlined,
            ),
            validator: InputValidators.email,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _loginPasswordCtrl,
            obscureText: _obscureLogin,
            decoration: AppStyle.inputDecoration(
              label: 'Password',
              prefixIcon: Icons.lock_outline,
              suffix: GestureDetector(
                onTap: () => setState(() => _obscureLogin = !_obscureLogin),
                child: Icon(
                  _obscureLogin
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                  color: AppStyle.mutedGrey,
                ),
              ),
            ),
            validator: (v) =>
                v == null || v.isEmpty ? 'Please enter your password.' : null,
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _loading ? null : _forgotPassword,
              child: Text(
                'Forgot Password?',
                style: GoogleFonts.lato(
                  color: AppStyle.dustyPink,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: AppStyle.primaryButton,
              onPressed: _loading ? null : _login,
              child: _loading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Login'),
            ),
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () => _tabController.animateTo(1),
            child: Text(
              "Don't have an account? Sign Up",
              style: GoogleFonts.lato(
                  color: AppStyle.dustyPink, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSignupForm() {
    return Form(
      key: _signupFormKey,
      child: Column(
        children: [
          TextFormField(
            controller: _signupNameCtrl,
            textCapitalization: TextCapitalization.words,
            decoration: AppStyle.inputDecoration(
              label: 'Full Name',
              prefixIcon: Icons.person_outline,
            ),
            validator: InputValidators.name,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _signupEmailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: AppStyle.inputDecoration(
              label: 'Email Address',
              prefixIcon: Icons.email_outlined,
            ),
            validator: InputValidators.email,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _signupPasswordCtrl,
            obscureText: _obscureSignup,
            decoration: AppStyle.inputDecoration(
              label: 'Password',
              prefixIcon: Icons.lock_outline,
              hint: 'At least 6 characters',
              suffix: GestureDetector(
                onTap: () => setState(() => _obscureSignup = !_obscureSignup),
                child: Icon(
                  _obscureSignup
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                  color: AppStyle.mutedGrey,
                ),
              ),
            ),
            validator: InputValidators.password,
          ),
          const SizedBox(height: 28),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: AppStyle.primaryButton,
              onPressed: _loading ? null : _signUp,
              child: _loading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Create Account'),
            ),
          ),
        ],
      ),
    );
  }
}
