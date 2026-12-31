import 'package:flutter/material.dart';

import '../../../core/widgets/opportunity_card.dart';
import '../services/opportunity_service.dart';
import '../../home/services/notification_service.dart';
import 'opportunity_details_screen.dart';

class ExploreScreen extends StatefulWidget {
  final String initialCategory;
  final Future<void> Function()? onOpportunityOpened;

  const ExploreScreen({
    super.key,
    this.initialCategory = 'All',
    this.onOpportunityOpened,
  });

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final OpportunityService _service = OpportunityService();
  final NotificationService _notificationService = NotificationService();
  final TextEditingController _searchController = TextEditingController();
  Set<int> _unreadOpportunityIds = {};

  late Future<List<Map<String, dynamic>>> _opportunitiesFuture;

  String _selectedCategory = 'All';
  String _selectedSort = 'Newest';

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
    _opportunitiesFuture = _service.getPublishedOpportunities();
    _loadUnreadOpportunityIds();
  }

  Future<void> _loadUnreadOpportunityIds() async {
    try {
      final ids = await _notificationService.getUnreadOpportunityIds();
      if (mounted) setState(() => _unreadOpportunityIds = ids);
    } catch (_) {
      // Opportunity browsing remains available if notification loading fails.
    }
  }

  Future<void> _openOpportunity(Map<String, dynamic> opportunity) async {
    final id = int.tryParse(opportunity['opportunity_id'].toString());
    if (id != null) {
      try {
        await _notificationService.markOpportunityAsRead(id);
        if (mounted) {
          setState(() => _unreadOpportunityIds.remove(id));
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not update the NEW status: $e')),
          );
        }
      }
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OpportunityDetailsScreen(opportunity: opportunity),
      ),
    );
    if (!mounted) return;
    await _loadUnreadOpportunityIds();
    await widget.onOpportunityOpened?.call();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() {
      _opportunitiesFuture = _service.getPublishedOpportunities();
    });

    await _opportunitiesFuture;
    await _loadUnreadOpportunityIds();
  }

  String _getType(Map<String, dynamic> opportunity) {
    final data = opportunity['opportunity_types'];

    if (data is Map) {
      return (data['type_name'] ?? 'Opportunity').toString();
    }

    if (data is List && data.isNotEmpty) {
      return (data.first['type_name'] ?? 'Opportunity').toString();
    }

    return 'Opportunity';
  }

  List<Map<String, dynamic>> _filterOpportunities(
    List<Map<String, dynamic>> opportunities,
  ) {
    var results = opportunities.where((opportunity) {
      if (_selectedCategory == 'All') return true;

      return _getType(opportunity).toLowerCase() ==
          _selectedCategory.toLowerCase();
    }).toList();

    final search = _searchController.text.trim().toLowerCase();

    if (search.isNotEmpty) {
      results = results.where((opportunity) {
        final title = opportunity['title']?.toString().toLowerCase() ?? '';
        final organizer =
            opportunity['organizer']?.toString().toLowerCase() ?? '';

        return title.contains(search) || organizer.contains(search);
      }).toList();
    }

    if (_selectedSort == 'Deadline') {
      results.sort((a, b) {
        final dateA = DateTime.tryParse(a['deadline']?.toString() ?? '');
        final dateB = DateTime.tryParse(b['deadline']?.toString() ?? '');

        if (dateA == null && dateB == null) return 0;
        if (dateA == null) return 1;
        if (dateB == null) return -1;

        return dateA.compareTo(dateB);
      });
    } else {
      results.sort((a, b) {
        final dateA = DateTime.tryParse(a['created_at']?.toString() ?? '');
        final dateB = DateTime.tryParse(b['created_at']?.toString() ?? '');

        if (dateA == null && dateB == null) return 0;
        if (dateA == null) return 1;
        if (dateB == null) return -1;

        return dateB.compareTo(dateA);
      });
    }

    return results;
  }

  Widget _buildFilterChip(String category) {
    final selected = _selectedCategory == category;

    final label = switch (category) {
      'Hackathon' => 'Hackathons',
      'Internship' => 'Internships',
      'Event' => 'Events',
      _ => 'All',
    };

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        setState(() {
          _selectedCategory = category;
        });
      },
    );
  }

  Widget _buildEmptyState() {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off,
              size: 50,
              color: theme.colorScheme.secondary,
            ),
            const SizedBox(height: 14),
            Text(
              'No matching opportunities',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Try another search or category filter.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _opportunitiesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 48, color: Colors.red),
                  const SizedBox(height: 12),
                  const Text('Unable to load opportunities.'),
                  const SizedBox(height: 8),
                  Text(snapshot.error.toString(), textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Try again'),
                  ),
                ],
              ),
            ),
          );
        }

        final opportunities = _filterOpportunities(snapshot.data ?? []);

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Find your next opportunity',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Explore hackathons, internships and events.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search title or organizer...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                              icon: const Icon(Icons.close),
                            )
                          : null,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildFilterChip('All'),
                        const SizedBox(width: 8),
                        _buildFilterChip('Hackathon'),
                        const SizedBox(width: 8),
                        _buildFilterChip('Internship'),
                        const SizedBox(width: 8),
                        _buildFilterChip('Event'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Text(
                        '${opportunities.length} opportunities found',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      const Icon(Icons.sort, size: 19),
                      const SizedBox(width: 6),
                      DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _selectedSort,
                          items: const [
                            DropdownMenuItem(
                              value: 'Deadline',
                              child: Text('Deadline'),
                            ),
                            DropdownMenuItem(
                              value: 'Newest',
                              child: Text('Newest first'),
                            ),
                          ],
                          onChanged: (value) {
                            if (value == null) return;

                            setState(() {
                              _selectedSort = value;
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: opportunities.isEmpty
                  ? _buildEmptyState()
                  : RefreshIndicator(
                      onRefresh: _refresh,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                        itemCount: opportunities.length,
                        itemBuilder: (context, index) {
                          return OpportunityCard(
                            opportunity: opportunities[index],
                            isNew: _unreadOpportunityIds.contains(
                              int.tryParse(
                                    opportunities[index]['opportunity_id']
                                        .toString(),
                                  ) ??
                                  -1,
                            ),
                            onTap: () => _openOpportunity(opportunities[index]),
                          );
                        },
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}
