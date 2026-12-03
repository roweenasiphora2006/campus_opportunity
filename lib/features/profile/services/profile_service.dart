import 'package:supabase_flutter/supabase_flutter.dart';

class ProfileService {
  final SupabaseClient _supabase = Supabase.instance.client;

  Future<Map<String, dynamic>> getMyProfile() async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('You must be logged in to view your profile.');
    }

    final profile = await _supabase
        .from('students')
        .select(
          'student_id, name, email, usn, username, department_code, academic_year',
        )
        .eq('student_id', user.id)
        .maybeSingle();

    if (profile == null) {
      throw Exception(
        'Your student profile could not be found. '
        'Please log out and log in again.',
      );
    }

    // Synchronize the database email after Supabase Auth confirms the change.
    final authenticatedEmail = user.email;
    final storedEmail = profile['email']?.toString();

    if (authenticatedEmail != null &&
        authenticatedEmail.toLowerCase() != storedEmail?.toLowerCase()) {
      await _supabase
          .from('students')
          .update({'email': authenticatedEmail})
          .eq('student_id', user.id);

      profile['email'] = authenticatedEmail;
    }

    final departmentCode = profile['department_code']?.toString();
    String? departmentName;

    if (departmentCode != null && departmentCode.isNotEmpty) {
      final department = await _supabase
          .from('departments')
          .select('department_name')
          .eq('department_code', departmentCode)
          .maybeSingle();

      departmentName = department?['department_name']?.toString();
    }

    return {
      ...profile,
      'department_name': departmentName ?? departmentCode ?? 'Not specified',
    };
  }

  Future<List<Map<String, dynamic>>> getDepartments() async {
    final response = await _supabase
        .from('departments')
        .select('department_code, department_name')
        .order('department_name');

    return List<Map<String, dynamic>>.from(response);
  }

  Future<void> updateMyProfile({
    required String name,
    required String usn,
    required String username,
    required String departmentCode,
    required int academicYear,
  }) async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('You must be logged in to update your profile.');
    }

    final normalizedUsername = username.trim().toLowerCase();

    if (!RegExp(r'^[a-z0-9_]{3,20}$').hasMatch(normalizedUsername)) {
      throw Exception(
        'Username must contain 3–20 lowercase letters, numbers, or underscores.',
      );
    }

    // Fetch the existing username to allow students to keep their own username.
    final currentProfile = await _supabase
        .from('students')
        .select('username')
        .eq('student_id', user.id)
        .maybeSingle();

    if (currentProfile == null) {
      throw Exception('Your student profile could not be found.');
    }

    final currentUsername = currentProfile['username']
        ?.toString()
        .toLowerCase();

    // Check availability only when the username is actually changing.
    if (currentUsername != normalizedUsername) {
      final isAvailable = await _supabase.rpc(
        'is_username_available',
        params: {'p_username': normalizedUsername},
      );

      if (isAvailable != true) {
        throw Exception(
          'This username is already taken. Please choose another.',
        );
      }
    }

    try {
      await _supabase
          .from('students')
          .update({
            'name': name.trim(),
            'usn': usn.trim().toUpperCase(),
            'username': normalizedUsername,
            'department_code': departmentCode,
            'academic_year': academicYear,
          })
          .eq('student_id', user.id);
    } on PostgrestException catch (e) {
      if (e.code == '23505') {
        throw Exception('This username or USN is already in use.');
      }
      rethrow;
    }
  }
}
