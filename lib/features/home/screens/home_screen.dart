import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/widgets/app_bottom_navigation.dart';
import '../../../core/widgets/opportunity_card.dart';
import '../../opportunities/screens/explore_screen.dart';
import '../../opportunities/screens/opportunity_details_screen.dart';
import '../../opportunities/services/opportunity_service.dart';
import '../../profile/screens/profile_screen.dart';
import '../../teams/screens/team_screen.dart';
import '../services/dashboard_service.dart';
import '../services/notification_service.dart';
import '../services/push_notification_service.dart';
import '../../chats/screens/chats_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final DashboardService _dashboardService = DashboardService();
  final NotificationService _notificationService = NotificationService();
  final OpportunityService _opportunityService = OpportunityService();

  int _selectedIndex = 0;
  String _exploreCategory = 'All';

  late Future<Map<String, dynamic>> _dashboardFuture;
  late Future<List<Map<String, dynamic>>> _notificationsFuture;

  @override
  void initState() {
    super.initState();
    _dashboardFuture = _dashboardService.loadDashboard();
    _notificationsFuture = _notificationService.getNotifications();
    PushNotificationService.instance.onOpportunityTap =
        _openOpportunityFromPush;
    unawaited(PushNotificationService.instance.registerCurrentDevice());
  }

  @override
  void dispose() {
    PushNotificationService.instance.onOpportunityTap = null;
    super.dispose();
  }

  Future<void> _openOpportunityFromPush(int opportunityId) async {
    try {
      final opportunity = await _opportunityService
          .getPublishedOpportunityById(opportunityId);
      if (!mounted) return;

      if (opportunity == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('This opportunity is no longer available.'),
          ),
        );
        return;
      }

      await _openOpportunityDetails(opportunity);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open this opportunity: $e')),
      );
    }
  }

  Future<void> _refreshDashboard() async {
    setState(() {
      _dashboardFuture = _dashboardService.loadDashboard();
      _notificationsFuture = _notificationService.getNotifications();
    });

    await Future.wait([_dashboardFuture, _notificationsFuture]);
  }

  Future<void> _refreshNotifications() async {
    setState(() {
      _notificationsFuture = _notificationService.getNotifications();
    });

    await _notificationsFuture;
  }

  Future<void> _logout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Logout'),
        content: const Text(
          'Are you sure you want to log out of your account?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (shouldLogout != true) return;

    try {
      await PushNotificationService.instance.unregisterCurrentDevice();
      await Supabase.instance.client.auth.signOut();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Logout failed: $e')));
    }
  }

  void _openExplore(String category) {
    setState(() {
      _exploreCategory = category;
      _selectedIndex = 1;
    });
  }

  Future<void> _openOpportunityDetails(Map<String, dynamic> opportunity) async {
    final opportunityId = int.tryParse(
      opportunity['opportunity_id'].toString(),
    );

    if (opportunityId != null) {
      try {
        await _notificationService.markOpportunityAsRead(opportunityId);
        if (mounted) await _refreshDashboard();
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

    if (mounted) await _refreshDashboard();
  }

  Map<String, dynamic>? _getOpportunity(Map<String, dynamic> notification) {
    final opportunity = notification['opportunity'];

    if (opportunity is Map) {
      return Map<String, dynamic>.from(opportunity);
    }

    return null;
  }

  Future<void> _openNotification(Map<String, dynamic> notification) async {
    final opportunity = _getOpportunity(notification);

    if (opportunity == null) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This opportunity is no longer available.'),
        ),
      );
      return;
    }

    final notificationId = int.tryParse(
      notification['notification_id'].toString(),
    );

    if (notificationId != null && notification['is_read'] != true) {
      try {
        await _notificationService.markAsRead(notificationId);

        if (!mounted) return;

        await _refreshDashboard();
      } catch (e) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update notification: $e')),
        );
      }
    }

    if (!mounted) return;

    _openOpportunityDetails(opportunity);
  }

  Future<void> _showNotificationsPopup() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);

        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * 0.65,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Notifications',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          try {
                            await _notificationService.markAllAsRead();

                            if (!mounted) return;

                            await _refreshDashboard();

                            if (!mounted) return;

                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'All notifications marked as read.',
                                ),
                              ),
                            );
                          } catch (e) {
                            if (!mounted) return;

                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Could not update notifications: $e',
                                ),
                              ),
                            );
                          }
                        },
                        child: const Text('Mark all as read'),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: FutureBuilder<List<Map<String, dynamic>>>(
                    future: _notificationsFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      if (snapshot.hasError) {
                        return _buildNotificationError(
                          snapshot.error.toString(),
                        );
                      }

                      final notifications = snapshot.data ?? [];

                      if (notifications.isEmpty) {
                        return _buildEmptyNotifications();
                      }

                      return ListView.separated(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        itemCount: notifications.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final notification = notifications[index];

                          return _buildNotificationTile(
                            notification,
                            onTap: () {
                              Navigator.pop(sheetContext);
                              _openNotification(notification);
                            },
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildNotificationTile(
    Map<String, dynamic> notification, {
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final opportunity = _getOpportunity(notification);
    final isRead = notification['is_read'] == true;

    final title =
        opportunity?['title']?.toString() ?? 'New opportunity announcement';

    final organizer = opportunity?['organizer']?.toString() ?? '';
    final createdAt = notification['created_at']?.toString();

    String dateText = '';

    if (createdAt != null) {
      final date = DateTime.tryParse(createdAt);

      if (date != null) {
        dateText = DateFormat('dd MMM, hh:mm a').format(date.toLocal());
      }
    }

    return Material(
      color: isRead
          ? theme.colorScheme.surface
          : theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                backgroundColor: theme.colorScheme.primaryContainer,
                child: Icon(
                  Icons.campaign_outlined,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: isRead
                                  ? FontWeight.w500
                                  : FontWeight.bold,
                            ),
                          ),
                        ),
                        if (!isRead) ...[
                          const SizedBox(width: 8),
                          Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (organizer.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        organizer,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (dateText.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        dateText,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyNotifications() {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.notifications_none,
              size: 52,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              'You’re all caught up!',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'New opportunity announcements will appear here.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationError(String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 40),
            const SizedBox(height: 10),
            const Text('Unable to load notifications.'),
            const SizedBox(height: 6),
            Text(
              error,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: _refreshNotifications,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationBell() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _notificationsFuture,
      builder: (context, snapshot) {
        final notifications = snapshot.data ?? [];

        final unreadCount = notifications
            .where((notification) => notification['is_read'] != true)
            .length;

        return IconButton(
          tooltip: 'Notifications',
          onPressed: _showNotificationsPopup,
          icon: Stack(
            clipBehavior: Clip.none,
            children: [
              const Icon(Icons.notifications_outlined),
              if (unreadCount > 0)
                Positioned(
                  right: -7,
                  top: -6,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    constraints: const BoxConstraints(
                      minWidth: 18,
                      minHeight: 18,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.error,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      unreadCount > 99 ? '99+' : '$unreadCount',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHomeContent() {
    final theme = Theme.of(context);

    return FutureBuilder<Map<String, dynamic>>(
      future: _dashboardFuture,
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
                  const Text('Unable to load your dashboard.'),
                  const SizedBox(height: 8),
                  Text(snapshot.error.toString(), textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _refreshDashboard,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Try again'),
                  ),
                ],
              ),
            ),
          );
        }

        final data = snapshot.data!;
        final profile = data['profile'] as Map<String, dynamic>?;
        final opportunities = (data['opportunities'] as List)
            .cast<Map<String, dynamic>>();

        final name = profile?['name']?.toString() ?? 'Student';
        final department = profile?['department_code']?.toString() ?? '';
        final year = profile?['academic_year'];
        final unreadOpportunityIds =
            (data['unreadOpportunityIds'] as Set<int>?) ?? <int>{};

        return RefreshIndicator(
          onRefresh: _refreshDashboard,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              Text(
                'Hello, $name! 👋',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Your next opportunity could be just around the corner.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (department.isNotEmpty || year != null) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    if (department.isNotEmpty)
                      Chip(
                        avatar: const Icon(Icons.school_outlined, size: 17),
                        label: Text(department),
                      ),
                    if (year != null)
                      Chip(
                        avatar: const Icon(Icons.calendar_month, size: 17),
                        label: Text('Year $year'),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 26),
              Text(
                'Explore opportunities',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (context, constraints) {
                  final cardWidth = (constraints.maxWidth - 14) / 2;

                  return Wrap(
                    spacing: 14,
                    runSpacing: 14,
                    children: [
                      SizedBox(
                        width: cardWidth,
                        child: _buildCategoryCard(
                          title: 'Hackathons',
                          subtitle: 'Build. Innovate. Compete.',
                          icon: Icons.code,
                          color: Colors.deepPurple,
                          onTap: () => _openExplore('Hackathon'),
                        ),
                      ),
                      SizedBox(
                        width: cardWidth,
                        child: _buildCategoryCard(
                          title: 'Internships',
                          subtitle: 'Learn. Work. Grow.',
                          icon: Icons.work_outline,
                          color: Colors.teal,
                          onTap: () => _openExplore('Internship'),
                        ),
                      ),
                      SizedBox(
                        width: cardWidth,
                        child: _buildCategoryCard(
                          title: 'Events',
                          subtitle: 'Discover. Participate.',
                          icon: Icons.calendar_month_outlined,
                          color: Colors.orange,
                          onTap: () => _openExplore('Event'),
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 30),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Recently published',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  TextButton(
                    onPressed: () => _openExplore('All'),
                    child: const Text('View all'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (opportunities.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('No published opportunities yet.'),
                  ),
                )
              else
                ...opportunities.map(
                  (opportunity) => OpportunityCard(
                    opportunity: opportunity,
                    isNew: unreadOpportunityIds.contains(
                      int.tryParse(opportunity['opportunity_id'].toString()) ??
                          -1,
                    ),
                    onTap: () => _openOpportunityDetails(opportunity),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCategoryCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.18)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 30),
            const SizedBox(height: 16),
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 5),
            Text(subtitle, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildHomeContent(),
      ExploreScreen(
        key: ValueKey(_exploreCategory),
        initialCategory: _exploreCategory,
        onOpportunityOpened: _refreshDashboard,
      ),
      const TeamScreen(),
      const ChatsScreen(),
      const ProfileScreen(),
    ];

    final titles = [
      'Campus Opportunities',
      'Explore Opportunities',
      'My Teams',
      'Chats',
      'My Profile',
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          titles[_selectedIndex],
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          if (_selectedIndex == 0) ...[
            _buildNotificationBell(),
            IconButton(
              tooltip: 'Refresh',
              onPressed: _refreshDashboard,
              icon: const Icon(Icons.refresh),
            ),
          ],
          IconButton(
            tooltip: 'Logout',
            onPressed: _logout,
            icon: const Icon(Icons.logout),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 850),
            child: IndexedStack(index: _selectedIndex, children: pages),
          ),
        ),
      ),
      bottomNavigationBar: AppBottomNavigation(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;

            if (index == 1) {
              _exploreCategory = 'All';
            }
          });
        },
      ),
    );
  }
}
