import 'package:flutter/material.dart';
import '../../core/utils/app_error_messages.dart';
import '../../data/models/carousel_item_model.dart';
import '../../data/models/message_model.dart';
import '../../data/models/event_model.dart';
import '../../data/models/prayer_time_model.dart';
import '../../data/models/notification_model.dart';
import '../../data/repositories/messaging_repository.dart';
import '../../data/repositories/event_repository.dart';
import '../../data/repositories/prayer_timings_repository.dart';
import '../../data/repositories/notification_repository.dart';

class AppStateProvider extends ChangeNotifier {
  final MessagingRepository _messagingRepository;
  final EventRepository _eventRepository;
  final PrayerRepository _prayerRepository;
  final NotificationRepository _notificationRepository;

  List<CarouselItem> _carouselItems = [];
  List<Message> _messages = [];
  List<Event> _events = [];
  List<PrayerTime> _prayerTimings = [];
  List<AppNotification> _notifications = [];

  bool _isLoading = false;
  bool _isLoadingNotifications = false;
  String? _errorMessage;
  String? _notificationsError;

  AppStateProvider({
    required MessagingRepository messagingRepository,
    required EventRepository eventRepository,
    required PrayerRepository prayerRepository,
    required NotificationRepository notificationRepository,
  })  : _messagingRepository = messagingRepository,
        _eventRepository = eventRepository,
        _prayerRepository = prayerRepository,
        _notificationRepository = notificationRepository;

  List<CarouselItem> get carouselItems => _carouselItems;
  List<Message> get messages => _messages;
  List<Event> get events => _events;
  List<PrayerTime> get prayerTimings => _prayerTimings;
  List<AppNotification> get notifications => _notifications;

  bool get isLoading => _isLoading;
  bool get isLoadingNotifications => _isLoadingNotifications;
  String? get errorMessage => _errorMessage;
  String? get notificationsError => _notificationsError;

  Future<void> fetchAllData() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Run parallel fetches for better performance
      final results = await Future.wait([
        _messagingRepository.getCarouselItems(),
        _messagingRepository.getLatestMessages(),
        _eventRepository.getUpcomingEvents(),
        _prayerRepository.getPrayerTimings(),
        _notificationRepository.getNotifications(),
      ]);

      _carouselItems = results[0] as List<CarouselItem>;
      _messages = results[1] as List<Message>;
      _events = results[2] as List<Event>;
      _prayerTimings = results[3] as List<PrayerTime>;
      _notifications = results[4] as List<AppNotification>;

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = AppErrorMessages.from(e);
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchNotifications() async {
    _isLoadingNotifications = true;
    _notificationsError = null;
    notifyListeners();

    try {
      _notifications = await _notificationRepository.getNotifications();
      _isLoadingNotifications = false;
      notifyListeners();
    } catch (e) {
      _notificationsError = AppErrorMessages.from(e);
      _isLoadingNotifications = false;
      notifyListeners();
    }
  }
}
