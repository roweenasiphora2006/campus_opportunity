import 'package:flutter/material.dart';

import '../services/profile_service.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final ProfileService _profileService = ProfileService();
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _usnController = TextEditingController();
  final _usernameController = TextEditingController();

  List<Map<String, dynamic>> _departments = [];
  String? _selectedDepartment;
  int? _selectedYear;

  bool _isLoading = true;
  bool _isSaving = false;
  String? _loadError;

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

  @override
  void initState() {
    super.initState();
    _loadFormData();
  }

  Future<void> _loadFormData() async {
    try {
      final results = await Future.wait([
        _profileService.getMyProfile(),
        _profileService.getDepartments(),
      ]);

      if (!mounted) return;

      final profile = results[0] as Map<String, dynamic>;
      final departments = results[1] as List<Map<String, dynamic>>;

      setState(() {
        _nameController.text = profile['name']?.toString() ?? '';
        _usnController.text = profile['usn']?.toString() ?? '';
        _usernameController.text = profile['username']?.toString() ?? '';

        _selectedDepartment = profile['department_code']?.toString();

        _selectedYear = int.tryParse(
          profile['academic_year']?.toString() ?? '',
        );

        _departments = departments;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loadError = e.toString();
        _isLoading = false;
      });
    }
  }

  String? _validateUsername(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please choose a username';
    }

    final username = value.trim().toLowerCase();

    if (!RegExp(r'^[a-z0-9_]{3,20}$').hasMatch(username)) {
      return 'Use 3–20 lowercase letters, numbers, or underscores';
    }

    return null;
  }

  String? _validateUsn(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your USN';
    }

    final usn = value.trim().toUpperCase();

    if (!RegExp(r'^1RV\d{2}[A-Z]{2}\d{3}$').hasMatch(usn)) {
      return 'Enter a valid USN (e.g. 1RV24IS037)';
    }

    final expectedCode = _selectedDepartment == null
        ? null
        : _usnDepartmentCodes[_selectedDepartment];

    if (expectedCode == null || usn.substring(5, 7) != expectedCode) {
      return 'USN department code must match your selected department';
    }

    return null;
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedDepartment == null || _selectedYear == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select your department and academic year.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      await _profileService.updateMyProfile(
        name: _nameController.text,
        usn: _usnController.text,
        username: _usernameController.text,
        departmentCode: _selectedDepartment!,
        academicYear: _selectedYear!,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated successfully.')),
      );

      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;

      setState(() => _isSaving = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usnController.dispose();
    _usernameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Edit Profile')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Unable to load profile information.\n\n$_loadError',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Keep your student information up to date.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 22),

                        TextFormField(
                          controller: _nameController,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Full name',
                            prefixIcon: Icon(Icons.person_outline),
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().length < 2) {
                              return 'Enter a name with at least 2 characters';
                            }
                            return null;
                          },
                        ),

                        const SizedBox(height: 18),

                        TextFormField(
                          controller: _usernameController,
                          textCapitalization: TextCapitalization.none,
                          autocorrect: false,
                          decoration: const InputDecoration(
                            labelText: 'Username',
                            prefixIcon: Icon(Icons.alternate_email),
                            helperText:
                                '3–20 characters. Letters, numbers and _ only.',
                            border: OutlineInputBorder(),
                          ),
                          validator: _validateUsername,
                          onChanged: (value) {
                            final normalized = value.toLowerCase();

                            if (value != normalized) {
                              final selection = _usernameController.selection;

                              _usernameController.value = TextEditingValue(
                                text: normalized,
                                selection: selection,
                              );
                            }
                          },
                        ),

                        const SizedBox(height: 18),

                        TextFormField(
                          controller: _usnController,
                          textCapitalization: TextCapitalization.characters,
                          maxLength: 10,
                          decoration: const InputDecoration(
                            labelText: 'University Seat Number (USN)',
                            prefixIcon: Icon(Icons.badge_outlined),
                            helperText: 'Example: 1RV24IS037',
                            border: OutlineInputBorder(),
                            counterText: '',
                          ),
                          validator: _validateUsn,
                        ),

                        const SizedBox(height: 18),

                        DropdownButtonFormField<String>(
                          initialValue:
                              _departments.any(
                                (department) =>
                                    department['department_code'] ==
                                    _selectedDepartment,
                              )
                              ? _selectedDepartment
                              : null,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Department',
                            prefixIcon: Icon(Icons.account_balance_outlined),
                            border: OutlineInputBorder(),
                          ),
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
                            setState(() {
                              _selectedDepartment = value;
                            });
                            _formKey.currentState?.validate();
                          },
                          validator: (value) => value == null
                              ? 'Please select your department'
                              : null,
                        ),

                        const SizedBox(height: 18),

                        DropdownButtonFormField<int>(
                          initialValue: _selectedYear,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Academic year',
                            prefixIcon: Icon(Icons.calendar_month_outlined),
                            border: OutlineInputBorder(),
                          ),
                          items: [1, 2, 3, 4].map((year) {
                            return DropdownMenuItem<int>(
                              value: year,
                              child: Text('Year $year'),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              _selectedYear = value;
                            });
                          },
                          validator: (value) => value == null
                              ? 'Please select your academic year'
                              : null,
                        ),

                        const SizedBox(height: 28),

                        FilledButton(
                          onPressed: _isSaving ? null : _saveProfile,
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                          child: _isSaving
                              ? const SizedBox(
                                  height: 22,
                                  width: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Save changes'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
