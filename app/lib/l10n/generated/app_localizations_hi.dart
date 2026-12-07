// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get appName => 'TentBook';

  @override
  String get tagline =>
      'आपके टेंट हाउस की बुकिंग, सामान भेजना और बिल—सब एक ही ऐप में।';

  @override
  String get home => 'होम';

  @override
  String get bookings => 'बुकिंग';

  @override
  String get items => 'सामान';

  @override
  String get money => 'पैसे';

  @override
  String get more => 'और';

  @override
  String get yourTentHouse => 'आपका टेंट हाउस';

  @override
  String get today => 'आज';

  @override
  String get dispatchToday => 'आज भेजना है';

  @override
  String get returnsToday => 'आज वापसी';

  @override
  String get totalDues => 'कुल बकाया';

  @override
  String get customersPending => 'ग्राहकों का बकाया';

  @override
  String get upcomingBookings => 'आने वाली बुकिंग';

  @override
  String get seeAll => 'सभी देखें';

  @override
  String get noUpcomingBookings => 'अभी कोई आने वाली बुकिंग नहीं';

  @override
  String get noUpcomingHint => 'पक्के कार्यक्रम यहाँ दिखाई देंगे।';

  @override
  String get newBooking => 'नई बुकिंग';

  @override
  String get dispatch => 'सामान भेजें';

  @override
  String get noBookings => 'अभी कोई बुकिंग नहीं';

  @override
  String get noBookingsHint =>
      'आपका कैलेंडर और कार्यक्रम की जानकारी यहाँ दिखेगी।';

  @override
  String get noItems => 'अभी कोई सामान नहीं';

  @override
  String get noItemsHint => 'आपके टेंट हाउस का सामान यहाँ दिखेगा।';

  @override
  String get noMoney => 'अभी कोई भुगतान नहीं';

  @override
  String get noMoneyHint => 'बकाया और भुगतान यहाँ दिखाई देंगे।';

  @override
  String get settings => 'सेटिंग';

  @override
  String get language => 'भाषा';

  @override
  String get english => 'English';

  @override
  String get hindi => 'हिन्दी';

  @override
  String get businessSetup => 'दुकान की जानकारी';

  @override
  String get licenseActivation => 'लाइसेंस चालू करें';

  @override
  String get reports => 'रिपोर्ट';

  @override
  String get staff => 'स्टाफ';

  @override
  String get activateTitle => 'TentBook शुरू करें';

  @override
  String get licenseKey => 'लाइसेंस कुंजी';

  @override
  String get licenseKeyHint => 'अपनी लाइसेंस कुंजी लिखें';

  @override
  String get phoneNumber => 'फ़ोन नंबर';

  @override
  String get phoneHint => '+91 98290 12345';

  @override
  String get activate => 'चालू करें';

  @override
  String get internetNeeded =>
      'पहली बार चालू करने के लिए इंटरनेट चाहिए। उसके बाद ऐप ऑफ़लाइन चलेगा।';

  @override
  String get requiredField => 'यह जानकारी ज़रूरी है';

  @override
  String get invalidPhone => 'सही 10 अंकों का मोबाइल नंबर लिखें';

  @override
  String get activationPending =>
      'लाइसेंस चालू करने की सुविधा अगले चरण में जुड़ेगी।';

  @override
  String get languageSaveFailed => 'भाषा की पसंद सेव नहीं हो सकी।';

  @override
  String get designPreview => 'डिज़ाइन की झलक';

  @override
  String get previewNotice =>
      'भेजने, पैसों और रिपोर्ट की सुविधाएँ अगले चरणों में जुड़ेंगी।';

  @override
  String get noActivityToday => 'आज कोई काम तय नहीं है';

  @override
  String get noActivityHint =>
      'बुकिंग जुड़ने पर भेजने और वापसी का काम यहाँ दिखेगा।';

  @override
  String get activationFailed =>
      'लाइसेंस चालू नहीं हुआ। जानकारी जाँचकर फिर कोशिश करें।';

  @override
  String get updateRequired =>
      'TentBook का नया संस्करण आवश्यक है। जारी रखने के लिए ऐप अपडेट करें।';

  @override
  String get announcements => 'सूचनाएँ';

  @override
  String get networkUnavailable =>
      'सर्वर से संपर्क नहीं हो सका। इंटरनेट जाँचें।';

  @override
  String get invalidKey => 'यह लाइसेंस कुंजी नहीं मिली। विक्रेता से जाँचें।';

  @override
  String get phoneMismatch => 'यह फ़ोन नंबर विक्रेता के रिकॉर्ड से नहीं मिलता।';

  @override
  String get licenseRevoked =>
      'यह लाइसेंस रद्द हो गया है। अपने TentBook विक्रेता से संपर्क करें।';

  @override
  String get licenseExpired =>
      'इस लाइसेंस की अवधि समाप्त हो गई है। अपने TentBook विक्रेता से संपर्क करें।';

  @override
  String get licenseNotStarted => 'यह लाइसेंस अभी शुरू नहीं हुआ है।';

  @override
  String get deviceBound =>
      'यह लाइसेंस दूसरे डिवाइस से जुड़ा है। विक्रेता से पुराना डिवाइस हटवाएँ।';

  @override
  String get deviceNotBound =>
      'यह डिवाइस अब जुड़ा नहीं है। विक्रेता से मदद लेकर फिर चालू करें।';

  @override
  String get deviceMismatch => 'यह डिवाइस दर्ज प्लेटफ़ॉर्म से मेल नहीं खाता।';

  @override
  String get graceEnded =>
      'ऑफ़लाइन समय समाप्त हो गया है। लाइसेंस जाँचने के लिए इंटरनेट से जुड़ें।';

  @override
  String get clockChanged =>
      'डिवाइस की तारीख पीछे चली गई है। लाइसेंस जाँचने के लिए इंटरनेट से जुड़ें।';

  @override
  String get verificationFailed =>
      'लाइसेंस की जाँच नहीं हो सकी। फिर कोशिश करें।';

  @override
  String get storageUnavailable =>
      'इस डिवाइस पर लाइसेंस की जानकारी सेव नहीं हो सकी।';

  @override
  String get profileSyncFailed =>
      'प्रोफ़ाइल यहाँ सेव है, लेकिन अभी सिंक नहीं हुई।';

  @override
  String get licenseStatus => 'लाइसेंस की स्थिति';

  @override
  String get licenseActive => 'लाइसेंस चालू है';

  @override
  String get offlineGraceStatus => 'ऑफ़लाइन काम जारी है';

  @override
  String get readOnlyStatus => 'केवल देखने की सुविधा';

  @override
  String get readOnlyHint =>
      'आपकी सेव जानकारी देखी और कॉपी की जा सकती है। लाइसेंस सही होने तक बदलाव बंद हैं।';

  @override
  String get checkNow => 'अभी लाइसेंस जाँचें';

  @override
  String get contactSeller =>
      'मदद के लिए अपने TentBook विक्रेता से संपर्क करें।';

  @override
  String get validUntil => 'इस तारीख तक मान्य';

  @override
  String get noExpiry => 'समाप्ति तारीख नहीं';

  @override
  String get offlineGraceDays => 'ऑफ़लाइन छूट के दिन';

  @override
  String get businessProfile => 'दुकान की प्रोफ़ाइल';

  @override
  String get businessProfileHint => 'बिल और रसीद के लिए दुकान की जानकारी।';

  @override
  String get shopName => 'दुकान का नाम';

  @override
  String get ownerName => 'मालिक का नाम';

  @override
  String get address => 'पता';

  @override
  String get gstin => 'जीएसटीआईएन (ज़रूरी नहीं)';

  @override
  String get upiId => 'यूपीआई आईडी (ज़रूरी नहीं)';

  @override
  String get invoiceFooter => 'बिल के नीचे लिखा संदेश';

  @override
  String get invoiceTerms => 'बिल की शर्तें';

  @override
  String get shopLogo => 'दुकान का लोगो';

  @override
  String get chooseLogo => 'फ़ोटो चुनें';

  @override
  String get takePhoto => 'फ़ोटो लें';

  @override
  String get removeLogo => 'लोगो हटाएँ';

  @override
  String get logoTooLarge => 'छोटी फ़ोटो चुनें (512 KB से कम)।';

  @override
  String get saveProfile => 'प्रोफ़ाइल सेव करें';

  @override
  String get profileSaved => 'इस डिवाइस पर सेव हो गया।';

  @override
  String get profilePendingSync => 'इंटरनेट मिलने पर प्रोफ़ाइल सिंक होगी।';

  @override
  String get copyProfile => 'प्रोफ़ाइल की जानकारी कॉपी करें';

  @override
  String get profileCopied => 'प्रोफ़ाइल की जानकारी कॉपी हो गई।';

  @override
  String get profileLoadFailed => 'सेव प्रोफ़ाइल नहीं खुल सकी।';

  @override
  String get noProfile => 'इस डिवाइस पर अभी प्रोफ़ाइल सेव नहीं है।';

  @override
  String get retry => 'फिर कोशिश करें';

  @override
  String get useAnotherLicense => 'दूसरा लाइसेंस उपयोग करें';

  @override
  String get phoneValidation => 'फ़ोन नंबर में 7 से 15 अंक लिखें';

  @override
  String get profileSaveFailed => 'प्रोफ़ाइल सेव नहीं हुई। फिर कोशिश करें।';

  @override
  String get syncAndBackup => 'सिंक और बैकअप';

  @override
  String get syncExplanation =>
      'इंटरनेट उपलब्ध होने और लाइसेंस मान्य होने पर ऑफ़लाइन सेव बदलाव भेजे जाते हैं।';

  @override
  String get pendingChanges => 'भेजने के लिए बाकी बदलाव';

  @override
  String get conflicts => 'जाँचने के लिए टकराव';

  @override
  String get lastSync => 'पिछला सिंक';

  @override
  String get neverSynced => 'अभी तक नहीं';

  @override
  String get syncNow => 'अभी सिंक करें';

  @override
  String get syncFinished => 'सिंक की जाँच पूरी हुई।';

  @override
  String get syncFailed =>
      'सिंक नहीं हो पाया। आपके बदलाव इस डिवाइस पर सुरक्षित हैं।';

  @override
  String get conflictExplanation =>
      'यह ग्राहक दूसरे डिवाइस पर बदला गया है। तय करें कि कौन सी प्रति रखनी है।';

  @override
  String get useServerCopy => 'सर्वर की प्रति रखें';

  @override
  String get keepMyChanges => 'मेरे बदलाव रखें';

  @override
  String get backup => 'बैकअप';

  @override
  String get backupExplanation =>
      'बैकअप इस डिवाइस से बाहर सुरक्षित रखें। इसमें दुकान और ग्राहक की जानकारी तथा सिंक के लिए बाकी बदलाव हैं। फ़ाइल निजी रखें। दोबारा इंस्टॉल करने के बाद इसी दुकान को सक्रिय करके बैकअप लौटाएँ।';

  @override
  String get exportBackup => 'बैकअप निकालें';

  @override
  String get restoreBackup => 'बैकअप लौटाएँ';

  @override
  String get backupCreated => 'बैकअप बना';

  @override
  String get backupRecords => 'सेव रिकॉर्ड';

  @override
  String get restoreWarning =>
      'बैकअप लौटाने से इस दुकान की स्थानीय जानकारी बदलेगी। इस डिवाइस के नए बदलाव खो सकते हैं। जारी रखें?';

  @override
  String get restoreFinished =>
      'बैकअप लौट गया। इंटरनेट मिलने पर सिंक जारी होगा।';

  @override
  String get backupFailed => 'बैकअप नहीं बन पाया।';

  @override
  String get restoreFailed =>
      'बैकअप नहीं लौट पाया। जाँचें कि फ़ाइल इसी दुकान और ऐप संस्करण की है।';

  @override
  String get catalogSearch => 'सामान खोजें';

  @override
  String get catalogAll => 'सभी श्रेणियाँ';

  @override
  String get catalogCustom => 'खुद जोड़ा';

  @override
  String get catalogSeating => 'बैठने का सामान';

  @override
  String get catalogTables => 'मेज़';

  @override
  String get catalogTent => 'टेंट';

  @override
  String get catalogFlooring => 'फ़र्श का सामान';

  @override
  String get catalogStage => 'मंच';

  @override
  String get catalogLighting => 'रोशनी';

  @override
  String get catalogElectrical => 'बिजली का सामान';

  @override
  String get catalogCatering => 'परोसने का सामान';

  @override
  String get catalogCooking => 'पकाने का सामान';

  @override
  String get catalogSound => 'आवाज़ का सामान';

  @override
  String get catalogDecor => 'सजावट';

  @override
  String get catalogActive => 'सक्रिय';

  @override
  String get catalogInactive => 'निष्क्रिय';

  @override
  String get catalogAdd => 'सामान जोड़ें';

  @override
  String get catalogEdit => 'सामान बदलें';

  @override
  String get catalogName => 'सामान का नाम';

  @override
  String get catalogUnit => 'इकाई';

  @override
  String get catalogStock => 'कुल स्टॉक';

  @override
  String get catalogRate => 'किराया दर (₹)';

  @override
  String get catalogLoss => 'नुकसान शुल्क (₹)';

  @override
  String get catalogPricing => 'किराया प्रकार';

  @override
  String get catalogPerDay => 'प्रति दिन';

  @override
  String get catalogPerEvent => 'प्रति कार्यक्रम';

  @override
  String get catalogPhoto => 'सामान की फ़ोटो';

  @override
  String get catalogSave => 'सामान सहेजें';

  @override
  String get catalogDeactivate => 'निष्क्रिय करें';

  @override
  String get catalogReactivate => 'सक्रिय करें';

  @override
  String get catalogSaved => 'सामान इस डिवाइस पर सहेजा गया।';

  @override
  String get catalogInvalid => 'सामान की जानकारी जाँचकर फिर कोशिश करें।';

  @override
  String get catalogPhotoLarge => 'छोटी फ़ोटो चुनें (512 KB से कम)।';

  @override
  String get catalogNoResults => 'कोई सामान नहीं मिला';

  @override
  String get catalogConflict =>
      'यह सामान दूसरे डिवाइस पर बदला गया। सिंक और बैकअप में तय करें कि कौन सी प्रति रखनी है।';

  @override
  String get bookingMonthView => 'महीना';

  @override
  String get bookingDayView => 'दिन';

  @override
  String get bookingPreviousMonth => 'पिछला महीना';

  @override
  String get bookingNextMonth => 'अगला महीना';

  @override
  String get bookingPreviousDay => 'पिछला दिन';

  @override
  String get bookingNextDay => 'अगला दिन';

  @override
  String get bookingSearch => 'ग्राहक या स्थान खोजें';

  @override
  String get bookingStatus => 'स्थिति';

  @override
  String get bookingAllStatuses => 'सभी स्थितियाँ';

  @override
  String get bookingDraft => 'प्रारूप';

  @override
  String get bookingConfirmed => 'पक्की';

  @override
  String get bookingDispatched => 'भेजी गई';

  @override
  String get bookingReturned => 'वापस आई';

  @override
  String get bookingClosed => 'बंद';

  @override
  String get bookingCancelled => 'रद्द';

  @override
  String get bookingCustomer => 'ग्राहक';

  @override
  String get bookingNewCustomer => 'नया ग्राहक';

  @override
  String get bookingCustomerName => 'ग्राहक का नाम';

  @override
  String get bookingEventType => 'कार्यक्रम';

  @override
  String get bookingWedding => 'शादी';

  @override
  String get bookingMundan => 'मुंडन';

  @override
  String get bookingFeast => 'भोज';

  @override
  String get bookingOther => 'अन्य';

  @override
  String get bookingVenue => 'कार्यक्रम का स्थान या पता';

  @override
  String get bookingStart => 'शुरू होने की तारीख';

  @override
  String get bookingEnd => 'समाप्ति की तारीख';

  @override
  String get bookingDelivery => 'सामान भेजने की तारीख और समय (वैकल्पिक)';

  @override
  String get bookingExpectedReturn => 'वापसी की अपेक्षित तारीख (वैकल्पिक)';

  @override
  String get bookingClearDelivery => 'भेजने का समय हटाएँ';

  @override
  String get bookingClearReturn => 'वापसी का समय हटाएँ';

  @override
  String get bookingNotes => 'नोट्स';

  @override
  String get bookingSave => 'बुकिंग सहेजें';

  @override
  String get bookingEdit => 'बदलें या तारीख बदलें';

  @override
  String get bookingConfirm => 'पुष्टि करें';

  @override
  String get bookingCancel => 'बुकिंग रद्द करें';

  @override
  String get bookingCancelReason => 'रद्द करने का कारण';

  @override
  String get bookingDelete => 'बुकिंग हटाएँ';

  @override
  String get bookingDeleteHint => 'इस बुकिंग को कैलेंडर से हटाएँ?';

  @override
  String get bookingInvalidDates => 'कार्यक्रम और वापसी की तारीख जाँचें।';

  @override
  String get bookingSaveFailed =>
      'बुकिंग सहेज नहीं पाए। जानकारी जाँचकर फिर कोशिश करें।';

  @override
  String get bookingConflict =>
      'यह बुकिंग दूसरे डिवाइस पर बदली गई है। कौन सी प्रति रखनी है, चुनें।';

  @override
  String get bookingItems => 'बुकिंग का सामान';

  @override
  String get bookingAddItems => 'सामान जोड़ें';

  @override
  String get bookingCatalog => 'सामान सूची';

  @override
  String get bookingSelectedItems => 'चुना हुआ सामान';

  @override
  String get bookingNoItems => 'अभी कोई सामान नहीं जोड़ा गया';

  @override
  String get bookingOneOff => 'एक बार का सामान जोड़ें';

  @override
  String get bookingOneOffName => 'सामान का नाम';

  @override
  String get bookingQuantity => 'मात्रा';

  @override
  String get bookingAvailable => 'उपलब्ध';

  @override
  String get bookingShortBy => 'कम';

  @override
  String get bookingShortageWarning => 'चुनी गई तारीखों के लिए यह सामान कम है:';

  @override
  String get bookingCannotConfirm =>
      'पुष्टि करने से पहले मात्रा घटाएँ या तारीख बदलें।';

  @override
  String get bookingLineTotal => 'सामान का कुल';

  @override
  String get bookingSaveItem => 'सामान सहेजें';

  @override
  String get bookingRemoveItem => 'सामान हटाएँ';

  @override
  String get bookingItemSaved => 'सामान इस डिवाइस पर सहेजा गया।';

  @override
  String get bookingItemInvalid => 'सामान की जानकारी जाँचकर फिर कोशिश करें।';

  @override
  String get bookingItemConflict =>
      'बुकिंग का सामान दूसरे डिवाइस पर बदला गया है। फिर से सिंक करने से पहले इसे जाँचें।';

  @override
  String get bookingSaveToCatalog => 'इसे सामान सूची में सहेजें';

  @override
  String get bookingItemSearch => 'सामान सूची में खोजें';

  @override
  String get bookingPhoto => 'फोटो (वैकल्पिक)';

  @override
  String get dispatchChecklist => 'सामान भेजने की सूची';

  @override
  String get dispatchDetails => 'भेजे गए सामान का विवरण';

  @override
  String get dispatchStaff => 'भेजने वाला';

  @override
  String get dispatchTime => 'भेजने का समय';

  @override
  String get dispatchCountHint =>
      'लादा गया सामान गिनें। जो नहीं भेजा, उसके लिए शून्य लिखें।';

  @override
  String get dispatchCount => 'लादा गया';

  @override
  String get dispatchInvalidCount =>
      'शून्य से बुक की गई मात्रा तक संख्या लिखें।';

  @override
  String get dispatchRecipient => 'ग्राहक का प्रतिनिधि';

  @override
  String get dispatchRecipientRequired => 'सामान लेने वाले का नाम लिखें।';

  @override
  String get dispatchTakePhoto => 'लदान की फोटो लें';

  @override
  String get dispatchChoosePhoto => 'फोटो चुनें';

  @override
  String get dispatchRemovePhoto => 'फोटो हटाएँ';

  @override
  String get dispatchPhotoLarge => '512 KB से छोटी PNG या JPEG फोटो चुनें।';

  @override
  String get dispatchNeedItems => 'कम से कम एक बुक किया गया सामान लादें।';

  @override
  String get dispatchComplete => 'सामान भेजना पूरा करें';

  @override
  String get dispatchFailed =>
      'सामान भेजने का रिकॉर्ड नहीं सहेजा गया। मात्रा जाँचकर फिर कोशिश करें।';

  @override
  String get dispatchConflict =>
      'यह रिकॉर्ड सिंक नहीं हुआ। बुकिंग जाँचें और सर्वर की प्रति सही हो तो स्थानीय रिकॉर्ड हटाएँ।';

  @override
  String get returnLog => 'वापसी और नुकसान';

  @override
  String get returnRemainingHint =>
      'हर वापसी अलग दर्ज करें। खराब सामान वापस आए सामान में शामिल है। खोया सामान वापस नहीं आया है।';

  @override
  String get returnAccounted => 'हिसाब हुआ';

  @override
  String get returnRemaining => 'अभी बाहर';

  @override
  String get returnReturned => 'वापस आया';

  @override
  String get returnDamaged => 'खराब';

  @override
  String get returnLost => 'खोया';

  @override
  String get returnCharge => 'नुकसान शुल्क';

  @override
  String get returnAutomatic => 'खराब या खोए सामान पर स्वतः शुल्क';

  @override
  String get returnOverride => 'शुल्क बदलें';

  @override
  String get returnWaive => 'शुल्क माफ करें';

  @override
  String get returnOverrideRupees => 'बदला हुआ शुल्क (रुपये)';

  @override
  String get returnNotes => 'वापसी की टिप्पणी';

  @override
  String get returnReasonHint => 'शुल्क बदलने या माफ करने का कारण लिखें।';

  @override
  String get returnReasonRequired => 'शुल्क बदलने या माफ करने का कारण लिखें।';

  @override
  String get returnInvalidCount =>
      'संख्या जाँचें: खराब सामान वापस आए सामान से अधिक नहीं हो सकता और वापस आया तथा खोया सामान अभी बाहर सामान से अधिक नहीं हो सकता।';

  @override
  String get returnNeedItems => 'कम से कम एक वापस आया या खोया सामान दर्ज करें।';

  @override
  String get returnSave => 'आंशिक वापसी सहेजें';

  @override
  String get returnSaved => 'वापसी इस डिवाइस पर सहेजी गई।';

  @override
  String get returnFailed =>
      'वापसी सहेजी नहीं गई। संख्या जाँचकर फिर कोशिश करें।';

  @override
  String get returnReconciled => 'भेजे गए सभी सामान का हिसाब हो गया है।';

  @override
  String get returnHistory => 'वापसी का इतिहास';

  @override
  String get returnLossTotal => 'अब तक का नुकसान शुल्क';

  @override
  String get returnConflict =>
      'यह वापसी सिंक नहीं हुई। संख्या जाँचें और स्थानीय वापसी हटाने के लिए सर्वर की प्रति चुनें।';

  @override
  String get cancel => 'रद्द करें';

  @override
  String get financeTitle => 'पैसे और बकाया';

  @override
  String get financeDetails => 'बिल और भुगतान';

  @override
  String get financeItems => 'सामान';

  @override
  String get financeExtras => 'अतिरिक्त शुल्क (₹)';

  @override
  String get financeDiscount => 'छूट (₹)';

  @override
  String get financeGst => 'जीएसटी जोड़ें';

  @override
  String get financeGstRate => 'जीएसटी दर (%)';

  @override
  String get financeLoss => 'नुकसान और खराब सामान';

  @override
  String get financeTax => 'जीएसटी';

  @override
  String get financeTotal => 'कुल रकम';

  @override
  String get financePaid => 'भुगतान हुआ';

  @override
  String get financeDue => 'बकाया';

  @override
  String get financeDueDate => 'बकाया तारीख';

  @override
  String get financeSave => 'बिल की जानकारी सहेजें';

  @override
  String get financeAddPayment => 'भुगतान दर्ज करें';

  @override
  String get financeAmount => 'रकम (₹)';

  @override
  String get financeKind => 'भुगतान का प्रकार';

  @override
  String get financeMode => 'भुगतान का तरीका';

  @override
  String get financeNote => 'टिप्पणी (ज़रूरी नहीं)';

  @override
  String get financePending => 'बाकी है';

  @override
  String get financePartial => 'कुछ भुगतान हुआ';

  @override
  String get financeOverdue => 'तारीख निकल गई';

  @override
  String get financePaidStatus => 'पूरा भुगतान हुआ';

  @override
  String get financeInvoice => 'बिल जारी करें';

  @override
  String get financeInvoices => 'जारी किए गए बिल';

  @override
  String get financePrintA4 => 'A4 पर प्रिंट करें';

  @override
  String get financePrintReceipt => '80 मिमी रसीद प्रिंट करें';

  @override
  String get financeShare => 'PDF / WhatsApp पर भेजें';

  @override
  String get financeRemind => 'WhatsApp पर याद दिलाएँ';

  @override
  String get financeSaved => 'इस डिवाइस पर सहेजा गया';

  @override
  String get financeFailed =>
      'यह काम पूरा नहीं हुआ। जानकारी जाँचकर फिर कोशिश करें।';

  @override
  String get financeNoPhone => 'याद दिलाने के लिए ग्राहक का फ़ोन नंबर जोड़ें।';

  @override
  String get financeFilterAll => 'सभी बकाया';

  @override
  String get financeFilterDue => 'सिर्फ़ बकाया';

  @override
  String get financeSnapshotHint =>
      'जारी किए गए बिल में उस समय की रकम रहती है। बदलाव के बाद नया बिल जारी करें।';

  @override
  String get financeAdvance => 'एडवांस';

  @override
  String get financeDeposit => 'जमा';

  @override
  String get financePartialPayment => 'आंशिक भुगतान';

  @override
  String get financeFinalPayment => 'अंतिम भुगतान';

  @override
  String get financeCash => 'नकद';

  @override
  String get financeUpi => 'यूपीआई';

  @override
  String get financeBank => 'बैंक';

  @override
  String get financeInvoiceDocument => 'बिल';

  @override
  String get financeIssued => 'जारी किया';

  @override
  String get financeBillTo => 'ग्राहक';

  @override
  String get financeEvent => 'समारोह';

  @override
  String get financeExtraCharges => 'अतिरिक्त शुल्क';

  @override
  String get financeDiscountLabel => 'छूट';

  @override
  String get financeBalanceDue => 'बाकी रकम';

  @override
  String get financePaymentsReceived => 'मिले हुए भुगतान';

  @override
  String get financeTerms => 'शर्तें';

  @override
  String get staffPinSetup => 'मालिक का पिन सेट करें';

  @override
  String get staffPinSetupHint =>
      'स्टाफ जोड़ने से पहले 6–12 अंकों का पिन बनाएं।';

  @override
  String get staffLogin => 'स्टाफ लॉग इन';

  @override
  String get staffSelect => 'अपना नाम चुनें';

  @override
  String get staffPin => 'पिन (6–12 अंक)';

  @override
  String get staffSignIn => 'लॉग इन करें';

  @override
  String get staffSignOut => 'लॉग आउट करें';

  @override
  String get staffWrongPin =>
      'पिन गलत है या खाता बंद है। फिर से जांचने के लिए इंटरनेट जोड़ें।';

  @override
  String get staffManage => 'स्टाफ प्रबंधन';

  @override
  String get staffAdd => 'स्टाफ जोड़ें';

  @override
  String get staffName => 'नाम';

  @override
  String get staffPhone => 'फोन (वैकल्पिक)';

  @override
  String get staffRole => 'भूमिका';

  @override
  String get staffManager => 'प्रबंधक';

  @override
  String get staffWorker => 'स्टाफ';

  @override
  String get staffActive => 'सक्रिय';

  @override
  String get staffInactive => 'निष्क्रिय';

  @override
  String get staffSave => 'सहेजें';

  @override
  String get staffAssign => 'बुकिंग सौंपें';

  @override
  String get staffUnassign => 'सौंपना हटाएं';

  @override
  String get staffActivity => 'गतिविधि लॉग';

  @override
  String get staffTasks => 'मेरी सौंपी गई बुकिंग';

  @override
  String get staffRefresh => 'बुकिंग ताज़ा करें';

  @override
  String get staffNoTasks => 'अभी कोई बुकिंग नहीं सौंपी गई है।';

  @override
  String get staffDispatch => 'डिस्पैच दर्ज करें';

  @override
  String get staffReturn => 'वापसी दर्ज करें';

  @override
  String get staffLoaded => 'भरी मात्रा';

  @override
  String get staffReturned => 'लौटी मात्रा';

  @override
  String get staffDamaged => 'क्षतिग्रस्त मात्रा';

  @override
  String get staffLost => 'खोई मात्रा';

  @override
  String get staffRecipient => 'ग्राहक प्रतिनिधि';

  @override
  String get staffSavedOffline =>
      'इस डिवाइस पर सहेजा गया। ऑनलाइन लॉग इन के बाद सिंक होगा।';

  @override
  String get staffFailed => 'यह काम पूरा नहीं हो सका।';

  @override
  String get staffPending => 'सिंक बाकी';

  @override
  String get staffConflict =>
      'यह काम सिंक नहीं हो सका। सर्वर पर बुकिंग जांचें।';

  @override
  String get staffUseServer => 'इस डिवाइस का काम हटाकर ताज़ा करें';

  @override
  String get staffChangePin => 'मेरा पिन बदलें';

  @override
  String get staffCurrentPin => 'मौजूदा पिन';

  @override
  String get staffNewPin => 'नया पिन';

  @override
  String get staffNeedsOnline =>
      'इस डिवाइस पर स्टाफ पहुंच जांचने के लिए एक बार इंटरनेट जोड़ें।';

  @override
  String get reportPeriod => 'रिपोर्ट की अवधि';

  @override
  String get reportThisMonth => 'इस महीने';

  @override
  String get reportAllTime => 'पूरा समय';

  @override
  String get reportDateBasis =>
      'बुकिंग और बिल कार्यक्रम की शुरू तारीख से, भुगतान जमा होने की तारीख से, और सामान व नुकसान भेजने या वापसी की तारीख से गिने जाते हैं। बकाया चुनी हुई अवधि की बुकिंग का वर्तमान बकाया है।';

  @override
  String get reportBookingCount => 'बुकिंग';

  @override
  String get reportDispatches => 'भेजे गए';

  @override
  String get reportReturns => 'वापसी दर्ज';

  @override
  String get reportBilled => 'बिल राशि';

  @override
  String get reportCashReceived => 'प्राप्त भुगतान';

  @override
  String get reportOpen => 'बकाया राशि';

  @override
  String get reportOverdue => 'समय से बाकी';

  @override
  String get reportLossCharges => 'नुकसान शुल्क';

  @override
  String get reportBookingsByStatus => 'स्थिति अनुसार बुकिंग';

  @override
  String get reportMovement => 'सामान की आवाजाही और नुकसान';

  @override
  String get reportTopCustomers => 'मुख्य ग्राहक';

  @override
  String get reportTopItems => 'सबसे अधिक भेजा गया सामान';

  @override
  String get reportExportCsv => 'CSV निकालें';

  @override
  String get reportExportPdf => 'PDF निकालें';

  @override
  String get reportExportFailed => 'रिपोर्ट नहीं निकाली जा सकी।';

  @override
  String get reportLoadFailed => 'रिपोर्ट नहीं खुल सकी।';

  @override
  String get reportMoreInExport => 'बाकी पंक्तियाँ निर्यात फ़ाइल में हैं।';

  @override
  String get reportEmpty => 'इस अवधि में कोई रिकॉर्ड नहीं है।';
}
