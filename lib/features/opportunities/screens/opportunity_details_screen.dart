import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/opportunity_attachment_service.dart';
import '../../teams/services/team_service.dart';
import '../../teams/screens/matching_students_screen.dart';

class OpportunityDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> opportunity;

  const OpportunityDetailsScreen({super.key, required this.opportunity});

  @override
  State<OpportunityDetailsScreen> createState() =>
      _OpportunityDetailsScreenState();
}

class _OpportunityDetailsScreenState extends State<OpportunityDetailsScreen> {
  late Future<Map<String, dynamic>?> _eligibilityFuture;
  late Future<List<Map<String, dynamic>>> _attachmentsFuture;

  final TeamService _teamService = TeamService();
  final OpportunityAttachmentService _attachmentService =
      OpportunityAttachmentService();
  final Set<String> _openingAttachments = {};

  String? _interestStatus;
  bool _interestLoading = false;
  bool _statusLoading = true;

  int get _opportunityId =>
      (widget.opportunity['opportunity_id'] as num).toInt();

  bool get _isTeamBased => widget.opportunity['team_based'] == true;

  @override
  void initState() {
    super.initState();
    _eligibilityFuture = _loadEligibility();
    _attachmentsFuture = _attachmentService.getAttachmentsForOpportunity(
      _opportunityId,
    );

    if (_isTeamBased) {
      _loadInterestStatus();
    } else {
      _statusLoading = false;
    }
  }

  Future<void> _loadInterestStatus() async {
    final user = Supabase.instance.client.auth.currentUser;

    if (user == null) {
      if (mounted) setState(() => _statusLoading = false);
      return;
    }

    try {
      final response = await Supabase.instance.client
          .from('opportunity_interests')
          .select('status')
          .eq('student_id', user.id)
          .eq('opportunity_id', _opportunityId)
          .maybeSingle();

      if (!mounted) return;

      setState(() {
        _interestStatus = response?['status']?.toString();
        _statusLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _statusLoading = false);
      _showMessage('Could not load your team interest.');
    }
  }

  Future<void> _findTeam() async {
    setState(() => _interestLoading = true);

    try {
      await _teamService.setOpportunityInterest(_opportunityId);

      if (!mounted) return;

      setState(() {
        _interestStatus = 'looking_for_team';
        _interestLoading = false;
      });

      _showMessage('You are now looking for a team!');
    } catch (e) {
      if (!mounted) return;

      setState(() => _interestLoading = false);
      _showMessage('Could not register your interest: $e');
    }
  }

  Future<void> _markFoundTeam() async {
    setState(() => _interestLoading = true);

    try {
      await _teamService.markAsFoundTeam(_opportunityId);

      if (!mounted) return;

      setState(() {
        _interestStatus = 'found_team';
        _interestLoading = false;
      });

      _showMessage('Your status has been updated.');
    } catch (e) {
      if (!mounted) return;

      setState(() => _interestLoading = false);
      _showMessage('Could not update your status: $e');
    }
  }

  Future<void> _removeInterest() async {
    setState(() => _interestLoading = true);

    try {
      await _teamService.removeInterest(_opportunityId);

      if (!mounted) return;

      setState(() {
        _interestStatus = null;
        _interestLoading = false;
      });

      _showMessage('Your team interest has been removed.');
    } catch (e) {
      if (!mounted) return;

      setState(() => _interestLoading = false);
      _showMessage('Could not remove your interest: $e');
    }
  }

  void _openMatchingStudents() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MatchingStudentsScreen(
          opportunityId: _opportunityId,
          opportunityTitle:
              widget.opportunity['title']?.toString() ?? 'Opportunity',
        ),
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openRegistrationLink() async {
    final rawLink = widget.opportunity['registration_link']?.toString().trim();

    if (rawLink == null || rawLink.isEmpty) {
      _showMessage('Registration link has not been provided.');
      return;
    }

    // Add HTTPS when the stored link does not include a scheme.
    final normalizedLink =
        rawLink.startsWith('http://') || rawLink.startsWith('https://')
        ? rawLink
        : 'https://$rawLink';

    final uri = Uri.tryParse(normalizedLink);

    if (uri == null ||
        !uri.hasAuthority ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      _showMessage('This registration link is invalid.');
      return;
    }

    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);

      if (!opened && mounted) {
        _showMessage('Could not open the registration link.');
      }
    } catch (_) {
      if (mounted) {
        _showMessage('Could not open the registration link.');
      }
    }
  }

  Future<void> _openAttachment(Map<String, dynamic> attachment) async {
    final attachmentId = attachment['attachment_id']?.toString() ?? '';
    if (attachmentId.isEmpty || _openingAttachments.contains(attachmentId)) {
      return;
    }

    setState(() => _openingAttachments.add(attachmentId));

    try {
      final uri = await _attachmentService.createOpenUri(
        attachment['storage_path']?.toString() ?? '',
        fileName: attachment['file_name']?.toString(),
      );
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);

      if (!opened && mounted) {
        _showMessage('Could not open this attachment.');
      }
    } catch (_) {
      if (mounted) {
        _showMessage('Could not load this attachment from Supabase Storage.');
      }
    } finally {
      if (mounted) {
        setState(() => _openingAttachments.remove(attachmentId));
      }
    }
  }

  Widget _buildAttachments(BuildContext context) {
    final theme = Theme.of(context);

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _attachmentsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _sectionCard(
            context: context,
            title: 'Attachments',
            icon: Icons.attach_file,
            children: const [
              Center(
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: CircularProgressIndicator(),
                ),
              ),
            ],
          );
        }

        if (snapshot.hasError) {
          return _sectionCard(
            context: context,
            title: 'Attachments',
            icon: Icons.attach_file,
            children: [
              Text(
                'Attachments could not be loaded. Please try again later.',
                style: theme.textTheme.bodyMedium,
              ),
            ],
          );
        }

        final attachments = snapshot.data ?? [];
        if (attachments.isEmpty) {
          return _sectionCard(
            context: context,
            title: 'Attachments',
            icon: Icons.attach_file,
            children: [
              Text(
                'No files are linked to this opportunity yet.',
                style: theme.textTheme.bodyMedium,
              ),
            ],
          );
        }

        return _sectionCard(
          context: context,
          title: 'Attachments',
          icon: Icons.attach_file,
          children: [
            for (final attachment in attachments)
              Builder(
                builder: (context) {
                  final id = attachment['attachment_id']?.toString() ?? '';
                  final name = attachment['file_name']?.toString().trim();
                  final fileType = attachment['file_type']?.toString().trim();
                  final isImage =
                      fileType?.toLowerCase().startsWith('image/') ?? false;
                  final isOpening = _openingAttachments.contains(id);

                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      isImage
                          ? Icons.image_outlined
                          : Icons.picture_as_pdf_outlined,
                      color: theme.colorScheme.primary,
                    ),
                    title: Text(
                      name == null || name.isEmpty ? 'Attachment' : name,
                    ),
                    subtitle: Text(
                      fileType == null || fileType.isEmpty
                          ? 'Tap to open'
                          : fileType,
                    ),
                    trailing: isOpening
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.open_in_new),
                    onTap: isOpening ? null : () => _openAttachment(attachment),
                  );
                },
              ),
            const SizedBox(height: 4),
            Text(
              'Files open in your device or browser.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildRegistrationSection(BuildContext context) {
    final theme = Theme.of(context);
    final rawLink = widget.opportunity['registration_link']?.toString().trim();
    final hasLink = rawLink != null && rawLink.isNotEmpty;

    return _sectionCard(
      context: context,
      title: 'Registration',
      icon: Icons.open_in_new,
      children: [
        if (!hasLink)
          Text(
            'Registration link has not been provided.',
            style: theme.textTheme.bodyMedium,
          )
        else
          Material(
            color: theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              onTap: _openRegistrationLink,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(Icons.link, color: theme.colorScheme.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SelectableText(
                        rawLink,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.primary,
                          decoration: TextDecoration.underline,
                          decorationColor: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(Icons.open_in_new, color: theme.colorScheme.primary),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        Text(
          hasLink
              ? 'Tap the link to open the registration page in your browser.'
              : 'Check the opportunity details later for a registration link.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Future<Map<String, dynamic>?> _loadEligibility() async {
    final opportunityId = widget.opportunity['opportunity_id'];
    if (opportunityId == null) return null;

    final client = Supabase.instance.client;

    final criteria = await client
        .from('eligibility_criteria')
        .select(
          'eligibility_id, min_year, max_year, min_cgpa, department_scope',
        )
        .eq('opportunity_id', opportunityId)
        .maybeSingle();

    if (criteria == null) return null;

    final eligibilityId = criteria['eligibility_id'];

    final departmentLinks = await client
        .from('eligibility_departments')
        .select('department_code')
        .eq('eligibility_id', eligibilityId);

    final codes = (departmentLinks as List)
        .map((row) => row['department_code'].toString())
        .toList();

    List<String> departmentNames = [];

    if (codes.isNotEmpty) {
      final departments = await client
          .from('departments')
          .select('department_code, department_name')
          .inFilter('department_code', codes);

      departmentNames = (departments as List)
          .map((row) => row['department_name'].toString())
          .toList();
    }

    return {...criteria, 'department_names': departmentNames};
  }

  String _typeName() {
    final data = widget.opportunity['opportunity_types'];

    if (data is Map) {
      return (data['type_name'] ?? 'Opportunity').toString();
    }

    if (data is List && data.isNotEmpty) {
      return (data.first['type_name'] ?? 'Opportunity').toString();
    }

    return 'Opportunity';
  }

  String _formatDate(dynamic value) {
    if (value == null || value.toString().isEmpty) {
      return 'Not specified';
    }

    final date = DateTime.tryParse(value.toString());
    if (date == null) return value.toString();

    return DateFormat('dd MMM yyyy').format(date.toLocal());
  }

  String _formatFee(dynamic value) {
    if (value == null) return 'Not specified';

    final fee = double.tryParse(value.toString());
    if (fee == null) return value.toString();
    if (fee == 0) return 'Free';

    return '₹${fee.toStringAsFixed(fee % 1 == 0 ? 0 : 2)}';
  }

  Widget _sectionTitle(BuildContext context, String title, IconData icon) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, color: theme.colorScheme.primary),
          const SizedBox(width: 9),
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: theme.colorScheme.secondary),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.labelMedium),
                const SizedBox(height: 3),
                SelectableText(value, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionCard({
    required BuildContext context,
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.dividerColor.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [_sectionTitle(context, title, icon), ...children],
        ),
      ),
    );
  }

  Widget _buildTeamInterestSection(BuildContext context) {
    final theme = Theme.of(context);

    return _sectionCard(
      context: context,
      title: 'Find a team',
      icon: Icons.groups_outlined,
      children: [
        Text(
          'Connect with other students who are looking for teammates '
          'for this opportunity.',
          style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
        ),
        const SizedBox(height: 16),
        if (_statusLoading || _interestLoading)
          const Center(child: CircularProgressIndicator())
        else if (_interestStatus == null)
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _findTeam,
              icon: const Icon(Icons.search),
              label: const Text('Find me a team'),
            ),
          )
        else if (_interestStatus == 'looking_for_team') ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              children: [
                Icon(Icons.check_circle_outline),
                SizedBox(width: 10),
                Expanded(child: Text("You're currently looking for a team.")),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _openMatchingStudents,
              icon: const Icon(Icons.people_outline),
              label: const Text('View Matching Students'),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _markFoundTeam,
            icon: const Icon(Icons.done),
            label: const Text("I've found a team"),
          ),
          TextButton(
            onPressed: _removeInterest,
            child: const Text('Remove my interest'),
          ),
        ] else if (_interestStatus == 'found_team') ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              children: [
                Icon(Icons.verified_outlined),
                SizedBox(width: 10),
                Expanded(
                  child: Text("You've marked that you've found a team."),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _findTeam,
            icon: const Icon(Icons.search),
            label: const Text('Look for a team again'),
          ),
          TextButton(
            onPressed: _removeInterest,
            child: const Text('Remove my interest'),
          ),
        ],
      ],
    );
  }

  Widget _buildEligibility(BuildContext context) {
    final theme = Theme.of(context);

    return FutureBuilder<Map<String, dynamic>?>(
      future: _eligibilityFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _sectionCard(
            context: context,
            title: 'Eligibility',
            icon: Icons.fact_check_outlined,
            children: const [
              Center(
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: CircularProgressIndicator(),
                ),
              ),
            ],
          );
        }

        if (snapshot.hasError) {
          return _sectionCard(
            context: context,
            title: 'Eligibility',
            icon: Icons.fact_check_outlined,
            children: [
              Text(
                'Eligibility information could not be loaded.',
                style: theme.textTheme.bodyMedium,
              ),
            ],
          );
        }

        final criteria = snapshot.data;

        if (criteria == null) {
          return _sectionCard(
            context: context,
            title: 'Eligibility',
            icon: Icons.fact_check_outlined,
            children: [
              Text(
                'No specific eligibility criteria have been provided.',
                style: theme.textTheme.bodyMedium,
              ),
            ],
          );
        }

        final minYear = criteria['min_year'];
        final maxYear = criteria['max_year'];
        final minCgpa = criteria['min_cgpa'];

        final departmentNames =
            (criteria['department_names'] as List<String>?) ?? [];

        String yearText = 'Not specified';

        if (minYear != null && maxYear != null) {
          yearText = minYear == maxYear
              ? 'Year $minYear'
              : 'Year $minYear to Year $maxYear';
        } else if (minYear != null) {
          yearText = 'Year $minYear and above';
        } else if (maxYear != null) {
          yearText = 'Up to Year $maxYear';
        }

        return _sectionCard(
          context: context,
          title: 'Eligibility',
          icon: Icons.fact_check_outlined,
          children: [
            _detailRow(
              context,
              icon: Icons.school_outlined,
              label: 'Academic year',
              value: yearText,
            ),
            if (minCgpa != null)
              _detailRow(
                context,
                icon: Icons.grade_outlined,
                label: 'Minimum CGPA',
                value: minCgpa.toString(),
              ),
            _detailRow(
              context,
              icon: Icons.account_balance_outlined,
              label: 'Eligible departments',
              value: departmentNames.isEmpty
                  ? 'All departments / not specified'
                  : departmentNames.join(', '),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final opportunity = widget.opportunity;

    final type = _typeName();
    final isHackathon = type.toLowerCase().contains('hackathon');
    final accent = isHackathon ? Colors.deepPurple : Colors.teal;

    final title = opportunity['title']?.toString() ?? 'Untitled opportunity';
    final description = opportunity['description']?.toString().trim() ?? '';
    final organizer = opportunity['organizer']?.toString() ?? 'Not specified';

    return Scaffold(
      appBar: AppBar(title: const Text('Opportunity Details')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 850),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: [
              Card(
                elevation: 0,
                color: accent.withValues(alpha: 0.09),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(color: accent.withValues(alpha: 0.2)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            isHackathon ? Icons.code : Icons.work_outline,
                            color: accent,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            type,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: accent,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Spacer(),
                          if (_isTeamBased)
                            const Chip(
                              label: Text('Team-based'),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        title,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Organized by $organizer',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              _sectionCard(
                context: context,
                title: 'About this opportunity',
                icon: Icons.description_outlined,
                children: [
                  Text(
                    description.isEmpty
                        ? 'No description has been provided.'
                        : description,
                    style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                  ),
                ],
              ),
              _sectionCard(
                context: context,
                title: 'Important information',
                icon: Icons.info_outline,
                children: [
                  _detailRow(
                    context,
                    icon: Icons.event_outlined,
                    label: 'Registration deadline',
                    value: _formatDate(opportunity['deadline']),
                  ),
                  _detailRow(
                    context,
                    icon: Icons.play_circle_outline,
                    label: 'Start date',
                    value: _formatDate(opportunity['start_date']),
                  ),
                  _detailRow(
                    context,
                    icon: Icons.flag_outlined,
                    label: 'End date',
                    value: _formatDate(opportunity['end_date']),
                  ),
                  _detailRow(
                    context,
                    icon: Icons.location_on_outlined,
                    label: 'Location',
                    value:
                        opportunity['location']?.toString() ?? 'Not specified',
                  ),
                  _detailRow(
                    context,
                    icon: Icons.currency_rupee,
                    label: 'Participation fee',
                    value: _formatFee(opportunity['fee']),
                  ),
                  _detailRow(
                    context,
                    icon: Icons.groups_outlined,
                    label: 'Participation type',
                    value: _isTeamBased
                        ? 'Team-based'
                        : 'Individual / not specified',
                  ),
                ],
              ),
              _buildEligibility(context),
              _buildAttachments(context),
              if (_isTeamBased) _buildTeamInterestSection(context),
              _buildRegistrationSection(context),
            ],
          ),
        ),
      ),
    );
  }
}
