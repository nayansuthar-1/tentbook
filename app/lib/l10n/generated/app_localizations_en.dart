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
      'Booking and inventory actions will be connected in later phases.';

  @override
  String get noActivityToday => 'Nothing scheduled today';

  @override
  String get noActivityHint =>
      'Dispatches and returns will appear here when bookings are added.';

  @override
  String get activationFailed =>
      'Could not activate. Check the details and try again.';

  @override
  String get networkUnavailable =>
      'Could not reach the server. Check your internet connection.';

  @override
  String get invalidKey =>
      'This license key was not found. Check it with your seller.';

  @override
  String get phoneMismatch =>
      'This phone number does not match the seller\'s record.';

  @override
  String get licenseRevoked =>
      'This license was revoked. Contact your TentBook seller.';

  @override
  String get licenseExpired =>
      'This license has expired. Contact your TentBook seller.';

  @override
  String get licenseNotStarted => 'This license has not started yet.';

  @override
  String get deviceBound =>
      'This license is already linked to another device. Ask your seller to unbind it.';

  @override
  String get deviceNotBound =>
      'This device is no longer linked. Ask your seller to unbind or activate it again.';

  @override
  String get deviceMismatch =>
      'This device does not match the recorded platform.';

  @override
  String get graceEnded =>
      'The offline grace period ended. Connect to the internet to check your license.';

  @override
  String get clockChanged =>
      'Your device date moved backwards. Connect to the internet to check your license.';

  @override
  String get verificationFailed => 'Could not check your license. Try again.';

  @override
  String get storageUnavailable =>
      'Could not save license data on this device.';

  @override
  String get profileSyncFailed =>
      'Your profile is saved here but could not sync yet.';

  @override
  String get licenseStatus => 'License status';

  @override
  String get licenseActive => 'License active';

  @override
  String get offlineGraceStatus => 'Working offline';

  @override
  String get readOnlyStatus => 'Read-only mode';

  @override
  String get readOnlyHint =>
      'Your saved data remains available to view and copy. Editing is paused until the license is valid again.';

  @override
  String get checkNow => 'Check license now';

  @override
  String get contactSeller => 'Contact your TentBook seller for help.';

  @override
  String get validUntil => 'Valid until';

  @override
  String get noExpiry => 'No expiry date';

  @override
  String get offlineGraceDays => 'Offline grace days';

  @override
  String get businessProfile => 'Business profile';

  @override
  String get businessProfileHint =>
      'Shop details for your invoices and receipts.';

  @override
  String get shopName => 'Shop name';

  @override
  String get ownerName => 'Owner name';

  @override
  String get address => 'Address';

  @override
  String get gstin => 'GSTIN (optional)';

  @override
  String get upiId => 'UPI ID (optional)';

  @override
  String get invoiceFooter => 'Invoice footer';

  @override
  String get invoiceTerms => 'Invoice terms';

  @override
  String get shopLogo => 'Shop logo';

  @override
  String get chooseLogo => 'Choose photo';

  @override
  String get takePhoto => 'Take photo';

  @override
  String get removeLogo => 'Remove logo';

  @override
  String get logoTooLarge => 'Choose a smaller photo (under 512 KB).';

  @override
  String get saveProfile => 'Save profile';

  @override
  String get profileSaved => 'Saved on this device.';

  @override
  String get profilePendingSync => 'Profile changes will sync when online.';

  @override
  String get copyProfile => 'Copy profile details';

  @override
  String get profileCopied => 'Profile details copied.';

  @override
  String get profileLoadFailed => 'Could not open the saved profile.';

  @override
  String get noProfile => 'No profile is saved on this device yet.';

  @override
  String get retry => 'Retry';

  @override
  String get useAnotherLicense => 'Use another license';

  @override
  String get phoneValidation => 'Enter 7 to 15 phone digits';

  @override
  String get profileSaveFailed => 'Could not save the profile. Try again.';
}
