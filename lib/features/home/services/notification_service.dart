import 'package:supabase_flutter/supabase_flutter.dart';

class NotificationService {
  final SupabaseClient _supabase = Supabase.instance.client;

  Future<List<Map<String, dynamic>>> getNotifications({
    int limit = 1000,
  }) async {
    final user = _supabase.auth.currentUser;
    if (user == null) return [];

    final response = await _supabase
        .from('notifications')
        .select('''
          notification_id,
          student_id,
          opportunity_id,
          created_at,
          is_read,
          opportunity:opportunities(
            opportunity_id,
            title,
            description,
            organizer,
            deadline,
            start_date,
            end_date,
            fee,
            location,
            registration_link,
            team_based,
            opportunity_types(type_name)
          )
        ''')
        .eq('student_id', user.id)
        .order('created_at', ascending: false)
        .limit(limit);

    return (response as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<Set<int>> getUnreadOpportunityIds() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return {};

    final rows = await _supabase
        .from('notifications')
        .select('opportunity_id')
        .eq('student_id', user.id)
        .eq('is_read', false);

    return (rows as List)
        .map((row) => int.tryParse(row['opportunity_id'].toString()))
        .whereType<int>()
        .toSet();
  }

  Future<void> markAsRead(int notificationId) async {
    final user = _supabase.auth.currentUser;
    if (user == null) throw Exception('No logged-in student found.');

    await _supabase
        .from('notifications')
        .update({'is_read': true})
        .eq('notification_id', notificationId)
        .eq('student_id', user.id);
  }

  Future<void> markOpportunityAsRead(int opportunityId) async {
    final user = _supabase.auth.currentUser;
    if (user == null) throw Exception('No logged-in student found.');

    await _supabase
        .from('notifications')
        .update({'is_read': true})
        .eq('student_id', user.id)
        .eq('opportunity_id', opportunityId)
        .eq('is_read', false);
  }

  Future<void> markAllAsRead() async {
    final user = _supabase.auth.currentUser;
    if (user == null) throw Exception('No logged-in student found.');

    await _supabase
        .from('notifications')
        .update({'is_read': true})
        .eq('student_id', user.id)
        .eq('is_read', false);
  }
}
