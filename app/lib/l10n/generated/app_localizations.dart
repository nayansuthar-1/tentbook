import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_hi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('hi'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'TentBook'**
  String get appName;

  /// No description provided for @tagline.
  ///
  /// In en, this message translates to:
  /// **'Bookings, dispatch and billing for your tent house, in one app.'**
  String get tagline;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @bookings.
  ///
  /// In en, this message translates to:
  /// **'Bookings'**
  String get bookings;

  /// No description provided for @items.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get items;

  /// No description provided for @money.
  ///
  /// In en, this message translates to:
  /// **'Money'**
  String get money;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @yourTentHouse.
  ///
  /// In en, this message translates to:
  /// **'Your tent house'**
  String get yourTentHouse;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @dispatchToday.
  ///
  /// In en, this message translates to:
  /// **'Dispatch today'**
  String get dispatchToday;

  /// No description provided for @returnsToday.
  ///
  /// In en, this message translates to:
  /// **'Returns today'**
  String get returnsToday;

  /// No description provided for @totalDues.
  ///
  /// In en, this message translates to:
  /// **'Total dues'**
  String get totalDues;

  /// No description provided for @customersPending.
  ///
  /// In en, this message translates to:
  /// **'Customers pending'**
  String get customersPending;

  /// No description provided for @upcomingBookings.
  ///
  /// In en, this message translates to:
  /// **'Upcoming bookings'**
  String get upcomingBookings;

  /// No description provided for @seeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get seeAll;

  /// No description provided for @noUpcomingBookings.
  ///
  /// In en, this message translates to:
  /// **'No upcoming bookings'**
  String get noUpcomingBookings;

  /// No description provided for @noUpcomingHint.
  ///
  /// In en, this message translates to:
  /// **'Confirmed events will appear here.'**
  String get noUpcomingHint;

  /// No description provided for @newBooking.
  ///
  /// In en, this message translates to:
  /// **'New booking'**
  String get newBooking;

  /// No description provided for @dispatch.
  ///
  /// In en, this message translates to:
  /// **'Dispatch'**
  String get dispatch;

  /// No description provided for @noBookings.
  ///
  /// In en, this message translates to:
  /// **'No bookings yet'**
  String get noBookings;

  /// No description provided for @noBookingsHint.
  ///
  /// In en, this message translates to:
  /// **'Your calendar and event details will appear here.'**
  String get noBookingsHint;

  /// No description provided for @noItems.
  ///
  /// In en, this message translates to:
  /// **'No items yet'**
  String get noItems;

  /// No description provided for @noItemsHint.
  ///
  /// In en, this message translates to:
  /// **'Your tent house inventory will appear here.'**
  String get noItemsHint;

  /// No description provided for @noMoney.
  ///
  /// In en, this message translates to:
  /// **'No payments yet'**
  String get noMoney;

  /// No description provided for @noMoneyHint.
  ///
  /// In en, this message translates to:
  /// **'Balances and payments will appear here.'**
  String get noMoneyHint;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @hindi.
  ///
  /// In en, this message translates to:
  /// **'हिन्दी'**
  String get hindi;

  /// No description provided for @businessSetup.
  ///
  /// In en, this message translates to:
  /// **'Business setup'**
  String get businessSetup;

  /// No description provided for @licenseActivation.
  ///
  /// In en, this message translates to:
  /// **'License activation'**
  String get licenseActivation;

  /// No description provided for @reports.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get reports;

  /// No description provided for @staff.
  ///
  /// In en, this message translates to:
  /// **'Staff'**
  String get staff;

  /// No description provided for @activateTitle.
  ///
  /// In en, this message translates to:
  /// **'Set up TentBook'**
  String get activateTitle;

  /// No description provided for @licenseKey.
  ///
  /// In en, this message translates to:
  /// **'License key'**
  String get licenseKey;

  /// No description provided for @licenseKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Enter your license key'**
  String get licenseKeyHint;

  /// No description provided for @phoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get phoneNumber;

  /// No description provided for @phoneHint.
  ///
  /// In en, this message translates to:
  /// **'+91 98290 12345'**
  String get phoneHint;

  /// No description provided for @activate.
  ///
  /// In en, this message translates to:
  /// **'Activate'**
  String get activate;

  /// No description provided for @internetNeeded.
  ///
  /// In en, this message translates to:
  /// **'Internet is needed for the first activation. After that, the app works offline.'**
  String get internetNeeded;

  /// No description provided for @requiredField.
  ///
  /// In en, this message translates to:
  /// **'This field is required'**
  String get requiredField;

  /// No description provided for @invalidPhone.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid 10-digit mobile number'**
  String get invalidPhone;

  /// No description provided for @activationPending.
  ///
  /// In en, this message translates to:
  /// **'Activation will be connected in a later phase.'**
  String get activationPending;

  /// No description provided for @languageSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save your language choice.'**
  String get languageSaveFailed;

  /// No description provided for @designPreview.
  ///
  /// In en, this message translates to:
  /// **'Design preview'**
  String get designPreview;

  /// No description provided for @previewNotice.
  ///
  /// In en, this message translates to:
  /// **'Finance and reports will be connected in later phases.'**
  String get previewNotice;

  /// No description provided for @noActivityToday.
  ///
  /// In en, this message translates to:
  /// **'Nothing scheduled today'**
  String get noActivityToday;

  /// No description provided for @noActivityHint.
  ///
  /// In en, this message translates to:
  /// **'Returns will appear here when they are recorded.'**
  String get noActivityHint;

  /// No description provided for @activationFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not activate. Check the details and try again.'**
  String get activationFailed;

  /// No description provided for @updateRequired.
  ///
  /// In en, this message translates to:
  /// **'A newer TentBook version is required. Update the app to continue.'**
  String get updateRequired;

  /// No description provided for @announcements.
  ///
  /// In en, this message translates to:
  /// **'Announcements'**
  String get announcements;

  /// No description provided for @networkUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the server. Check your internet connection.'**
  String get networkUnavailable;

  /// No description provided for @invalidKey.
  ///
  /// In en, this message translates to:
  /// **'This license key was not found. Check it with your seller.'**
  String get invalidKey;

  /// No description provided for @phoneMismatch.
  ///
  /// In en, this message translates to:
  /// **'This phone number does not match the seller\'s record.'**
  String get phoneMismatch;

  /// No description provided for @licenseRevoked.
  ///
  /// In en, this message translates to:
  /// **'This license was revoked. Contact your TentBook seller.'**
  String get licenseRevoked;

  /// No description provided for @licenseExpired.
  ///
  /// In en, this message translates to:
  /// **'This license has expired. Contact your TentBook seller.'**
  String get licenseExpired;

  /// No description provided for @licenseNotStarted.
  ///
  /// In en, this message translates to:
  /// **'This license has not started yet.'**
  String get licenseNotStarted;

  /// No description provided for @deviceBound.
  ///
  /// In en, this message translates to:
  /// **'This license is already linked to another device. Ask your seller to unbind it.'**
  String get deviceBound;

  /// No description provided for @deviceNotBound.
  ///
  /// In en, this message translates to:
  /// **'This device is no longer linked. Ask your seller to unbind or activate it again.'**
  String get deviceNotBound;

  /// No description provided for @deviceMismatch.
  ///
  /// In en, this message translates to:
  /// **'This device does not match the recorded platform.'**
  String get deviceMismatch;

  /// No description provided for @graceEnded.
  ///
  /// In en, this message translates to:
  /// **'The offline grace period ended. Connect to the internet to check your license.'**
  String get graceEnded;

  /// No description provided for @clockChanged.
  ///
  /// In en, this message translates to:
  /// **'Your device date moved backwards. Connect to the internet to check your license.'**
  String get clockChanged;

  /// No description provided for @verificationFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not check your license. Try again.'**
  String get verificationFailed;

  /// No description provided for @storageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not save license data on this device.'**
  String get storageUnavailable;

  /// No description provided for @profileSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Your profile is saved here but could not sync yet.'**
  String get profileSyncFailed;

  /// No description provided for @licenseStatus.
  ///
  /// In en, this message translates to:
  /// **'License status'**
  String get licenseStatus;

  /// No description provided for @licenseActive.
  ///
  /// In en, this message translates to:
  /// **'License active'**
  String get licenseActive;

  /// No description provided for @offlineGraceStatus.
  ///
  /// In en, this message translates to:
  /// **'Working offline'**
  String get offlineGraceStatus;

  /// No description provided for @readOnlyStatus.
  ///
  /// In en, this message translates to:
  /// **'Read-only mode'**
  String get readOnlyStatus;

  /// No description provided for @readOnlyHint.
  ///
  /// In en, this message translates to:
  /// **'Your saved data remains available to view and copy. Editing is paused until the license is valid again.'**
  String get readOnlyHint;

  /// No description provided for @checkNow.
  ///
  /// In en, this message translates to:
  /// **'Check license now'**
  String get checkNow;

  /// No description provided for @contactSeller.
  ///
  /// In en, this message translates to:
  /// **'Contact your TentBook seller for help.'**
  String get contactSeller;

  /// No description provided for @validUntil.
  ///
  /// In en, this message translates to:
  /// **'Valid until'**
  String get validUntil;

  /// No description provided for @noExpiry.
  ///
  /// In en, this message translates to:
  /// **'No expiry date'**
  String get noExpiry;

  /// No description provided for @offlineGraceDays.
  ///
  /// In en, this message translates to:
  /// **'Offline grace days'**
  String get offlineGraceDays;

  /// No description provided for @businessProfile.
  ///
  /// In en, this message translates to:
  /// **'Business profile'**
  String get businessProfile;

  /// No description provided for @businessProfileHint.
  ///
  /// In en, this message translates to:
  /// **'Shop details for your invoices and receipts.'**
  String get businessProfileHint;

  /// No description provided for @shopName.
  ///
  /// In en, this message translates to:
  /// **'Shop name'**
  String get shopName;

  /// No description provided for @ownerName.
  ///
  /// In en, this message translates to:
  /// **'Owner name'**
  String get ownerName;

  /// No description provided for @address.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get address;

  /// No description provided for @gstin.
  ///
  /// In en, this message translates to:
  /// **'GSTIN (optional)'**
  String get gstin;

  /// No description provided for @upiId.
  ///
  /// In en, this message translates to:
  /// **'UPI ID (optional)'**
  String get upiId;

  /// No description provided for @invoiceFooter.
  ///
  /// In en, this message translates to:
  /// **'Invoice footer'**
  String get invoiceFooter;

  /// No description provided for @invoiceTerms.
  ///
  /// In en, this message translates to:
  /// **'Invoice terms'**
  String get invoiceTerms;

  /// No description provided for @shopLogo.
  ///
  /// In en, this message translates to:
  /// **'Shop logo'**
  String get shopLogo;

  /// No description provided for @chooseLogo.
  ///
  /// In en, this message translates to:
  /// **'Choose photo'**
  String get chooseLogo;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get takePhoto;

  /// No description provided for @removeLogo.
  ///
  /// In en, this message translates to:
  /// **'Remove logo'**
  String get removeLogo;

  /// No description provided for @logoTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Choose a smaller photo (under 512 KB).'**
  String get logoTooLarge;

  /// No description provided for @saveProfile.
  ///
  /// In en, this message translates to:
  /// **'Save profile'**
  String get saveProfile;

  /// No description provided for @profileSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved on this device.'**
  String get profileSaved;

  /// No description provided for @profilePendingSync.
  ///
  /// In en, this message translates to:
  /// **'Profile changes will sync when online.'**
  String get profilePendingSync;

  /// No description provided for @copyProfile.
  ///
  /// In en, this message translates to:
  /// **'Copy profile details'**
  String get copyProfile;

  /// No description provided for @profileCopied.
  ///
  /// In en, this message translates to:
  /// **'Profile details copied.'**
  String get profileCopied;

  /// No description provided for @profileLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the saved profile.'**
  String get profileLoadFailed;

  /// No description provided for @noProfile.
  ///
  /// In en, this message translates to:
  /// **'No profile is saved on this device yet.'**
  String get noProfile;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @useAnotherLicense.
  ///
  /// In en, this message translates to:
  /// **'Use another license'**
  String get useAnotherLicense;

  /// No description provided for @phoneValidation.
  ///
  /// In en, this message translates to:
  /// **'Enter 7 to 15 phone digits'**
  String get phoneValidation;

  /// No description provided for @profileSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the profile. Try again.'**
  String get profileSaveFailed;

  /// No description provided for @syncAndBackup.
  ///
  /// In en, this message translates to:
  /// **'Sync and backup'**
  String get syncAndBackup;

  /// No description provided for @syncExplanation.
  ///
  /// In en, this message translates to:
  /// **'Changes saved offline are sent when your license is valid and the internet is available.'**
  String get syncExplanation;

  /// No description provided for @pendingChanges.
  ///
  /// In en, this message translates to:
  /// **'Pending changes'**
  String get pendingChanges;

  /// No description provided for @conflicts.
  ///
  /// In en, this message translates to:
  /// **'Conflicts to review'**
  String get conflicts;

  /// No description provided for @lastSync.
  ///
  /// In en, this message translates to:
  /// **'Last sync'**
  String get lastSync;

  /// No description provided for @neverSynced.
  ///
  /// In en, this message translates to:
  /// **'Not yet'**
  String get neverSynced;

  /// No description provided for @syncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get syncNow;

  /// No description provided for @syncFinished.
  ///
  /// In en, this message translates to:
  /// **'Sync check finished.'**
  String get syncFinished;

  /// No description provided for @syncFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not sync. Your changes are still saved here.'**
  String get syncFailed;

  /// No description provided for @conflictExplanation.
  ///
  /// In en, this message translates to:
  /// **'This customer changed on another device. Choose which copy to keep.'**
  String get conflictExplanation;

  /// No description provided for @useServerCopy.
  ///
  /// In en, this message translates to:
  /// **'Use server copy'**
  String get useServerCopy;

  /// No description provided for @keepMyChanges.
  ///
  /// In en, this message translates to:
  /// **'Keep my changes'**
  String get keepMyChanges;

  /// No description provided for @backup.
  ///
  /// In en, this message translates to:
  /// **'Backup'**
  String get backup;

  /// No description provided for @backupExplanation.
  ///
  /// In en, this message translates to:
  /// **'Save a backup outside this device. It contains shop and customer data, including changes waiting to sync. Keep the file private. After reinstalling, activate the same shop before restoring.'**
  String get backupExplanation;

  /// No description provided for @exportBackup.
  ///
  /// In en, this message translates to:
  /// **'Export backup'**
  String get exportBackup;

  /// No description provided for @restoreBackup.
  ///
  /// In en, this message translates to:
  /// **'Restore backup'**
  String get restoreBackup;

  /// No description provided for @backupCreated.
  ///
  /// In en, this message translates to:
  /// **'Backup created'**
  String get backupCreated;

  /// No description provided for @backupRecords.
  ///
  /// In en, this message translates to:
  /// **'Saved records'**
  String get backupRecords;

  /// No description provided for @restoreWarning.
  ///
  /// In en, this message translates to:
  /// **'Restoring replaces this shop\'s local data. Unsaved changes on this device may be lost. Continue?'**
  String get restoreWarning;

  /// No description provided for @restoreFinished.
  ///
  /// In en, this message translates to:
  /// **'Backup restored. Sync will continue when online.'**
  String get restoreFinished;

  /// No description provided for @backupFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not create the backup.'**
  String get backupFailed;

  /// No description provided for @restoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not restore this backup. Check that it is for this shop and app version.'**
  String get restoreFailed;

  /// No description provided for @catalogSearch.
  ///
  /// In en, this message translates to:
  /// **'Search items'**
  String get catalogSearch;

  /// No description provided for @catalogAll.
  ///
  /// In en, this message translates to:
  /// **'All categories'**
  String get catalogAll;

  /// No description provided for @catalogCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get catalogCustom;

  /// No description provided for @catalogSeating.
  ///
  /// In en, this message translates to:
  /// **'Seating'**
  String get catalogSeating;

  /// No description provided for @catalogTables.
  ///
  /// In en, this message translates to:
  /// **'Tables'**
  String get catalogTables;

  /// No description provided for @catalogTent.
  ///
  /// In en, this message translates to:
  /// **'Tent'**
  String get catalogTent;

  /// No description provided for @catalogFlooring.
  ///
  /// In en, this message translates to:
  /// **'Flooring'**
  String get catalogFlooring;

  /// No description provided for @catalogStage.
  ///
  /// In en, this message translates to:
  /// **'Stage'**
  String get catalogStage;

  /// No description provided for @catalogLighting.
  ///
  /// In en, this message translates to:
  /// **'Lighting'**
  String get catalogLighting;

  /// No description provided for @catalogElectrical.
  ///
  /// In en, this message translates to:
  /// **'Electrical'**
  String get catalogElectrical;

  /// No description provided for @catalogCatering.
  ///
  /// In en, this message translates to:
  /// **'Catering'**
  String get catalogCatering;

  /// No description provided for @catalogCooking.
  ///
  /// In en, this message translates to:
  /// **'Cooking'**
  String get catalogCooking;

  /// No description provided for @catalogSound.
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get catalogSound;

  /// No description provided for @catalogDecor.
  ///
  /// In en, this message translates to:
  /// **'Decoration'**
  String get catalogDecor;

  /// No description provided for @catalogActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get catalogActive;

  /// No description provided for @catalogInactive.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get catalogInactive;

  /// No description provided for @catalogAdd.
  ///
  /// In en, this message translates to:
  /// **'Add item'**
  String get catalogAdd;

  /// No description provided for @catalogEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit item'**
  String get catalogEdit;

  /// No description provided for @catalogName.
  ///
  /// In en, this message translates to:
  /// **'Item name'**
  String get catalogName;

  /// No description provided for @catalogUnit.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get catalogUnit;

  /// No description provided for @catalogStock.
  ///
  /// In en, this message translates to:
  /// **'Total stock'**
  String get catalogStock;

  /// No description provided for @catalogRate.
  ///
  /// In en, this message translates to:
  /// **'Rental rate (₹)'**
  String get catalogRate;

  /// No description provided for @catalogLoss.
  ///
  /// In en, this message translates to:
  /// **'Loss or damage charge (₹)'**
  String get catalogLoss;

  /// No description provided for @catalogPricing.
  ///
  /// In en, this message translates to:
  /// **'Pricing'**
  String get catalogPricing;

  /// No description provided for @catalogPerDay.
  ///
  /// In en, this message translates to:
  /// **'Per day'**
  String get catalogPerDay;

  /// No description provided for @catalogPerEvent.
  ///
  /// In en, this message translates to:
  /// **'Per event'**
  String get catalogPerEvent;

  /// No description provided for @catalogPhoto.
  ///
  /// In en, this message translates to:
  /// **'Item photo'**
  String get catalogPhoto;

  /// No description provided for @catalogSave.
  ///
  /// In en, this message translates to:
  /// **'Save item'**
  String get catalogSave;

  /// No description provided for @catalogDeactivate.
  ///
  /// In en, this message translates to:
  /// **'Deactivate'**
  String get catalogDeactivate;

  /// No description provided for @catalogReactivate.
  ///
  /// In en, this message translates to:
  /// **'Reactivate'**
  String get catalogReactivate;

  /// No description provided for @catalogSaved.
  ///
  /// In en, this message translates to:
  /// **'Item saved on this device.'**
  String get catalogSaved;

  /// No description provided for @catalogInvalid.
  ///
  /// In en, this message translates to:
  /// **'Check the item details and try again.'**
  String get catalogInvalid;

  /// No description provided for @catalogPhotoLarge.
  ///
  /// In en, this message translates to:
  /// **'Choose a smaller photo (under 512 KB).'**
  String get catalogPhotoLarge;

  /// No description provided for @catalogNoResults.
  ///
  /// In en, this message translates to:
  /// **'No matching items'**
  String get catalogNoResults;

  /// No description provided for @catalogConflict.
  ///
  /// In en, this message translates to:
  /// **'This item changed on another device. Choose which copy to keep in Sync and backup.'**
  String get catalogConflict;

  /// No description provided for @bookingMonthView.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get bookingMonthView;

  /// No description provided for @bookingDayView.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get bookingDayView;

  /// No description provided for @bookingPreviousMonth.
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get bookingPreviousMonth;

  /// No description provided for @bookingNextMonth.
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get bookingNextMonth;

  /// No description provided for @bookingPreviousDay.
  ///
  /// In en, this message translates to:
  /// **'Previous day'**
  String get bookingPreviousDay;

  /// No description provided for @bookingNextDay.
  ///
  /// In en, this message translates to:
  /// **'Next day'**
  String get bookingNextDay;

  /// No description provided for @bookingSearch.
  ///
  /// In en, this message translates to:
  /// **'Search customer or venue'**
  String get bookingSearch;

  /// No description provided for @bookingStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get bookingStatus;

  /// No description provided for @bookingAllStatuses.
  ///
  /// In en, this message translates to:
  /// **'All statuses'**
  String get bookingAllStatuses;

  /// No description provided for @bookingDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get bookingDraft;

  /// No description provided for @bookingConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get bookingConfirmed;

  /// No description provided for @bookingDispatched.
  ///
  /// In en, this message translates to:
  /// **'Dispatched'**
  String get bookingDispatched;

  /// No description provided for @bookingReturned.
  ///
  /// In en, this message translates to:
  /// **'Returned'**
  String get bookingReturned;

  /// No description provided for @bookingClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get bookingClosed;

  /// No description provided for @bookingCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get bookingCancelled;

  /// No description provided for @bookingCustomer.
  ///
  /// In en, this message translates to:
  /// **'Customer'**
  String get bookingCustomer;

  /// No description provided for @bookingNewCustomer.
  ///
  /// In en, this message translates to:
  /// **'New customer'**
  String get bookingNewCustomer;

  /// No description provided for @bookingCustomerName.
  ///
  /// In en, this message translates to:
  /// **'Customer name'**
  String get bookingCustomerName;

  /// No description provided for @bookingEventType.
  ///
  /// In en, this message translates to:
  /// **'Event type'**
  String get bookingEventType;

  /// No description provided for @bookingWedding.
  ///
  /// In en, this message translates to:
  /// **'Wedding'**
  String get bookingWedding;

  /// No description provided for @bookingMundan.
  ///
  /// In en, this message translates to:
  /// **'Mundan'**
  String get bookingMundan;

  /// No description provided for @bookingFeast.
  ///
  /// In en, this message translates to:
  /// **'Feast'**
  String get bookingFeast;

  /// No description provided for @bookingOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get bookingOther;

  /// No description provided for @bookingVenue.
  ///
  /// In en, this message translates to:
  /// **'Venue or address'**
  String get bookingVenue;

  /// No description provided for @bookingStart.
  ///
  /// In en, this message translates to:
  /// **'Event start'**
  String get bookingStart;

  /// No description provided for @bookingEnd.
  ///
  /// In en, this message translates to:
  /// **'Event end'**
  String get bookingEnd;

  /// No description provided for @bookingDelivery.
  ///
  /// In en, this message translates to:
  /// **'Delivery date and time (optional)'**
  String get bookingDelivery;

  /// No description provided for @bookingExpectedReturn.
  ///
  /// In en, this message translates to:
  /// **'Expected return (optional)'**
  String get bookingExpectedReturn;

  /// No description provided for @bookingClearDelivery.
  ///
  /// In en, this message translates to:
  /// **'Clear delivery time'**
  String get bookingClearDelivery;

  /// No description provided for @bookingClearReturn.
  ///
  /// In en, this message translates to:
  /// **'Clear return time'**
  String get bookingClearReturn;

  /// No description provided for @bookingNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get bookingNotes;

  /// No description provided for @bookingSave.
  ///
  /// In en, this message translates to:
  /// **'Save booking'**
  String get bookingSave;

  /// No description provided for @bookingEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit or reschedule'**
  String get bookingEdit;

  /// No description provided for @bookingConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get bookingConfirm;

  /// No description provided for @bookingCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel booking'**
  String get bookingCancel;

  /// No description provided for @bookingCancelReason.
  ///
  /// In en, this message translates to:
  /// **'Cancellation reason'**
  String get bookingCancelReason;

  /// No description provided for @bookingDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete booking'**
  String get bookingDelete;

  /// No description provided for @bookingDeleteHint.
  ///
  /// In en, this message translates to:
  /// **'Remove this booking from the calendar?'**
  String get bookingDeleteHint;

  /// No description provided for @bookingInvalidDates.
  ///
  /// In en, this message translates to:
  /// **'Check the event and return dates.'**
  String get bookingInvalidDates;

  /// No description provided for @bookingSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save this booking. Check its details and try again.'**
  String get bookingSaveFailed;

  /// No description provided for @bookingConflict.
  ///
  /// In en, this message translates to:
  /// **'This booking changed on another device. Choose which copy to keep.'**
  String get bookingConflict;

  /// No description provided for @bookingItems.
  ///
  /// In en, this message translates to:
  /// **'Booking items'**
  String get bookingItems;

  /// No description provided for @bookingAddItems.
  ///
  /// In en, this message translates to:
  /// **'Add items'**
  String get bookingAddItems;

  /// No description provided for @bookingCatalog.
  ///
  /// In en, this message translates to:
  /// **'Catalog'**
  String get bookingCatalog;

  /// No description provided for @bookingSelectedItems.
  ///
  /// In en, this message translates to:
  /// **'Selected items'**
  String get bookingSelectedItems;

  /// No description provided for @bookingNoItems.
  ///
  /// In en, this message translates to:
  /// **'No items added yet'**
  String get bookingNoItems;

  /// No description provided for @bookingOneOff.
  ///
  /// In en, this message translates to:
  /// **'Add one-off item'**
  String get bookingOneOff;

  /// No description provided for @bookingOneOffName.
  ///
  /// In en, this message translates to:
  /// **'One-off item name'**
  String get bookingOneOffName;

  /// No description provided for @bookingQuantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get bookingQuantity;

  /// No description provided for @bookingAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get bookingAvailable;

  /// No description provided for @bookingShortBy.
  ///
  /// In en, this message translates to:
  /// **'Short by'**
  String get bookingShortBy;

  /// No description provided for @bookingShortageWarning.
  ///
  /// In en, this message translates to:
  /// **'These items are short for the selected dates:'**
  String get bookingShortageWarning;

  /// No description provided for @bookingCannotConfirm.
  ///
  /// In en, this message translates to:
  /// **'Reduce the quantities or change the dates before confirming.'**
  String get bookingCannotConfirm;

  /// No description provided for @bookingLineTotal.
  ///
  /// In en, this message translates to:
  /// **'Items total'**
  String get bookingLineTotal;

  /// No description provided for @bookingSaveItem.
  ///
  /// In en, this message translates to:
  /// **'Save item'**
  String get bookingSaveItem;

  /// No description provided for @bookingRemoveItem.
  ///
  /// In en, this message translates to:
  /// **'Remove item'**
  String get bookingRemoveItem;

  /// No description provided for @bookingItemSaved.
  ///
  /// In en, this message translates to:
  /// **'Item saved on this device.'**
  String get bookingItemSaved;

  /// No description provided for @bookingItemInvalid.
  ///
  /// In en, this message translates to:
  /// **'Check the item details and try again.'**
  String get bookingItemInvalid;

  /// No description provided for @bookingItemConflict.
  ///
  /// In en, this message translates to:
  /// **'A booking item changed on another device. Review this line before syncing again.'**
  String get bookingItemConflict;

  /// No description provided for @bookingSaveToCatalog.
  ///
  /// In en, this message translates to:
  /// **'Save this item to the catalog'**
  String get bookingSaveToCatalog;

  /// No description provided for @bookingItemSearch.
  ///
  /// In en, this message translates to:
  /// **'Search catalog items'**
  String get bookingItemSearch;

  /// No description provided for @bookingPhoto.
  ///
  /// In en, this message translates to:
  /// **'Optional photo'**
  String get bookingPhoto;

  /// No description provided for @dispatchChecklist.
  ///
  /// In en, this message translates to:
  /// **'Dispatch checklist'**
  String get dispatchChecklist;

  /// No description provided for @dispatchDetails.
  ///
  /// In en, this message translates to:
  /// **'Dispatch details'**
  String get dispatchDetails;

  /// No description provided for @dispatchStaff.
  ///
  /// In en, this message translates to:
  /// **'Dispatched by'**
  String get dispatchStaff;

  /// No description provided for @dispatchTime.
  ///
  /// In en, this message translates to:
  /// **'Dispatched at'**
  String get dispatchTime;

  /// No description provided for @dispatchCountHint.
  ///
  /// In en, this message translates to:
  /// **'Count the items loaded. Enter zero for any item not sent.'**
  String get dispatchCountHint;

  /// No description provided for @dispatchCount.
  ///
  /// In en, this message translates to:
  /// **'Loaded'**
  String get dispatchCount;

  /// No description provided for @dispatchInvalidCount.
  ///
  /// In en, this message translates to:
  /// **'Enter a count from zero up to the booked quantity.'**
  String get dispatchInvalidCount;

  /// No description provided for @dispatchRecipient.
  ///
  /// In en, this message translates to:
  /// **'Customer representative'**
  String get dispatchRecipient;

  /// No description provided for @dispatchRecipientRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the recipient\'s name.'**
  String get dispatchRecipientRequired;

  /// No description provided for @dispatchTakePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take loading photo'**
  String get dispatchTakePhoto;

  /// No description provided for @dispatchChoosePhoto.
  ///
  /// In en, this message translates to:
  /// **'Choose photo'**
  String get dispatchChoosePhoto;

  /// No description provided for @dispatchRemovePhoto.
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get dispatchRemovePhoto;

  /// No description provided for @dispatchPhotoLarge.
  ///
  /// In en, this message translates to:
  /// **'Choose a PNG or JPEG photo under 512 KB.'**
  String get dispatchPhotoLarge;

  /// No description provided for @dispatchNeedItems.
  ///
  /// In en, this message translates to:
  /// **'At least one booked item must be loaded.'**
  String get dispatchNeedItems;

  /// No description provided for @dispatchComplete.
  ///
  /// In en, this message translates to:
  /// **'Complete dispatch'**
  String get dispatchComplete;

  /// No description provided for @dispatchFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save dispatch. Check the counts and try again.'**
  String get dispatchFailed;

  /// No description provided for @dispatchConflict.
  ///
  /// In en, this message translates to:
  /// **'This dispatch could not sync. Review the booking and discard this local dispatch if the server copy is correct.'**
  String get dispatchConflict;

  /// No description provided for @returnLog.
  ///
  /// In en, this message translates to:
  /// **'Returns and loss'**
  String get returnLog;

  /// No description provided for @returnRemainingHint.
  ///
  /// In en, this message translates to:
  /// **'Record each pickup separately. Damaged items are included in returned items. Lost items are not returned.'**
  String get returnRemainingHint;

  /// No description provided for @returnAccounted.
  ///
  /// In en, this message translates to:
  /// **'Accounted for'**
  String get returnAccounted;

  /// No description provided for @returnRemaining.
  ///
  /// In en, this message translates to:
  /// **'Still out'**
  String get returnRemaining;

  /// No description provided for @returnReturned.
  ///
  /// In en, this message translates to:
  /// **'Returned'**
  String get returnReturned;

  /// No description provided for @returnDamaged.
  ///
  /// In en, this message translates to:
  /// **'Damaged'**
  String get returnDamaged;

  /// No description provided for @returnLost.
  ///
  /// In en, this message translates to:
  /// **'Lost'**
  String get returnLost;

  /// No description provided for @returnCharge.
  ///
  /// In en, this message translates to:
  /// **'Loss charge'**
  String get returnCharge;

  /// No description provided for @returnAutomatic.
  ///
  /// In en, this message translates to:
  /// **'Automatic per damaged or lost item'**
  String get returnAutomatic;

  /// No description provided for @returnOverride.
  ///
  /// In en, this message translates to:
  /// **'Override charge'**
  String get returnOverride;

  /// No description provided for @returnWaive.
  ///
  /// In en, this message translates to:
  /// **'Waive charge'**
  String get returnWaive;

  /// No description provided for @returnOverrideRupees.
  ///
  /// In en, this message translates to:
  /// **'Override amount in rupees'**
  String get returnOverrideRupees;

  /// No description provided for @returnNotes.
  ///
  /// In en, this message translates to:
  /// **'Return notes'**
  String get returnNotes;

  /// No description provided for @returnReasonHint.
  ///
  /// In en, this message translates to:
  /// **'A reason is required for an override or waiver.'**
  String get returnReasonHint;

  /// No description provided for @returnReasonRequired.
  ///
  /// In en, this message translates to:
  /// **'Add a reason for the override or waiver.'**
  String get returnReasonRequired;

  /// No description provided for @returnInvalidCount.
  ///
  /// In en, this message translates to:
  /// **'Check counts: damaged cannot exceed returned, and returned plus lost cannot exceed items still out.'**
  String get returnInvalidCount;

  /// No description provided for @returnNeedItems.
  ///
  /// In en, this message translates to:
  /// **'Enter at least one returned or lost item.'**
  String get returnNeedItems;

  /// No description provided for @returnSave.
  ///
  /// In en, this message translates to:
  /// **'Save partial return'**
  String get returnSave;

  /// No description provided for @returnSaved.
  ///
  /// In en, this message translates to:
  /// **'Return saved on this device.'**
  String get returnSaved;

  /// No description provided for @returnFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save return. Check the counts and try again.'**
  String get returnFailed;

  /// No description provided for @returnReconciled.
  ///
  /// In en, this message translates to:
  /// **'All dispatched items are accounted for.'**
  String get returnReconciled;

  /// No description provided for @returnHistory.
  ///
  /// In en, this message translates to:
  /// **'Return history'**
  String get returnHistory;

  /// No description provided for @returnLossTotal.
  ///
  /// In en, this message translates to:
  /// **'Loss charges so far'**
  String get returnLossTotal;

  /// No description provided for @returnConflict.
  ///
  /// In en, this message translates to:
  /// **'This return could not sync. Review the counts and choose the server copy to discard this local return.'**
  String get returnConflict;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @financeTitle.
  ///
  /// In en, this message translates to:
  /// **'Money and dues'**
  String get financeTitle;

  /// No description provided for @financeDetails.
  ///
  /// In en, this message translates to:
  /// **'Bill and payments'**
  String get financeDetails;

  /// No description provided for @financeItems.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get financeItems;

  /// No description provided for @financeExtras.
  ///
  /// In en, this message translates to:
  /// **'Extra charges (₹)'**
  String get financeExtras;

  /// No description provided for @financeDiscount.
  ///
  /// In en, this message translates to:
  /// **'Discount (₹)'**
  String get financeDiscount;

  /// No description provided for @financeGst.
  ///
  /// In en, this message translates to:
  /// **'Add GST'**
  String get financeGst;

  /// No description provided for @financeGstRate.
  ///
  /// In en, this message translates to:
  /// **'GST rate (%)'**
  String get financeGstRate;

  /// No description provided for @financeLoss.
  ///
  /// In en, this message translates to:
  /// **'Loss and damage'**
  String get financeLoss;

  /// No description provided for @financeTax.
  ///
  /// In en, this message translates to:
  /// **'GST'**
  String get financeTax;

  /// No description provided for @financeTotal.
  ///
  /// In en, this message translates to:
  /// **'Grand total'**
  String get financeTotal;

  /// No description provided for @financePaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get financePaid;

  /// No description provided for @financeDue.
  ///
  /// In en, this message translates to:
  /// **'Due'**
  String get financeDue;

  /// No description provided for @financeDueDate.
  ///
  /// In en, this message translates to:
  /// **'Balance due date'**
  String get financeDueDate;

  /// No description provided for @financeSave.
  ///
  /// In en, this message translates to:
  /// **'Save bill details'**
  String get financeSave;

  /// No description provided for @financeAddPayment.
  ///
  /// In en, this message translates to:
  /// **'Record payment'**
  String get financeAddPayment;

  /// No description provided for @financeAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount (₹)'**
  String get financeAmount;

  /// No description provided for @financeKind.
  ///
  /// In en, this message translates to:
  /// **'Payment type'**
  String get financeKind;

  /// No description provided for @financeMode.
  ///
  /// In en, this message translates to:
  /// **'Payment mode'**
  String get financeMode;

  /// No description provided for @financeNote.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get financeNote;

  /// No description provided for @financePending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get financePending;

  /// No description provided for @financePartial.
  ///
  /// In en, this message translates to:
  /// **'Partially paid'**
  String get financePartial;

  /// No description provided for @financeOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get financeOverdue;

  /// No description provided for @financePaidStatus.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get financePaidStatus;

  /// No description provided for @financeInvoice.
  ///
  /// In en, this message translates to:
  /// **'Issue invoice'**
  String get financeInvoice;

  /// No description provided for @financeInvoices.
  ///
  /// In en, this message translates to:
  /// **'Issued invoices'**
  String get financeInvoices;

  /// No description provided for @financePrintA4.
  ///
  /// In en, this message translates to:
  /// **'Print A4'**
  String get financePrintA4;

  /// No description provided for @financePrintReceipt.
  ///
  /// In en, this message translates to:
  /// **'Print 80 mm receipt'**
  String get financePrintReceipt;

  /// No description provided for @financeShare.
  ///
  /// In en, this message translates to:
  /// **'Share PDF / WhatsApp'**
  String get financeShare;

  /// No description provided for @financeRemind.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp reminder'**
  String get financeRemind;

  /// No description provided for @financeSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved on this device'**
  String get financeSaved;

  /// No description provided for @financeFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not complete this action. Check the values and try again.'**
  String get financeFailed;

  /// No description provided for @financeNoPhone.
  ///
  /// In en, this message translates to:
  /// **'Add a customer phone number to send a reminder.'**
  String get financeNoPhone;

  /// No description provided for @financeFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All balances'**
  String get financeFilterAll;

  /// No description provided for @financeFilterDue.
  ///
  /// In en, this message translates to:
  /// **'Unpaid only'**
  String get financeFilterDue;

  /// No description provided for @financeSnapshotHint.
  ///
  /// In en, this message translates to:
  /// **'Issued invoices keep the bill as it was at issue time. Issue a new invoice after later changes.'**
  String get financeSnapshotHint;

  /// No description provided for @financeAdvance.
  ///
  /// In en, this message translates to:
  /// **'Advance'**
  String get financeAdvance;

  /// No description provided for @financeDeposit.
  ///
  /// In en, this message translates to:
  /// **'Deposit'**
  String get financeDeposit;

  /// No description provided for @financePartialPayment.
  ///
  /// In en, this message translates to:
  /// **'Part payment'**
  String get financePartialPayment;

  /// No description provided for @financeFinalPayment.
  ///
  /// In en, this message translates to:
  /// **'Final payment'**
  String get financeFinalPayment;

  /// No description provided for @financeCash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get financeCash;

  /// No description provided for @financeUpi.
  ///
  /// In en, this message translates to:
  /// **'UPI'**
  String get financeUpi;

  /// No description provided for @financeBank.
  ///
  /// In en, this message translates to:
  /// **'Bank'**
  String get financeBank;

  /// No description provided for @financeInvoiceDocument.
  ///
  /// In en, this message translates to:
  /// **'Invoice'**
  String get financeInvoiceDocument;

  /// No description provided for @financeIssued.
  ///
  /// In en, this message translates to:
  /// **'Issued'**
  String get financeIssued;

  /// No description provided for @financeBillTo.
  ///
  /// In en, this message translates to:
  /// **'Bill to'**
  String get financeBillTo;

  /// No description provided for @financeEvent.
  ///
  /// In en, this message translates to:
  /// **'Event'**
  String get financeEvent;

  /// No description provided for @financeExtraCharges.
  ///
  /// In en, this message translates to:
  /// **'Extra charges'**
  String get financeExtraCharges;

  /// No description provided for @financeDiscountLabel.
  ///
  /// In en, this message translates to:
  /// **'Discount'**
  String get financeDiscountLabel;

  /// No description provided for @financeBalanceDue.
  ///
  /// In en, this message translates to:
  /// **'Balance due'**
  String get financeBalanceDue;

  /// No description provided for @financePaymentsReceived.
  ///
  /// In en, this message translates to:
  /// **'Payments received'**
  String get financePaymentsReceived;

  /// No description provided for @financeTerms.
  ///
  /// In en, this message translates to:
  /// **'Terms'**
  String get financeTerms;

  /// No description provided for @staffPinSetup.
  ///
  /// In en, this message translates to:
  /// **'Set owner PIN'**
  String get staffPinSetup;

  /// No description provided for @staffPinSetupHint.
  ///
  /// In en, this message translates to:
  /// **'Create a 6–12 digit PIN before adding staff.'**
  String get staffPinSetupHint;

  /// No description provided for @staffLogin.
  ///
  /// In en, this message translates to:
  /// **'Staff sign in'**
  String get staffLogin;

  /// No description provided for @staffSelect.
  ///
  /// In en, this message translates to:
  /// **'Select your name'**
  String get staffSelect;

  /// No description provided for @staffPin.
  ///
  /// In en, this message translates to:
  /// **'PIN (6–12 digits)'**
  String get staffPin;

  /// No description provided for @staffSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get staffSignIn;

  /// No description provided for @staffSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get staffSignOut;

  /// No description provided for @staffWrongPin.
  ///
  /// In en, this message translates to:
  /// **'PIN incorrect or account inactive. Connect to check again.'**
  String get staffWrongPin;

  /// No description provided for @staffManage.
  ///
  /// In en, this message translates to:
  /// **'Manage staff'**
  String get staffManage;

  /// No description provided for @staffAdd.
  ///
  /// In en, this message translates to:
  /// **'Add staff'**
  String get staffAdd;

  /// No description provided for @staffName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get staffName;

  /// No description provided for @staffPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone (optional)'**
  String get staffPhone;

  /// No description provided for @staffRole.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get staffRole;

  /// No description provided for @staffManager.
  ///
  /// In en, this message translates to:
  /// **'Manager'**
  String get staffManager;

  /// No description provided for @staffWorker.
  ///
  /// In en, this message translates to:
  /// **'Staff'**
  String get staffWorker;

  /// No description provided for @staffActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get staffActive;

  /// No description provided for @staffInactive.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get staffInactive;

  /// No description provided for @staffSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get staffSave;

  /// No description provided for @staffAssign.
  ///
  /// In en, this message translates to:
  /// **'Assign booking'**
  String get staffAssign;

  /// No description provided for @staffUnassign.
  ///
  /// In en, this message translates to:
  /// **'Remove assignment'**
  String get staffUnassign;

  /// No description provided for @staffActivity.
  ///
  /// In en, this message translates to:
  /// **'Activity log'**
  String get staffActivity;

  /// No description provided for @staffTasks.
  ///
  /// In en, this message translates to:
  /// **'My assigned bookings'**
  String get staffTasks;

  /// No description provided for @staffRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh assignments'**
  String get staffRefresh;

  /// No description provided for @staffNoTasks.
  ///
  /// In en, this message translates to:
  /// **'No assigned bookings yet.'**
  String get staffNoTasks;

  /// No description provided for @staffDispatch.
  ///
  /// In en, this message translates to:
  /// **'Record dispatch'**
  String get staffDispatch;

  /// No description provided for @staffReturn.
  ///
  /// In en, this message translates to:
  /// **'Record return'**
  String get staffReturn;

  /// No description provided for @staffLoaded.
  ///
  /// In en, this message translates to:
  /// **'Loaded count'**
  String get staffLoaded;

  /// No description provided for @staffReturned.
  ///
  /// In en, this message translates to:
  /// **'Returned count'**
  String get staffReturned;

  /// No description provided for @staffDamaged.
  ///
  /// In en, this message translates to:
  /// **'Damaged count'**
  String get staffDamaged;

  /// No description provided for @staffLost.
  ///
  /// In en, this message translates to:
  /// **'Lost count'**
  String get staffLost;

  /// No description provided for @staffRecipient.
  ///
  /// In en, this message translates to:
  /// **'Customer representative'**
  String get staffRecipient;

  /// No description provided for @staffSavedOffline.
  ///
  /// In en, this message translates to:
  /// **'Saved on this device. It will sync after sign in online.'**
  String get staffSavedOffline;

  /// No description provided for @staffFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not complete this action.'**
  String get staffFailed;

  /// No description provided for @staffPending.
  ///
  /// In en, this message translates to:
  /// **'Pending sync'**
  String get staffPending;

  /// No description provided for @staffConflict.
  ///
  /// In en, this message translates to:
  /// **'This action could not be synced. Review the booking on the server.'**
  String get staffConflict;

  /// No description provided for @staffUseServer.
  ///
  /// In en, this message translates to:
  /// **'Discard local action and refresh'**
  String get staffUseServer;

  /// No description provided for @staffChangePin.
  ///
  /// In en, this message translates to:
  /// **'Change my PIN'**
  String get staffChangePin;

  /// No description provided for @staffCurrentPin.
  ///
  /// In en, this message translates to:
  /// **'Current PIN'**
  String get staffCurrentPin;

  /// No description provided for @staffNewPin.
  ///
  /// In en, this message translates to:
  /// **'New PIN'**
  String get staffNewPin;

  /// No description provided for @staffNeedsOnline.
  ///
  /// In en, this message translates to:
  /// **'Connect once to verify staff access on this device.'**
  String get staffNeedsOnline;

  /// No description provided for @reportPeriod.
  ///
  /// In en, this message translates to:
  /// **'Report period'**
  String get reportPeriod;

  /// No description provided for @reportThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get reportThisMonth;

  /// No description provided for @reportAllTime.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get reportAllTime;

  /// No description provided for @reportDateBasis.
  ///
  /// In en, this message translates to:
  /// **'Bookings and bills use the event start date; cash uses payment date; movement and loss use dispatch or return date. Open and overdue balances show the current balance for bookings in this period.'**
  String get reportDateBasis;

  /// No description provided for @reportBookingCount.
  ///
  /// In en, this message translates to:
  /// **'Bookings'**
  String get reportBookingCount;

  /// No description provided for @reportDispatches.
  ///
  /// In en, this message translates to:
  /// **'Dispatches'**
  String get reportDispatches;

  /// No description provided for @reportReturns.
  ///
  /// In en, this message translates to:
  /// **'Return visits'**
  String get reportReturns;

  /// No description provided for @reportBilled.
  ///
  /// In en, this message translates to:
  /// **'Billed'**
  String get reportBilled;

  /// No description provided for @reportCashReceived.
  ///
  /// In en, this message translates to:
  /// **'Payments received'**
  String get reportCashReceived;

  /// No description provided for @reportOpen.
  ///
  /// In en, this message translates to:
  /// **'Open balance'**
  String get reportOpen;

  /// No description provided for @reportOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get reportOverdue;

  /// No description provided for @reportLossCharges.
  ///
  /// In en, this message translates to:
  /// **'Loss charges'**
  String get reportLossCharges;

  /// No description provided for @reportBookingsByStatus.
  ///
  /// In en, this message translates to:
  /// **'Bookings by status'**
  String get reportBookingsByStatus;

  /// No description provided for @reportMovement.
  ///
  /// In en, this message translates to:
  /// **'Item movement and loss'**
  String get reportMovement;

  /// No description provided for @reportTopCustomers.
  ///
  /// In en, this message translates to:
  /// **'Top customers'**
  String get reportTopCustomers;

  /// No description provided for @reportTopItems.
  ///
  /// In en, this message translates to:
  /// **'Top items'**
  String get reportTopItems;

  /// No description provided for @reportExportCsv.
  ///
  /// In en, this message translates to:
  /// **'Export CSV'**
  String get reportExportCsv;

  /// No description provided for @reportExportPdf.
  ///
  /// In en, this message translates to:
  /// **'Export PDF'**
  String get reportExportPdf;

  /// No description provided for @reportExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not export this report.'**
  String get reportExportFailed;

  /// No description provided for @reportLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the report.'**
  String get reportLoadFailed;

  /// No description provided for @reportMoreInExport.
  ///
  /// In en, this message translates to:
  /// **'More rows are included in the export.'**
  String get reportMoreInExport;

  /// No description provided for @reportEmpty.
  ///
  /// In en, this message translates to:
  /// **'No records in this period.'**
  String get reportEmpty;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'hi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'hi':
      return AppLocalizationsHi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
