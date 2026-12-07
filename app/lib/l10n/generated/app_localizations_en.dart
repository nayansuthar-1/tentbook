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
      'Finance and reports will be connected in later phases.';

  @override
  String get noActivityToday => 'Nothing scheduled today';

  @override
  String get noActivityHint =>
      'Returns will appear here when they are recorded.';

  @override
  String get activationFailed =>
      'Could not activate. Check the details and try again.';

  @override
  String get updateRequired =>
      'A newer TentBook version is required. Update the app to continue.';

  @override
  String get announcements => 'Announcements';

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

  @override
  String get syncAndBackup => 'Sync and backup';

  @override
  String get syncExplanation =>
      'Changes saved offline are sent when your license is valid and the internet is available.';

  @override
  String get pendingChanges => 'Pending changes';

  @override
  String get conflicts => 'Conflicts to review';

  @override
  String get lastSync => 'Last sync';

  @override
  String get neverSynced => 'Not yet';

  @override
  String get syncNow => 'Sync now';

  @override
  String get syncFinished => 'Sync check finished.';

  @override
  String get syncFailed => 'Could not sync. Your changes are still saved here.';

  @override
  String get conflictExplanation =>
      'This customer changed on another device. Choose which copy to keep.';

  @override
  String get useServerCopy => 'Use server copy';

  @override
  String get keepMyChanges => 'Keep my changes';

  @override
  String get backup => 'Backup';

  @override
  String get backupExplanation =>
      'Save a backup outside this device. It contains shop and customer data, including changes waiting to sync. Keep the file private. After reinstalling, activate the same shop before restoring.';

  @override
  String get exportBackup => 'Export backup';

  @override
  String get restoreBackup => 'Restore backup';

  @override
  String get backupCreated => 'Backup created';

  @override
  String get backupRecords => 'Saved records';

  @override
  String get restoreWarning =>
      'Restoring replaces this shop\'s local data. Unsaved changes on this device may be lost. Continue?';

  @override
  String get restoreFinished =>
      'Backup restored. Sync will continue when online.';

  @override
  String get backupFailed => 'Could not create the backup.';

  @override
  String get restoreFailed =>
      'Could not restore this backup. Check that it is for this shop and app version.';

  @override
  String get catalogSearch => 'Search items';

  @override
  String get catalogAll => 'All categories';

  @override
  String get catalogCustom => 'Custom';

  @override
  String get catalogSeating => 'Seating';

  @override
  String get catalogTables => 'Tables';

  @override
  String get catalogTent => 'Tent';

  @override
  String get catalogFlooring => 'Flooring';

  @override
  String get catalogStage => 'Stage';

  @override
  String get catalogLighting => 'Lighting';

  @override
  String get catalogElectrical => 'Electrical';

  @override
  String get catalogCatering => 'Catering';

  @override
  String get catalogCooking => 'Cooking';

  @override
  String get catalogSound => 'Sound';

  @override
  String get catalogDecor => 'Decoration';

  @override
  String get catalogActive => 'Active';

  @override
  String get catalogInactive => 'Inactive';

  @override
  String get catalogAdd => 'Add item';

  @override
  String get catalogEdit => 'Edit item';

  @override
  String get catalogName => 'Item name';

  @override
  String get catalogUnit => 'Unit';

  @override
  String get catalogStock => 'Total stock';

  @override
  String get catalogRate => 'Rental rate (₹)';

  @override
  String get catalogLoss => 'Loss or damage charge (₹)';

  @override
  String get catalogPricing => 'Pricing';

  @override
  String get catalogPerDay => 'Per day';

  @override
  String get catalogPerEvent => 'Per event';

  @override
  String get catalogPhoto => 'Item photo';

  @override
  String get catalogSave => 'Save item';

  @override
  String get catalogDeactivate => 'Deactivate';

  @override
  String get catalogReactivate => 'Reactivate';

  @override
  String get catalogSaved => 'Item saved on this device.';

  @override
  String get catalogInvalid => 'Check the item details and try again.';

  @override
  String get catalogPhotoLarge => 'Choose a smaller photo (under 512 KB).';

  @override
  String get catalogNoResults => 'No matching items';

  @override
  String get catalogConflict =>
      'This item changed on another device. Choose which copy to keep in Sync and backup.';

  @override
  String get bookingMonthView => 'Month';

  @override
  String get bookingDayView => 'Day';

  @override
  String get bookingPreviousMonth => 'Previous month';

  @override
  String get bookingNextMonth => 'Next month';

  @override
  String get bookingPreviousDay => 'Previous day';

  @override
  String get bookingNextDay => 'Next day';

  @override
  String get bookingSearch => 'Search customer or venue';

  @override
  String get bookingStatus => 'Status';

  @override
  String get bookingAllStatuses => 'All statuses';

  @override
  String get bookingDraft => 'Draft';

  @override
  String get bookingConfirmed => 'Confirmed';

  @override
  String get bookingDispatched => 'Dispatched';

  @override
  String get bookingReturned => 'Returned';

  @override
  String get bookingClosed => 'Closed';

  @override
  String get bookingCancelled => 'Cancelled';

  @override
  String get bookingCustomer => 'Customer';

  @override
  String get bookingNewCustomer => 'New customer';

  @override
  String get bookingCustomerName => 'Customer name';

  @override
  String get bookingEventType => 'Event type';

  @override
  String get bookingWedding => 'Wedding';

  @override
  String get bookingMundan => 'Mundan';

  @override
  String get bookingFeast => 'Feast';

  @override
  String get bookingOther => 'Other';

  @override
  String get bookingVenue => 'Venue or address';

  @override
  String get bookingStart => 'Event start';

  @override
  String get bookingEnd => 'Event end';

  @override
  String get bookingDelivery => 'Delivery date and time (optional)';

  @override
  String get bookingExpectedReturn => 'Expected return (optional)';

  @override
  String get bookingClearDelivery => 'Clear delivery time';

  @override
  String get bookingClearReturn => 'Clear return time';

  @override
  String get bookingNotes => 'Notes';

  @override
  String get bookingSave => 'Save booking';

  @override
  String get bookingEdit => 'Edit or reschedule';

  @override
  String get bookingConfirm => 'Confirm';

  @override
  String get bookingCancel => 'Cancel booking';

  @override
  String get bookingCancelReason => 'Cancellation reason';

  @override
  String get bookingDelete => 'Delete booking';

  @override
  String get bookingDeleteHint => 'Remove this booking from the calendar?';

  @override
  String get bookingInvalidDates => 'Check the event and return dates.';

  @override
  String get bookingSaveFailed =>
      'Could not save this booking. Check its details and try again.';

  @override
  String get bookingConflict =>
      'This booking changed on another device. Choose which copy to keep.';

  @override
  String get bookingItems => 'Booking items';

  @override
  String get bookingAddItems => 'Add items';

  @override
  String get bookingCatalog => 'Catalog';

  @override
  String get bookingSelectedItems => 'Selected items';

  @override
  String get bookingNoItems => 'No items added yet';

  @override
  String get bookingOneOff => 'Add one-off item';

  @override
  String get bookingOneOffName => 'One-off item name';

  @override
  String get bookingQuantity => 'Quantity';

  @override
  String get bookingAvailable => 'Available';

  @override
  String get bookingShortBy => 'Short by';

  @override
  String get bookingShortageWarning =>
      'These items are short for the selected dates:';

  @override
  String get bookingCannotConfirm =>
      'Reduce the quantities or change the dates before confirming.';

  @override
  String get bookingLineTotal => 'Items total';

  @override
  String get bookingSaveItem => 'Save item';

  @override
  String get bookingRemoveItem => 'Remove item';

  @override
  String get bookingItemSaved => 'Item saved on this device.';

  @override
  String get bookingItemInvalid => 'Check the item details and try again.';

  @override
  String get bookingItemConflict =>
      'A booking item changed on another device. Review this line before syncing again.';

  @override
  String get bookingSaveToCatalog => 'Save this item to the catalog';

  @override
  String get bookingItemSearch => 'Search catalog items';

  @override
  String get bookingPhoto => 'Optional photo';

  @override
  String get dispatchChecklist => 'Dispatch checklist';

  @override
  String get dispatchDetails => 'Dispatch details';

  @override
  String get dispatchStaff => 'Dispatched by';

  @override
  String get dispatchTime => 'Dispatched at';

  @override
  String get dispatchCountHint =>
      'Count the items loaded. Enter zero for any item not sent.';

  @override
  String get dispatchCount => 'Loaded';

  @override
  String get dispatchInvalidCount =>
      'Enter a count from zero up to the booked quantity.';

  @override
  String get dispatchRecipient => 'Customer representative';

  @override
  String get dispatchRecipientRequired => 'Enter the recipient\'s name.';

  @override
  String get dispatchTakePhoto => 'Take loading photo';

  @override
  String get dispatchChoosePhoto => 'Choose photo';

  @override
  String get dispatchRemovePhoto => 'Remove photo';

  @override
  String get dispatchPhotoLarge => 'Choose a PNG or JPEG photo under 512 KB.';

  @override
  String get dispatchNeedItems => 'At least one booked item must be loaded.';

  @override
  String get dispatchComplete => 'Complete dispatch';

  @override
  String get dispatchFailed =>
      'Could not save dispatch. Check the counts and try again.';

  @override
  String get dispatchConflict =>
      'This dispatch could not sync. Review the booking and discard this local dispatch if the server copy is correct.';

  @override
  String get returnLog => 'Returns and loss';

  @override
  String get returnRemainingHint =>
      'Record each pickup separately. Damaged items are included in returned items. Lost items are not returned.';

  @override
  String get returnAccounted => 'Accounted for';

  @override
  String get returnRemaining => 'Still out';

  @override
  String get returnReturned => 'Returned';

  @override
  String get returnDamaged => 'Damaged';

  @override
  String get returnLost => 'Lost';

  @override
  String get returnCharge => 'Loss charge';

  @override
  String get returnAutomatic => 'Automatic per damaged or lost item';

  @override
  String get returnOverride => 'Override charge';

  @override
  String get returnWaive => 'Waive charge';

  @override
  String get returnOverrideRupees => 'Override amount in rupees';

  @override
  String get returnNotes => 'Return notes';

  @override
  String get returnReasonHint =>
      'A reason is required for an override or waiver.';

  @override
  String get returnReasonRequired => 'Add a reason for the override or waiver.';

  @override
  String get returnInvalidCount =>
      'Check counts: damaged cannot exceed returned, and returned plus lost cannot exceed items still out.';

  @override
  String get returnNeedItems => 'Enter at least one returned or lost item.';

  @override
  String get returnSave => 'Save partial return';

  @override
  String get returnSaved => 'Return saved on this device.';

  @override
  String get returnFailed =>
      'Could not save return. Check the counts and try again.';

  @override
  String get returnReconciled => 'All dispatched items are accounted for.';

  @override
  String get returnHistory => 'Return history';

  @override
  String get returnLossTotal => 'Loss charges so far';

  @override
  String get returnConflict =>
      'This return could not sync. Review the counts and choose the server copy to discard this local return.';

  @override
  String get cancel => 'Cancel';

  @override
  String get financeTitle => 'Money and dues';

  @override
  String get financeDetails => 'Bill and payments';

  @override
  String get financeItems => 'Items';

  @override
  String get financeExtras => 'Extra charges (₹)';

  @override
  String get financeDiscount => 'Discount (₹)';

  @override
  String get financeGst => 'Add GST';

  @override
  String get financeGstRate => 'GST rate (%)';

  @override
  String get financeLoss => 'Loss and damage';

  @override
  String get financeTax => 'GST';

  @override
  String get financeTotal => 'Grand total';

  @override
  String get financePaid => 'Paid';

  @override
  String get financeDue => 'Due';

  @override
  String get financeDueDate => 'Balance due date';

  @override
  String get financeSave => 'Save bill details';

  @override
  String get financeAddPayment => 'Record payment';

  @override
  String get financeAmount => 'Amount (₹)';

  @override
  String get financeKind => 'Payment type';

  @override
  String get financeMode => 'Payment mode';

  @override
  String get financeNote => 'Note (optional)';

  @override
  String get financePending => 'Pending';

  @override
  String get financePartial => 'Partially paid';

  @override
  String get financeOverdue => 'Overdue';

  @override
  String get financePaidStatus => 'Paid';

  @override
  String get financeInvoice => 'Issue invoice';

  @override
  String get financeInvoices => 'Issued invoices';

  @override
  String get financePrintA4 => 'Print A4';

  @override
  String get financePrintReceipt => 'Print 80 mm receipt';

  @override
  String get financeShare => 'Share PDF / WhatsApp';

  @override
  String get financeRemind => 'WhatsApp reminder';

  @override
  String get financeSaved => 'Saved on this device';

  @override
  String get financeFailed =>
      'Could not complete this action. Check the values and try again.';

  @override
  String get financeNoPhone =>
      'Add a customer phone number to send a reminder.';

  @override
  String get financeFilterAll => 'All balances';

  @override
  String get financeFilterDue => 'Unpaid only';

  @override
  String get financeSnapshotHint =>
      'Issued invoices keep the bill as it was at issue time. Issue a new invoice after later changes.';

  @override
  String get financeAdvance => 'Advance';

  @override
  String get financeDeposit => 'Deposit';

  @override
  String get financePartialPayment => 'Part payment';

  @override
  String get financeFinalPayment => 'Final payment';

  @override
  String get financeCash => 'Cash';

  @override
  String get financeUpi => 'UPI';

  @override
  String get financeBank => 'Bank';

  @override
  String get financeInvoiceDocument => 'Invoice';

  @override
  String get financeIssued => 'Issued';

  @override
  String get financeBillTo => 'Bill to';

  @override
  String get financeEvent => 'Event';

  @override
  String get financeExtraCharges => 'Extra charges';

  @override
  String get financeDiscountLabel => 'Discount';

  @override
  String get financeBalanceDue => 'Balance due';

  @override
  String get financePaymentsReceived => 'Payments received';

  @override
  String get financeTerms => 'Terms';

  @override
  String get staffPinSetup => 'Set owner PIN';

  @override
  String get staffPinSetupHint =>
      'Create a 6–12 digit PIN before adding staff.';

  @override
  String get staffLogin => 'Staff sign in';

  @override
  String get staffSelect => 'Select your name';

  @override
  String get staffPin => 'PIN (6–12 digits)';

  @override
  String get staffSignIn => 'Sign in';

  @override
  String get staffSignOut => 'Sign out';

  @override
  String get staffWrongPin =>
      'PIN incorrect or account inactive. Connect to check again.';

  @override
  String get staffManage => 'Manage staff';

  @override
  String get staffAdd => 'Add staff';

  @override
  String get staffName => 'Name';

  @override
  String get staffPhone => 'Phone (optional)';

  @override
  String get staffRole => 'Role';

  @override
  String get staffManager => 'Manager';

  @override
  String get staffWorker => 'Staff';

  @override
  String get staffActive => 'Active';

  @override
  String get staffInactive => 'Inactive';

  @override
  String get staffSave => 'Save';

  @override
  String get staffAssign => 'Assign booking';

  @override
  String get staffUnassign => 'Remove assignment';

  @override
  String get staffActivity => 'Activity log';

  @override
  String get staffTasks => 'My assigned bookings';

  @override
  String get staffRefresh => 'Refresh assignments';

  @override
  String get staffNoTasks => 'No assigned bookings yet.';

  @override
  String get staffDispatch => 'Record dispatch';

  @override
  String get staffReturn => 'Record return';

  @override
  String get staffLoaded => 'Loaded count';

  @override
  String get staffReturned => 'Returned count';

  @override
  String get staffDamaged => 'Damaged count';

  @override
  String get staffLost => 'Lost count';

  @override
  String get staffRecipient => 'Customer representative';

  @override
  String get staffSavedOffline =>
      'Saved on this device. It will sync after sign in online.';

  @override
  String get staffFailed => 'Could not complete this action.';

  @override
  String get staffPending => 'Pending sync';

  @override
  String get staffConflict =>
      'This action could not be synced. Review the booking on the server.';

  @override
  String get staffUseServer => 'Discard local action and refresh';

  @override
  String get staffChangePin => 'Change my PIN';

  @override
  String get staffCurrentPin => 'Current PIN';

  @override
  String get staffNewPin => 'New PIN';

  @override
  String get staffNeedsOnline =>
      'Connect once to verify staff access on this device.';

  @override
  String get reportPeriod => 'Report period';

  @override
  String get reportThisMonth => 'This month';

  @override
  String get reportAllTime => 'All time';

  @override
  String get reportDateBasis =>
      'Bookings and bills use the event start date; cash uses payment date; movement and loss use dispatch or return date. Open and overdue balances show the current balance for bookings in this period.';

  @override
  String get reportBookingCount => 'Bookings';

  @override
  String get reportDispatches => 'Dispatches';

  @override
  String get reportReturns => 'Return visits';

  @override
  String get reportBilled => 'Billed';

  @override
  String get reportCashReceived => 'Payments received';

  @override
  String get reportOpen => 'Open balance';

  @override
  String get reportOverdue => 'Overdue';

  @override
  String get reportLossCharges => 'Loss charges';

  @override
  String get reportBookingsByStatus => 'Bookings by status';

  @override
  String get reportMovement => 'Item movement and loss';

  @override
  String get reportTopCustomers => 'Top customers';

  @override
  String get reportTopItems => 'Top items';

  @override
  String get reportExportCsv => 'Export CSV';

  @override
  String get reportExportPdf => 'Export PDF';

  @override
  String get reportExportFailed => 'Could not export this report.';

  @override
  String get reportLoadFailed => 'Could not load the report.';

  @override
  String get reportMoreInExport => 'More rows are included in the export.';

  @override
  String get reportEmpty => 'No records in this period.';
}
