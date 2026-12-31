import 'package:supabase_flutter/supabase_flutter.dart';

class OpportunityService {
  final SupabaseClient _supabase = Supabase.instance.client;

  Future<Map<String, dynamic>?> getPublishedOpportunityById(int opportunityId) async {
    final response = await _supabase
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
          location,
          registration_link,
          fee,
          team_based,
          opportunity_types(type_name)
        ''')
        .eq('opportunity_id', opportunityId)
        .eq('status', 'published')
        .maybeSingle();

    return response == null ? null : Map<String, dynamic>.from(response);
  }

  Future<List<Map<String, dynamic>>> getPublishedOpportunities() async {
    final response = await _supabase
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
          location,
          registration_link,
          fee,
          team_based,
          opportunity_types(type_name)
        ''')
        .eq('status', 'published')
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }
}
