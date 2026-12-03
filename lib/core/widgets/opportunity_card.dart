import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class OpportunityCard extends StatelessWidget {
  final Map<String, dynamic> opportunity;
  final VoidCallback onTap;
  final bool isNew;

  const OpportunityCard({
    super.key,
    required this.opportunity,
    required this.onTap,
    this.isNew = false,
  });

  String get opportunityType {
    final data = opportunity['opportunity_types'];

    if (data is Map) {
      return (data['type_name'] ?? 'Opportunity').toString();
    }

    if (data is List && data.isNotEmpty) {
      return (data.first['type_name'] ?? 'Opportunity').toString();
    }

    return 'Opportunity';
  }

  String _formatDeadline(dynamic value) {
    if (value == null) return 'No deadline specified';

    try {
      final date = DateTime.parse(value.toString()).toLocal();
      return 'Deadline: ${DateFormat('dd MMM yyyy').format(date)}';
    } catch (_) {
      return 'Deadline: $value';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isHackathon = opportunityType.toLowerCase().contains('hackathon');
    final color = isHackathon ? Colors.deepPurple : Colors.teal;

    // NEW badge is based on unread notification status.
    final showNew = isNew || opportunity['is_new'] == true;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.dividerColor.withValues(alpha: 0.5)),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isHackathon ? Icons.code : Icons.work_outline,
                      color: color,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      opportunityType,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: color,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (showNew)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'NEW',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  if (opportunity['team_based'] == true) ...[
                    if (showNew) const SizedBox(width: 6),
                    const Chip(
                      label: Text('Team-based'),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              Text(
                opportunity['title']?.toString() ?? 'Untitled opportunity',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              if (opportunity['organizer'] != null)
                Text(
                  opportunity['organizer'].toString(),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              if (opportunity['description'] != null) ...[
                const SizedBox(height: 10),
                Text(
                  opportunity['description'].toString(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 15,
                    color: theme.colorScheme.secondary,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      _formatDeadline(opportunity['deadline']),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  Text(
                    'View details',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.arrow_forward_ios,
                    size: 12,
                    color: theme.colorScheme.primary,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
