// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appName => 'SureSeat';

  @override
  String get findRide => 'Trouver un trajet';

  @override
  String get offerRide => 'Proposer un trajet';

  @override
  String get departure => 'Départ';

  @override
  String get selectDeparture => 'Sélectionnez votre départ';

  @override
  String get arrival => 'Arrivée';

  @override
  String get selectArrival => 'Sélectionnez votre destination';

  @override
  String get phoneNumber => 'Numéro de téléphone';

  @override
  String get phoneHint => 'Ex: 22 123 456';

  @override
  String get departureTime => 'Heure de départ';

  @override
  String get timeHint => 'Ex: 14:00';

  @override
  String get price => 'Prix';

  @override
  String get priceHint => 'Ex: 10';

  @override
  String get dailyRide => 'Trajet quotidien';

  @override
  String get dailyRideDesc => 'Ce trajet se répète chaque jour';

  @override
  String get uniqueRide => 'Trajet unique';

  @override
  String get description => 'Description (optionnel)';

  @override
  String get descriptionHint => 'Décrivez votre trajet...';

  @override
  String get publishRide => 'Publier le trajet';

  @override
  String get offerRideTitle => 'Proposer un trajet';

  @override
  String get offerRideSubtitle =>
      'Partagez votre trajet avec d\'autres voyageurs';

  @override
  String get stepRoute => 'Itinéraire';

  @override
  String get stepDetails => 'Détails';

  @override
  String get stepPublish => 'Publier';

  @override
  String get validationRequired => 'Champ requis';

  @override
  String get validationPhone =>
      'Le numéro de téléphone est requis et doit contenir 8 chiffres.';

  @override
  String get validationTime => 'Veuillez choisir une heure';

  @override
  String get gotIt => 'Compris';

  @override
  String get successTitle => 'Trajet proposé !';

  @override
  String successMessage(String depart, String arrivee) {
    return 'Votre trajet de $depart à $arrivee a été publié avec succès.';
  }

  @override
  String get filterOptions => 'Options de filtrage';

  @override
  String get time => 'Heure';

  @override
  String get all => 'Tous';

  @override
  String get morning => 'Matin';

  @override
  String get afternoon => 'Après-midi';

  @override
  String get evening => 'Soirée';

  @override
  String get applyFilters => 'Appliquer les filtres';

  @override
  String get departureCity => 'Ville de départ';

  @override
  String get arrivalCity => 'Ville d\'arrivée';

  @override
  String get filters => 'Filtres';

  @override
  String get availableRides => 'Trajets disponibles';

  @override
  String results(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count résultats',
      one: '1 résultat',
      zero: 'Aucun résultat',
    );
    return '$_temp0';
  }

  @override
  String get personalInfo => 'Informations personnelles';

  @override
  String get personalInfoDesc => 'Consultez et modifiez vos infos';

  @override
  String get history => 'Historique';

  @override
  String get historyDesc => 'Consultez vos trajets passés';

  @override
  String get messages => 'Messages';

  @override
  String get signOut => 'Se déconnecter';

  @override
  String get errorNetwork =>
      'Pas de connexion internet. Vérifiez votre réseau, puis réessayez.';

  @override
  String get errorSessionExpired => 'Votre session a expiré. Reconnectez-vous.';

  @override
  String get errorPermission =>
      'Vous n\'avez pas l\'autorisation de faire cela.';

  @override
  String get errorNotFound =>
      'Introuvable : cet élément a peut-être été supprimé.';

  @override
  String get errorDuplicate => 'Cela existe déjà.';

  @override
  String get errorValidation =>
      'Certaines informations ne sont pas valides. Vérifiez-les, puis réessayez.';

  @override
  String get errorRateLimited =>
      'Trop de tentatives. Patientez un moment, puis réessayez.';

  @override
  String get errorUnknown => 'Une erreur est survenue. Réessayez.';

  @override
  String get errorUnavailable =>
      'Ce trajet est complet ou n\'est plus disponible.';

  @override
  String get errorConflict =>
      'Cette demande a changé entre-temps. Actualisez, puis réessayez.';

  @override
  String get errorInvalidCredentials => 'E-mail ou mot de passe incorrect.';

  @override
  String get errorEmailTaken => 'Un compte existe déjà avec cet e-mail.';

  @override
  String get errorBookingDuplicate =>
      'Vous avez déjà une demande en cours pour ce trajet.';

  @override
  String get stateOfflineTitle => 'Vous êtes hors ligne';

  @override
  String get stateErrorTitle => 'Chargement impossible';

  @override
  String get stateSessionTitle => 'Session expirée';

  @override
  String get stateRetry => 'Réessayer';

  @override
  String get stateSignInAgain => 'Se reconnecter';

  @override
  String get stateLoading => 'Chargement…';

  @override
  String get dailyBadge => 'Quotidien';

  @override
  String get bookAction => 'Réserver';

  @override
  String seatsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count places',
      one: '1 place',
      zero: 'Complet',
    );
    return '$_temp0';
  }

  @override
  String routeFromTo(String from, String to) {
    return 'de $from à $to';
  }

  @override
  String get noMessagesYet => 'Aucun message';

  @override
  String youPrefix(String message) {
    return 'Vous : $message';
  }

  @override
  String get statusPending => 'En attente';

  @override
  String get statusAccepted => 'Accepté';

  @override
  String get statusRejected => 'Refusé';

  @override
  String get statusCancelled => 'Annulé';

  @override
  String get statusExpired => 'Expiré';

  @override
  String get statusCompleted => 'Trajet effectué';

  @override
  String get statusNoBooking => 'Pas de réservation';

  @override
  String get rolePassenger => 'Passager';

  @override
  String get roleDriver => 'Conducteur';

  @override
  String get today => 'Aujourd\'hui';

  @override
  String get tomorrow => 'Demain';

  @override
  String get yesterday => 'Hier';

  @override
  String priceAmount(String amount) {
    return '$amount DT';
  }

  @override
  String get inboxEmptyTitle => 'Aucune conversation';

  @override
  String get inboxEmptyBody =>
      'Écrivez à un conducteur depuis un trajet pour lui poser une question.';

  @override
  String get rideMessagesEmptyTitle => 'Aucun message pour ce trajet';

  @override
  String get rideMessagesEmptyBody =>
      'Les passagers peuvent vous écrire depuis votre annonce.';

  @override
  String get mapPickTitle => 'Choisir une position';

  @override
  String get mapPickHint => 'Appuyez sur la carte pour déplacer le marqueur.';

  @override
  String get mapPickConfirm => 'Confirmer cette position';

  @override
  String get chatPrivateTitle => 'Conversation privée';

  @override
  String chatPrivateDriver(String name) {
    return 'Écrivez à $name. Vous seuls verrez ces messages.';
  }

  @override
  String chatPrivatePassenger(String name) {
    return 'Posez votre question à $name. Vous seuls verrez ces messages.';
  }

  @override
  String get chatInputHint => 'Écrire un message…';

  @override
  String get profileUpdated => 'Profil mis à jour';

  @override
  String get editProfileSubtitle => 'Modifiez vos informations personnelles';

  @override
  String get fullNameLabel => 'Nom complet';

  @override
  String get fullNameHint => 'Prénom Nom';

  @override
  String get nameRequired => 'Le nom est requis';

  @override
  String minChars(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Minimum $count caractères',
      one: 'Minimum 1 caractère',
    );
    return '$_temp0';
  }

  @override
  String get saveChanges => 'Enregistrer les modifications';

  @override
  String get cancel => 'Annuler';

  @override
  String get loginTitle => 'Bon retour !';

  @override
  String get loginSubtitle => 'Connectez-vous à votre compte';

  @override
  String get emailLabel => 'Adresse e-mail';

  @override
  String get emailHint => 'vous@exemple.com';

  @override
  String get emailRequired => 'Veuillez saisir votre e-mail';

  @override
  String get emailInvalid => 'E-mail invalide';

  @override
  String get passwordLabel => 'Mot de passe';

  @override
  String get passwordRequired => 'Veuillez saisir votre mot de passe';

  @override
  String get signIn => 'Se connecter';

  @override
  String get orDivider => 'ou';

  @override
  String get acceptTermsRequired =>
      'Veuillez accepter les conditions d\'utilisation';

  @override
  String get registerTitle => 'Créer un compte';

  @override
  String get registerTagline => 'Rejoignez la communauté SureSeat';

  @override
  String get confirmPasswordLabel => 'Confirmer le mot de passe';

  @override
  String get passwordsDontMatch => 'Les mots de passe ne correspondent pas';

  @override
  String get acceptTermsLabel =>
      'J\'accepte les conditions d\'utilisation et la politique de confidentialité';

  @override
  String get historyEmptyTitle => 'Aucune réservation';

  @override
  String get historyEmptyBody =>
      'Vous n\'avez encore effectué aucune réservation. Trouvez un trajet et réservez votre place !';

  @override
  String get contactDriver => 'Contacter le conducteur';

  @override
  String get rideDeleted => 'Trajet supprimé avec succès';

  @override
  String get deleteRideTitle => 'Supprimer le trajet ?';

  @override
  String get deleteRideBody =>
      'Cette action est irréversible. Le trajet sera définitivement supprimé.';

  @override
  String get delete => 'Supprimer';

  @override
  String get myRidesTitle => 'Mes trajets publiés';

  @override
  String ridesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count trajets',
      one: '1 trajet',
      zero: 'Aucun trajet',
    );
    return '$_temp0';
  }

  @override
  String get myRidesEmptyTitle => 'Aucun trajet publié';

  @override
  String get myRidesEmptyBody =>
      'Vous n\'avez encore publié aucun trajet. Proposez votre premier covoiturage !';

  @override
  String get noSeatsLeft => 'Plus de places disponibles pour ce trajet.';

  @override
  String get bookingAccepted => 'Réservation acceptée !';

  @override
  String get bookingRejected => 'Réservation refusée.';

  @override
  String get requestsEmptyTitle => 'Aucune demande';

  @override
  String get requestsEmptyBody =>
      'Vous n\'avez aucune demande de réservation en attente.';

  @override
  String get requestsSubtitle => 'Gérez vos demandes de réservation';

  @override
  String get newRequest => 'Nouvelle demande';

  @override
  String requestFrom(String name) {
    return 'De $name';
  }

  @override
  String get aPassenger => 'Un passager';

  @override
  String get writeAction => 'Écrire';

  @override
  String get requestBody =>
      'Souhaite réserver une place pour votre trajet. Voulez-vous accepter cette demande ?';

  @override
  String get decline => 'Refuser';

  @override
  String get accept => 'Accepter';

  @override
  String get signOutConfirm => 'Êtes-vous sûr de vouloir vous déconnecter ?';

  @override
  String get signOutAction => 'Déconnecter';

  @override
  String get sectionAccount => 'Compte';

  @override
  String get language => 'Langue';

  @override
  String get resetFilters => 'Réinitialiser';

  @override
  String get signInToBook => 'Veuillez vous connecter pour réserver.';

  @override
  String get cannotBookOwnRide =>
      'Vous ne pouvez pas réserver votre propre trajet.';

  @override
  String get noSeatsLeftSorry =>
      'Désolé, il n\'y a plus de places disponibles.';

  @override
  String bookingRequestSent(String from, String to) {
    return 'Demande envoyée pour le trajet de $from à $to.';
  }

  @override
  String get noRidesFoundTitle => 'Aucun trajet trouvé';

  @override
  String get noRidesFoundBody =>
      'Essayez de modifier vos critères de recherche ou revenez plus tard.';

  @override
  String get clearFilters => 'Effacer les filtres';

  @override
  String get warningTitle => 'Attention';

  @override
  String get currencyUnit => 'DT';

  @override
  String get rideDateLabel => 'Date du trajet';

  @override
  String get seatsAvailableLabel => 'Places disponibles';

  @override
  String seatsAvailable(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count places disponibles',
      one: '1 place disponible',
    );
    return '$_temp0';
  }

  @override
  String get descriptionHelp =>
      'Ajoutez des précisions (ex : bagages acceptés, climatisation, point de rendez-vous précis).';

  @override
  String get back => 'Retour';

  @override
  String get continueAction => 'Continuer';

  @override
  String get showPassword => 'Afficher le mot de passe';

  @override
  String get hidePassword => 'Masquer le mot de passe';

  @override
  String get designGallery => 'Système de design';

  @override
  String get navSearch => 'Rechercher';

  @override
  String get navPublish => 'Publier';

  @override
  String get navTrips => 'Trajets';

  @override
  String get navMessages => 'Messages';

  @override
  String get navProfile => 'Profil';

  @override
  String get loginPromise => 'Partagez la route, partagez les frais';

  @override
  String languageCurrent(String language) {
    return 'Langue : $language';
  }

  @override
  String get noAccountPrompt => 'Pas encore de compte ?';

  @override
  String get createAccountAction => 'Créer un compte';

  @override
  String get haveAccountPrompt => 'Déjà un compte ?';

  @override
  String get tryDemo => 'Essayer la démo';

  @override
  String get createMyAccount => 'Créer mon compte';

  @override
  String get registerSectionYou => 'Vous';

  @override
  String get registerSectionSignIn => 'Connexion';

  @override
  String searchGreeting(String name) {
    return 'Bonjour, $name';
  }

  @override
  String get searchGreetingAlone => 'Bonjour';

  @override
  String get searchTitle => 'Où allez-vous ?';

  @override
  String get searchFrom => 'De';

  @override
  String get searchTo => 'À';

  @override
  String get searchAnyDate => 'Toutes les dates';

  @override
  String get searchAction => 'Rechercher';

  @override
  String get swapCities => 'Inverser départ et arrivée';

  @override
  String get clearDate => 'Effacer la date';

  @override
  String get anyCity => 'Toutes les villes';

  @override
  String get searchCityHint => 'Rechercher une ville';

  @override
  String get dateLabel => 'Date';

  @override
  String get pricePerSeat => 'par place';

  @override
  String rideSummary(
    String time,
    String from,
    String to,
    String price,
    String driver,
    String seats,
  ) {
    return '$time, de $from à $to, $price par place, $driver, $seats';
  }

  @override
  String get contactAction => 'Contacter';

  @override
  String get rideDetailsTitle => 'Détails du trajet';

  @override
  String get bookingRequestsTitle => 'Demandes de réservation';

  @override
  String memberSince(String date) {
    return 'Membre depuis $date';
  }

  @override
  String get sectionActivity => 'Activité';

  @override
  String get sectionPreferences => 'Préférences';

  @override
  String get sectionAbout => 'À propos';

  @override
  String statBookings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Réservations',
      one: 'Réservation',
    );
    return '$_temp0';
  }

  @override
  String get versionTitle => 'Version';

  @override
  String get licences => 'Licences';

  @override
  String get offerSuccessTrips => 'Voir mes trajets';

  @override
  String statRides(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Trajets publiés',
      one: 'Trajet publié',
    );
    return '$_temp0';
  }

  @override
  String get tripsTitle => 'Mes trajets';

  @override
  String get searchPopularRoutes => 'Trajets populaires';

  @override
  String get searchRecent => 'Recherches récentes';

  @override
  String placeGovernorate(String name) {
    return '$name (gouvernorat)';
  }

  @override
  String get placeGovernorateHint => 'Toutes les villes du gouvernorat';

  @override
  String get placeMainTowns => 'Villes principales';

  @override
  String placeNoMatch(String query) {
    return 'Aucune ville ne correspond à « $query ».';
  }

  @override
  String get filterAc => 'Climatisation';

  @override
  String get filterLuggage => 'Place pour une valise';

  @override
  String get filterTimeNeedsDate =>
      'Choisissez une date pour filtrer par heure.';

  @override
  String get filterComfort => 'Confort';

  @override
  String get resultsLoadMoreError => 'Impossible de charger la suite.';

  @override
  String get detailsMeetingPoint => 'Point de rendez-vous';

  @override
  String get detailsMeetingUnknown => 'À convenir avec le conducteur';

  @override
  String get detailsConditions => 'Conditions du trajet';

  @override
  String get detailsNoConditions => 'Le conducteur n\'a rien précisé.';

  @override
  String detailsSeats(int free, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      free,
      locale: localeName,
      other: '$free places libres sur $total',
      one: '$free place libre sur $total',
    );
    return '$_temp0';
  }

  @override
  String get detailsGone => 'Ce trajet n\'est plus disponible.';

  @override
  String get detailsCancelled => 'Trajet annulé par le conducteur.';

  @override
  String get detailsDeparted => 'Ce trajet est déjà parti.';

  @override
  String get detailsOwnRide => 'C\'est votre trajet.';

  @override
  String distanceAbout(String km) {
    return 'Environ $km km';
  }

  @override
  String get prefAc => 'Climatisation';

  @override
  String get prefNoAc => 'Sans climatisation';

  @override
  String get prefLuggageSmall => 'Petits sacs seulement';

  @override
  String get prefLuggageMedium => 'Valise moyenne';

  @override
  String get prefLuggageLarge => 'Grande valise';

  @override
  String get prefSmoking => 'Fumeurs acceptés';

  @override
  String get prefNoSmoking => 'Non-fumeur';

  @override
  String get prefPets => 'Animaux acceptés';

  @override
  String get prefNoPets => 'Pas d\'animaux';

  @override
  String get prefMaxTwoBack => 'Deux au maximum à l\'arrière';

  @override
  String get bookingSheetTitle => 'Réserver des places';

  @override
  String get bookingSeats => 'Places';

  @override
  String get bookingSeatsFewer => 'Une place de moins';

  @override
  String get bookingSeatsMore => 'Une place de plus';

  @override
  String get bookingTotal => 'Total';

  @override
  String get bookingCashReminder =>
      'Partage des frais entre particuliers : vous payez le conducteur en espèces, le jour du trajet. SureSeat ne prend aucune commission.';

  @override
  String get bookingDriverDecides =>
      'Le conducteur accepte ou refuse votre demande ; vous serez prévenu dans Mes trajets.';

  @override
  String get bookingSend => 'Envoyer la demande';

  @override
  String get placesAttribution => 'Villes : GeoNames (CC BY 4.0)';

  @override
  String resultsMore(int count) {
    return '$count+ résultats';
  }

  @override
  String detailsFull(int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'Complet ($total places)',
      one: 'Complet ($total place)',
    );
    return '$_temp0';
  }

  @override
  String get filterPickDate => 'Choisir une date';

  @override
  String get publishStepWhen => 'Date et heure';

  @override
  String get publishStepSeats => 'Places';

  @override
  String get publishStepPrice => 'Prix par place';

  @override
  String get publishStepConditions => 'Conditions';

  @override
  String get publishStepDescription => 'Un mot pour les passagers';

  @override
  String get publishStepReview => 'Vérifier et publier';

  @override
  String publishStepOf(int step, int total) {
    return 'Étape $step sur $total';
  }

  @override
  String get publishMeetingPoint => 'Point de rendez-vous (facultatif)';

  @override
  String get publishMeetingHint => 'Ex. : station de louage de Bab Saadoun';

  @override
  String get publishErrorRoute =>
      'Choisissez la ville de départ et la ville d\'arrivée.';

  @override
  String get publishErrorSameTown =>
      'Le départ et l\'arrivée doivent être différents.';

  @override
  String get publishErrorWhen => 'Choisissez le jour et l\'heure du départ.';

  @override
  String get publishErrorPast =>
      'Le départ doit être dans au moins 15 minutes.';

  @override
  String get publishOtherDay => 'Autre date';

  @override
  String get publishPickTime => 'Choisir l\'heure';

  @override
  String get publishSeatsHint => 'Combien de places proposez-vous ?';

  @override
  String publishPriceSuggested(String price) {
    return 'Prix conseillé : $price';
  }

  @override
  String publishPriceRange(String min, String max) {
    return 'Entre $min et $max : on partage les frais, on ne gagne pas d\'argent.';
  }

  @override
  String get publishPriceLower => 'Baisser le prix';

  @override
  String get publishPriceHigher => 'Augmenter le prix';

  @override
  String get publishLuggage => 'Bagages';

  @override
  String get publishDescriptionHint =>
      'Ex. : départ devant la gare, une pause à mi-chemin.';

  @override
  String get publishReviewHint =>
      'L\'heure, le prix et l\'itinéraire ne pourront plus changer après la première réservation acceptée.';

  @override
  String get publishEdit => 'Modifier';

  @override
  String get tripsUpcoming => 'À venir';

  @override
  String get tripsPast => 'Passés';

  @override
  String get rideStateCancelled => 'Annulé';

  @override
  String get rideStateDone => 'Trajet effectué';

  @override
  String get rideStateDeparted => 'En route';

  @override
  String pendingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count demandes en attente',
      one: '$count demande en attente',
    );
    return '$_temp0';
  }

  @override
  String get passengersTitle => 'Passagers';

  @override
  String get passengersEmpty => 'Pas encore de demande pour ce trajet.';

  @override
  String get cancelRideAction => 'Annuler le trajet';

  @override
  String get cancelRideTitle => 'Annuler ce trajet ?';

  @override
  String get cancelRideBody =>
      'Les passagers verront le trajet annulé, avec votre raison. Rien n\'est supprimé.';

  @override
  String get cancelBookingAction => 'Annuler ma réservation';

  @override
  String get withdrawRequestAction => 'Retirer ma demande';

  @override
  String get cancelBookingTitle => 'Annuler votre réservation ?';

  @override
  String get cancelBookingBody =>
      'Le conducteur verra votre raison. Les places reviennent au trajet.';

  @override
  String get cancelReasonRequired => 'Choisissez une raison.';

  @override
  String get reasonScheduleChange => 'Changement de programme';

  @override
  String get reasonCarBreakdown => 'Voiture en panne';

  @override
  String get reasonOtherTransport => 'J\'ai trouvé un autre moyen';

  @override
  String get reasonOther => 'Autre raison';

  @override
  String get reasonAccountDeleted => 'Compte supprimé';

  @override
  String get deletedAccount => 'Compte supprimé';

  @override
  String get chatDriverDeleted => 'Le conducteur a supprimé son compte.';

  @override
  String reasonWithDetails(String reason, String details) {
    return '$reason — $details';
  }

  @override
  String get cancelReasonOtherRequired => 'Dites pourquoi en quelques mots.';

  @override
  String get cancelReasonDetails => 'Précisez';

  @override
  String get cancelReasonDetailsOptional => 'Précisions (facultatif)';

  @override
  String get cancelKeep => 'Garder';

  @override
  String get cancelConfirm => 'Confirmer l\'annulation';

  @override
  String get rideCancelledToast => 'Trajet annulé.';

  @override
  String get bookingCancelledToast => 'Réservation annulée.';

  @override
  String get cancelledByYou => 'Annulé par vous';

  @override
  String get cancelledByDriver => 'Annulé par le conducteur';

  @override
  String get cancelledByPassenger => 'Annulé par le passager';

  @override
  String cancelReasonShown(String reason) {
    return 'Raison : $reason';
  }

  @override
  String get rideFullHint => 'Trajet complet';

  @override
  String get seatsShortHint => 'Pas assez de places libres';

  @override
  String get timelineRequested => 'Demande';

  @override
  String get timelineAccepted => 'Acceptée';

  @override
  String get timelineDone => 'Trajet effectué';

  @override
  String get phoneLabel => 'Téléphone (facultatif)';

  @override
  String get phoneHelper =>
      'Visible seulement par le conducteur qui accepte votre demande, ou par les passagers que vous acceptez.';

  @override
  String get phoneInvalid => 'Entrez un numéro de mobile tunisien (8 chiffres)';

  @override
  String get callAction => 'Appeler';

  @override
  String get whatsAppAction => 'WhatsApp';

  @override
  String get phoneOpenFailed =>
      'Aucune application de ce téléphone ne peut ouvrir ce lien.';

  @override
  String get passwordRule =>
      'Au moins 8 caractères, avec des lettres et des chiffres';

  @override
  String get adultLabel => 'J\'ai 18 ans ou plus';

  @override
  String get adultRequired =>
      'SureSeat est réservé aux personnes de 18 ans ou plus';

  @override
  String get errorWrongPassword => 'Mot de passe incorrect.';

  @override
  String get downloadMyData => 'Télécharger mes données';

  @override
  String get downloadMyDataSubtitle =>
      'Un fichier avec tout ce que SureSeat garde sur vous';

  @override
  String get deleteAccountTitle => 'Supprimer mon compte';

  @override
  String get deleteAccountIntro => 'Avant de supprimer votre compte';

  @override
  String get deleteAccountWhatGoes =>
      'Votre profil, votre numéro de téléphone, vos demandes de réservation et vos messages sont supprimés.';

  @override
  String get deleteAccountRidesCancelled =>
      'Vos trajets à venir sont annulés (vos passagers voient que le compte a été supprimé) et les places que vous avez réservées sont libérées.';

  @override
  String get deleteAccountWhatStays =>
      'Les trajets passés que vous avez conduits restent dans l\'historique de vos passagers, sans votre nom.';

  @override
  String get deleteAccountFinal =>
      'C\'est définitif : le compte ne peut pas être récupéré. Vous pouvez d\'abord télécharger vos données.';

  @override
  String get deleteAccountPasswordLabel => 'Votre mot de passe, pour confirmer';

  @override
  String get deleteAccountAction => 'Supprimer définitivement';

  @override
  String get deleteAccountConfirmTitle => 'Supprimer votre compte ?';

  @override
  String get deleteAccountConfirmBody => 'Cette action est définitive.';

  @override
  String get deleteAccountReauth =>
      'Pour votre sécurité, saisissez de nouveau votre mot de passe.';

  @override
  String get deleteAccountDone => 'Votre compte a été supprimé.';

  @override
  String get reportAction => 'Signaler';

  @override
  String get blockAction => 'Bloquer';

  @override
  String get reportTitle => 'Signaler un problème';

  @override
  String get reportMessageTitle => 'Signaler ce message';

  @override
  String get reportIntro =>
      'Votre signalement reste confidentiel. Choisissez la raison :';

  @override
  String get reportReasonSpam => 'Spam ou publicité';

  @override
  String get reportReasonHarassment => 'Harcèlement ou insultes';

  @override
  String get reportReasonInappropriate => 'Contenu inapproprié';

  @override
  String get reportReasonDangerousDriving => 'Conduite dangereuse';

  @override
  String get reportReasonNoShow => 'Absent au rendez-vous';

  @override
  String get reportReasonFakeProfile => 'Faux profil';

  @override
  String get reportReasonScam => 'Arnaque ou demande d\'argent';

  @override
  String get reportReasonOther => 'Autre';

  @override
  String get reportDetailsLabel => 'Détails (facultatif)';

  @override
  String get reportDetailsHint => 'Ce qui s\'est passé';

  @override
  String get reportSend => 'Envoyer le signalement';

  @override
  String get reportSent => 'Merci. Votre signalement a été envoyé.';

  @override
  String blockConfirmTitle(String name) {
    return 'Bloquer $name ?';
  }

  @override
  String get blockConfirmBody =>
      'Vous ne pourrez plus réserver l\'un chez l\'autre ni vous écrire, et vos numéros seront masqués. Cette personne n\'en est pas informée. Vous pouvez la débloquer depuis Profil → Paramètres → Utilisateurs bloqués.';

  @override
  String blockDone(String name) {
    return '$name est bloqué(e).';
  }

  @override
  String get blockedUsersTitle => 'Utilisateurs bloqués';

  @override
  String get blockedUsersIntro =>
      'Ces personnes ne peuvent pas réserver vos trajets ni vous écrire, et vous ne voyez plus leurs trajets.';

  @override
  String get blockedEmptyTitle => 'Personne n\'est bloqué';

  @override
  String get blockedEmptyBody =>
      'Pour bloquer quelqu\'un, utilisez le menu ⋮ sur son trajet ou dans la conversation.';

  @override
  String blockedSince(String date) {
    return 'Bloqué(e) le $date';
  }

  @override
  String get unblockAction => 'Débloquer';

  @override
  String get unblockDone => 'Utilisateur débloqué.';

  @override
  String get photoTitle => 'Photo de profil';

  @override
  String get photoChange => 'Choisir une autre photo';

  @override
  String get photoRemove => 'Supprimer la photo';

  @override
  String get photoPickFailed => 'Impossible d\'ouvrir vos photos.';

  @override
  String get photoWrongType => 'Choisissez une photo JPEG, PNG ou WebP.';

  @override
  String get photoTooBig => 'Cette photo dépasse 2 Mo.';

  @override
  String get photoSaved => 'Photo enregistrée.';

  @override
  String get photoRemoved => 'Photo supprimée.';

  @override
  String get bioLabel => 'À propos de vous (facultatif)';

  @override
  String get bioHint => 'Ex : Tunis–Sousse chaque semaine, non-fumeur';

  @override
  String get carModelLabel => 'Modèle de voiture (facultatif)';

  @override
  String get carModelHint => 'Ex : Peugeot 208';

  @override
  String get carColourLabel => 'Couleur (facultatif)';

  @override
  String get carColourHint => 'Ex : gris';

  @override
  String get plateLabel => 'Immatriculation (facultatif)';

  @override
  String get plateHint => 'Ex : 123 TU 4567';

  @override
  String get plateHelper =>
      'Visible seulement par les passagers que vous acceptez.';

  @override
  String get demoBanner => 'Démo : les données reviennent à zéro chaque nuit';

  @override
  String get demoUnavailable =>
      'La démo n\'est pas disponible pour le moment. Réessayez plus tard.';

  @override
  String get demoAccountSubtitle => 'Compte de démonstration partagé';

  @override
  String get demoProfileNote =>
      'Démo : la photo et le téléphone sont désactivés, et vos modifications disparaissent chaque nuit.';

  @override
  String get termsOfUse => 'Conditions d\'utilisation';

  @override
  String get privacyPolicy => 'Politique de confidentialité';

  @override
  String get readTermsAndPrivacy => 'Lire les textes :';

  @override
  String get editSectionPublic => 'Profil public';

  @override
  String get editSectionPublicHint =>
      'Visible par les autres utilisateurs connectés.';

  @override
  String get editSectionCar => 'Voiture';

  @override
  String get editSectionPrivate => 'Contact privé';

  @override
  String get photoEditLabel => 'Modifier la photo';

  @override
  String get settingsTitle => 'Paramètres';

  @override
  String get settingsSubtitle => 'Langue, confidentialité, aide';

  @override
  String get sectionPrivacySafety => 'Confidentialité et sécurité';

  @override
  String get sectionHelp => 'Aide';

  @override
  String get contactSupport => 'Contacter le support';

  @override
  String get contactSupportSubtitle =>
      'Une question ou un problème ? Écrivez-nous';

  @override
  String get supportEmailSubject => 'SureSeat : demande d\'aide';

  @override
  String supportEmailBody(String version) {
    return 'Version de l\'application : $version';
  }

  @override
  String supportNoEmailApp(String email) {
    return 'Aucune application d\'e-mail sur ce téléphone. Écrivez à $email';
  }

  @override
  String get copyAction => 'Copier';

  @override
  String get supportEmailCopied => 'Adresse copiée';

  @override
  String developedBy(String name) {
    return 'Développé par $name';
  }
}
