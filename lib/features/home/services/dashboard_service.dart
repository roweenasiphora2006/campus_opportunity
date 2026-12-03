import 'package:supabase_flutter/supabase_flutter.dart';

class DashboardService {
  final SupabaseClient _supabase = Supabase.instance.client;

  Future<Map<String, dynamic>> loadDashboard() async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('No logged-in student found.');
    }

    final profile = await _supabase
        .from('students')
        .select('name, department_code, academic_year')
        .eq('student_id', user.id)
        .maybeSingle();

    final opportunitiesResponse = await _supabase
        .from('opportunities')
        .select('''
          opportunity_id,
          title,
          description,
          organizer,
          created_at,
          deadline,
          start_date,
          end_date,
          fee,
          location,
          registration_link,
          team_based,
          opportunity_types(type_name)
        ''')
        .eq('status', 'published')
        .order('created_at', ascending: false)
        .limit(6);

    final unreadRows = await _supabase
        .from('notifications')
        .select('opportunity_id')
        .eq('student_id', user.id)
        .eq('is_read', false);

    final unreadOpportunityIds = (unreadRows as List)
        .map((row) => int.tryParse(row['opportunity_id'].toString()))
        .whereType<int>()
        .toSet();

    final opportunities = List<Map<String, dynamic>>.from(
      opportunitiesResponse,
    );

    // Attach unread status to each opportunity.
    for (final opportunity in opportunities) {
      final id = int.tryParse(opportunity['opportunity_id'].toString());

      opportunity['is_new'] = id != null && unreadOpportunityIds.contains(id);
    }

    // Sort unread opportunities first.
    // Within each group, show the newest publication first.
    opportunities.sort((a, b) {
      final aIsNew = a['is_new'] == true;
      final bIsNew = b['is_new'] == true;

      if (aIsNew != bIsNew) {
        return aIsNew ? -1 : 1;
      }

      final aDate = DateTime.tryParse(a['created_at']?.toString() ?? '');

      final bDate = DateTime.tryParse(b['created_at']?.toString() ?? '');

      if (aDate == null && bDate == null) return 0;
      if (aDate == null) return 1;
      if (bDate == null) return -1;

      return bDate.compareTo(aDate);
    });

    return {
      'profile': profile,
      'opportunities': opportunities,
      'unreadOpportunityIds': unreadOpportunityIds,
    };
  }
}
