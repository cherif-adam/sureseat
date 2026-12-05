// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appName => 'SureSeat';

  @override
  String get findRide => 'ابحث عن رحلة';

  @override
  String get offerRide => 'اقترح رحلة';

  @override
  String get departure => 'الانطلاق';

  @override
  String get selectDeparture => 'اختر نقطة الانطلاق';

  @override
  String get arrival => 'الوصول';

  @override
  String get selectArrival => 'اختر وجهتك';

  @override
  String get phoneNumber => 'رقم الهاتف';

  @override
  String get phoneHint => 'مثال: 22 123 456';

  @override
  String get departureTime => 'وقت الانطلاق';

  @override
  String get timeHint => 'مثال: 14:00';

  @override
  String get price => 'السعر';

  @override
  String get priceHint => 'مثال: 10';

  @override
  String get dailyRide => 'رحلة يومية';

  @override
  String get dailyRideDesc => 'تتكرر هذه الرحلة كل يوم';

  @override
  String get uniqueRide => 'رحلة لمرة واحدة';

  @override
  String get description => 'وصف (اختياري)';

  @override
  String get descriptionHint => 'صف رحلتك...';

  @override
  String get publishRide => 'نشر الرحلة';

  @override
  String get offerRideTitle => 'اقترح رحلة';

  @override
  String get offerRideSubtitle => 'شارك رحلتك مع مسافرين آخرين';

  @override
  String get stepRoute => 'المسار';

  @override
  String get stepDetails => 'تفاصيل';

  @override
  String get stepPublish => 'نشر';

  @override
  String get validationRequired => 'حقل مطلوب';

  @override
  String get validationPhone => 'رقم الهاتف مطلوب ويجب أن يتكون من 8 أرقام.';

  @override
  String get validationTime => 'يرجى اختيار الوقت';

  @override
  String get gotIt => 'مفهوم';

  @override
  String get successTitle => 'تم اقتراح الرحلة!';

  @override
  String successMessage(String depart, String arrivee) {
    return 'تم نشر رحلتك من $depart إلى $arrivee بنجاح.';
  }

  @override
  String get filterOptions => 'خيارات التصفية';

  @override
  String get time => 'الوقت';

  @override
  String get all => 'الكل';

  @override
  String get morning => 'صباحاً';

  @override
  String get afternoon => 'بعد الظهر';

  @override
  String get evening => 'مساءً';

  @override
  String get applyFilters => 'تطبيق عوامل التصفية';

  @override
  String get departureCity => 'مدينة الانطلاق';

  @override
  String get arrivalCity => 'مدينة الوصول';

  @override
  String get filters => 'تصفية';

  @override
  String get availableRides => 'الرحلات المتاحة';

  @override
  String results(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count نتيجة',
      many: '$count نتيجة',
      few: '$count نتائج',
      two: 'نتيجتان',
      one: 'نتيجة واحدة',
      zero: 'لا نتائج',
    );
    return '$_temp0';
  }

  @override
  String get personalInfo => 'المعلومات الشخصية';

  @override
  String get personalInfoDesc => 'عرض وتعديل معلوماتك';

  @override
  String get history => 'السجل';

  @override
  String get historyDesc => 'عرض رحلاتك السابقة';

  @override
  String get messages => 'الرسائل';

  @override
  String get signOut => 'تسجيل الخروج';

  @override
  String get errorNetwork =>
      'لا يوجد اتصال بالإنترنت. تحقّق من الشبكة ثم أعد المحاولة.';

  @override
  String get errorSessionExpired => 'انتهت صلاحية جلستك. سجّل الدخول من جديد.';

  @override
  String get errorPermission => 'ليس لديك صلاحية للقيام بهذا.';

  @override
  String get errorNotFound => 'غير موجود: ربما تمّ حذفه.';

  @override
  String get errorDuplicate => 'هذا موجود بالفعل.';

  @override
  String get errorValidation =>
      'بعض المعلومات غير صحيحة. تحقّق منها ثم أعد المحاولة.';

  @override
  String get errorRateLimited => 'محاولات كثيرة. انتظر قليلًا ثم أعد المحاولة.';

  @override
  String get errorUnknown => 'حدث خطأ ما. أعد المحاولة.';

  @override
  String get errorUnavailable => 'هذه الرحلة ممتلئة أو لم تعد متاحة.';

  @override
  String get errorConflict =>
      'تغيّر هذا في الأثناء. حدِّث الصفحة ثم أعد المحاولة.';

  @override
  String get errorInvalidCredentials =>
      'البريد الإلكتروني أو كلمة المرور غير صحيحة.';

  @override
  String get errorEmailTaken => 'يوجد حساب بهذا البريد الإلكتروني بالفعل.';

  @override
  String get errorBookingDuplicate => 'لديك طلب قائم بالفعل لهذه الرحلة.';

  @override
  String get stateOfflineTitle => 'أنت غير متصل بالإنترنت';

  @override
  String get stateErrorTitle => 'تعذّر التحميل';

  @override
  String get stateSessionTitle => 'انتهت الجلسة';

  @override
  String get stateRetry => 'إعادة المحاولة';

  @override
  String get stateSignInAgain => 'تسجيل الدخول من جديد';

  @override
  String get stateLoading => 'جارٍ التحميل…';

  @override
  String get dailyBadge => 'يومية';

  @override
  String get bookAction => 'احجز';

  @override
  String seatsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مقعد',
      many: '$count مقعدًا',
      few: '$count مقاعد',
      two: 'مقعدان',
      one: 'مقعد واحد',
      zero: 'مكتملة',
    );
    return '$_temp0';
  }

  @override
  String routeFromTo(String from, String to) {
    return 'من $from إلى $to';
  }

  @override
  String get noMessagesYet => 'لا توجد رسائل بعد';

  @override
  String youPrefix(String message) {
    return 'أنت: $message';
  }

  @override
  String get statusPending => 'قيد الانتظار';

  @override
  String get statusAccepted => 'مقبول';

  @override
  String get statusRejected => 'مرفوض';

  @override
  String get statusCancelled => 'ملغى';

  @override
  String get statusExpired => 'منتهي الصلاحية';

  @override
  String get statusCompleted => 'تمّت الرحلة';

  @override
  String get statusNoBooking => 'لا يوجد حجز';

  @override
  String get rolePassenger => 'راكب';

  @override
  String get roleDriver => 'سائق';

  @override
  String get today => 'اليوم';

  @override
  String get tomorrow => 'غدًا';

  @override
  String get yesterday => 'أمس';

  @override
  String priceAmount(String amount) {
    return '$amount د.ت';
  }

  @override
  String get inboxEmptyTitle => 'لا توجد محادثات';

  @override
  String get inboxEmptyBody => 'راسل سائقًا من صفحة رحلة لتطرح عليه سؤالك.';

  @override
  String get rideMessagesEmptyTitle => 'لا توجد رسائل حول هذه الرحلة';

  @override
  String get rideMessagesEmptyBody => 'يمكن للركاب مراسلتك من صفحة رحلتك.';

  @override
  String get mapPickTitle => 'اختر موقعًا';

  @override
  String get mapPickHint => 'انقر على الخريطة لتحريك العلامة.';

  @override
  String get mapPickConfirm => 'تأكيد هذا الموقع';

  @override
  String get chatPrivateTitle => 'محادثة خاصة';

  @override
  String chatPrivateDriver(String name) {
    return 'راسل $name. لن يرى هذه الرسائل أحد غيركما.';
  }

  @override
  String chatPrivatePassenger(String name) {
    return 'اطرح سؤالك على $name. لن يرى هذه الرسائل أحد غيركما.';
  }

  @override
  String get chatInputHint => 'اكتب رسالة…';

  @override
  String get profileUpdated => 'تم تحديث الملف الشخصي';

  @override
  String get editProfileSubtitle => 'عدّل معلوماتك الشخصية';

  @override
  String get fullNameLabel => 'الاسم الكامل';

  @override
  String get fullNameHint => 'الاسم واللقب';

  @override
  String get nameRequired => 'الاسم مطلوب';

  @override
  String minChars(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count حرف على الأقل',
      many: '$count حرفًا على الأقل',
      few: '$count أحرف على الأقل',
      two: 'حرفان على الأقل',
      one: 'حرف واحد على الأقل',
    );
    return '$_temp0';
  }

  @override
  String get saveChanges => 'حفظ التغييرات';

  @override
  String get cancel => 'إلغاء';

  @override
  String get loginTitle => 'مرحبًا بعودتك!';

  @override
  String get loginSubtitle => 'سجّل الدخول إلى حسابك';

  @override
  String get emailLabel => 'البريد الإلكتروني';

  @override
  String get emailHint => 'name@example.com';

  @override
  String get emailRequired => 'يرجى إدخال بريدك الإلكتروني';

  @override
  String get emailInvalid => 'بريد إلكتروني غير صالح';

  @override
  String get passwordLabel => 'كلمة المرور';

  @override
  String get passwordRequired => 'يرجى إدخال كلمة المرور';

  @override
  String get signIn => 'تسجيل الدخول';

  @override
  String get orDivider => 'أو';

  @override
  String get acceptTermsRequired => 'يرجى قبول شروط الاستخدام';

  @override
  String get registerTitle => 'إنشاء حساب';

  @override
  String get registerTagline => 'انضم إلى مجتمع SureSeat';

  @override
  String get confirmPasswordLabel => 'تأكيد كلمة المرور';

  @override
  String get passwordsDontMatch => 'كلمتا المرور غير متطابقتين';

  @override
  String get acceptTermsLabel => 'أوافق على شروط الاستخدام وسياسة الخصوصية';

  @override
  String get historyEmptyTitle => 'لا توجد حجوزات';

  @override
  String get historyEmptyBody =>
      'لم تحجز أي رحلة بعد. ابحث عن رحلة واحجز مقعدك!';

  @override
  String get contactDriver => 'التواصل مع السائق';

  @override
  String get rideDeleted => 'تم حذف الرحلة';

  @override
  String get deleteRideTitle => 'حذف الرحلة؟';

  @override
  String get deleteRideBody =>
      'لا يمكن التراجع عن هذا الإجراء. ستُحذف الرحلة نهائيًا.';

  @override
  String get delete => 'حذف';

  @override
  String get myRidesTitle => 'رحلاتي المنشورة';

  @override
  String ridesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count رحلة',
      many: '$count رحلة',
      few: '$count رحلات',
      two: 'رحلتان',
      one: 'رحلة واحدة',
      zero: 'لا رحلات',
    );
    return '$_temp0';
  }

  @override
  String get myRidesEmptyTitle => 'لا توجد رحلات منشورة';

  @override
  String get myRidesEmptyBody => 'لم تنشر أي رحلة بعد. اقترح أول رحلة لك!';

  @override
  String get noSeatsLeft => 'لم يعد هناك مقاعد متاحة في هذه الرحلة.';

  @override
  String get bookingAccepted => 'تم قبول الحجز!';

  @override
  String get bookingRejected => 'تم رفض الحجز.';

  @override
  String get requestsEmptyTitle => 'لا توجد طلبات';

  @override
  String get requestsEmptyBody => 'ليس لديك أي طلبات حجز قيد الانتظار.';

  @override
  String get requestsSubtitle => 'إدارة طلبات الحجز';

  @override
  String get newRequest => 'طلب جديد';

  @override
  String requestFrom(String name) {
    return 'من $name';
  }

  @override
  String get aPassenger => 'راكب';

  @override
  String get writeAction => 'مراسلة';

  @override
  String get requestBody => 'يرغب في حجز مقعد في رحلتك. هل تقبل هذا الطلب؟';

  @override
  String get decline => 'رفض';

  @override
  String get accept => 'قبول';

  @override
  String get signOutConfirm => 'هل تريد فعلًا تسجيل الخروج؟';

  @override
  String get signOutAction => 'خروج';

  @override
  String get sectionAccount => 'الحساب';

  @override
  String get language => 'اللغة';

  @override
  String get resetFilters => 'إعادة الضبط';

  @override
  String get signInToBook => 'يرجى تسجيل الدخول للحجز.';

  @override
  String get cannotBookOwnRide => 'لا يمكنك حجز رحلتك الخاصة.';

  @override
  String get noSeatsLeftSorry => 'عذرًا، لم تعد هناك مقاعد متاحة.';

  @override
  String bookingRequestSent(String from, String to) {
    return 'تم إرسال طلبك لرحلة من $from إلى $to.';
  }

  @override
  String get noRidesFoundTitle => 'لم يتم العثور على رحلات';

  @override
  String get noRidesFoundBody => 'جرّب تغيير معايير البحث أو عُد لاحقًا.';

  @override
  String get clearFilters => 'مسح عوامل التصفية';

  @override
  String get warningTitle => 'تنبيه';

  @override
  String get currencyUnit => 'د.ت';

  @override
  String get rideDateLabel => 'تاريخ الرحلة';

  @override
  String get seatsAvailableLabel => 'المقاعد المتاحة';

  @override
  String seatsAvailable(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مقعد متاح',
      many: '$count مقعدًا متاحًا',
      few: '$count مقاعد متاحة',
      two: 'مقعدان متاحان',
      one: 'مقعد واحد متاح',
    );
    return '$_temp0';
  }

  @override
  String get descriptionHelp =>
      'أضف تفاصيل (مثلًا: الأمتعة المسموح بها، التكييف، نقطة اللقاء بالضبط).';

  @override
  String get back => 'رجوع';

  @override
  String get continueAction => 'متابعة';

  @override
  String get showPassword => 'إظهار كلمة المرور';

  @override
  String get hidePassword => 'إخفاء كلمة المرور';

  @override
  String get designGallery => 'نظام التصميم';

  @override
  String get navSearch => 'بحث';

  @override
  String get navPublish => 'نشر';

  @override
  String get navTrips => 'رحلاتي';

  @override
  String get navMessages => 'الرسائل';

  @override
  String get navProfile => 'حسابي';

  @override
  String get loginPromise => 'شارك الطريق، وتقاسم المصاريف';

  @override
  String languageCurrent(String language) {
    return 'اللغة: $language';
  }

  @override
  String get noAccountPrompt => 'ليس لديك حساب؟';

  @override
  String get createAccountAction => 'أنشئ حسابًا';

  @override
  String get haveAccountPrompt => 'لديك حساب؟';

  @override
  String get tryDemo => 'جرّب النسخة التجريبية';

  @override
  String get createMyAccount => 'أنشئ حسابي';

  @override
  String get registerSectionYou => 'معلوماتك';

  @override
  String get registerSectionSignIn => 'بيانات الدخول';

  @override
  String searchGreeting(String name) {
    return 'مرحبًا، $name';
  }

  @override
  String get searchGreetingAlone => 'مرحبًا';

  @override
  String get searchTitle => 'إلى أين تذهب؟';

  @override
  String get searchFrom => 'من';

  @override
  String get searchTo => 'إلى';

  @override
  String get searchAnyDate => 'كل التواريخ';

  @override
  String get searchAction => 'ابحث';

  @override
  String get swapCities => 'تبديل الانطلاق والوصول';

  @override
  String get clearDate => 'مسح التاريخ';

  @override
  String get anyCity => 'كل المدن';

  @override
  String get searchCityHint => 'ابحث عن مدينة';

  @override
  String get dateLabel => 'التاريخ';

  @override
  String get pricePerSeat => 'للمقعد';

  @override
  String rideSummary(
    String time,
    String from,
    String to,
    String price,
    String driver,
    String seats,
  ) {
    return '$time، من $from إلى $to، $price للمقعد، $driver، $seats';
  }

  @override
  String get contactAction => 'تواصل';

  @override
  String get rideDetailsTitle => 'تفاصيل الرحلة';

  @override
  String get bookingRequestsTitle => 'طلبات الحجز';

  @override
  String memberSince(String date) {
    return 'عضو منذ $date';
  }

  @override
  String get sectionActivity => 'النشاط';

  @override
  String get sectionPreferences => 'التفضيلات';

  @override
  String get sectionAbout => 'حول التطبيق';

  @override
  String statBookings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'حجز',
      many: 'حجزًا',
      few: 'حجوزات',
      two: 'حجزان',
      one: 'حجز',
      zero: 'حجوزات',
    );
    return '$_temp0';
  }

  @override
  String get versionTitle => 'الإصدار';

  @override
  String get licences => 'التراخيص';

  @override
  String get offerSuccessTrips => 'عرض رحلاتي';

  @override
  String statRides(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'رحلة منشورة',
      many: 'رحلة منشورة',
      few: 'رحلات منشورة',
      two: 'رحلتان منشورتان',
      one: 'رحلة منشورة',
      zero: 'رحلات منشورة',
    );
    return '$_temp0';
  }

  @override
  String get tripsTitle => 'رحلاتي';

  @override
  String get searchPopularRoutes => 'رحلات شائعة';

  @override
  String get searchRecent => 'عمليات البحث الأخيرة';

  @override
  String placeGovernorate(String name) {
    return 'ولاية $name';
  }

  @override
  String get placeGovernorateHint => 'كل مدن الولاية';

  @override
  String get placeMainTowns => 'المدن الرئيسية';

  @override
  String placeNoMatch(String query) {
    return 'لا توجد مدينة تطابق «$query».';
  }

  @override
  String get filterAc => 'مكيّف';

  @override
  String get filterLuggage => 'مكان لحقيبة سفر';

  @override
  String get filterTimeNeedsDate => 'اختر تاريخًا للتصفية حسب الوقت.';

  @override
  String get filterComfort => 'الراحة';

  @override
  String get resultsLoadMoreError => 'تعذّر تحميل المزيد من الرحلات.';

  @override
  String get detailsMeetingPoint => 'مكان اللقاء';

  @override
  String get detailsMeetingUnknown => 'يُتّفق عليه مع السائق';

  @override
  String get detailsConditions => 'شروط الرحلة';

  @override
  String get detailsNoConditions => 'لم يحدّد السائق شيئًا.';

  @override
  String detailsSeats(int free, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      free,
      locale: localeName,
      other: '$free مقعد شاغر من $total',
      many: '$free مقعدًا شاغرًا من $total',
      few: '$free مقاعد شاغرة من $total',
      two: 'مقعدان شاغران من $total',
      one: 'مقعد واحد شاغر من $total',
    );
    return '$_temp0';
  }

  @override
  String get detailsGone => 'هذه الرحلة لم تعد متاحة.';

  @override
  String get detailsCancelled => 'ألغى السائق هذه الرحلة.';

  @override
  String get detailsDeparted => 'انطلقت هذه الرحلة بالفعل.';

  @override
  String get detailsOwnRide => 'هذه رحلتك.';

  @override
  String distanceAbout(String km) {
    return 'حوالي $km كم';
  }

  @override
  String get prefAc => 'مكيّف';

  @override
  String get prefNoAc => 'دون مكيّف';

  @override
  String get prefLuggageSmall => 'حقائب صغيرة فقط';

  @override
  String get prefLuggageMedium => 'حقيبة متوسطة';

  @override
  String get prefLuggageLarge => 'حقيبة كبيرة';

  @override
  String get prefSmoking => 'التدخين مسموح';

  @override
  String get prefNoSmoking => 'ممنوع التدخين';

  @override
  String get prefPets => 'الحيوانات مرحّب بها';

  @override
  String get prefNoPets => 'ممنوع اصطحاب الحيوانات';

  @override
  String get prefMaxTwoBack => 'راكبان على الأكثر في الخلف';

  @override
  String get bookingSheetTitle => 'حجز مقاعد';

  @override
  String get bookingSeats => 'المقاعد';

  @override
  String get bookingSeatsFewer => 'مقعد أقل';

  @override
  String get bookingSeatsMore => 'مقعد إضافي';

  @override
  String get bookingTotal => 'المجموع';

  @override
  String get bookingCashReminder =>
      'تقاسم مصاريف بين أفراد: تدفع للسائق نقدًا يوم الرحلة. لا يأخذ SureSeat أي عمولة.';

  @override
  String get bookingDriverDecides =>
      'يقبل السائق طلبك أو يرفضه، وستجد الردّ في رحلاتي.';

  @override
  String get bookingSend => 'إرسال الطلب';

  @override
  String get placesAttribution => 'المدن: GeoNames (CC BY 4.0)';

  @override
  String resultsMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count نتيجة',
      many: '+$count نتيجة',
      few: '+$count نتائج',
      two: '+$count نتيجة',
      one: '+$count نتيجة',
    );
    return '$_temp0';
  }

  @override
  String detailsFull(int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'مكتملة ($total مقعد)',
      many: 'مكتملة ($total مقعدًا)',
      few: 'مكتملة ($total مقاعد)',
      two: 'مكتملة (مقعدان)',
      one: 'مكتملة (مقعد واحد)',
    );
    return '$_temp0';
  }

  @override
  String get filterPickDate => 'اختيار تاريخ';

  @override
  String get publishStepWhen => 'التاريخ والوقت';

  @override
  String get publishStepSeats => 'المقاعد';

  @override
  String get publishStepPrice => 'السعر للمقعد';

  @override
  String get publishStepConditions => 'الشروط';

  @override
  String get publishStepDescription => 'كلمة للركاب';

  @override
  String get publishStepReview => 'المراجعة والنشر';

  @override
  String publishStepOf(int step, int total) {
    return 'الخطوة $step من $total';
  }

  @override
  String get publishMeetingPoint => 'مكان اللقاء (اختياري)';

  @override
  String get publishMeetingHint => 'مثال: محطة اللواج بباب سعدون';

  @override
  String get publishErrorRoute => 'اختر مدينة الانطلاق ومدينة الوصول.';

  @override
  String get publishErrorSameTown =>
      'يجب أن تختلف مدينة الانطلاق عن مدينة الوصول.';

  @override
  String get publishErrorWhen => 'اختر يوم الانطلاق وساعته.';

  @override
  String get publishErrorPast => 'يجب أن يكون الانطلاق بعد 15 دقيقة على الأقل.';

  @override
  String get publishOtherDay => 'تاريخ آخر';

  @override
  String get publishPickTime => 'اختيار الساعة';

  @override
  String get publishSeatsHint => 'كم مقعدًا تعرض؟';

  @override
  String publishPriceSuggested(String price) {
    return 'السعر المقترح: $price';
  }

  @override
  String publishPriceRange(String min, String max) {
    return 'بين $min و$max: نتقاسم المصاريف ولا نربح المال.';
  }

  @override
  String get publishPriceLower => 'تخفيض السعر';

  @override
  String get publishPriceHigher => 'رفع السعر';

  @override
  String get publishLuggage => 'الأمتعة';

  @override
  String get publishDescriptionHint =>
      'مثال: الانطلاق من أمام المحطة مع توقف في منتصف الطريق.';

  @override
  String get publishReviewHint =>
      'لا يمكن تغيير الوقت والسعر والمسار بعد قبول أول حجز.';

  @override
  String get publishEdit => 'تعديل';

  @override
  String get tripsUpcoming => 'القادمة';

  @override
  String get tripsPast => 'السابقة';

  @override
  String get rideStateCancelled => 'ملغاة';

  @override
  String get rideStateDone => 'تمّت الرحلة';

  @override
  String get rideStateDeparted => 'في الطريق';

  @override
  String pendingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count طلب في الانتظار',
      many: '$count طلبًا في الانتظار',
      few: '$count طلبات في الانتظار',
      two: 'طلبان في الانتظار',
      one: 'طلب واحد في الانتظار',
    );
    return '$_temp0';
  }

  @override
  String get passengersTitle => 'الركاب';

  @override
  String get passengersEmpty => 'لا طلبات لهذه الرحلة بعد.';

  @override
  String get cancelRideAction => 'إلغاء الرحلة';

  @override
  String get cancelRideTitle => 'إلغاء هذه الرحلة؟';

  @override
  String get cancelRideBody =>
      'سيرى الركاب أن الرحلة أُلغيت مع السبب. لا يُحذف شيء.';

  @override
  String get cancelBookingAction => 'إلغاء حجزي';

  @override
  String get withdrawRequestAction => 'سحب طلبي';

  @override
  String get cancelBookingTitle => 'إلغاء حجزك؟';

  @override
  String get cancelBookingBody =>
      'سيرى السائق السبب، وتعود المقاعد إلى الرحلة.';

  @override
  String get cancelReasonRequired => 'اختر سببًا.';

  @override
  String get reasonScheduleChange => 'تغيّر في البرنامج';

  @override
  String get reasonCarBreakdown => 'عطل في السيارة';

  @override
  String get reasonOtherTransport => 'وجدت وسيلة أخرى';

  @override
  String get reasonOther => 'سبب آخر';

  @override
  String get reasonAccountDeleted => 'تم حذف الحساب';

  @override
  String get deletedAccount => 'حساب محذوف';

  @override
  String get chatDriverDeleted => 'حذف السائق حسابه.';

  @override
  String reasonWithDetails(String reason, String details) {
    return '$reason — $details';
  }

  @override
  String get cancelReasonOtherRequired => 'اذكر السبب في كلمات قليلة.';

  @override
  String get cancelReasonDetails => 'التفاصيل';

  @override
  String get cancelReasonDetailsOptional => 'تفاصيل (اختياري)';

  @override
  String get cancelKeep => 'إبقاء';

  @override
  String get cancelConfirm => 'تأكيد الإلغاء';

  @override
  String get rideCancelledToast => 'أُلغيت الرحلة.';

  @override
  String get bookingCancelledToast => 'أُلغي الحجز.';

  @override
  String get cancelledByYou => 'ألغيته أنت';

  @override
  String get cancelledByDriver => 'ألغاه السائق';

  @override
  String get cancelledByPassenger => 'ألغاه الراكب';

  @override
  String cancelReasonShown(String reason) {
    return 'السبب: $reason';
  }

  @override
  String get rideFullHint => 'الرحلة ممتلئة';

  @override
  String get seatsShortHint => 'لا توجد مقاعد شاغرة كافية';

  @override
  String get timelineRequested => 'الطلب';

  @override
  String get timelineAccepted => 'القبول';

  @override
  String get timelineDone => 'تمّت الرحلة';

  @override
  String get phoneLabel => 'الهاتف (اختياري)';

  @override
  String get phoneHelper =>
      'لا يظهر إلا للسائق الذي يقبل طلبك، أو للركّاب الذين تقبلهم.';

  @override
  String get phoneInvalid => 'أدخل رقم هاتف جوّال تونسي (8 أرقام)';

  @override
  String get callAction => 'اتصال';

  @override
  String get whatsAppAction => 'واتساب';

  @override
  String get phoneOpenFailed =>
      'لا يوجد تطبيق على هذا الهاتف يمكنه فتح هذا الرابط.';

  @override
  String get passwordRule => '8 أحرف على الأقل، تتضمّن حروفًا وأرقامًا';

  @override
  String get adultLabel => 'عمري 18 سنة أو أكثر';

  @override
  String get adultRequired => 'SureSeat مخصّص لمن بلغوا 18 سنة أو أكثر';

  @override
  String get errorWrongPassword => 'كلمة المرور غير صحيحة.';

  @override
  String get downloadMyData => 'تنزيل بياناتي';

  @override
  String get downloadMyDataSubtitle => 'ملف يتضمّن كل ما يحتفظ به SureSeat عنك';

  @override
  String get deleteAccountTitle => 'حذف حسابي';

  @override
  String get deleteAccountIntro => 'قبل حذف حسابك';

  @override
  String get deleteAccountWhatGoes =>
      'يُحذف ملفك الشخصي ورقم هاتفك وطلبات الحجز ورسائلك.';

  @override
  String get deleteAccountRidesCancelled =>
      'تُلغى رحلاتك القادمة (يرى ركّابك أن الحساب حُذف) وتُحرَّر المقاعد التي حجزتها.';

  @override
  String get deleteAccountWhatStays =>
      'تبقى الرحلات السابقة التي قدتها في سجلّ ركّابك، دون اسمك.';

  @override
  String get deleteAccountFinal =>
      'هذا الإجراء نهائي: لا يمكن استرجاع الحساب. يمكنك تنزيل بياناتك أولًا.';

  @override
  String get deleteAccountPasswordLabel => 'كلمة المرور، للتأكيد';

  @override
  String get deleteAccountAction => 'حذف نهائيًا';

  @override
  String get deleteAccountConfirmTitle => 'حذف حسابك؟';

  @override
  String get deleteAccountConfirmBody => 'لا يمكن التراجع عن هذا الإجراء.';

  @override
  String get deleteAccountReauth => 'لأمانك، أدخل كلمة المرور مرة أخرى.';

  @override
  String get deleteAccountDone => 'تم حذف حسابك.';

  @override
  String get reportAction => 'إبلاغ';

  @override
  String get blockAction => 'حظر';

  @override
  String get reportTitle => 'الإبلاغ عن مشكلة';

  @override
  String get reportMessageTitle => 'الإبلاغ عن هذه الرسالة';

  @override
  String get reportIntro => 'يبقى بلاغك سريًا. اختر السبب:';

  @override
  String get reportReasonSpam => 'رسائل مزعجة أو إشهار';

  @override
  String get reportReasonHarassment => 'تحرّش أو إهانة';

  @override
  String get reportReasonInappropriate => 'محتوى غير لائق';

  @override
  String get reportReasonDangerousDriving => 'قيادة خطيرة';

  @override
  String get reportReasonNoShow => 'لم يحضر في الموعد';

  @override
  String get reportReasonFakeProfile => 'حساب مزيّف';

  @override
  String get reportReasonScam => 'احتيال أو طلب مال';

  @override
  String get reportReasonOther => 'سبب آخر';

  @override
  String get reportDetailsLabel => 'تفاصيل (اختياري)';

  @override
  String get reportDetailsHint => 'ماذا حدث';

  @override
  String get reportSend => 'إرسال البلاغ';

  @override
  String get reportSent => 'شكرًا. تم إرسال بلاغك.';

  @override
  String blockConfirmTitle(String name) {
    return 'حظر $name؟';
  }

  @override
  String get blockConfirmBody =>
      'لن تتمكّنا من حجز رحلات بعضكما أو المراسلة، وستُخفى أرقامكما. لا يتم إعلام هذا الشخص. يمكنك إلغاء الحظر من حسابي ← الإعدادات ← المستخدمون المحظورون.';

  @override
  String blockDone(String name) {
    return 'تم حظر $name.';
  }

  @override
  String get blockedUsersTitle => 'المستخدمون المحظورون';

  @override
  String get blockedUsersIntro =>
      'لا يستطيع هؤلاء حجز رحلاتك أو مراسلتك، ولم تعد ترى رحلاتهم.';

  @override
  String get blockedEmptyTitle => 'لا يوجد أي مستخدم محظور';

  @override
  String get blockedEmptyBody =>
      'لحظر شخص ما، استخدم القائمة ⋮ في رحلته أو في المحادثة.';

  @override
  String blockedSince(String date) {
    return 'محظور منذ $date';
  }

  @override
  String get unblockAction => 'إلغاء الحظر';

  @override
  String get unblockDone => 'تم إلغاء الحظر.';

  @override
  String get photoTitle => 'صورة الملف الشخصي';

  @override
  String get photoChange => 'اختيار صورة أخرى';

  @override
  String get photoRemove => 'حذف الصورة';

  @override
  String get photoPickFailed => 'تعذّر فتح صورك.';

  @override
  String get photoWrongType => 'اختر صورة بصيغة JPEG أو PNG أو WebP.';

  @override
  String get photoTooBig => 'هذه الصورة أكبر من 2 ميغابايت.';

  @override
  String get photoSaved => 'تم حفظ الصورة.';

  @override
  String get photoRemoved => 'تم حذف الصورة.';

  @override
  String get bioLabel => 'نبذة عنك (اختياري)';

  @override
  String get bioHint => 'مثال: تونس–سوسة كل أسبوع، غير مدخّن';

  @override
  String get carModelLabel => 'طراز السيارة (اختياري)';

  @override
  String get carModelHint => 'مثال: بيجو 208';

  @override
  String get carColourLabel => 'اللون (اختياري)';

  @override
  String get carColourHint => 'مثال: رمادي';

  @override
  String get plateLabel => 'رقم اللوحة (اختياري)';

  @override
  String get plateHint => 'مثال: 123 تونس 4567';

  @override
  String get plateHelper => 'لا تظهر إلا للركّاب الذين تقبلهم.';

  @override
  String get demoBanner => 'نسخة تجريبية: تُعاد البيانات كل ليلة';

  @override
  String get demoUnavailable =>
      'النسخة التجريبية غير متاحة حاليًا. أعد المحاولة لاحقًا.';

  @override
  String get demoAccountSubtitle => 'حساب تجريبي مشترك';

  @override
  String get demoProfileNote =>
      'نسخة تجريبية: الصورة والهاتف غير مفعّلين، وتُلغى تعديلاتك كل ليلة.';

  @override
  String get termsOfUse => 'شروط الاستخدام';

  @override
  String get privacyPolicy => 'سياسة الخصوصية';

  @override
  String get readTermsAndPrivacy => 'اقرأها:';

  @override
  String get editSectionPublic => 'الملف العام';

  @override
  String get editSectionPublicHint => 'يراه المستخدمون الآخرون المسجّلون.';

  @override
  String get editSectionCar => 'السيارة';

  @override
  String get editSectionPrivate => 'التواصل الخاص';

  @override
  String get photoEditLabel => 'تعديل الصورة';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get settingsSubtitle => 'اللغة، الخصوصية، المساعدة';

  @override
  String get sectionPrivacySafety => 'الخصوصية والأمان';

  @override
  String get sectionHelp => 'المساعدة';

  @override
  String get contactSupport => 'التواصل مع الدعم';

  @override
  String get contactSupportSubtitle => 'سؤال أو مشكلة؟ راسلنا';

  @override
  String get supportEmailSubject => 'SureSeat: طلب مساعدة';

  @override
  String supportEmailBody(String version) {
    return 'نسخة التطبيق: $version';
  }

  @override
  String supportNoEmailApp(String email) {
    return 'لا يوجد تطبيق بريد إلكتروني على هذا الهاتف. راسلنا على $email';
  }

  @override
  String get copyAction => 'نسخ';

  @override
  String get supportEmailCopied => 'تم نسخ العنوان';

  @override
  String developedBy(String name) {
    return 'من تطوير $name';
  }
}
