import 'package:flutter/material.dart';
import '../../core/utils/app_error_messages.dart';
import '../../data/models/carousel_item_model.dart';
import '../../data/models/message_model.dart';
import '../../data/models/event_model.dart';
import '../../data/models/prayer_time_model.dart';
import '../../data/repositories/messaging_repository.dart';
import '../../data/repositories/event_repository.dart';
import '../../data/repositories/prayer_timings_repository.dart';

class AppStateProvider extends ChangeNotifier {
  final MessagingRepository _messagingRepository;
  final EventRepository _eventRepository;
  final PrayerRepository _prayerRepository;

  List<CarouselItem> _carouselItems = [];
  List<Message> _messages = [];
  List<Event> _events = [];
  List<PrayerTime> _prayerTimings = [];

  bool _isLoading = false;
  String? _errorMessage;

  AppStateProvider({
    required MessagingRepository messagingRepository,
    required EventRepository eventRepository,
    required PrayerRepository prayerRepository,
  })  : _messagingRepository = messagingRepository,
        _eventRepository = eventRepository,
        _prayerRepository = prayerRepository;

  List<CarouselItem> get carouselItems => _carouselItems;
  List<Message> get messages => _messages;
  List<Event> get events => _events;
  List<PrayerTime> get prayerTimings => _prayerTimings;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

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
      ]);

      _carouselItems = results[0] as List<CarouselItem>;
      _messages = results[1] as List<Message>;
      _events = results[2] as List<Event>;
      _prayerTimings = results[3] as List<PrayerTime>;

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = AppErrorMessages.from(e);
      _isLoading = false;
      notifyListeners();
    }
  }
}
