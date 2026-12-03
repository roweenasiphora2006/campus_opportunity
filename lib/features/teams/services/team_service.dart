import 'package:supabase_flutter/supabase_flutter.dart';

class TeamService {
  final SupabaseClient _supabase = Supabase.instance.client;

  String get _userId {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('User is not logged in.');
    }

    return user.id;
  }

  String get currentUserId => _userId;

  // 1. Express interest in finding a team
  Future<int> setOpportunityInterest(int opportunityId) async {
    final response = await _supabase.rpc(
      'set_opportunity_interest',
      params: {'p_opportunity_id': opportunityId},
    );

    return (response as num).toInt();
  }

  // 2. Update interest status
  Future<void> updateInterestStatus(int opportunityId, String status) async {
    await _supabase.rpc(
      'update_opportunity_interest_status',
      params: {'p_opportunity_id': opportunityId, 'p_status': status},
    );
  }

  // 3. Mark that the student has found a team
  Future<void> markAsFoundTeam(int opportunityId) async {
    await updateInterestStatus(opportunityId, 'found_team');
  }

  // 4. Remove interest
  Future<void> removeInterest(int opportunityId) async {
    await _supabase.rpc(
      'remove_opportunity_interest',
      params: {'p_opportunity_id': opportunityId},
    );
  }

  // 5. Get the current student's interests
  Future<List<Map<String, dynamic>>> getMyInterests() async {
    final response = await _supabase
        .from('opportunity_interests')
        .select('''
          interest_id,
          opportunity_id,
          status,
          created_at,
          opportunities (
            title,
            deadline,
            team_based,
            status
          )
        ''')
        .eq('student_id', _userId)
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  // 6. Find other students looking for a team
  Future<List<Map<String, dynamic>>> getMatchingStudents(
    int opportunityId,
  ) async {
    final response = await _supabase.rpc(
      'search_opportunity_matches',
      params: {'p_opportunity_id': opportunityId},
    );

    return List<Map<String, dynamic>>.from(response);
  }

  // 7. Create or retrieve an opportunity-specific conversation
  Future<int> createConversation({
    required String otherStudentId,
    required int opportunityId,
  }) async {
    final response = await _supabase.rpc(
      'create_direct_conversation',
      params: {
        'p_other_student_id': otherStudentId,
        'p_opportunity_id': opportunityId,
      },
    );

    return (response as num).toInt();
  }

  // 8. Search students for general Chats.
  // Matches name, username, email and USN.
  Future<List<Map<String, dynamic>>> searchStudentsForChat(String query) async {
    final searchQuery = query.trim();

    if (searchQuery.length < 2) {
      return [];
    }

    final response = await _supabase.rpc(
      'search_students_for_chat',
      params: {'p_search_query': searchQuery},
    );

    return List<Map<String, dynamic>>.from(response);
  }

  // 9. Create or retrieve a general conversation.
  // This conversation is independent of any opportunity.
  Future<int> createGeneralConversation({
    required String otherStudentId,
  }) async {
    final response = await _supabase.rpc(
      'create_direct_conversation',
      params: {'other_student_id': otherStudentId},
    );

    return (response as num).toInt();
  }

  // 10. Get all personal conversations
  Future<List<Map<String, dynamic>>> getMyConversations() async {
    final response = await _supabase.rpc('get_my_direct_conversations');

    return List<Map<String, dynamic>>.from(response);
  }

  // 11. Get messages for a conversation
  Future<List<Map<String, dynamic>>> getMessages(int conversationId) async {
    final response = await _supabase
        .from('direct_messages')
        .select('''
          message_id,
          conversation_id,
          sender_student_id,
          message_text,
          sent_at,
          is_read
        ''')
        .eq('conversation_id', conversationId)
        .order('sent_at', ascending: true);

    return List<Map<String, dynamic>>.from(response);
  }

  // 12. Send a message
  Future<void> sendMessage({
    required int conversationId,
    required String message,
  }) async {
    final trimmedMessage = message.trim();

    if (trimmedMessage.isEmpty) {
      throw Exception('Message cannot be empty.');
    }

    if (trimmedMessage.length > 5000) {
      throw Exception('Message cannot exceed 5000 characters.');
    }

    await _supabase.from('direct_messages').insert({
      'conversation_id': conversationId,
      'sender_student_id': _userId,
      'message_text': trimmedMessage,
    });
  }

  // 13. Mark received messages as read
  Future<void> markMessagesAsRead(int conversationId) async {
    await _supabase.rpc(
      'mark_direct_messages_read',
      params: {'p_conversation_id': conversationId},
    );
  }

  // 14. Realtime message stream
  Stream<List<Map<String, dynamic>>> streamMessages(int conversationId) {
    return _supabase
        .from('direct_messages')
        .stream(primaryKey: ['message_id'])
        .eq('conversation_id', conversationId)
        .order('sent_at', ascending: true);
  }
}
