import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/theme/theme_provider.dart';
import '../services/auth_service.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final AuthService _authService = AuthService();

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _isResettingPassword = false;
  bool _isResendingVerification = false;
  bool _obscurePassword = true;

  // --------------------------------------------------
  // 1. LOGIN
  // --------------------------------------------------

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    try {
      await _authService.loginStudent(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return AlertDialog(
            icon: const Icon(
              Icons.check_circle_outline,
              color: Colors.green,
              size: 48,
            ),
            title: const Text('Login Successful'),
            content: const Text(
              'You have successfully logged in. '
              'Your student profile is ready.',
            ),
            actions: [
              FilledButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                },
                child: const Text('Continue'),
              ),
            ],
          );
        },
      );
    } on AuthException catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      if (e.code == 'email_not_confirmed') {
        _showVerificationRequiredDialog();
      } else {
        _showError(e.message);
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showError(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  // --------------------------------------------------
  // 2. EMAIL VERIFICATION REQUIRED DIALOG
  // --------------------------------------------------

  Future<void> _showVerificationRequiredDialog() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(
            Icons.mark_email_unread_outlined,
            color: Colors.orange,
            size: 48,
          ),
          title: const Text('Email Not Verified'),
          content: const Text(
            'You need to verify your email address before '
            'logging in.\n\n'
            'Would you like us to send you a fresh verification link?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Later'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                _resendVerificationEmail();
              },
              child: const Text('Resend Email'),
            ),
          ],
        );
      },
    );
  }

  // --------------------------------------------------
  // 3. RESEND VERIFICATION EMAIL
  // --------------------------------------------------

  Future<void> _resendVerificationEmail() async {
    final email = _emailController.text.trim();

    if (email.isEmpty ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      _showError('Please enter a valid email address first.');
      return;
    }

    setState(() {
      _isResendingVerification = true;
    });

    try {
      await _authService.resendVerificationEmail(email);

      if (!mounted) return;

      setState(() {
        _isResendingVerification = false;
      });

      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            icon: const Icon(
              Icons.mark_email_read_outlined,
              color: Colors.green,
              size: 48,
            ),
            title: const Text('Verification Email Sent'),
            content: Text(
              'A new verification link has been requested for:\n\n'
              '$email\n\n'
              'Please open the latest email and click the '
              'verification link promptly. Check your spam folder too.',
            ),
            actions: [
              FilledButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                },
                child: const Text('Got it'),
              ),
            ],
          );
        },
      );
    } on AuthException catch (e) {
      if (!mounted) return;

      setState(() {
        _isResendingVerification = false;
      });

      _showError(e.message);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isResendingVerification = false;
      });

      _showError(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  // --------------------------------------------------
  // 4. FORGOT PASSWORD
  // --------------------------------------------------

  Future<void> _forgotPassword() async {
    final email = _emailController.text.trim();

    if (email.isEmpty ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      _showError('Please enter your registered email first.');
      return;
    }

    setState(() {
      _isResettingPassword = true;
    });

    try {
      await _authService.resetPassword(email);

      if (!mounted) return;

      setState(() {
        _isResettingPassword = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'If an account exists for this email, '
            'password reset instructions will be sent.',
          ),
        ),
      );
    } on AuthException catch (e) {
      if (!mounted) return;

      setState(() {
        _isResettingPassword = false;
      });

      _showError(e.message);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isResettingPassword = false;
      });

      _showError(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  // --------------------------------------------------
  // 5. ERROR MESSAGE
  // --------------------------------------------------

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  // --------------------------------------------------
  // 6. THEME SELECTION
  // --------------------------------------------------

  void _changeTheme(ThemeMode mode) {
    Provider.of<ThemeProvider>(context, listen: false).setTheme(mode);
  }

  // --------------------------------------------------
  // 7. DISPOSE
  // --------------------------------------------------

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();

    super.dispose();
  }

  // --------------------------------------------------
  // 8. LOGIN SCREEN UI
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        actions: [
          PopupMenuButton<ThemeMode>(
            tooltip: 'Change theme',
            icon: const Icon(Icons.palette_outlined),
            onSelected: _changeTheme,
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: ThemeMode.system,
                child: Row(
                  children: [
                    Icon(Icons.settings_suggest_outlined),
                    SizedBox(width: 12),
                    Text('System'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: ThemeMode.light,
                child: Row(
                  children: [
                    Icon(Icons.light_mode_outlined),
                    SizedBox(width: 12),
                    Text('Light'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: ThemeMode.dark,
                child: Row(
                  children: [
                    Icon(Icons.dark_mode_outlined),
                    SizedBox(width: 12),
                    Text('Dark'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),

      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 35),

                    // APP ICON
                    Icon(
                      Icons.school_outlined,
                      size: 75,
                      color: theme.colorScheme.primary,
                    ),

                    const SizedBox(height: 24),

                    // HEADING
                    Text(
                      'Welcome Back!',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 10),

                    Text(
                      'Sign in to explore hackathons '
                      'and internships.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),

                    const SizedBox(height: 45),

                    // EMAIL FIELD
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'Email Address',
                        prefixIcon: const Icon(Icons.email_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your email';
                        }

                        if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                            .hasMatch(value.trim())) {
                          return 'Please enter a valid email';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 20),

                    // PASSWORD FIELD
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _login(),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter your password';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 8),

                    // FORGOT PASSWORD
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _isResettingPassword
                            ? null
                            : _forgotPassword,
                        child: _isResettingPassword
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Forgot Password?'),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // LOGIN BUTTON
                    FilledButton(
                      onPressed: _isLoading ? null : _login,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text(
                              'Login',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),

                    const SizedBox(height: 20),

                    // RESEND VERIFICATION EMAIL
                    Column(
                      children: [
                        const Text(
                          "Didn't receive your verification email?",
                          textAlign: TextAlign.center,
                        ),
                        TextButton(
                          onPressed: _isResendingVerification
                              ? null
                              : _resendVerificationEmail,
                          child: _isResendingVerification
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Resend Verification Email'),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // REGISTRATION NAVIGATION
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Flexible(child: Text("Don't have an account?")),
                        TextButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const RegisterScreen(),
                              ),
                            );
                          },
                          child: const Text('Register'),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // FOOTER
                    Text(
                      'Campus Opportunities',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.secondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
