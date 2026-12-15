import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state_provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/navigation/app_routes.dart';
import '../../data/services/firebase_messaging_service.dart';
import '../widgets/custom_carousel.dart';
import '../widgets/message_card.dart';
import '../widgets/event_card.dart';
import 'qibla_compass_screen.dart';
import 'islamic_finder_screen.dart';
import 'prayer_timings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentTab = 0;
  bool _isSubscribedToNotifications = false;

  @override
  void initState() {
    super.initState();
    _loadSubscriptionStatus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAndPromptTopicSubscription();
    });
  }

  Future<void> _loadSubscriptionStatus() async {
    final status = await FirebaseMessagingService.isSubscribedToTopic();
    if (mounted) {
      setState(() {
        _isSubscribedToNotifications = status;
      });
    }
  }

  Future<void> _checkAndPromptTopicSubscription() async {
    final hasPrompted = await FirebaseMessagingService.hasPromptedTopicSubscription();
    if (!hasPrompted && mounted) {
      _showTopicSubscriptionPrompt(context);
    }
  }

  void _showTopicSubscriptionPrompt(BuildContext context) {
    final theme = Theme.of(context);
    final isSubscribed = _isSubscribedToNotifications;

    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        icon: Icon(
          isSubscribed ? Icons.notifications_active : Icons.notifications_active_outlined,
          size: 44,
          color: theme.colorScheme.primary,
        ),
        title: Text(
          isSubscribed ? 'Notification Settings' : 'Stay Informed',
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        content: Text(
          isSubscribed
              ? 'You are currently subscribed to receive important community announcements and updates.'
              : 'Would you like to receive important community announcements and updates via notifications?',
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        actions: isSubscribed
            ? [
                TextButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    unawaited(
                      FirebaseMessagingService.unsubscribeFromTopic().then((_) {
                        _loadSubscriptionStatus();
                      }),
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Unsubscribed from topic notifications'),
                          behavior: SnackBarBehavior.floating,
                          duration: Duration(seconds: 2),
                        ),
                      );
                    }
                  },
                  child: Text(
                    'Unsubscribe',
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Close'),
                ),
              ]
            : [
                TextButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    unawaited(
                      FirebaseMessagingService.declineTopicSubscription().then((_) {
                        _loadSubscriptionStatus();
                      }),
                    );
                  },
                  child: Text(
                    'Not Now',
                    style: TextStyle(color: theme.colorScheme.outline),
                  ),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    unawaited(
                      FirebaseMessagingService.subscribeToTopic().then((_) {
                        _loadSubscriptionStatus();
                      }),
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Subscribed to notifications & updates!'),
                          behavior: SnackBarBehavior.floating,
                          duration: Duration(seconds: 2),
                        ),
                      );
                    }
                  },
                  child: const Text('Subscribe'),
                ),
              ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appState = Provider.of<AppStateProvider>(context);

    final tabs = [
      _buildHomeTab(appState, theme),
      IslamicFinderScreen(isTabActive: _currentTab == 1),
      QiblaCompassScreen(isTabActive: _currentTab == 2),
      const PrayerTimingsScreen(isTab: true),
    ];

    return Scaffold(
      appBar: AppBar(
        centerTitle: _currentTab != 0,
        toolbarHeight: _currentTab == 0 ? 64 : kToolbarHeight,
        automaticallyImplyLeading: _currentTab == 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            tooltip: 'Notifications',
            onPressed: () {
              Navigator.pushNamed(context, AppRoutes.notifications);
            },
          ),
        ],
        title: _currentTab == 1
            ? const Text('Islamic Finder')
            : _currentTab == 2
                ? const Text('Qibla Compass')
                : _currentTab == 3
                    ? const Text('Daily Jammat Timings')
                    : Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      AppConstants.appName,
                      maxLines: 2,
                      style: theme.appBarTheme.titleTextStyle?.copyWith(
                        fontSize: 15,
                        height: 1.15,
                      ),
                    ),
                  ),
                ],
              ),
      ),
      drawer: Drawer(
        child: Column(
          children: [
            UserAccountsDrawerHeader(
              decoration: BoxDecoration(
                color: theme.colorScheme.primary,
              ),
              currentAccountPicture: CircleAvatar(
                backgroundColor: Colors.white,
                child: Icon(
                  Icons.mosque,
                  size: 40,
                  color: theme.colorScheme.primary,
                ),
              ),
              accountName: const Text(
                AppConstants.orgName,
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              accountEmail: const Text(
                AppConstants.orgAddress,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.home_outlined),
              title: const Text('Home'),
              selected: _currentTab == 0,
              onTap: () {
                setState(() {
                  _currentTab = 0;
                });
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.travel_explore_outlined),
              title: const Text('Islamic Finder'),
              selected: _currentTab == 1,
              onTap: () {
                setState(() => _currentTab = 1);
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.explore_outlined),
              title: const Text('Qibla Compass'),
              selected: _currentTab == 2,
              onTap: () {
                setState(() => _currentTab = 2);
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.access_time_outlined),
              title: const Text('Daily Jammat Timings'),
              selected: _currentTab == 3,
              onTap: () {
                setState(() => _currentTab = 3);
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.contact_support_outlined),
              title: const Text('Contact Us'),
              onTap: () {
                Navigator.pop(context);
                Navigator.pushNamed(context, AppRoutes.contactUs);
              },
            ),
            const Divider(),
            ListTile(
              leading: Icon(
                _isSubscribedToNotifications
                    ? Icons.notifications_active
                    : Icons.notifications_off_outlined,
                color: _isSubscribedToNotifications
                    ? theme.colorScheme.primary
                    : theme.colorScheme.outline,
              ),
              title: const Text('Notification Settings'),
              subtitle: Text(
                _isSubscribedToNotifications
                    ? 'Subscribed • Receiving announcements'
                    : 'Not subscribed • Tap to manage',
                style: theme.textTheme.bodySmall,
              ),
              onTap: () {
                Navigator.pop(context);
                _showTopicSubscriptionPrompt(context);
              },
            ),
          ],
        ),
      ),
      body: IndexedStack(
        index: _currentTab,
        children: tabs,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentTab,
        onTap: (index) => setState(() => _currentTab = index),
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.travel_explore_outlined),
            activeIcon: Icon(Icons.travel_explore),
            label: 'Finder',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.explore_outlined),
            activeIcon: Icon(Icons.explore),
            label: 'Qibla',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.access_time_outlined),
            activeIcon: Icon(Icons.access_time),
            label: 'Jammat',
          ),
        ],
      ),
    );
  }

  Widget _buildHomeTab(AppStateProvider appState, ThemeData theme) {
    if (appState.isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation(Color(0xFF2E7D32)),
        ),
      );
    }

    if (appState.errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.red),
              const SizedBox(height: 16),
              Text(
                'Failed to load community feed.',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                appState.errorMessage!,
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => appState.fetchAllData(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => appState.fetchAllData(),
      color: theme.colorScheme.primary,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          // 1. Image Carousel Section
          if (appState.carouselItems.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: CustomCarousel(items: appState.carouselItems),
            ),

          // 2. Messages Section
          if (appState.messages.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                'Latest Messages',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            ...appState.messages.map((message) {
              return MessageCard(
                message: message,
                onTap: () {
                  Navigator.pushNamed(
                    context,
                    AppRoutes.messageDetails,
                    arguments: message,
                  );
                },
              );
            }),
          ],

          // 3. Events Section
          if (appState.events.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
              child: Text(
                'Upcoming Events',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            ...appState.events.map((event) {
              return EventCard(
                event: event,
                onTap: () {
                  Navigator.pushNamed(
                    context,
                    AppRoutes.eventDetails,
                    arguments: event,
                  );
                },
              );
            }),
          ],
        ],
      ),
    );
  }
}
