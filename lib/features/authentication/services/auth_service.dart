import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Native apps may have a file:// base URI. Only use a browser origin on web;
  // on mobile, let Supabase use its configured Site URL.
  String? get _emailRedirectTo {
    if (!kIsWeb) return null;

    final uri = Uri.base;
    if (uri.scheme == 'http' || uri.scheme == 'https') {
      return uri.origin;
    }

    return null;
  }

  // 1. FETCH DEPARTMENTS

  Future<List<Map<String, dynamic>>> getDepartments() async {
    try {
      final response = await _supabase
          .from('departments')
          .select('department_code, department_name')
          .order('department_name');

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      throw Exception('Unable to fetch departments: $e');
    }
  }

  // 2. CHECK USERNAME AVAILABILITY

  Future<bool> isUsernameAvailable(String username) async {
    final normalized = username.trim().toLowerCase();

    if (!RegExp(r'^[a-z0-9_]{3,20}$').hasMatch(normalized)) {
      throw Exception(
        'Username must contain 3–20 lowercase letters, numbers or underscores.',
      );
    }

    try {
      final response = await _supabase.rpc(
        'is_username_available',
        params: {'p_username': normalized},
      );

      return response == true;
    } catch (e) {
      throw Exception('Unable to check username availability: $e');
    }
  }

  // 3. STUDENT REGISTRATION

  Future<AuthResponse> registerStudent({
    required String name,
    required String username,
    required String usn,
    required String email,
    required String password,
    required String departmentCode,
    required int academicYear,
  }) async {
    final normalizedUsername = username.trim().toLowerCase();

    try {
      final available = await isUsernameAvailable(normalizedUsername);

      if (!available) {
        throw Exception('This username is already taken.');
      }

      return await _supabase.auth.signUp(
        email: email.trim().toLowerCase(),
        password: password,
        emailRedirectTo: _emailRedirectTo,
        data: {
          'name': name.trim(),
          'username': normalizedUsername,
          'usn': usn.trim().toUpperCase(),
          'department_code': departmentCode,
          'academic_year': academicYear,
        },
      );
    } on AuthException {
      rethrow;
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Registration failed: $e');
    }
  }

  // 4. RESEND EMAIL VERIFICATION

  Future<void> resendVerificationEmail(String email) async {
    try {
      await _supabase.auth.resend(
        type: OtpType.signup,
        email: email.trim(),
        emailRedirectTo: _emailRedirectTo,
      );
    } on AuthException {
      rethrow;
    } catch (e) {
      throw Exception('Unable to resend verification email: $e');
    }
  }

  // 5. STUDENT LOGIN

  Future<AuthResponse> loginStudent({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _supabase.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );

      if (response.user != null) {
        await ensureStudentProfile(response.user!);
      }

      return response;
    } on AuthException {
      rethrow;
    } catch (e) {
      throw Exception('Login failed: $e');
    }
  }

  // 6. CREATE OR COMPLETE STUDENT PROFILE

  Future<void> ensureStudentProfile(User user) async {
    try {
      final metadata = user.userMetadata ?? {};

      final existingProfile = await _supabase
          .from('students')
          .select('student_id, usn, username')
          .eq('student_id', user.id)
          .maybeSingle();

      if (existingProfile != null) {
        final updates = <String, dynamic>{};

        final existingUsn = existingProfile['usn'];
        final metadataUsn = metadata['usn'];

        if ((existingUsn == null || existingUsn.toString().isEmpty) &&
            metadataUsn != null) {
          updates['usn'] = metadataUsn.toString().trim().toUpperCase();
        }

        final existingUsername = existingProfile['username'];
        final metadataUsername = metadata['username'];

        if ((existingUsername == null || existingUsername.toString().isEmpty) &&
            metadataUsername != null) {
          updates['username'] = metadataUsername
              .toString()
              .trim()
              .toLowerCase();
        }

        if (updates.isNotEmpty) {
          await _supabase
              .from('students')
              .update(updates)
              .eq('student_id', user.id);
        }

        return;
      }

      final name = metadata['name'];
      final username = metadata['username'];
      final usn = metadata['usn'];
      final departmentCode = metadata['department_code'];
      final academicYear = metadata['academic_year'];

      if (name == null ||
          username == null ||
          usn == null ||
          departmentCode == null ||
          academicYear == null ||
          user.email == null) {
        throw Exception(
          'Student profile information is incomplete. '
          'Please contact the administrator.',
        );
      }

      await _supabase.from('students').insert({
        'student_id': user.id,
        'name': name,
        'username': username.toString().trim().toLowerCase(),
        'usn': usn.toString().trim().toUpperCase(),
        'email': user.email,
        'department_code': departmentCode,
        'academic_year': academicYear,
      });
    } catch (e) {
      throw Exception('Unable to create student profile: $e');
    }
  }

  // 7. REQUEST EMAIL CHANGE

  Future<void> requestEmailChange(String newEmail) async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('You must be logged in to change your email.');
    }

    final normalizedEmail = newEmail.trim().toLowerCase();

    if (normalizedEmail.isEmpty) {
      throw Exception('Please enter a new email address.');
    }

    if (normalizedEmail == user.email?.toLowerCase()) {
      throw Exception('This is already your current email address.');
    }

    try {
      await _supabase.auth.updateUser(
        UserAttributes(email: normalizedEmail),
        emailRedirectTo: _emailRedirectTo,
      );
    } on AuthException {
      rethrow;
    } catch (e) {
      throw Exception('Unable to request email change: $e');
    }
  }

  // 8. CHANGE PASSWORD

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _supabase.auth.currentUser;

    if (user == null || user.email == null) {
      throw Exception('You must be logged in to change your password.');
    }

    if (currentPassword.isEmpty || newPassword.isEmpty) {
      throw Exception('Please fill in all password fields.');
    }

    if (newPassword.length < 8) {
      throw Exception('Your new password must contain at least 8 characters.');
    }

    if (currentPassword == newPassword) {
      throw Exception('Your new password must be different.');
    }

    try {
      await _supabase.auth.signInWithPassword(
        email: user.email!,
        password: currentPassword,
      );

      await _supabase.auth.updateUser(UserAttributes(password: newPassword));
    } on AuthException {
      rethrow;
    } catch (e) {
      throw Exception('Unable to change password: $e');
    }
  }

  // 9. FORGOT PASSWORD

  Future<void> resetPassword(String email) async {
    try {
      await _supabase.auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: _emailRedirectTo,
      );
    } on AuthException {
      rethrow;
    } catch (e) {
      throw Exception('Unable to send password reset email: $e');
    }
  }

  // 10. LOGOUT

  Future<void> logout() async {
    await _supabase.auth.signOut();
  }

  // 11. CURRENT USER

  User? get currentUser => _supabase.auth.currentUser;

  // 12. AUTHENTICATION STATUS

  bool get isLoggedIn => currentUser != null;
}
