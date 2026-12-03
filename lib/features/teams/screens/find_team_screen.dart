import 'package:flutter/material.dart';

import '../services/team_service.dart';
import 'matching_students_screen.dart';

class FindTeamScreen extends StatefulWidget {
  const FindTeamScreen({super.key});

  @override
  State<FindTeamScreen> createState() => _FindTeamScreenState();
}

class _FindTeamScreenState extends State<FindTeamScreen> {
  final TeamService _teamService = TeamService();

  List<Map<String, dynamic>> _interests = [];
  bool _loading = true;
  String? _error;

  final Set<int> _updatingInterests = {};

  @override
  void initState() {
    super.initState();
    _loadInterests();
  }

  Future<void> _loadInterests() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await _teamService.getMyInterests();

      if (!mounted) return;

      setState(() {
        _interests = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  String _opportunityTitle(Map<String, dynamic> interest) {
    final opportunity = interest['opportunities'];

    if (opportunity is Map) {
      return opportunity['title']?.toString() ?? 'Opportunity';
    }

    return 'Opportunity';
  }

  String _formatDate(dynamic value) {
    if (value == null) return 'No deadline specified';

    final date = DateTime.tryParse(value.toString());
    if (date == null) return 'No deadline specified';

    final local = date.toLocal();

    return 'Deadline: ${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/'
        '${local.year}';
  }

  Future<void> _openMatches(Map<String, dynamic> interest) async {
    final opportunityId = int.tryParse(interest['opportunity_id'].toString());

    if (opportunityId == null) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MatchingStudentsScreen(
          opportunityId: opportunityId,
          opportunityTitle: _opportunityTitle(interest),
        ),
      ),
    );

    if (mounted) await _loadInterests();
  }

  Future<void> _updateInterest(
    Map<String, dynamic> interest, {
    required bool foundTeam,
  }) async {
    final opportunityId = int.tryParse(interest['opportunity_id'].toString());

    if (opportunityId == null) return;

    setState(() => _updatingInterests.add(opportunityId));

    try {
      if (foundTeam) {
        await _teamService.markAsFoundTeam(opportunityId);
      } else {
        await _teamService.setOpportunityInterest(opportunityId);
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            foundTeam
                ? 'Your status has been updated.'
                : 'You are looking for a team again.',
          ),
        ),
      );

      await _loadInterests();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update your status: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _updatingInterests.remove(opportunityId));
      }
    }
  }

  Future<void> _removeInterest(Map<String, dynamic> interest) async {
    final opportunityId = int.tryParse(interest['opportunity_id'].toString());

    if (opportunityId == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove interest?'),
        content: const Text(
          'You will no longer appear in the matching students list '
          'for this opportunity. Existing conversations will remain.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _updatingInterests.add(opportunityId));

    try {
      await _teamService.removeInterest(opportunityId);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your interest has been removed.')),
      );

      await _loadInterests();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not remove interest: $e')));
    } finally {
      if (mounted) {
        setState(() => _updatingInterests.remove(opportunityId));
      }
    }
  }

  Widget _buildInterestCard(Map<String, dynamic> interest) {
    final theme = Theme.of(context);
    final status = interest['status']?.toString() ?? '';

    final opportunityId = int.tryParse(interest['opportunity_id'].toString());

    final isUpdating =
        opportunityId != null && _updatingInterests.contains(opportunityId);

    final opportunity = interest['opportunities'];
    final deadline = opportunity is Map ? opportunity['deadline'] : null;

    final looking = status == 'looking_for_team';

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: theme.dividerColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _opportunityTitle(interest),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _formatDate(deadline),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  looking ? Icons.search : Icons.verified_outlined,
                  size: 18,
                  color: looking
                      ? theme.colorScheme.primary
                      : theme.colorScheme.secondary,
                ),
                const SizedBox(width: 8),
                Text(
                  looking ? 'Looking for a team' : 'Found a team',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (isUpdating)
              const Center(child: CircularProgressIndicator())
            else ...[
              if (looking)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    onPressed: () => _openMatches(interest),
                    icon: const Icon(Icons.people_outline),
                    label: const Text('View Matching Students'),
                  ),
                )
              else
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        _updateInterest(interest, foundTeam: false),
                    icon: const Icon(Icons.search),
                    label: const Text('Look for a team again'),
                  ),
                ),
              Row(
                children: [
                  if (looking)
                    Expanded(
                      child: TextButton(
                        onPressed: () =>
                            _updateInterest(interest, foundTeam: true),
                        child: const Text("I've found a team"),
                      ),
                    ),
                  Expanded(
                    child: TextButton(
                      onPressed: () => _removeInterest(interest),
                      child: Text(
                        'Remove interest',
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 24),
      child: Column(
        children: [
          Icon(
            Icons.people_outline,
            size: 55,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 14),
          Text(
            'No team interests yet',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Open a team-based opportunity and select Find me a team.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Could not load your interests.'),
                    const SizedBox(height: 10),
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _loadInterests,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadInterests,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'My Interests',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Manage the opportunities where you are looking for teammates.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (_interests.isEmpty)
                    _buildEmptyState()
                  else
                    ..._interests.map(_buildInterestCard),
                ],
              ),
            ),
    );
  }
}
