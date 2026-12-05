// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'SureSeat';

  @override
  String get findRide => 'Find a ride';

  @override
  String get offerRide => 'Offer a ride';

  @override
  String get departure => 'Departure';

  @override
  String get selectDeparture => 'Select your departure';

  @override
  String get arrival => 'Arrival';

  @override
  String get selectArrival => 'Select your destination';

  @override
  String get phoneNumber => 'Phone Number';

  @override
  String get phoneHint => 'Ex: 22 123 456';

  @override
  String get departureTime => 'Departure Time';

  @override
  String get timeHint => 'Ex: 14:00';

  @override
  String get price => 'Price';

  @override
  String get priceHint => 'Ex: 10';

  @override
  String get dailyRide => 'Daily ride';

  @override
  String get dailyRideDesc => 'This ride repeats every day';

  @override
  String get uniqueRide => 'Unique ride';

  @override
  String get description => 'Description (optional)';

  @override
  String get descriptionHint => 'Describe your ride...';

  @override
  String get publishRide => 'Publish the ride';

  @override
  String get offerRideTitle => 'Offer a ride';

  @override
  String get offerRideSubtitle => 'Share your ride with other travelers';

  @override
  String get stepRoute => 'Route';

  @override
  String get stepDetails => 'Details';

  @override
  String get stepPublish => 'Publish';

  @override
  String get validationRequired => 'Required field';

  @override
  String get validationPhone =>
      'Phone number is required and must contain 8 digits.';

  @override
  String get validationTime => 'Please choose a time';

  @override
  String get gotIt => 'Got it';

  @override
  String get successTitle => 'Ride offered!';

  @override
  String successMessage(String depart, String arrivee) {
    return 'Your ride from $depart to $arrivee has been published successfully.';
  }

  @override
  String get filterOptions => 'Filter Options';

  @override
  String get time => 'Time';

  @override
  String get all => 'All';

  @override
  String get morning => 'Morning';

  @override
  String get afternoon => 'Afternoon';

  @override
  String get evening => 'Evening';

  @override
  String get applyFilters => 'Apply Filters';

  @override
  String get departureCity => 'Departure City';

  @override
  String get arrivalCity => 'Arrival City';

  @override
  String get filters => 'Filters';

  @override
  String get availableRides => 'Available Rides';

  @override
  String results(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count results',
      one: '1 result',
      zero: 'No results',
    );
    return '$_temp0';
  }

  @override
  String get personalInfo => 'Personal Information';

  @override
  String get personalInfoDesc => 'View and edit your info';

  @override
  String get history => 'History';

  @override
  String get historyDesc => 'View your past rides';

  @override
  String get messages => 'Messages';

  @override
  String get signOut => 'Sign Out';

  @override
  String get errorNetwork =>
      'No internet connection. Check your network, then try again.';

  @override
  String get errorSessionExpired =>
      'Your session has expired. Please sign in again.';

  @override
  String get errorPermission => 'You\'re not allowed to do this.';

  @override
  String get errorNotFound => 'Not found: it may have been deleted.';

  @override
  String get errorDuplicate => 'This already exists.';

  @override
  String get errorValidation =>
      'Some information isn\'t valid. Check it, then try again.';

  @override
  String get errorRateLimited =>
      'Too many attempts. Wait a moment, then try again.';

  @override
  String get errorUnknown => 'Something went wrong. Please try again.';

  @override
  String get errorUnavailable => 'This ride is full or no longer available.';

  @override
  String get errorConflict =>
      'This changed in the meantime. Refresh, then try again.';

  @override
  String get errorInvalidCredentials => 'Incorrect email or password.';

  @override
  String get errorEmailTaken => 'An account already exists with this email.';

  @override
  String get errorBookingDuplicate =>
      'You already have a request for this ride.';

  @override
  String get stateOfflineTitle => 'You\'re offline';

  @override
  String get stateErrorTitle => 'Couldn\'t load';

  @override
  String get stateSessionTitle => 'Session expired';

  @override
  String get stateRetry => 'Try again';

  @override
  String get stateSignInAgain => 'Sign in again';

  @override
  String get stateLoading => 'Loading…';

  @override
  String get dailyBadge => 'Daily';

  @override
  String get bookAction => 'Book';

  @override
  String seatsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seats',
      one: '1 seat',
      zero: 'Full',
    );
    return '$_temp0';
  }

  @override
  String routeFromTo(String from, String to) {
    return 'from $from to $to';
  }

  @override
  String get noMessagesYet => 'No messages yet';

  @override
  String youPrefix(String message) {
    return 'You: $message';
  }

  @override
  String get statusPending => 'Pending';

  @override
  String get statusAccepted => 'Accepted';

  @override
  String get statusRejected => 'Declined';

  @override
  String get statusCancelled => 'Cancelled';

  @override
  String get statusExpired => 'Expired';

  @override
  String get statusCompleted => 'Ride completed';

  @override
  String get statusNoBooking => 'No booking';

  @override
  String get rolePassenger => 'Passenger';

  @override
  String get roleDriver => 'Driver';

  @override
  String get today => 'Today';

  @override
  String get tomorrow => 'Tomorrow';

  @override
  String get yesterday => 'Yesterday';

  @override
  String priceAmount(String amount) {
    return '$amount TND';
  }

  @override
  String get inboxEmptyTitle => 'No conversations';

  @override
  String get inboxEmptyBody =>
      'Write to a driver from a ride to ask them a question.';

  @override
  String get rideMessagesEmptyTitle => 'No messages for this ride';

  @override
  String get rideMessagesEmptyBody =>
      'Passengers can write to you from your listing.';

  @override
  String get mapPickTitle => 'Choose a location';

  @override
  String get mapPickHint => 'Tap the map to move the marker.';

  @override
  String get mapPickConfirm => 'Confirm this location';

  @override
  String get chatPrivateTitle => 'Private conversation';

  @override
  String chatPrivateDriver(String name) {
    return 'Write to $name. Only the two of you will see these messages.';
  }

  @override
  String chatPrivatePassenger(String name) {
    return 'Ask $name your question. Only the two of you will see these messages.';
  }

  @override
  String get chatInputHint => 'Write a message…';

  @override
  String get profileUpdated => 'Profile updated';

  @override
  String get editProfileSubtitle => 'Edit your personal details';

  @override
  String get fullNameLabel => 'Full name';

  @override
  String get fullNameHint => 'First and last name';

  @override
  String get nameRequired => 'Your name is required';

  @override
  String minChars(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'At least $count characters',
      one: 'At least 1 character',
    );
    return '$_temp0';
  }

  @override
  String get saveChanges => 'Save changes';

  @override
  String get cancel => 'Cancel';

  @override
  String get loginTitle => 'Welcome back!';

  @override
  String get loginSubtitle => 'Sign in to your account';

  @override
  String get emailLabel => 'Email address';

  @override
  String get emailHint => 'you@example.com';

  @override
  String get emailRequired => 'Please enter your email';

  @override
  String get emailInvalid => 'Invalid email';

  @override
  String get passwordLabel => 'Password';

  @override
  String get passwordRequired => 'Please enter your password';

  @override
  String get signIn => 'Sign in';

  @override
  String get orDivider => 'or';

  @override
  String get acceptTermsRequired => 'Please accept the terms of use';

  @override
  String get registerTitle => 'Create an account';

  @override
  String get registerTagline => 'Join the SureSeat community';

  @override
  String get confirmPasswordLabel => 'Confirm the password';

  @override
  String get passwordsDontMatch => 'The passwords don\'t match';

  @override
  String get acceptTermsLabel =>
      'I accept the terms of use and the privacy policy';

  @override
  String get historyEmptyTitle => 'No bookings';

  @override
  String get historyEmptyBody =>
      'You haven\'t booked anything yet. Find a ride and book your seat!';

  @override
  String get contactDriver => 'Contact the driver';

  @override
  String get rideDeleted => 'Ride deleted';

  @override
  String get deleteRideTitle => 'Delete this ride?';

  @override
  String get deleteRideBody =>
      'This can\'t be undone. The ride will be deleted for good.';

  @override
  String get delete => 'Delete';

  @override
  String get myRidesTitle => 'My published rides';

  @override
  String ridesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rides',
      one: '1 ride',
      zero: 'No rides',
    );
    return '$_temp0';
  }

  @override
  String get myRidesEmptyTitle => 'No published rides';

  @override
  String get myRidesEmptyBody =>
      'You haven\'t published a ride yet. Offer your first carpool!';

  @override
  String get noSeatsLeft => 'No seats left on this ride.';

  @override
  String get bookingAccepted => 'Booking accepted!';

  @override
  String get bookingRejected => 'Booking declined.';

  @override
  String get requestsEmptyTitle => 'No requests';

  @override
  String get requestsEmptyBody => 'You have no pending booking requests.';

  @override
  String get requestsSubtitle => 'Manage your booking requests';

  @override
  String get newRequest => 'New request';

  @override
  String requestFrom(String name) {
    return 'From $name';
  }

  @override
  String get aPassenger => 'A passenger';

  @override
  String get writeAction => 'Write';

  @override
  String get requestBody =>
      'Would like to book a seat on your ride. Do you accept this request?';

  @override
  String get decline => 'Decline';

  @override
  String get accept => 'Accept';

  @override
  String get signOutConfirm => 'Do you really want to sign out?';

  @override
  String get signOutAction => 'Sign out';

  @override
  String get sectionAccount => 'Account';

  @override
  String get language => 'Language';

  @override
  String get resetFilters => 'Reset';

  @override
  String get signInToBook => 'Please sign in to book.';

  @override
  String get cannotBookOwnRide => 'You can\'t book your own ride.';

  @override
  String get noSeatsLeftSorry => 'Sorry, there are no seats left.';

  @override
  String bookingRequestSent(String from, String to) {
    return 'Request sent for the ride from $from to $to.';
  }

  @override
  String get noRidesFoundTitle => 'No rides found';

  @override
  String get noRidesFoundBody => 'Try changing your search or come back later.';

  @override
  String get clearFilters => 'Clear filters';

  @override
  String get warningTitle => 'Warning';

  @override
  String get currencyUnit => 'TND';

  @override
  String get rideDateLabel => 'Ride date';

  @override
  String get seatsAvailableLabel => 'Available seats';

  @override
  String seatsAvailable(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seats available',
      one: '1 seat available',
    );
    return '$_temp0';
  }

  @override
  String get descriptionHelp =>
      'Add details (e.g. luggage allowed, air conditioning, exact meeting point).';

  @override
  String get back => 'Back';

  @override
  String get continueAction => 'Continue';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get designGallery => 'Design system';

  @override
  String get navSearch => 'Search';

  @override
  String get navPublish => 'Publish';

  @override
  String get navTrips => 'Trips';

  @override
  String get navMessages => 'Messages';

  @override
  String get navProfile => 'Profile';

  @override
  String get loginPromise => 'Share the road, share the costs';

  @override
  String languageCurrent(String language) {
    return 'Language: $language';
  }

  @override
  String get noAccountPrompt => 'No account yet?';

  @override
  String get createAccountAction => 'Create an account';

  @override
  String get haveAccountPrompt => 'Already have an account?';

  @override
  String get tryDemo => 'Try the demo';

  @override
  String get createMyAccount => 'Create my account';

  @override
  String get registerSectionYou => 'About you';

  @override
  String get registerSectionSignIn => 'Sign-in details';

  @override
  String searchGreeting(String name) {
    return 'Hello, $name';
  }

  @override
  String get searchGreetingAlone => 'Hello';

  @override
  String get searchTitle => 'Where are you going?';

  @override
  String get searchFrom => 'From';

  @override
  String get searchTo => 'To';

  @override
  String get searchAnyDate => 'Any date';

  @override
  String get searchAction => 'Search';

  @override
  String get swapCities => 'Swap departure and arrival';

  @override
  String get clearDate => 'Clear the date';

  @override
  String get anyCity => 'Any city';

  @override
  String get searchCityHint => 'Search for a city';

  @override
  String get dateLabel => 'Date';

  @override
  String get pricePerSeat => 'per seat';

  @override
  String rideSummary(
    String time,
    String from,
    String to,
    String price,
    String driver,
    String seats,
  ) {
    return '$time, from $from to $to, $price per seat, $driver, $seats';
  }

  @override
  String get contactAction => 'Contact';

  @override
  String get rideDetailsTitle => 'Ride details';

  @override
  String get bookingRequestsTitle => 'Booking requests';

  @override
  String memberSince(String date) {
    return 'Member since $date';
  }

  @override
  String get sectionActivity => 'Activity';

  @override
  String get sectionPreferences => 'Preferences';

  @override
  String get sectionAbout => 'About';

  @override
  String statBookings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Bookings',
      one: 'Booking',
    );
    return '$_temp0';
  }

  @override
  String get versionTitle => 'Version';

  @override
  String get licences => 'Licenses';

  @override
  String get offerSuccessTrips => 'See my trips';

  @override
  String statRides(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Rides published',
      one: 'Ride published',
    );
    return '$_temp0';
  }

  @override
  String get tripsTitle => 'My trips';

  @override
  String get searchPopularRoutes => 'Popular routes';

  @override
  String get searchRecent => 'Recent searches';

  @override
  String placeGovernorate(String name) {
    return '$name (governorate)';
  }

  @override
  String get placeGovernorateHint => 'Every town in the governorate';

  @override
  String get placeMainTowns => 'Main towns';

  @override
  String placeNoMatch(String query) {
    return 'No town matches “$query”.';
  }

  @override
  String get filterAc => 'Air conditioning';

  @override
  String get filterLuggage => 'Room for a suitcase';

  @override
  String get filterTimeNeedsDate => 'Pick a date to filter by time of day.';

  @override
  String get filterComfort => 'Comfort';

  @override
  String get resultsLoadMoreError => 'Couldn\'t load more rides.';

  @override
  String get detailsMeetingPoint => 'Meeting point';

  @override
  String get detailsMeetingUnknown => 'To agree with the driver';

  @override
  String get detailsConditions => 'Trip conditions';

  @override
  String get detailsNoConditions => 'The driver didn\'t say.';

  @override
  String detailsSeats(int free, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      free,
      locale: localeName,
      other: '$free seats free of $total',
      one: '$free seat free of $total',
    );
    return '$_temp0';
  }

  @override
  String get detailsGone => 'This ride is no longer available.';

  @override
  String get detailsCancelled => 'The driver cancelled this ride.';

  @override
  String get detailsDeparted => 'This ride has already left.';

  @override
  String get detailsOwnRide => 'This is your ride.';

  @override
  String distanceAbout(String km) {
    return 'About $km km';
  }

  @override
  String get prefAc => 'Air conditioning';

  @override
  String get prefNoAc => 'No air conditioning';

  @override
  String get prefLuggageSmall => 'Small bags only';

  @override
  String get prefLuggageMedium => 'Medium suitcase';

  @override
  String get prefLuggageLarge => 'Large suitcase';

  @override
  String get prefSmoking => 'Smoking allowed';

  @override
  String get prefNoSmoking => 'No smoking';

  @override
  String get prefPets => 'Pets welcome';

  @override
  String get prefNoPets => 'No pets';

  @override
  String get prefMaxTwoBack => 'Two at most in the back';

  @override
  String get bookingSheetTitle => 'Book seats';

  @override
  String get bookingSeats => 'Seats';

  @override
  String get bookingSeatsFewer => 'One seat fewer';

  @override
  String get bookingSeatsMore => 'One more seat';

  @override
  String get bookingTotal => 'Total';

  @override
  String get bookingCashReminder =>
      'Cost sharing between individuals: you pay the driver in cash on the day. SureSeat takes no fee.';

  @override
  String get bookingDriverDecides =>
      'The driver accepts or declines your request; you\'ll see it in My trips.';

  @override
  String get bookingSend => 'Send request';

  @override
  String get placesAttribution => 'Towns: GeoNames (CC BY 4.0)';

  @override
  String resultsMore(int count) {
    return '$count+ results';
  }

  @override
  String detailsFull(int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'Full ($total seats)',
      one: 'Full ($total seat)',
    );
    return '$_temp0';
  }

  @override
  String get filterPickDate => 'Pick a date';

  @override
  String get publishStepWhen => 'Date and time';

  @override
  String get publishStepSeats => 'Seats';

  @override
  String get publishStepPrice => 'Price per seat';

  @override
  String get publishStepConditions => 'Conditions';

  @override
  String get publishStepDescription => 'A word for passengers';

  @override
  String get publishStepReview => 'Check and publish';

  @override
  String publishStepOf(int step, int total) {
    return 'Step $step of $total';
  }

  @override
  String get publishMeetingPoint => 'Meeting point (optional)';

  @override
  String get publishMeetingHint => 'E.g. Bab Saadoun louage station';

  @override
  String get publishErrorRoute => 'Pick the departure and arrival towns.';

  @override
  String get publishErrorSameTown => 'Departure and arrival must be different.';

  @override
  String get publishErrorWhen => 'Pick the day and time of departure.';

  @override
  String get publishErrorPast =>
      'Departure must be at least 15 minutes from now.';

  @override
  String get publishOtherDay => 'Another day';

  @override
  String get publishPickTime => 'Pick the time';

  @override
  String get publishSeatsHint => 'How many seats do you offer?';

  @override
  String publishPriceSuggested(String price) {
    return 'Suggested price: $price';
  }

  @override
  String publishPriceRange(String min, String max) {
    return 'Between $min and $max: you share costs, you don\'t make money.';
  }

  @override
  String get publishPriceLower => 'Lower the price';

  @override
  String get publishPriceHigher => 'Raise the price';

  @override
  String get publishLuggage => 'Luggage';

  @override
  String get publishDescriptionHint =>
      'E.g. leaving from the station, one stop halfway.';

  @override
  String get publishReviewHint =>
      'Time, price and route can\'t change after the first accepted booking.';

  @override
  String get publishEdit => 'Edit';

  @override
  String get tripsUpcoming => 'Upcoming';

  @override
  String get tripsPast => 'Past';

  @override
  String get rideStateCancelled => 'Cancelled';

  @override
  String get rideStateDone => 'Ride completed';

  @override
  String get rideStateDeparted => 'On the road';

  @override
  String pendingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pending requests',
      one: '$count pending request',
    );
    return '$_temp0';
  }

  @override
  String get passengersTitle => 'Passengers';

  @override
  String get passengersEmpty => 'No requests for this ride yet.';

  @override
  String get cancelRideAction => 'Cancel ride';

  @override
  String get cancelRideTitle => 'Cancel this ride?';

  @override
  String get cancelRideBody =>
      'Passengers will see the ride as cancelled, with your reason. Nothing is deleted.';

  @override
  String get cancelBookingAction => 'Cancel my booking';

  @override
  String get withdrawRequestAction => 'Withdraw my request';

  @override
  String get cancelBookingTitle => 'Cancel your booking?';

  @override
  String get cancelBookingBody =>
      'The driver will see your reason. The seats go back to the ride.';

  @override
  String get cancelReasonRequired => 'Pick a reason.';

  @override
  String get reasonScheduleChange => 'Change of plans';

  @override
  String get reasonCarBreakdown => 'Car broke down';

  @override
  String get reasonOtherTransport => 'Found another way';

  @override
  String get reasonOther => 'Other reason';

  @override
  String get reasonAccountDeleted => 'Account deleted';

  @override
  String get deletedAccount => 'Deleted account';

  @override
  String get chatDriverDeleted => 'The driver deleted their account.';

  @override
  String reasonWithDetails(String reason, String details) {
    return '$reason — $details';
  }

  @override
  String get cancelReasonOtherRequired => 'Say why in a few words.';

  @override
  String get cancelReasonDetails => 'Details';

  @override
  String get cancelReasonDetailsOptional => 'Details (optional)';

  @override
  String get cancelKeep => 'Keep';

  @override
  String get cancelConfirm => 'Confirm cancellation';

  @override
  String get rideCancelledToast => 'Ride cancelled.';

  @override
  String get bookingCancelledToast => 'Booking cancelled.';

  @override
  String get cancelledByYou => 'Cancelled by you';

  @override
  String get cancelledByDriver => 'Cancelled by the driver';

  @override
  String get cancelledByPassenger => 'Cancelled by the passenger';

  @override
  String cancelReasonShown(String reason) {
    return 'Reason: $reason';
  }

  @override
  String get rideFullHint => 'Ride full';

  @override
  String get seatsShortHint => 'Not enough free seats';

  @override
  String get timelineRequested => 'Requested';

  @override
  String get timelineAccepted => 'Accepted';

  @override
  String get timelineDone => 'Ride completed';

  @override
  String get phoneLabel => 'Phone (optional)';

  @override
  String get phoneHelper =>
      'Only shown to the driver who accepts your request, or to the passengers you accept.';

  @override
  String get phoneInvalid => 'Enter a Tunisian mobile number (8 digits)';

  @override
  String get callAction => 'Call';

  @override
  String get whatsAppAction => 'WhatsApp';

  @override
  String get phoneOpenFailed => 'No app on this phone can open this link.';

  @override
  String get passwordRule => 'At least 8 characters, with letters and digits';

  @override
  String get adultLabel => 'I am 18 or older';

  @override
  String get adultRequired => 'SureSeat is for people aged 18 or over';

  @override
  String get errorWrongPassword => 'Incorrect password.';

  @override
  String get downloadMyData => 'Download my data';

  @override
  String get downloadMyDataSubtitle =>
      'A file with everything SureSeat keeps about you';

  @override
  String get deleteAccountTitle => 'Delete my account';

  @override
  String get deleteAccountIntro => 'Before you delete your account';

  @override
  String get deleteAccountWhatGoes =>
      'Your profile, phone number, booking requests and messages are deleted.';

  @override
  String get deleteAccountRidesCancelled =>
      'Your upcoming rides are cancelled (your passengers see that the account was deleted) and the seats you booked are freed.';

  @override
  String get deleteAccountWhatStays =>
      'Past rides you drove stay in your passengers\' history, without your name.';

  @override
  String get deleteAccountFinal =>
      'This is permanent: the account can\'t be recovered. You can download your data first.';

  @override
  String get deleteAccountPasswordLabel => 'Your password, to confirm';

  @override
  String get deleteAccountAction => 'Delete permanently';

  @override
  String get deleteAccountConfirmTitle => 'Delete your account?';

  @override
  String get deleteAccountConfirmBody => 'This can\'t be undone.';

  @override
  String get deleteAccountReauth =>
      'For your security, enter your password again.';

  @override
  String get deleteAccountDone => 'Your account has been deleted.';

  @override
  String get reportAction => 'Report';

  @override
  String get blockAction => 'Block';

  @override
  String get reportTitle => 'Report a problem';

  @override
  String get reportMessageTitle => 'Report this message';

  @override
  String get reportIntro => 'Your report stays confidential. Choose a reason:';

  @override
  String get reportReasonSpam => 'Spam or advertising';

  @override
  String get reportReasonHarassment => 'Harassment or insults';

  @override
  String get reportReasonInappropriate => 'Inappropriate content';

  @override
  String get reportReasonDangerousDriving => 'Dangerous driving';

  @override
  String get reportReasonNoShow => 'Didn\'t show up';

  @override
  String get reportReasonFakeProfile => 'Fake profile';

  @override
  String get reportReasonScam => 'Scam or request for money';

  @override
  String get reportReasonOther => 'Other';

  @override
  String get reportDetailsLabel => 'Details (optional)';

  @override
  String get reportDetailsHint => 'What happened';

  @override
  String get reportSend => 'Send report';

  @override
  String get reportSent => 'Thank you. Your report has been sent.';

  @override
  String blockConfirmTitle(String name) {
    return 'Block $name?';
  }

  @override
  String get blockConfirmBody =>
      'You won\'t be able to book each other\'s rides or write to each other, and your numbers will be hidden. This person isn\'t told. You can unblock them from Profile → Settings → Blocked users.';

  @override
  String blockDone(String name) {
    return '$name is blocked.';
  }

  @override
  String get blockedUsersTitle => 'Blocked users';

  @override
  String get blockedUsersIntro =>
      'These people can\'t book your rides or write to you, and you no longer see their rides.';

  @override
  String get blockedEmptyTitle => 'Nobody is blocked';

  @override
  String get blockedEmptyBody =>
      'To block someone, use the ⋮ menu on their ride or in the conversation.';

  @override
  String blockedSince(String date) {
    return 'Blocked on $date';
  }

  @override
  String get unblockAction => 'Unblock';

  @override
  String get unblockDone => 'User unblocked.';

  @override
  String get photoTitle => 'Profile photo';

  @override
  String get photoChange => 'Choose another photo';

  @override
  String get photoRemove => 'Remove photo';

  @override
  String get photoPickFailed => 'Couldn\'t open your photos.';

  @override
  String get photoWrongType => 'Choose a JPEG, PNG or WebP photo.';

  @override
  String get photoTooBig => 'This photo is over 2 MB.';

  @override
  String get photoSaved => 'Photo saved.';

  @override
  String get photoRemoved => 'Photo removed.';

  @override
  String get bioLabel => 'About you (optional)';

  @override
  String get bioHint => 'E.g. Tunis–Sousse every week, non-smoker';

  @override
  String get carModelLabel => 'Car model (optional)';

  @override
  String get carModelHint => 'E.g. Peugeot 208';

  @override
  String get carColourLabel => 'Colour (optional)';

  @override
  String get carColourHint => 'E.g. grey';

  @override
  String get plateLabel => 'Number plate (optional)';

  @override
  String get plateHint => 'E.g. 123 TU 4567';

  @override
  String get plateHelper => 'Only shown to the passengers you accept.';

  @override
  String get demoBanner => 'Demo: data resets every night';

  @override
  String get demoUnavailable =>
      'The demo isn\'t available right now. Try again later.';

  @override
  String get demoAccountSubtitle => 'Shared demo account';

  @override
  String get demoProfileNote =>
      'Demo: photo and phone are turned off, and your changes are undone every night.';

  @override
  String get termsOfUse => 'Terms of use';

  @override
  String get privacyPolicy => 'Privacy policy';

  @override
  String get readTermsAndPrivacy => 'Read them:';

  @override
  String get editSectionPublic => 'Public profile';

  @override
  String get editSectionPublicHint => 'Seen by other signed-in users.';

  @override
  String get editSectionCar => 'Car';

  @override
  String get editSectionPrivate => 'Private contact';

  @override
  String get photoEditLabel => 'Edit photo';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsSubtitle => 'Language, privacy, help';

  @override
  String get sectionPrivacySafety => 'Privacy and safety';

  @override
  String get sectionHelp => 'Help';

  @override
  String get contactSupport => 'Contact support';

  @override
  String get contactSupportSubtitle => 'A question or a problem? Write to us';

  @override
  String get supportEmailSubject => 'SureSeat: help request';

  @override
  String supportEmailBody(String version) {
    return 'App version: $version';
  }

  @override
  String supportNoEmailApp(String email) {
    return 'No email app on this phone. Write to $email';
  }

  @override
  String get copyAction => 'Copy';

  @override
  String get supportEmailCopied => 'Address copied';

  @override
  String developedBy(String name) {
    return 'Developed by $name';
  }
}
