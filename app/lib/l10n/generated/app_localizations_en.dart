// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'TentBook';

  @override
  String get tagline =>
      'Bookings, dispatch and billing for your tent house, in one app.';

  @override
  String get home => 'Home';

  @override
  String get bookings => 'Bookings';

  @override
  String get items => 'Items';

  @override
  String get money => 'Money';

  @override
  String get more => 'More';

  @override
  String get yourTentHouse => 'Your tent house';

  @override
  String get today => 'Today';

  @override
  String get dispatchToday => 'Dispatch today';

  @override
  String get returnsToday => 'Returns today';

  @override
  String get totalDues => 'Total dues';

  @override
  String get customersPending => 'Customers pending';

  @override
  String get upcomingBookings => 'Upcoming bookings';

  @override
  String get seeAll => 'See all';

  @override
  String get noUpcomingBookings => 'No upcoming bookings';

  @override
  String get noUpcomingHint => 'Confirmed events will appear here.';

  @override
  String get newBooking => 'New booking';

  @override
  String get dispatch => 'Dispatch';

  @override
  String get noBookings => 'No bookings yet';

  @override
  String get noBookingsHint =>
      'Your calendar and event details will appear here.';

  @override
  String get noItems => 'No items yet';

  @override
  String get noItemsHint => 'Your tent house inventory will appear here.';

  @override
  String get noMoney => 'No payments yet';

  @override
  String get noMoneyHint => 'Balances and payments will appear here.';

  @override
  String get settings => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get english => 'English';

  @override
  String get hindi => 'हिन्दी';

  @override
  String get businessSetup => 'Business setup';

  @override
  String get licenseActivation => 'License activation';

  @override
  String get reports => 'Reports';

  @override
  String get staff => 'Staff';

  @override
  String get activateTitle => 'Set up TentBook';

  @override
  String get licenseKey => 'License key';

  @override
  String get licenseKeyHint => 'Enter your license key';

  @override
  String get phoneNumber => 'Phone number';

  @override
  String get phoneHint => '+91 98290 12345';

  @override
  String get activate => 'Activate';

  @override
  String get internetNeeded =>
      'Internet is needed for the first activation. After that, the app works offline.';

  @override
  String get requiredField => 'This field is required';

  @override
  String get invalidPhone => 'Enter a valid 10-digit mobile number';

  @override
  String get activationPending =>
      'Activation will be connected in a later phase.';

  @override
  String get languageSaveFailed => 'Could not save your language choice.';

  @override
  String get designPreview => 'Design preview';

  @override
  String get previewNotice =>
      'This preview shows the new layout. Booking and activation actions will be connected in later phases.';

  @override
  String get noActivityToday => 'Nothing scheduled today';

  @override
  String get noActivityHint =>
      'Dispatches and returns will appear here when bookings are added.';
}
