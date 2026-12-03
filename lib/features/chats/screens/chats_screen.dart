import 'package:flutter/material.dart';

import '../../teams/services/team_service.dart';
import '../../teams/screens/team_chat_screen.dart';

class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key});

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  final TeamService _teamService = TeamService();
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _searchResults = [];
  List<Map<String, dynamic>> _conversations = [];

  bool _isSearching = false;
  bool _isLoadingChats = true;
  bool _isOpeningChat = false;
  String? _searchError;
  String? _chatError;

  int _searchRequestNumber = 0;

  @override
  void initState() {
    super.initState();
    _loadConversations();
  }

  Future<void> _loadConversations() async {
    try {
      final results = await _teamService.getMyConversations();

      if (!mounted) return;

      setState(() {
        // General conversations only.
        // Opportunity-specific conversations remain in Teams.
        _conversations = results.where((conversation) {
          return conversation['opportunity_id'] == null;
        }).toList();

        _isLoadingChats = false;
        _chatError = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoadingChats = false;
        _chatError = e.toString();
      });
    }
  }

  Future<void> _searchStudents(String query) async {
    final requestNumber = ++_searchRequestNumber;
    final trimmedQuery = query.trim();

    if (trimmedQuery.length < 2) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
        _searchError = null;
      });
      return;
    }

    setState(() {
      _isSearching = true;
      _searchError = null;
    });

    try {
      final results = await _teamService.searchStudentsForChat(trimmedQuery);

      if (!mounted || requestNumber != _searchRequestNumber) return;

      setState(() {
        _searchResults = results;
        _isSearching = false;
      });
    } catch (e) {
      if (!mounted || requestNumber != _searchRequestNumber) return;

      setState(() {
        _searchResults = [];
        _isSearching = false;
        _searchError = e.toString();
      });
    }
  }

  Future<void> _openGeneralChat(Map<String, dynamic> student) async {
    if (_isOpeningChat) return;

    setState(() => _isOpeningChat = true);

    try {
      final conversationId = await _teamService.createGeneralConversation(
        otherStudentId: student['student_id'].toString(),
      );

      if (!mounted) return;

      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TeamChatScreen(
            conversationId: conversationId,
            otherStudentName: student['name']?.toString() ?? 'Student',
            opportunityTitle: 'Personal chat',
          ),
        ),
      );

      if (!mounted) return;

      await _loadConversations();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isOpeningChat = false);
      }
    }
  }

  Future<void> _openExistingChat(Map<String, dynamic> conversation) async {
    final conversationId = int.tryParse(
      conversation['conversation_id'].toString(),
    );

    if (conversationId == null) return;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TeamChatScreen(
          conversationId: conversationId,
          otherStudentName:
              conversation['other_student_name']?.toString() ?? 'Student',
          opportunityTitle: 'Personal chat',
        ),
      ),
    );

    if (!mounted) return;

    await _loadConversations();
  }

  String _formatTime(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');

    if (date == null) return '';

    final local = date.toLocal();
    final now = DateTime.now();

    final isToday =
        local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;

    if (isToday) {
      final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
      final minute = local.minute.toString().padLeft(2, '0');
      final period = local.hour >= 12 ? 'PM' : 'AM';

      return '$hour:$minute $period';
    }

    if (local.year == now.year) {
      return '${local.day}/${local.month}';
    }

    return '${local.day}/${local.month}/${local.year}';
  }

  Widget _buildStudentTile(Map<String, dynamic> student) {
    final theme = Theme.of(context);

    final name = student['name']?.toString() ?? 'Student';
    final username = student['username']?.toString();
    final department = student['department_code']?.toString() ?? '';
    final year = student['academic_year'];

    final details = [
      if (department.isNotEmpty) department,
      if (year != null) 'Year $year',
    ].join(' • ');

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: theme.colorScheme.primaryContainer,
        child: Text(
          name.isNotEmpty ? name[0].toUpperCase() : '?',
          style: TextStyle(
            color: theme.colorScheme.onPrimaryContainer,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (username != null && username.isNotEmpty) Text('@$username'),
          if (details.isNotEmpty)
            Text(
              details,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
      trailing: const Icon(Icons.message_outlined),
      onTap: _isOpeningChat ? null : () => _openGeneralChat(student),
    );
  }

  Widget _buildConversationTile(Map<String, dynamic> conversation) {
    final theme = Theme.of(context);

    final name = conversation['other_student_name']?.toString() ?? 'Student';

    final lastMessage =
        conversation['last_message']?.toString() ?? 'Start a conversation';

    final unreadCount =
        int.tryParse(conversation['unread_count']?.toString() ?? '0') ?? 0;

    final time = _formatTime(conversation['last_message_at']);

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: theme.colorScheme.secondaryContainer,
        child: Text(
          name.isNotEmpty ? name[0].toUpperCase() : '?',
          style: TextStyle(
            color: theme.colorScheme.onSecondaryContainer,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      title: Text(
        name,
        style: TextStyle(
          fontWeight: unreadCount > 0 ? FontWeight.bold : FontWeight.w600,
        ),
      ),
      subtitle: Text(lastMessage, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (time.isNotEmpty) Text(time, style: theme.textTheme.labelSmall),
          if (unreadCount > 0) ...[
            const SizedBox(height: 5),
            CircleAvatar(
              radius: 10,
              backgroundColor: theme.colorScheme.primary,
              child: Text(
                unreadCount > 99 ? '99+' : '$unreadCount',
                style: TextStyle(
                  fontSize: 10,
                  color: theme.colorScheme.onPrimary,
                ),
              ),
            ),
          ],
        ],
      ),
      onTap: () => _openExistingChat(conversation),
    );
  }

  Widget _buildSearchSection() {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Find students',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _searchController,
          onChanged: _searchStudents,
          decoration: InputDecoration(
            hintText: 'Name, username, email or USN',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    onPressed: () {
                      _searchController.clear();
                      _searchStudents('');
                    },
                    icon: const Icon(Icons.close),
                  )
                : null,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 8),
        if (_searchController.text.trim().length < 2)
          Text(
            'Enter at least 2 characters to search.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        if (_isSearching)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (_searchError != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              'Search failed: $_searchError',
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        if (!_isSearching &&
            _searchError == null &&
            _searchController.text.trim().length >= 2 &&
            _searchResults.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: Text('No students found.')),
          ),
        if (_searchResults.isNotEmpty)
          Card(
            margin: const EdgeInsets.only(top: 8),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: _searchResults.map((student) {
                return _buildStudentTile(student);
              }).toList(),
            ),
          ),
      ],
    );
  }

  Widget _buildRecentChatsSection() {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Recent conversations',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        if (_isLoadingChats)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          )
        else if (_chatError != null)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Icon(Icons.error_outline, size: 36),
                  const SizedBox(height: 8),
                  const Text('Unable to load conversations.'),
                  const SizedBox(height: 8),
                  Text(
                    _chatError!,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                  TextButton.icon(
                    onPressed: _loadConversations,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Try again'),
                  ),
                ],
              ),
            ),
          )
        else if (_conversations.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
              child: Column(
                children: [
                  Icon(
                    Icons.chat_bubble_outline,
                    size: 48,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No conversations yet',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Search for a student above and say hello!',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: _conversations.map((conversation) {
                return _buildConversationTile(conversation);
              }).toList(),
            ),
          ),
      ],
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _loadConversations,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _buildSearchSection(),
          const SizedBox(height: 30),
          _buildRecentChatsSection(),
        ],
      ),
    );
  }
}
