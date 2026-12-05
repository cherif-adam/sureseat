import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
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
    Locale('ar'),
    Locale('en'),
    Locale('fr'),
  ];

  /// No description provided for @appName.
  ///
  /// In fr, this message translates to:
  /// **'SureSeat'**
  String get appName;

  /// No description provided for @findRide.
  ///
  /// In fr, this message translates to:
  /// **'Trouver un trajet'**
  String get findRide;

  /// No description provided for @offerRide.
  ///
  /// In fr, this message translates to:
  /// **'Proposer un trajet'**
  String get offerRide;

  /// No description provided for @departure.
  ///
  /// In fr, this message translates to:
  /// **'Départ'**
  String get departure;

  /// No description provided for @selectDeparture.
  ///
  /// In fr, this message translates to:
  /// **'Sélectionnez votre départ'**
  String get selectDeparture;

  /// No description provided for @arrival.
  ///
  /// In fr, this message translates to:
  /// **'Arrivée'**
  String get arrival;

  /// No description provided for @selectArrival.
  ///
  /// In fr, this message translates to:
  /// **'Sélectionnez votre destination'**
  String get selectArrival;

  /// No description provided for @phoneNumber.
  ///
  /// In fr, this message translates to:
  /// **'Numéro de téléphone'**
  String get phoneNumber;

  /// No description provided for @phoneHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex: 22 123 456'**
  String get phoneHint;

  /// No description provided for @departureTime.
  ///
  /// In fr, this message translates to:
  /// **'Heure de départ'**
  String get departureTime;

  /// No description provided for @timeHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex: 14:00'**
  String get timeHint;

  /// No description provided for @price.
  ///
  /// In fr, this message translates to:
  /// **'Prix'**
  String get price;

  /// No description provided for @priceHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex: 10'**
  String get priceHint;

  /// No description provided for @dailyRide.
  ///
  /// In fr, this message translates to:
  /// **'Trajet quotidien'**
  String get dailyRide;

  /// No description provided for @dailyRideDesc.
  ///
  /// In fr, this message translates to:
  /// **'Ce trajet se répète chaque jour'**
  String get dailyRideDesc;

  /// No description provided for @uniqueRide.
  ///
  /// In fr, this message translates to:
  /// **'Trajet unique'**
  String get uniqueRide;

  /// No description provided for @description.
  ///
  /// In fr, this message translates to:
  /// **'Description (optionnel)'**
  String get description;

  /// No description provided for @descriptionHint.
  ///
  /// In fr, this message translates to:
  /// **'Décrivez votre trajet...'**
  String get descriptionHint;

  /// No description provided for @publishRide.
  ///
  /// In fr, this message translates to:
  /// **'Publier le trajet'**
  String get publishRide;

  /// No description provided for @offerRideTitle.
  ///
  /// In fr, this message translates to:
  /// **'Proposer un trajet'**
  String get offerRideTitle;

  /// No description provided for @offerRideSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Partagez votre trajet avec d\'autres voyageurs'**
  String get offerRideSubtitle;

  /// No description provided for @stepRoute.
  ///
  /// In fr, this message translates to:
  /// **'Itinéraire'**
  String get stepRoute;

  /// No description provided for @stepDetails.
  ///
  /// In fr, this message translates to:
  /// **'Détails'**
  String get stepDetails;

  /// No description provided for @stepPublish.
  ///
  /// In fr, this message translates to:
  /// **'Publier'**
  String get stepPublish;

  /// No description provided for @validationRequired.
  ///
  /// In fr, this message translates to:
  /// **'Champ requis'**
  String get validationRequired;

  /// No description provided for @validationPhone.
  ///
  /// In fr, this message translates to:
  /// **'Le numéro de téléphone est requis et doit contenir 8 chiffres.'**
  String get validationPhone;

  /// No description provided for @validationTime.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez choisir une heure'**
  String get validationTime;

  /// No description provided for @gotIt.
  ///
  /// In fr, this message translates to:
  /// **'Compris'**
  String get gotIt;

  /// No description provided for @successTitle.
  ///
  /// In fr, this message translates to:
  /// **'Trajet proposé !'**
  String get successTitle;

  /// No description provided for @successMessage.
  ///
  /// In fr, this message translates to:
  /// **'Votre trajet de {depart} à {arrivee} a été publié avec succès.'**
  String successMessage(String depart, String arrivee);

  /// No description provided for @filterOptions.
  ///
  /// In fr, this message translates to:
  /// **'Options de filtrage'**
  String get filterOptions;

  /// No description provided for @time.
  ///
  /// In fr, this message translates to:
  /// **'Heure'**
  String get time;

  /// No description provided for @all.
  ///
  /// In fr, this message translates to:
  /// **'Tous'**
  String get all;

  /// No description provided for @morning.
  ///
  /// In fr, this message translates to:
  /// **'Matin'**
  String get morning;

  /// No description provided for @afternoon.
  ///
  /// In fr, this message translates to:
  /// **'Après-midi'**
  String get afternoon;

  /// No description provided for @evening.
  ///
  /// In fr, this message translates to:
  /// **'Soirée'**
  String get evening;

  /// No description provided for @applyFilters.
  ///
  /// In fr, this message translates to:
  /// **'Appliquer les filtres'**
  String get applyFilters;

  /// No description provided for @departureCity.
  ///
  /// In fr, this message translates to:
  /// **'Ville de départ'**
  String get departureCity;

  /// No description provided for @arrivalCity.
  ///
  /// In fr, this message translates to:
  /// **'Ville d\'arrivée'**
  String get arrivalCity;

  /// No description provided for @filters.
  ///
  /// In fr, this message translates to:
  /// **'Filtres'**
  String get filters;

  /// No description provided for @availableRides.
  ///
  /// In fr, this message translates to:
  /// **'Trajets disponibles'**
  String get availableRides;

  /// No description provided for @results.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Aucun résultat} =1{1 résultat} other{{count} résultats}}'**
  String results(int count);

  /// No description provided for @personalInfo.
  ///
  /// In fr, this message translates to:
  /// **'Informations personnelles'**
  String get personalInfo;

  /// No description provided for @personalInfoDesc.
  ///
  /// In fr, this message translates to:
  /// **'Consultez et modifiez vos infos'**
  String get personalInfoDesc;

  /// No description provided for @history.
  ///
  /// In fr, this message translates to:
  /// **'Historique'**
  String get history;

  /// No description provided for @historyDesc.
  ///
  /// In fr, this message translates to:
  /// **'Consultez vos trajets passés'**
  String get historyDesc;

  /// No description provided for @messages.
  ///
  /// In fr, this message translates to:
  /// **'Messages'**
  String get messages;

  /// No description provided for @signOut.
  ///
  /// In fr, this message translates to:
  /// **'Se déconnecter'**
  String get signOut;

  /// No description provided for @errorNetwork.
  ///
  /// In fr, this message translates to:
  /// **'Pas de connexion internet. Vérifiez votre réseau, puis réessayez.'**
  String get errorNetwork;

  /// No description provided for @errorSessionExpired.
  ///
  /// In fr, this message translates to:
  /// **'Votre session a expiré. Reconnectez-vous.'**
  String get errorSessionExpired;

  /// No description provided for @errorPermission.
  ///
  /// In fr, this message translates to:
  /// **'Vous n\'avez pas l\'autorisation de faire cela.'**
  String get errorPermission;

  /// No description provided for @errorNotFound.
  ///
  /// In fr, this message translates to:
  /// **'Introuvable : cet élément a peut-être été supprimé.'**
  String get errorNotFound;

  /// No description provided for @errorDuplicate.
  ///
  /// In fr, this message translates to:
  /// **'Cela existe déjà.'**
  String get errorDuplicate;

  /// No description provided for @errorValidation.
  ///
  /// In fr, this message translates to:
  /// **'Certaines informations ne sont pas valides. Vérifiez-les, puis réessayez.'**
  String get errorValidation;

  /// No description provided for @errorRateLimited.
  ///
  /// In fr, this message translates to:
  /// **'Trop de tentatives. Patientez un moment, puis réessayez.'**
  String get errorRateLimited;

  /// No description provided for @errorUnknown.
  ///
  /// In fr, this message translates to:
  /// **'Une erreur est survenue. Réessayez.'**
  String get errorUnknown;

  /// No description provided for @errorUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Ce trajet est complet ou n\'est plus disponible.'**
  String get errorUnavailable;

  /// No description provided for @errorConflict.
  ///
  /// In fr, this message translates to:
  /// **'Cette demande a changé entre-temps. Actualisez, puis réessayez.'**
  String get errorConflict;

  /// No description provided for @errorInvalidCredentials.
  ///
  /// In fr, this message translates to:
  /// **'E-mail ou mot de passe incorrect.'**
  String get errorInvalidCredentials;

  /// No description provided for @errorEmailTaken.
  ///
  /// In fr, this message translates to:
  /// **'Un compte existe déjà avec cet e-mail.'**
  String get errorEmailTaken;

  /// No description provided for @errorBookingDuplicate.
  ///
  /// In fr, this message translates to:
  /// **'Vous avez déjà une demande en cours pour ce trajet.'**
  String get errorBookingDuplicate;

  /// No description provided for @stateOfflineTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vous êtes hors ligne'**
  String get stateOfflineTitle;

  /// No description provided for @stateErrorTitle.
  ///
  /// In fr, this message translates to:
  /// **'Chargement impossible'**
  String get stateErrorTitle;

  /// No description provided for @stateSessionTitle.
  ///
  /// In fr, this message translates to:
  /// **'Session expirée'**
  String get stateSessionTitle;

  /// No description provided for @stateRetry.
  ///
  /// In fr, this message translates to:
  /// **'Réessayer'**
  String get stateRetry;

  /// No description provided for @stateSignInAgain.
  ///
  /// In fr, this message translates to:
  /// **'Se reconnecter'**
  String get stateSignInAgain;

  /// No description provided for @stateLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement…'**
  String get stateLoading;

  /// No description provided for @dailyBadge.
  ///
  /// In fr, this message translates to:
  /// **'Quotidien'**
  String get dailyBadge;

  /// No description provided for @bookAction.
  ///
  /// In fr, this message translates to:
  /// **'Réserver'**
  String get bookAction;

  /// No description provided for @seatsLeft.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Complet} =1{1 place} other{{count} places}}'**
  String seatsLeft(int count);

  /// No description provided for @routeFromTo.
  ///
  /// In fr, this message translates to:
  /// **'de {from} à {to}'**
  String routeFromTo(String from, String to);

  /// No description provided for @noMessagesYet.
  ///
  /// In fr, this message translates to:
  /// **'Aucun message'**
  String get noMessagesYet;

  /// No description provided for @youPrefix.
  ///
  /// In fr, this message translates to:
  /// **'Vous : {message}'**
  String youPrefix(String message);

  /// No description provided for @statusPending.
  ///
  /// In fr, this message translates to:
  /// **'En attente'**
  String get statusPending;

  /// No description provided for @statusAccepted.
  ///
  /// In fr, this message translates to:
  /// **'Accepté'**
  String get statusAccepted;

  /// No description provided for @statusRejected.
  ///
  /// In fr, this message translates to:
  /// **'Refusé'**
  String get statusRejected;

  /// No description provided for @statusCancelled.
  ///
  /// In fr, this message translates to:
  /// **'Annulé'**
  String get statusCancelled;

  /// No description provided for @statusExpired.
  ///
  /// In fr, this message translates to:
  /// **'Expiré'**
  String get statusExpired;

  /// No description provided for @statusCompleted.
  ///
  /// In fr, this message translates to:
  /// **'Trajet effectué'**
  String get statusCompleted;

  /// No description provided for @statusNoBooking.
  ///
  /// In fr, this message translates to:
  /// **'Pas de réservation'**
  String get statusNoBooking;

  /// No description provided for @rolePassenger.
  ///
  /// In fr, this message translates to:
  /// **'Passager'**
  String get rolePassenger;

  /// No description provided for @roleDriver.
  ///
  /// In fr, this message translates to:
  /// **'Conducteur'**
  String get roleDriver;

  /// No description provided for @today.
  ///
  /// In fr, this message translates to:
  /// **'Aujourd\'hui'**
  String get today;

  /// No description provided for @tomorrow.
  ///
  /// In fr, this message translates to:
  /// **'Demain'**
  String get tomorrow;

  /// No description provided for @yesterday.
  ///
  /// In fr, this message translates to:
  /// **'Hier'**
  String get yesterday;

  /// No description provided for @priceAmount.
  ///
  /// In fr, this message translates to:
  /// **'{amount} DT'**
  String priceAmount(String amount);

  /// No description provided for @inboxEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucune conversation'**
  String get inboxEmptyTitle;

  /// No description provided for @inboxEmptyBody.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez à un conducteur depuis un trajet pour lui poser une question.'**
  String get inboxEmptyBody;

  /// No description provided for @rideMessagesEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun message pour ce trajet'**
  String get rideMessagesEmptyTitle;

  /// No description provided for @rideMessagesEmptyBody.
  ///
  /// In fr, this message translates to:
  /// **'Les passagers peuvent vous écrire depuis votre annonce.'**
  String get rideMessagesEmptyBody;

  /// No description provided for @mapPickTitle.
  ///
  /// In fr, this message translates to:
  /// **'Choisir une position'**
  String get mapPickTitle;

  /// No description provided for @mapPickHint.
  ///
  /// In fr, this message translates to:
  /// **'Appuyez sur la carte pour déplacer le marqueur.'**
  String get mapPickHint;

  /// No description provided for @mapPickConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer cette position'**
  String get mapPickConfirm;

  /// No description provided for @chatPrivateTitle.
  ///
  /// In fr, this message translates to:
  /// **'Conversation privée'**
  String get chatPrivateTitle;

  /// No description provided for @chatPrivateDriver.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez à {name}. Vous seuls verrez ces messages.'**
  String chatPrivateDriver(String name);

  /// No description provided for @chatPrivatePassenger.
  ///
  /// In fr, this message translates to:
  /// **'Posez votre question à {name}. Vous seuls verrez ces messages.'**
  String chatPrivatePassenger(String name);

  /// No description provided for @chatInputHint.
  ///
  /// In fr, this message translates to:
  /// **'Écrire un message…'**
  String get chatInputHint;

  /// No description provided for @profileUpdated.
  ///
  /// In fr, this message translates to:
  /// **'Profil mis à jour'**
  String get profileUpdated;

  /// No description provided for @editProfileSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Modifiez vos informations personnelles'**
  String get editProfileSubtitle;

  /// No description provided for @fullNameLabel.
  ///
  /// In fr, this message translates to:
  /// **'Nom complet'**
  String get fullNameLabel;

  /// No description provided for @fullNameHint.
  ///
  /// In fr, this message translates to:
  /// **'Prénom Nom'**
  String get fullNameHint;

  /// No description provided for @nameRequired.
  ///
  /// In fr, this message translates to:
  /// **'Le nom est requis'**
  String get nameRequired;

  /// No description provided for @minChars.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{Minimum 1 caractère} other{Minimum {count} caractères}}'**
  String minChars(int count);

  /// No description provided for @saveChanges.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer les modifications'**
  String get saveChanges;

  /// No description provided for @cancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get cancel;

  /// No description provided for @loginTitle.
  ///
  /// In fr, this message translates to:
  /// **'Bon retour !'**
  String get loginTitle;

  /// No description provided for @loginSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Connectez-vous à votre compte'**
  String get loginSubtitle;

  /// No description provided for @emailLabel.
  ///
  /// In fr, this message translates to:
  /// **'Adresse e-mail'**
  String get emailLabel;

  /// No description provided for @emailHint.
  ///
  /// In fr, this message translates to:
  /// **'vous@exemple.com'**
  String get emailHint;

  /// No description provided for @emailRequired.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez saisir votre e-mail'**
  String get emailRequired;

  /// No description provided for @emailInvalid.
  ///
  /// In fr, this message translates to:
  /// **'E-mail invalide'**
  String get emailInvalid;

  /// No description provided for @passwordLabel.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe'**
  String get passwordLabel;

  /// No description provided for @passwordRequired.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez saisir votre mot de passe'**
  String get passwordRequired;

  /// No description provided for @signIn.
  ///
  /// In fr, this message translates to:
  /// **'Se connecter'**
  String get signIn;

  /// No description provided for @orDivider.
  ///
  /// In fr, this message translates to:
  /// **'ou'**
  String get orDivider;

  /// No description provided for @acceptTermsRequired.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez accepter les conditions d\'utilisation'**
  String get acceptTermsRequired;

  /// No description provided for @registerTitle.
  ///
  /// In fr, this message translates to:
  /// **'Créer un compte'**
  String get registerTitle;

  /// No description provided for @registerTagline.
  ///
  /// In fr, this message translates to:
  /// **'Rejoignez la communauté SureSeat'**
  String get registerTagline;

  /// No description provided for @confirmPasswordLabel.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer le mot de passe'**
  String get confirmPasswordLabel;

  /// No description provided for @passwordsDontMatch.
  ///
  /// In fr, this message translates to:
  /// **'Les mots de passe ne correspondent pas'**
  String get passwordsDontMatch;

  /// No description provided for @acceptTermsLabel.
  ///
  /// In fr, this message translates to:
  /// **'J\'accepte les conditions d\'utilisation et la politique de confidentialité'**
  String get acceptTermsLabel;

  /// No description provided for @historyEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucune réservation'**
  String get historyEmptyTitle;

  /// No description provided for @historyEmptyBody.
  ///
  /// In fr, this message translates to:
  /// **'Vous n\'avez encore effectué aucune réservation. Trouvez un trajet et réservez votre place !'**
  String get historyEmptyBody;

  /// No description provided for @contactDriver.
  ///
  /// In fr, this message translates to:
  /// **'Contacter le conducteur'**
  String get contactDriver;

  /// No description provided for @rideDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Trajet supprimé avec succès'**
  String get rideDeleted;

  /// No description provided for @deleteRideTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer le trajet ?'**
  String get deleteRideTitle;

  /// No description provided for @deleteRideBody.
  ///
  /// In fr, this message translates to:
  /// **'Cette action est irréversible. Le trajet sera définitivement supprimé.'**
  String get deleteRideBody;

  /// No description provided for @delete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer'**
  String get delete;

  /// No description provided for @myRidesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mes trajets publiés'**
  String get myRidesTitle;

  /// No description provided for @ridesCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Aucun trajet} =1{1 trajet} other{{count} trajets}}'**
  String ridesCount(int count);

  /// No description provided for @myRidesEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun trajet publié'**
  String get myRidesEmptyTitle;

  /// No description provided for @myRidesEmptyBody.
  ///
  /// In fr, this message translates to:
  /// **'Vous n\'avez encore publié aucun trajet. Proposez votre premier covoiturage !'**
  String get myRidesEmptyBody;

  /// No description provided for @noSeatsLeft.
  ///
  /// In fr, this message translates to:
  /// **'Plus de places disponibles pour ce trajet.'**
  String get noSeatsLeft;

  /// No description provided for @bookingAccepted.
  ///
  /// In fr, this message translates to:
  /// **'Réservation acceptée !'**
  String get bookingAccepted;

  /// No description provided for @bookingRejected.
  ///
  /// In fr, this message translates to:
  /// **'Réservation refusée.'**
  String get bookingRejected;

  /// No description provided for @requestsEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucune demande'**
  String get requestsEmptyTitle;

  /// No description provided for @requestsEmptyBody.
  ///
  /// In fr, this message translates to:
  /// **'Vous n\'avez aucune demande de réservation en attente.'**
  String get requestsEmptyBody;

  /// No description provided for @requestsSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Gérez vos demandes de réservation'**
  String get requestsSubtitle;

  /// No description provided for @newRequest.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle demande'**
  String get newRequest;

  /// No description provided for @requestFrom.
  ///
  /// In fr, this message translates to:
  /// **'De {name}'**
  String requestFrom(String name);

  /// No description provided for @aPassenger.
  ///
  /// In fr, this message translates to:
  /// **'Un passager'**
  String get aPassenger;

  /// No description provided for @writeAction.
  ///
  /// In fr, this message translates to:
  /// **'Écrire'**
  String get writeAction;

  /// No description provided for @requestBody.
  ///
  /// In fr, this message translates to:
  /// **'Souhaite réserver une place pour votre trajet. Voulez-vous accepter cette demande ?'**
  String get requestBody;

  /// No description provided for @decline.
  ///
  /// In fr, this message translates to:
  /// **'Refuser'**
  String get decline;

  /// No description provided for @accept.
  ///
  /// In fr, this message translates to:
  /// **'Accepter'**
  String get accept;

  /// No description provided for @signOutConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Êtes-vous sûr de vouloir vous déconnecter ?'**
  String get signOutConfirm;

  /// No description provided for @signOutAction.
  ///
  /// In fr, this message translates to:
  /// **'Déconnecter'**
  String get signOutAction;

  /// No description provided for @sectionAccount.
  ///
  /// In fr, this message translates to:
  /// **'Compte'**
  String get sectionAccount;

  /// No description provided for @language.
  ///
  /// In fr, this message translates to:
  /// **'Langue'**
  String get language;

  /// No description provided for @resetFilters.
  ///
  /// In fr, this message translates to:
  /// **'Réinitialiser'**
  String get resetFilters;

  /// No description provided for @signInToBook.
  ///
  /// In fr, this message translates to:
  /// **'Veuillez vous connecter pour réserver.'**
  String get signInToBook;

  /// No description provided for @cannotBookOwnRide.
  ///
  /// In fr, this message translates to:
  /// **'Vous ne pouvez pas réserver votre propre trajet.'**
  String get cannotBookOwnRide;

  /// No description provided for @noSeatsLeftSorry.
  ///
  /// In fr, this message translates to:
  /// **'Désolé, il n\'y a plus de places disponibles.'**
  String get noSeatsLeftSorry;

  /// No description provided for @bookingRequestSent.
  ///
  /// In fr, this message translates to:
  /// **'Demande envoyée pour le trajet de {from} à {to}.'**
  String bookingRequestSent(String from, String to);

  /// No description provided for @noRidesFoundTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun trajet trouvé'**
  String get noRidesFoundTitle;

  /// No description provided for @noRidesFoundBody.
  ///
  /// In fr, this message translates to:
  /// **'Essayez de modifier vos critères de recherche ou revenez plus tard.'**
  String get noRidesFoundBody;

  /// No description provided for @clearFilters.
  ///
  /// In fr, this message translates to:
  /// **'Effacer les filtres'**
  String get clearFilters;

  /// No description provided for @warningTitle.
  ///
  /// In fr, this message translates to:
  /// **'Attention'**
  String get warningTitle;

  /// No description provided for @currencyUnit.
  ///
  /// In fr, this message translates to:
  /// **'DT'**
  String get currencyUnit;

  /// No description provided for @rideDateLabel.
  ///
  /// In fr, this message translates to:
  /// **'Date du trajet'**
  String get rideDateLabel;

  /// No description provided for @seatsAvailableLabel.
  ///
  /// In fr, this message translates to:
  /// **'Places disponibles'**
  String get seatsAvailableLabel;

  /// No description provided for @seatsAvailable.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 place disponible} other{{count} places disponibles}}'**
  String seatsAvailable(int count);

  /// No description provided for @descriptionHelp.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez des précisions (ex : bagages acceptés, climatisation, point de rendez-vous précis).'**
  String get descriptionHelp;

  /// No description provided for @back.
  ///
  /// In fr, this message translates to:
  /// **'Retour'**
  String get back;

  /// No description provided for @continueAction.
  ///
  /// In fr, this message translates to:
  /// **'Continuer'**
  String get continueAction;

  /// No description provided for @showPassword.
  ///
  /// In fr, this message translates to:
  /// **'Afficher le mot de passe'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In fr, this message translates to:
  /// **'Masquer le mot de passe'**
  String get hidePassword;

  /// Debug builds only: opens the design-system gallery from Profile.
  ///
  /// In fr, this message translates to:
  /// **'Système de design'**
  String get designGallery;

  /// No description provided for @navSearch.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher'**
  String get navSearch;

  /// No description provided for @navPublish.
  ///
  /// In fr, this message translates to:
  /// **'Publier'**
  String get navPublish;

  /// No description provided for @navTrips.
  ///
  /// In fr, this message translates to:
  /// **'Trajets'**
  String get navTrips;

  /// No description provided for @navMessages.
  ///
  /// In fr, this message translates to:
  /// **'Messages'**
  String get navMessages;

  /// No description provided for @navProfile.
  ///
  /// In fr, this message translates to:
  /// **'Profil'**
  String get navProfile;

  /// No description provided for @loginPromise.
  ///
  /// In fr, this message translates to:
  /// **'Partagez la route, partagez les frais'**
  String get loginPromise;

  /// No description provided for @languageCurrent.
  ///
  /// In fr, this message translates to:
  /// **'Langue : {language}'**
  String languageCurrent(String language);

  /// No description provided for @noAccountPrompt.
  ///
  /// In fr, this message translates to:
  /// **'Pas encore de compte ?'**
  String get noAccountPrompt;

  /// No description provided for @createAccountAction.
  ///
  /// In fr, this message translates to:
  /// **'Créer un compte'**
  String get createAccountAction;

  /// No description provided for @haveAccountPrompt.
  ///
  /// In fr, this message translates to:
  /// **'Déjà un compte ?'**
  String get haveAccountPrompt;

  /// No description provided for @tryDemo.
  ///
  /// In fr, this message translates to:
  /// **'Essayer la démo'**
  String get tryDemo;

  /// No description provided for @createMyAccount.
  ///
  /// In fr, this message translates to:
  /// **'Créer mon compte'**
  String get createMyAccount;

  /// No description provided for @registerSectionYou.
  ///
  /// In fr, this message translates to:
  /// **'Vous'**
  String get registerSectionYou;

  /// No description provided for @registerSectionSignIn.
  ///
  /// In fr, this message translates to:
  /// **'Connexion'**
  String get registerSectionSignIn;

  /// No description provided for @searchGreeting.
  ///
  /// In fr, this message translates to:
  /// **'Bonjour, {name}'**
  String searchGreeting(String name);

  /// No description provided for @searchGreetingAlone.
  ///
  /// In fr, this message translates to:
  /// **'Bonjour'**
  String get searchGreetingAlone;

  /// No description provided for @searchTitle.
  ///
  /// In fr, this message translates to:
  /// **'Où allez-vous ?'**
  String get searchTitle;

  /// No description provided for @searchFrom.
  ///
  /// In fr, this message translates to:
  /// **'De'**
  String get searchFrom;

  /// No description provided for @searchTo.
  ///
  /// In fr, this message translates to:
  /// **'À'**
  String get searchTo;

  /// No description provided for @searchAnyDate.
  ///
  /// In fr, this message translates to:
  /// **'Toutes les dates'**
  String get searchAnyDate;

  /// No description provided for @searchAction.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher'**
  String get searchAction;

  /// No description provided for @swapCities.
  ///
  /// In fr, this message translates to:
  /// **'Inverser départ et arrivée'**
  String get swapCities;

  /// No description provided for @clearDate.
  ///
  /// In fr, this message translates to:
  /// **'Effacer la date'**
  String get clearDate;

  /// No description provided for @anyCity.
  ///
  /// In fr, this message translates to:
  /// **'Toutes les villes'**
  String get anyCity;

  /// No description provided for @searchCityHint.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher une ville'**
  String get searchCityHint;

  /// No description provided for @dateLabel.
  ///
  /// In fr, this message translates to:
  /// **'Date'**
  String get dateLabel;

  /// No description provided for @pricePerSeat.
  ///
  /// In fr, this message translates to:
  /// **'par place'**
  String get pricePerSeat;

  /// No description provided for @rideSummary.
  ///
  /// In fr, this message translates to:
  /// **'{time}, de {from} à {to}, {price} par place, {driver}, {seats}'**
  String rideSummary(
    String time,
    String from,
    String to,
    String price,
    String driver,
    String seats,
  );

  /// No description provided for @contactAction.
  ///
  /// In fr, this message translates to:
  /// **'Contacter'**
  String get contactAction;

  /// No description provided for @rideDetailsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Détails du trajet'**
  String get rideDetailsTitle;

  /// No description provided for @bookingRequestsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Demandes de réservation'**
  String get bookingRequestsTitle;

  /// No description provided for @memberSince.
  ///
  /// In fr, this message translates to:
  /// **'Membre depuis {date}'**
  String memberSince(String date);

  /// No description provided for @sectionActivity.
  ///
  /// In fr, this message translates to:
  /// **'Activité'**
  String get sectionActivity;

  /// No description provided for @sectionPreferences.
  ///
  /// In fr, this message translates to:
  /// **'Préférences'**
  String get sectionPreferences;

  /// No description provided for @sectionAbout.
  ///
  /// In fr, this message translates to:
  /// **'À propos'**
  String get sectionAbout;

  /// No description provided for @statBookings.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{Réservation} other{Réservations}}'**
  String statBookings(int count);

  /// No description provided for @versionTitle.
  ///
  /// In fr, this message translates to:
  /// **'Version'**
  String get versionTitle;

  /// No description provided for @licences.
  ///
  /// In fr, this message translates to:
  /// **'Licences'**
  String get licences;

  /// No description provided for @offerSuccessTrips.
  ///
  /// In fr, this message translates to:
  /// **'Voir mes trajets'**
  String get offerSuccessTrips;

  /// No description provided for @statRides.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{Trajet publié} other{Trajets publiés}}'**
  String statRides(int count);

  /// No description provided for @tripsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Mes trajets'**
  String get tripsTitle;

  /// No description provided for @searchPopularRoutes.
  ///
  /// In fr, this message translates to:
  /// **'Trajets populaires'**
  String get searchPopularRoutes;

  /// No description provided for @searchRecent.
  ///
  /// In fr, this message translates to:
  /// **'Recherches récentes'**
  String get searchRecent;

  /// No description provided for @placeGovernorate.
  ///
  /// In fr, this message translates to:
  /// **'{name} (gouvernorat)'**
  String placeGovernorate(String name);

  /// No description provided for @placeGovernorateHint.
  ///
  /// In fr, this message translates to:
  /// **'Toutes les villes du gouvernorat'**
  String get placeGovernorateHint;

  /// No description provided for @placeMainTowns.
  ///
  /// In fr, this message translates to:
  /// **'Villes principales'**
  String get placeMainTowns;

  /// No description provided for @placeNoMatch.
  ///
  /// In fr, this message translates to:
  /// **'Aucune ville ne correspond à « {query} ».'**
  String placeNoMatch(String query);

  /// No description provided for @filterAc.
  ///
  /// In fr, this message translates to:
  /// **'Climatisation'**
  String get filterAc;

  /// No description provided for @filterLuggage.
  ///
  /// In fr, this message translates to:
  /// **'Place pour une valise'**
  String get filterLuggage;

  /// No description provided for @filterTimeNeedsDate.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez une date pour filtrer par heure.'**
  String get filterTimeNeedsDate;

  /// No description provided for @filterComfort.
  ///
  /// In fr, this message translates to:
  /// **'Confort'**
  String get filterComfort;

  /// No description provided for @resultsLoadMoreError.
  ///
  /// In fr, this message translates to:
  /// **'Impossible de charger la suite.'**
  String get resultsLoadMoreError;

  /// No description provided for @detailsMeetingPoint.
  ///
  /// In fr, this message translates to:
  /// **'Point de rendez-vous'**
  String get detailsMeetingPoint;

  /// No description provided for @detailsMeetingUnknown.
  ///
  /// In fr, this message translates to:
  /// **'À convenir avec le conducteur'**
  String get detailsMeetingUnknown;

  /// No description provided for @detailsConditions.
  ///
  /// In fr, this message translates to:
  /// **'Conditions du trajet'**
  String get detailsConditions;

  /// No description provided for @detailsNoConditions.
  ///
  /// In fr, this message translates to:
  /// **'Le conducteur n\'a rien précisé.'**
  String get detailsNoConditions;

  /// No description provided for @detailsSeats.
  ///
  /// In fr, this message translates to:
  /// **'{free, plural, one{{free} place libre sur {total}} other{{free} places libres sur {total}}}'**
  String detailsSeats(int free, int total);

  /// No description provided for @detailsGone.
  ///
  /// In fr, this message translates to:
  /// **'Ce trajet n\'est plus disponible.'**
  String get detailsGone;

  /// No description provided for @detailsCancelled.
  ///
  /// In fr, this message translates to:
  /// **'Trajet annulé par le conducteur.'**
  String get detailsCancelled;

  /// No description provided for @detailsDeparted.
  ///
  /// In fr, this message translates to:
  /// **'Ce trajet est déjà parti.'**
  String get detailsDeparted;

  /// No description provided for @detailsOwnRide.
  ///
  /// In fr, this message translates to:
  /// **'C\'est votre trajet.'**
  String get detailsOwnRide;

  /// No description provided for @distanceAbout.
  ///
  /// In fr, this message translates to:
  /// **'Environ {km} km'**
  String distanceAbout(String km);

  /// No description provided for @prefAc.
  ///
  /// In fr, this message translates to:
  /// **'Climatisation'**
  String get prefAc;

  /// No description provided for @prefNoAc.
  ///
  /// In fr, this message translates to:
  /// **'Sans climatisation'**
  String get prefNoAc;

  /// No description provided for @prefLuggageSmall.
  ///
  /// In fr, this message translates to:
  /// **'Petits sacs seulement'**
  String get prefLuggageSmall;

  /// No description provided for @prefLuggageMedium.
  ///
  /// In fr, this message translates to:
  /// **'Valise moyenne'**
  String get prefLuggageMedium;

  /// No description provided for @prefLuggageLarge.
  ///
  /// In fr, this message translates to:
  /// **'Grande valise'**
  String get prefLuggageLarge;

  /// No description provided for @prefSmoking.
  ///
  /// In fr, this message translates to:
  /// **'Fumeurs acceptés'**
  String get prefSmoking;

  /// No description provided for @prefNoSmoking.
  ///
  /// In fr, this message translates to:
  /// **'Non-fumeur'**
  String get prefNoSmoking;

  /// No description provided for @prefPets.
  ///
  /// In fr, this message translates to:
  /// **'Animaux acceptés'**
  String get prefPets;

  /// No description provided for @prefNoPets.
  ///
  /// In fr, this message translates to:
  /// **'Pas d\'animaux'**
  String get prefNoPets;

  /// No description provided for @prefMaxTwoBack.
  ///
  /// In fr, this message translates to:
  /// **'Deux au maximum à l\'arrière'**
  String get prefMaxTwoBack;

  /// No description provided for @bookingSheetTitle.
  ///
  /// In fr, this message translates to:
  /// **'Réserver des places'**
  String get bookingSheetTitle;

  /// No description provided for @bookingSeats.
  ///
  /// In fr, this message translates to:
  /// **'Places'**
  String get bookingSeats;

  /// No description provided for @bookingSeatsFewer.
  ///
  /// In fr, this message translates to:
  /// **'Une place de moins'**
  String get bookingSeatsFewer;

  /// No description provided for @bookingSeatsMore.
  ///
  /// In fr, this message translates to:
  /// **'Une place de plus'**
  String get bookingSeatsMore;

  /// No description provided for @bookingTotal.
  ///
  /// In fr, this message translates to:
  /// **'Total'**
  String get bookingTotal;

  /// No description provided for @bookingCashReminder.
  ///
  /// In fr, this message translates to:
  /// **'Partage des frais entre particuliers : vous payez le conducteur en espèces, le jour du trajet. SureSeat ne prend aucune commission.'**
  String get bookingCashReminder;

  /// No description provided for @bookingDriverDecides.
  ///
  /// In fr, this message translates to:
  /// **'Le conducteur accepte ou refuse votre demande ; vous serez prévenu dans Mes trajets.'**
  String get bookingDriverDecides;

  /// No description provided for @bookingSend.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer la demande'**
  String get bookingSend;

  /// No description provided for @placesAttribution.
  ///
  /// In fr, this message translates to:
  /// **'Villes : GeoNames (CC BY 4.0)'**
  String get placesAttribution;

  /// No description provided for @resultsMore.
  ///
  /// In fr, this message translates to:
  /// **'{count}+ résultats'**
  String resultsMore(int count);

  /// No description provided for @detailsFull.
  ///
  /// In fr, this message translates to:
  /// **'{total, plural, one{Complet ({total} place)} other{Complet ({total} places)}}'**
  String detailsFull(int total);

  /// No description provided for @filterPickDate.
  ///
  /// In fr, this message translates to:
  /// **'Choisir une date'**
  String get filterPickDate;

  /// No description provided for @publishStepWhen.
  ///
  /// In fr, this message translates to:
  /// **'Date et heure'**
  String get publishStepWhen;

  /// No description provided for @publishStepSeats.
  ///
  /// In fr, this message translates to:
  /// **'Places'**
  String get publishStepSeats;

  /// No description provided for @publishStepPrice.
  ///
  /// In fr, this message translates to:
  /// **'Prix par place'**
  String get publishStepPrice;

  /// No description provided for @publishStepConditions.
  ///
  /// In fr, this message translates to:
  /// **'Conditions'**
  String get publishStepConditions;

  /// No description provided for @publishStepDescription.
  ///
  /// In fr, this message translates to:
  /// **'Un mot pour les passagers'**
  String get publishStepDescription;

  /// No description provided for @publishStepReview.
  ///
  /// In fr, this message translates to:
  /// **'Vérifier et publier'**
  String get publishStepReview;

  /// No description provided for @publishStepOf.
  ///
  /// In fr, this message translates to:
  /// **'Étape {step} sur {total}'**
  String publishStepOf(int step, int total);

  /// No description provided for @publishMeetingPoint.
  ///
  /// In fr, this message translates to:
  /// **'Point de rendez-vous (facultatif)'**
  String get publishMeetingPoint;

  /// No description provided for @publishMeetingHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex. : station de louage de Bab Saadoun'**
  String get publishMeetingHint;

  /// No description provided for @publishErrorRoute.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez la ville de départ et la ville d\'arrivée.'**
  String get publishErrorRoute;

  /// No description provided for @publishErrorSameTown.
  ///
  /// In fr, this message translates to:
  /// **'Le départ et l\'arrivée doivent être différents.'**
  String get publishErrorSameTown;

  /// No description provided for @publishErrorWhen.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez le jour et l\'heure du départ.'**
  String get publishErrorWhen;

  /// No description provided for @publishErrorPast.
  ///
  /// In fr, this message translates to:
  /// **'Le départ doit être dans au moins 15 minutes.'**
  String get publishErrorPast;

  /// No description provided for @publishOtherDay.
  ///
  /// In fr, this message translates to:
  /// **'Autre date'**
  String get publishOtherDay;

  /// No description provided for @publishPickTime.
  ///
  /// In fr, this message translates to:
  /// **'Choisir l\'heure'**
  String get publishPickTime;

  /// No description provided for @publishSeatsHint.
  ///
  /// In fr, this message translates to:
  /// **'Combien de places proposez-vous ?'**
  String get publishSeatsHint;

  /// No description provided for @publishPriceSuggested.
  ///
  /// In fr, this message translates to:
  /// **'Prix conseillé : {price}'**
  String publishPriceSuggested(String price);

  /// No description provided for @publishPriceRange.
  ///
  /// In fr, this message translates to:
  /// **'Entre {min} et {max} : on partage les frais, on ne gagne pas d\'argent.'**
  String publishPriceRange(String min, String max);

  /// No description provided for @publishPriceLower.
  ///
  /// In fr, this message translates to:
  /// **'Baisser le prix'**
  String get publishPriceLower;

  /// No description provided for @publishPriceHigher.
  ///
  /// In fr, this message translates to:
  /// **'Augmenter le prix'**
  String get publishPriceHigher;

  /// No description provided for @publishLuggage.
  ///
  /// In fr, this message translates to:
  /// **'Bagages'**
  String get publishLuggage;

  /// No description provided for @publishDescriptionHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex. : départ devant la gare, une pause à mi-chemin.'**
  String get publishDescriptionHint;

  /// No description provided for @publishReviewHint.
  ///
  /// In fr, this message translates to:
  /// **'L\'heure, le prix et l\'itinéraire ne pourront plus changer après la première réservation acceptée.'**
  String get publishReviewHint;

  /// No description provided for @publishEdit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get publishEdit;

  /// No description provided for @tripsUpcoming.
  ///
  /// In fr, this message translates to:
  /// **'À venir'**
  String get tripsUpcoming;

  /// No description provided for @tripsPast.
  ///
  /// In fr, this message translates to:
  /// **'Passés'**
  String get tripsPast;

  /// No description provided for @rideStateCancelled.
  ///
  /// In fr, this message translates to:
  /// **'Annulé'**
  String get rideStateCancelled;

  /// No description provided for @rideStateDone.
  ///
  /// In fr, this message translates to:
  /// **'Trajet effectué'**
  String get rideStateDone;

  /// No description provided for @rideStateDeparted.
  ///
  /// In fr, this message translates to:
  /// **'En route'**
  String get rideStateDeparted;

  /// No description provided for @pendingCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, one{{count} demande en attente} other{{count} demandes en attente}}'**
  String pendingCount(int count);

  /// No description provided for @passengersTitle.
  ///
  /// In fr, this message translates to:
  /// **'Passagers'**
  String get passengersTitle;

  /// No description provided for @passengersEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Pas encore de demande pour ce trajet.'**
  String get passengersEmpty;

  /// No description provided for @cancelRideAction.
  ///
  /// In fr, this message translates to:
  /// **'Annuler le trajet'**
  String get cancelRideAction;

  /// No description provided for @cancelRideTitle.
  ///
  /// In fr, this message translates to:
  /// **'Annuler ce trajet ?'**
  String get cancelRideTitle;

  /// No description provided for @cancelRideBody.
  ///
  /// In fr, this message translates to:
  /// **'Les passagers verront le trajet annulé, avec votre raison. Rien n\'est supprimé.'**
  String get cancelRideBody;

  /// No description provided for @cancelBookingAction.
  ///
  /// In fr, this message translates to:
  /// **'Annuler ma réservation'**
  String get cancelBookingAction;

  /// No description provided for @withdrawRequestAction.
  ///
  /// In fr, this message translates to:
  /// **'Retirer ma demande'**
  String get withdrawRequestAction;

  /// No description provided for @cancelBookingTitle.
  ///
  /// In fr, this message translates to:
  /// **'Annuler votre réservation ?'**
  String get cancelBookingTitle;

  /// No description provided for @cancelBookingBody.
  ///
  /// In fr, this message translates to:
  /// **'Le conducteur verra votre raison. Les places reviennent au trajet.'**
  String get cancelBookingBody;

  /// No description provided for @cancelReasonRequired.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez une raison.'**
  String get cancelReasonRequired;

  /// No description provided for @reasonScheduleChange.
  ///
  /// In fr, this message translates to:
  /// **'Changement de programme'**
  String get reasonScheduleChange;

  /// No description provided for @reasonCarBreakdown.
  ///
  /// In fr, this message translates to:
  /// **'Voiture en panne'**
  String get reasonCarBreakdown;

  /// No description provided for @reasonOtherTransport.
  ///
  /// In fr, this message translates to:
  /// **'J\'ai trouvé un autre moyen'**
  String get reasonOtherTransport;

  /// No description provided for @reasonOther.
  ///
  /// In fr, this message translates to:
  /// **'Autre raison'**
  String get reasonOther;

  /// No description provided for @reasonAccountDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Compte supprimé'**
  String get reasonAccountDeleted;

  /// No description provided for @deletedAccount.
  ///
  /// In fr, this message translates to:
  /// **'Compte supprimé'**
  String get deletedAccount;

  /// No description provided for @chatDriverDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Le conducteur a supprimé son compte.'**
  String get chatDriverDeleted;

  /// No description provided for @reasonWithDetails.
  ///
  /// In fr, this message translates to:
  /// **'{reason} — {details}'**
  String reasonWithDetails(String reason, String details);

  /// No description provided for @cancelReasonOtherRequired.
  ///
  /// In fr, this message translates to:
  /// **'Dites pourquoi en quelques mots.'**
  String get cancelReasonOtherRequired;

  /// No description provided for @cancelReasonDetails.
  ///
  /// In fr, this message translates to:
  /// **'Précisez'**
  String get cancelReasonDetails;

  /// No description provided for @cancelReasonDetailsOptional.
  ///
  /// In fr, this message translates to:
  /// **'Précisions (facultatif)'**
  String get cancelReasonDetailsOptional;

  /// No description provided for @cancelKeep.
  ///
  /// In fr, this message translates to:
  /// **'Garder'**
  String get cancelKeep;

  /// No description provided for @cancelConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer l\'annulation'**
  String get cancelConfirm;

  /// No description provided for @rideCancelledToast.
  ///
  /// In fr, this message translates to:
  /// **'Trajet annulé.'**
  String get rideCancelledToast;

  /// No description provided for @bookingCancelledToast.
  ///
  /// In fr, this message translates to:
  /// **'Réservation annulée.'**
  String get bookingCancelledToast;

  /// No description provided for @cancelledByYou.
  ///
  /// In fr, this message translates to:
  /// **'Annulé par vous'**
  String get cancelledByYou;

  /// No description provided for @cancelledByDriver.
  ///
  /// In fr, this message translates to:
  /// **'Annulé par le conducteur'**
  String get cancelledByDriver;

  /// No description provided for @cancelledByPassenger.
  ///
  /// In fr, this message translates to:
  /// **'Annulé par le passager'**
  String get cancelledByPassenger;

  /// No description provided for @cancelReasonShown.
  ///
  /// In fr, this message translates to:
  /// **'Raison : {reason}'**
  String cancelReasonShown(String reason);

  /// No description provided for @rideFullHint.
  ///
  /// In fr, this message translates to:
  /// **'Trajet complet'**
  String get rideFullHint;

  /// No description provided for @seatsShortHint.
  ///
  /// In fr, this message translates to:
  /// **'Pas assez de places libres'**
  String get seatsShortHint;

  /// No description provided for @timelineRequested.
  ///
  /// In fr, this message translates to:
  /// **'Demande'**
  String get timelineRequested;

  /// No description provided for @timelineAccepted.
  ///
  /// In fr, this message translates to:
  /// **'Acceptée'**
  String get timelineAccepted;

  /// No description provided for @timelineDone.
  ///
  /// In fr, this message translates to:
  /// **'Trajet effectué'**
  String get timelineDone;

  /// No description provided for @phoneLabel.
  ///
  /// In fr, this message translates to:
  /// **'Téléphone (facultatif)'**
  String get phoneLabel;

  /// No description provided for @phoneHelper.
  ///
  /// In fr, this message translates to:
  /// **'Visible seulement par le conducteur qui accepte votre demande, ou par les passagers que vous acceptez.'**
  String get phoneHelper;

  /// No description provided for @phoneInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Entrez un numéro de mobile tunisien (8 chiffres)'**
  String get phoneInvalid;

  /// No description provided for @callAction.
  ///
  /// In fr, this message translates to:
  /// **'Appeler'**
  String get callAction;

  /// No description provided for @whatsAppAction.
  ///
  /// In fr, this message translates to:
  /// **'WhatsApp'**
  String get whatsAppAction;

  /// No description provided for @phoneOpenFailed.
  ///
  /// In fr, this message translates to:
  /// **'Aucune application de ce téléphone ne peut ouvrir ce lien.'**
  String get phoneOpenFailed;

  /// No description provided for @passwordRule.
  ///
  /// In fr, this message translates to:
  /// **'Au moins 8 caractères, avec des lettres et des chiffres'**
  String get passwordRule;

  /// No description provided for @adultLabel.
  ///
  /// In fr, this message translates to:
  /// **'J\'ai 18 ans ou plus'**
  String get adultLabel;

  /// No description provided for @adultRequired.
  ///
  /// In fr, this message translates to:
  /// **'SureSeat est réservé aux personnes de 18 ans ou plus'**
  String get adultRequired;

  /// No description provided for @errorWrongPassword.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe incorrect.'**
  String get errorWrongPassword;

  /// No description provided for @downloadMyData.
  ///
  /// In fr, this message translates to:
  /// **'Télécharger mes données'**
  String get downloadMyData;

  /// No description provided for @downloadMyDataSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Un fichier avec tout ce que SureSeat garde sur vous'**
  String get downloadMyDataSubtitle;

  /// No description provided for @deleteAccountTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer mon compte'**
  String get deleteAccountTitle;

  /// No description provided for @deleteAccountIntro.
  ///
  /// In fr, this message translates to:
  /// **'Avant de supprimer votre compte'**
  String get deleteAccountIntro;

  /// No description provided for @deleteAccountWhatGoes.
  ///
  /// In fr, this message translates to:
  /// **'Votre profil, votre numéro de téléphone, vos demandes de réservation et vos messages sont supprimés.'**
  String get deleteAccountWhatGoes;

  /// No description provided for @deleteAccountRidesCancelled.
  ///
  /// In fr, this message translates to:
  /// **'Vos trajets à venir sont annulés (vos passagers voient que le compte a été supprimé) et les places que vous avez réservées sont libérées.'**
  String get deleteAccountRidesCancelled;

  /// No description provided for @deleteAccountWhatStays.
  ///
  /// In fr, this message translates to:
  /// **'Les trajets passés que vous avez conduits restent dans l\'historique de vos passagers, sans votre nom.'**
  String get deleteAccountWhatStays;

  /// No description provided for @deleteAccountFinal.
  ///
  /// In fr, this message translates to:
  /// **'C\'est définitif : le compte ne peut pas être récupéré. Vous pouvez d\'abord télécharger vos données.'**
  String get deleteAccountFinal;

  /// No description provided for @deleteAccountPasswordLabel.
  ///
  /// In fr, this message translates to:
  /// **'Votre mot de passe, pour confirmer'**
  String get deleteAccountPasswordLabel;

  /// No description provided for @deleteAccountAction.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer définitivement'**
  String get deleteAccountAction;

  /// No description provided for @deleteAccountConfirmTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer votre compte ?'**
  String get deleteAccountConfirmTitle;

  /// No description provided for @deleteAccountConfirmBody.
  ///
  /// In fr, this message translates to:
  /// **'Cette action est définitive.'**
  String get deleteAccountConfirmBody;

  /// No description provided for @deleteAccountReauth.
  ///
  /// In fr, this message translates to:
  /// **'Pour votre sécurité, saisissez de nouveau votre mot de passe.'**
  String get deleteAccountReauth;

  /// No description provided for @deleteAccountDone.
  ///
  /// In fr, this message translates to:
  /// **'Votre compte a été supprimé.'**
  String get deleteAccountDone;

  /// No description provided for @reportAction.
  ///
  /// In fr, this message translates to:
  /// **'Signaler'**
  String get reportAction;

  /// No description provided for @blockAction.
  ///
  /// In fr, this message translates to:
  /// **'Bloquer'**
  String get blockAction;

  /// No description provided for @reportTitle.
  ///
  /// In fr, this message translates to:
  /// **'Signaler un problème'**
  String get reportTitle;

  /// No description provided for @reportMessageTitle.
  ///
  /// In fr, this message translates to:
  /// **'Signaler ce message'**
  String get reportMessageTitle;

  /// No description provided for @reportIntro.
  ///
  /// In fr, this message translates to:
  /// **'Votre signalement reste confidentiel. Choisissez la raison :'**
  String get reportIntro;

  /// No description provided for @reportReasonSpam.
  ///
  /// In fr, this message translates to:
  /// **'Spam ou publicité'**
  String get reportReasonSpam;

  /// No description provided for @reportReasonHarassment.
  ///
  /// In fr, this message translates to:
  /// **'Harcèlement ou insultes'**
  String get reportReasonHarassment;

  /// No description provided for @reportReasonInappropriate.
  ///
  /// In fr, this message translates to:
  /// **'Contenu inapproprié'**
  String get reportReasonInappropriate;

  /// No description provided for @reportReasonDangerousDriving.
  ///
  /// In fr, this message translates to:
  /// **'Conduite dangereuse'**
  String get reportReasonDangerousDriving;

  /// No description provided for @reportReasonNoShow.
  ///
  /// In fr, this message translates to:
  /// **'Absent au rendez-vous'**
  String get reportReasonNoShow;

  /// No description provided for @reportReasonFakeProfile.
  ///
  /// In fr, this message translates to:
  /// **'Faux profil'**
  String get reportReasonFakeProfile;

  /// No description provided for @reportReasonScam.
  ///
  /// In fr, this message translates to:
  /// **'Arnaque ou demande d\'argent'**
  String get reportReasonScam;

  /// No description provided for @reportReasonOther.
  ///
  /// In fr, this message translates to:
  /// **'Autre'**
  String get reportReasonOther;

  /// No description provided for @reportDetailsLabel.
  ///
  /// In fr, this message translates to:
  /// **'Détails (facultatif)'**
  String get reportDetailsLabel;

  /// No description provided for @reportDetailsHint.
  ///
  /// In fr, this message translates to:
  /// **'Ce qui s\'est passé'**
  String get reportDetailsHint;

  /// No description provided for @reportSend.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer le signalement'**
  String get reportSend;

  /// No description provided for @reportSent.
  ///
  /// In fr, this message translates to:
  /// **'Merci. Votre signalement a été envoyé.'**
  String get reportSent;

  /// No description provided for @blockConfirmTitle.
  ///
  /// In fr, this message translates to:
  /// **'Bloquer {name} ?'**
  String blockConfirmTitle(String name);

  /// No description provided for @blockConfirmBody.
  ///
  /// In fr, this message translates to:
  /// **'Vous ne pourrez plus réserver l\'un chez l\'autre ni vous écrire, et vos numéros seront masqués. Cette personne n\'en est pas informée. Vous pouvez la débloquer depuis Profil → Paramètres → Utilisateurs bloqués.'**
  String get blockConfirmBody;

  /// No description provided for @blockDone.
  ///
  /// In fr, this message translates to:
  /// **'{name} est bloqué(e).'**
  String blockDone(String name);

  /// No description provided for @blockedUsersTitle.
  ///
  /// In fr, this message translates to:
  /// **'Utilisateurs bloqués'**
  String get blockedUsersTitle;

  /// No description provided for @blockedUsersIntro.
  ///
  /// In fr, this message translates to:
  /// **'Ces personnes ne peuvent pas réserver vos trajets ni vous écrire, et vous ne voyez plus leurs trajets.'**
  String get blockedUsersIntro;

  /// No description provided for @blockedEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Personne n\'est bloqué'**
  String get blockedEmptyTitle;

  /// No description provided for @blockedEmptyBody.
  ///
  /// In fr, this message translates to:
  /// **'Pour bloquer quelqu\'un, utilisez le menu ⋮ sur son trajet ou dans la conversation.'**
  String get blockedEmptyBody;

  /// No description provided for @blockedSince.
  ///
  /// In fr, this message translates to:
  /// **'Bloqué(e) le {date}'**
  String blockedSince(String date);

  /// No description provided for @unblockAction.
  ///
  /// In fr, this message translates to:
  /// **'Débloquer'**
  String get unblockAction;

  /// No description provided for @unblockDone.
  ///
  /// In fr, this message translates to:
  /// **'Utilisateur débloqué.'**
  String get unblockDone;

  /// No description provided for @photoTitle.
  ///
  /// In fr, this message translates to:
  /// **'Photo de profil'**
  String get photoTitle;

  /// No description provided for @photoChange.
  ///
  /// In fr, this message translates to:
  /// **'Choisir une autre photo'**
  String get photoChange;

  /// No description provided for @photoRemove.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer la photo'**
  String get photoRemove;

  /// No description provided for @photoPickFailed.
  ///
  /// In fr, this message translates to:
  /// **'Impossible d\'ouvrir vos photos.'**
  String get photoPickFailed;

  /// No description provided for @photoWrongType.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez une photo JPEG, PNG ou WebP.'**
  String get photoWrongType;

  /// No description provided for @photoTooBig.
  ///
  /// In fr, this message translates to:
  /// **'Cette photo dépasse 2 Mo.'**
  String get photoTooBig;

  /// No description provided for @photoSaved.
  ///
  /// In fr, this message translates to:
  /// **'Photo enregistrée.'**
  String get photoSaved;

  /// No description provided for @photoRemoved.
  ///
  /// In fr, this message translates to:
  /// **'Photo supprimée.'**
  String get photoRemoved;

  /// No description provided for @bioLabel.
  ///
  /// In fr, this message translates to:
  /// **'À propos de vous (facultatif)'**
  String get bioLabel;

  /// No description provided for @bioHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex : Tunis–Sousse chaque semaine, non-fumeur'**
  String get bioHint;

  /// No description provided for @carModelLabel.
  ///
  /// In fr, this message translates to:
  /// **'Modèle de voiture (facultatif)'**
  String get carModelLabel;

  /// No description provided for @carModelHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex : Peugeot 208'**
  String get carModelHint;

  /// No description provided for @carColourLabel.
  ///
  /// In fr, this message translates to:
  /// **'Couleur (facultatif)'**
  String get carColourLabel;

  /// No description provided for @carColourHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex : gris'**
  String get carColourHint;

  /// No description provided for @plateLabel.
  ///
  /// In fr, this message translates to:
  /// **'Immatriculation (facultatif)'**
  String get plateLabel;

  /// No description provided for @plateHint.
  ///
  /// In fr, this message translates to:
  /// **'Ex : 123 TU 4567'**
  String get plateHint;

  /// No description provided for @plateHelper.
  ///
  /// In fr, this message translates to:
  /// **'Visible seulement par les passagers que vous acceptez.'**
  String get plateHelper;

  /// No description provided for @demoBanner.
  ///
  /// In fr, this message translates to:
  /// **'Démo : les données reviennent à zéro chaque nuit'**
  String get demoBanner;

  /// No description provided for @demoUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'La démo n\'est pas disponible pour le moment. Réessayez plus tard.'**
  String get demoUnavailable;

  /// No description provided for @demoAccountSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Compte de démonstration partagé'**
  String get demoAccountSubtitle;

  /// No description provided for @demoProfileNote.
  ///
  /// In fr, this message translates to:
  /// **'Démo : la photo et le téléphone sont désactivés, et vos modifications disparaissent chaque nuit.'**
  String get demoProfileNote;

  /// No description provided for @termsOfUse.
  ///
  /// In fr, this message translates to:
  /// **'Conditions d\'utilisation'**
  String get termsOfUse;

  /// No description provided for @privacyPolicy.
  ///
  /// In fr, this message translates to:
  /// **'Politique de confidentialité'**
  String get privacyPolicy;

  /// No description provided for @readTermsAndPrivacy.
  ///
  /// In fr, this message translates to:
  /// **'Lire les textes :'**
  String get readTermsAndPrivacy;

  /// No description provided for @editSectionPublic.
  ///
  /// In fr, this message translates to:
  /// **'Profil public'**
  String get editSectionPublic;

  /// No description provided for @editSectionPublicHint.
  ///
  /// In fr, this message translates to:
  /// **'Visible par les autres utilisateurs connectés.'**
  String get editSectionPublicHint;

  /// No description provided for @editSectionCar.
  ///
  /// In fr, this message translates to:
  /// **'Voiture'**
  String get editSectionCar;

  /// No description provided for @editSectionPrivate.
  ///
  /// In fr, this message translates to:
  /// **'Contact privé'**
  String get editSectionPrivate;

  /// No description provided for @photoEditLabel.
  ///
  /// In fr, this message translates to:
  /// **'Modifier la photo'**
  String get photoEditLabel;

  /// No description provided for @settingsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Paramètres'**
  String get settingsTitle;

  /// No description provided for @settingsSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Langue, confidentialité, aide'**
  String get settingsSubtitle;

  /// No description provided for @sectionPrivacySafety.
  ///
  /// In fr, this message translates to:
  /// **'Confidentialité et sécurité'**
  String get sectionPrivacySafety;

  /// No description provided for @sectionHelp.
  ///
  /// In fr, this message translates to:
  /// **'Aide'**
  String get sectionHelp;

  /// No description provided for @contactSupport.
  ///
  /// In fr, this message translates to:
  /// **'Contacter le support'**
  String get contactSupport;

  /// No description provided for @contactSupportSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Une question ou un problème ? Écrivez-nous'**
  String get contactSupportSubtitle;

  /// No description provided for @supportEmailSubject.
  ///
  /// In fr, this message translates to:
  /// **'SureSeat : demande d\'aide'**
  String get supportEmailSubject;

  /// First line of the support email, prefilled
  ///
  /// In fr, this message translates to:
  /// **'Version de l\'application : {version}'**
  String supportEmailBody(String version);

  /// When no email app can open the support address
  ///
  /// In fr, this message translates to:
  /// **'Aucune application d\'e-mail sur ce téléphone. Écrivez à {email}'**
  String supportNoEmailApp(String email);

  /// No description provided for @copyAction.
  ///
  /// In fr, this message translates to:
  /// **'Copier'**
  String get copyAction;

  /// No description provided for @supportEmailCopied.
  ///
  /// In fr, this message translates to:
  /// **'Adresse copiée'**
  String get supportEmailCopied;

  /// Settings → About: who made the app; the name stays in Latin letters
  ///
  /// In fr, this message translates to:
  /// **'Développé par {name}'**
  String developedBy(String name);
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
      <String>['ar', 'en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
