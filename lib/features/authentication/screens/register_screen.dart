import 'package:flutter/material.dart';

import '../services/auth_service.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final AuthService _authService = AuthService();

  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _usnController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  static const Map<String, String> _usnDepartmentCodes = {
    'CSE': 'CS',
    'CI': 'CI',
    'CY': 'CY',
    'CD': 'CD',
    'BT': 'BT',
    'ME': 'ME',
    'CV': 'CV',
    'ISE': 'IS',
    'AS': 'AS',
    'EEE': 'EE',
    'ETE': 'ET',
    'ECE': 'EC',
    'IEM': 'IM',
  };

  List<Map<String, dynamic>> _departments = [];

  String? _selectedDepartment;
  int? _selectedYear;

  bool _isLoadingDepartments = true;
  bool _isRegistering = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void initState() {
    super.initState();
    _loadDepartments();
  }

  Future<void> _loadDepartments() async {
    try {
      final departments = await _authService.getDepartments();

      if (!mounted) return;

      setState(() {
        _departments = departments;
        _isLoadingDepartments = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _isLoadingDepartments = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to load departments: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  String? _validateName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your name';
    }

    if (value.trim().length < 2) {
      return 'Name must contain at least 2 characters';
    }

    return null;
  }

  String? _validateUsername(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please choose a username';
    }

    final username = value.trim().toLowerCase();

    if (!RegExp(r'^[a-z0-9_]{3,20}$').hasMatch(username)) {
      return 'Use 3–20 lowercase letters, numbers or underscores';
    }

    return null;
  }

  String? _validateUsn(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your USN';
    }

    final usn = value.trim().toUpperCase();
    final usnRegex = RegExp(r'^1RV\d{2}[A-Z]{2}\d{3}$');

    if (!usnRegex.hasMatch(usn)) {
      return 'Enter a valid USN (e.g. 1RV24IS037)';
    }

    return null;
  }

  bool _isUsnDepartmentValid() {
    final usn = _usnController.text.trim().toUpperCase();

    if (_selectedDepartment == null || usn.length < 7) {
      return false;
    }

    final expectedCode = _usnDepartmentCodes[_selectedDepartment];

    if (expectedCode == null) return false;

    return usn.substring(5, 7) == expectedCode;
  }

  Future<void> _registerStudent() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedDepartment == null || _selectedYear == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select your department and academic year.'),
        ),
      );
      return;
    }

    if (!_isUsnDepartmentValid()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Your USN department code does not match '
            'the selected department.',
          ),
        ),
      );
      return;
    }

    setState(() => _isRegistering = true);

    try {
      final username = _usernameController.text.trim().toLowerCase();

      // Check username availability before creating the account.
      final available = await _authService.isUsernameAvailable(username);

      if (!available) {
        throw Exception('This username is already taken. Try another one.');
      }

      await _authService.registerStudent(
        name: _nameController.text.trim(),
        username: username,
        usn: _usnController.text.trim().toUpperCase(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
        departmentCode: _selectedDepartment!,
        academicYear: _selectedYear!,
      );

      if (!mounted) return;

      setState(() => _isRegistering = false);

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return AlertDialog(
            icon: const Icon(
              Icons.mark_email_read_outlined,
              size: 48,
              color: Colors.green,
            ),
            title: const Text('Verify Your Email'),
            content: Text(
              'Your account has been created successfully!\n\n'
              'We have sent a verification link to '
              '${_emailController.text.trim()}.\n\n'
              'Please verify your email before logging in.',
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Got it'),
              ),
            ],
          );
        },
      );

      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;

      setState(() => _isRegistering = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      suffixIcon: suffixIcon,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _usnController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Create Account'), centerTitle: true),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      Icons.school_outlined,
                      size: 65,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Join Campus Opportunities',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Create your student account to explore '
                      'hackathons and internships.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 32),

                    // FULL NAME
                    TextFormField(
                      controller: _nameController,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: _inputDecoration(
                        label: 'Full Name',
                        icon: Icons.person_outline,
                      ),
                      validator: _validateName,
                    ),
                    const SizedBox(height: 18),

                    // USERNAME
                    TextFormField(
                      controller: _usernameController,
                      textCapitalization: TextCapitalization.none,
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      decoration: _inputDecoration(
                        label: 'Username',
                        icon: Icons.alternate_email,
                      ).copyWith(helperText: '3–20 characters: a-z, 0-9 and _'),
                      validator: _validateUsername,
                    ),
                    const SizedBox(height: 18),

                    // USN
                    TextFormField(
                      controller: _usnController,
                      textCapitalization: TextCapitalization.characters,
                      textInputAction: TextInputAction.next,
                      maxLength: 10,
                      decoration:
                          _inputDecoration(
                            label: 'University Seat Number (USN)',
                            icon: Icons.badge_outlined,
                          ).copyWith(
                            counterText: '',
                            helperText: 'Example: 1RV24IS037',
                          ),
                      validator: _validateUsn,
                    ),
                    const SizedBox(height: 18),

                    // COLLEGE EMAIL
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      decoration: _inputDecoration(
                        label: 'College Email',
                        icon: Icons.email_outlined,
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your email';
                        }

                        final emailRegex = RegExp(
                          r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                        );

                        if (!emailRegex.hasMatch(value.trim())) {
                          return 'Please enter a valid email address';
                        }

                        return null;
                      },
                    ),
                    const SizedBox(height: 18),

                    // DEPARTMENT
                    if (_isLoadingDepartments)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else
                      DropdownButtonFormField<String>(
                        initialValue: _selectedDepartment,
                        isExpanded: true,
                        decoration: _inputDecoration(
                          label: 'Department',
                          icon: Icons.account_balance_outlined,
                        ),
                        hint: const Text('Select your department'),
                        items: _departments.map((department) {
                          return DropdownMenuItem<String>(
                            value: department['department_code'].toString(),
                            child: Text(
                              department['department_name'].toString(),
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setState(() => _selectedDepartment = value);
                        },
                        validator: (value) {
                          if (value == null) {
                            return 'Please select your department';
                          }
                          return null;
                        },
                      ),
                    const SizedBox(height: 18),

                    // ACADEMIC YEAR
                    DropdownButtonFormField<int>(
                      initialValue: _selectedYear,
                      isExpanded: true,
                      decoration: _inputDecoration(
                        label: 'Academic Year',
                        icon: Icons.calendar_today_outlined,
                      ),
                      hint: const Text('Select your academic year'),
                      items: [1, 2, 3, 4].map((year) {
                        return DropdownMenuItem<int>(
                          value: year,
                          child: Text('Year $year'),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() => _selectedYear = value);
                      },
                      validator: (value) {
                        if (value == null) {
                          return 'Please select your academic year';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 18),

                    // PASSWORD
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.next,
                      decoration: _inputDecoration(
                        label: 'Password',
                        icon: Icons.lock_outline,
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
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter a password';
                        }

                        if (value.length < 8) {
                          return 'Password must contain at least 8 characters';
                        }

                        return null;
                      },
                    ),
                    const SizedBox(height: 18),

                    // CONFIRM PASSWORD
                    TextFormField(
                      controller: _confirmPasswordController,
                      obscureText: _obscureConfirmPassword,
                      textInputAction: TextInputAction.done,
                      decoration: _inputDecoration(
                        label: 'Confirm Password',
                        icon: Icons.lock_reset_outlined,
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureConfirmPassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscureConfirmPassword =
                                  !_obscureConfirmPassword;
                            });
                          },
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please confirm your password';
                        }

                        if (value != _passwordController.text) {
                          return 'Passwords do not match';
                        }

                        return null;
                      },
                    ),
                    const SizedBox(height: 28),

                    // CREATE ACCOUNT
                    FilledButton(
                      onPressed: _isRegistering ? null : _registerStudent,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isRegistering
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text(
                              'Create Account',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'By registering, you agree to provide accurate '
                      'academic information.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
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
