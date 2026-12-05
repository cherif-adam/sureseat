import '../l10n/app_localizations.dart';
import 'app_error.dart';

/// The one mapper from an error to a short message in the user's language.
///
/// Accepts any error (it is classified with [AppException.from]), so a
/// screen can pass whatever it caught. [overrides] lets a screen say
/// something more precise for one kind, for example "you already asked for
/// this ride" instead of the generic duplicate message.
String errorMessage(
  AppLocalizations loc,
  Object error, {
  Map<AppErrorKind, String> overrides = const {},
}) {
  final kind = AppException.from(error).kind;
  return overrides[kind] ?? messageForKind(loc, kind);
}

String messageForKind(AppLocalizations loc, AppErrorKind kind) =>
    switch (kind) {
      AppErrorKind.network => loc.errorNetwork,
      AppErrorKind.sessionExpired => loc.errorSessionExpired,
      AppErrorKind.permission => loc.errorPermission,
      AppErrorKind.notFound => loc.errorNotFound,
      AppErrorKind.duplicate => loc.errorDuplicate,
      AppErrorKind.validation => loc.errorValidation,
      AppErrorKind.rateLimited => loc.errorRateLimited,
      AppErrorKind.unavailable => loc.errorUnavailable,
      AppErrorKind.conflict => loc.errorConflict,
      AppErrorKind.unknown => loc.errorUnknown,
    };
