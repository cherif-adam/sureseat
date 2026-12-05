import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'logger.dart';

/// What went wrong, in terms the user can act on. Each kind has one short
/// message in FR, EN and AR (see `error_messages.dart`).
enum AppErrorKind {
  /// No connection, DNS failure, timeout: retrying later can work.
  network,

  /// The session is gone (expired, revoked, user deleted): sign in again.
  sessionExpired,

  /// Row-level security or a missing grant refused the request.
  permission,

  /// The row doesn't exist (any more).
  notFound,

  /// A unique rule refused a second copy (same booking twice, email taken).
  duplicate,

  /// The data was refused as invalid (check constraint, bad format,
  /// wrong password, weak password).
  validation,

  /// Too many requests in a short time.
  rateLimited,

  /// The ride is full, has left, or was cancelled or completed (booking
  /// functions, SQLSTATE SS001 / SS002, migration 0005).
  unavailable,

  /// The booking or ride changed in the meantime: no longer pending, or
  /// frozen by an accepted booking (SS003 / SS004). Refreshing shows why.
  conflict,

  /// Anything else. Logged with its stack for crash reporting.
  unknown,
}

/// The only error type services throw. [cause] keeps the original error for
/// logs; screens show `errorMessage(loc, error)` and never the raw text.
class AppException implements Exception {
  const AppException(this.kind, {this.code, this.cause});

  /// Classifies any error thrown by Supabase, `http` or `dart:io`.
  /// An [AppException] is returned as is.
  factory AppException.from(Object error) {
    if (error is AppException) return error;
    final (kind, code) = _classify(error);
    return AppException(kind, code: code, cause: error);
  }

  final AppErrorKind kind;

  /// The backend's code when there is one: a Postgres SQLSTATE (`23505`),
  /// a PostgREST code (`PGRST116`), a Supabase Auth code
  /// (`invalid_credentials`) or an HTTP status (`429`).
  final String? code;

  final Object? cause;

  bool get isNetwork => kind == AppErrorKind.network;

  @override
  String toString() =>
      // l10n-ignore: debug text for logs
      'AppException(${kind.name}${code == null ? '' : ', code: $code'})';
}

/// Runs [body] and turns any error into an [AppException], logged under
/// [operation]. Services wrap every backend call in it.
Future<T> guard<T>(String operation, Future<T> Function() body) async {
  try {
    return await body();
  } catch (error, stack) {
    throw _logged(operation, error, stack);
  }
}

/// Same as [guard] for a live stream: its errors become [AppException]s.
Stream<T> guardStream<T>(String operation, Stream<T> stream) =>
    stream.transform(
      StreamTransformer.fromHandlers(
        handleError: (error, stack, sink) =>
            sink.addError(_logged(operation, error, stack), stack),
      ),
    );

AppException _logged(String operation, Object error, StackTrace stack) {
  final appError = AppException.from(error);
  switch (appError.kind) {
    case AppErrorKind.unknown:
      Log.error(operation, error, stack);
    case AppErrorKind.network:
      Log.info('$operation: offline or unreachable ($error)');
    default:
      Log.warning(operation, appError);
  }
  return appError;
}

(AppErrorKind, String?) _classify(Object error) {
  if (error is AuthException) return _classifyAuth(error);
  if (error is PostgrestException) return _classifyPostgrest(error);
  if (error is StorageException) {
    return (_fromHttpStatus(error.statusCode), error.statusCode);
  }
  if (error is SocketException ||
      error is HandshakeException ||
      error is HttpException ||
      error is ClientException ||
      error is TimeoutException ||
      error is RealtimeSubscribeException) {
    return (AppErrorKind.network, null);
  }
  return (AppErrorKind.unknown, null);
}

const _sessionCodes = {
  'session_not_found',
  'session_expired',
  'refresh_token_not_found',
  'refresh_token_already_used',
  'bad_jwt',
  'no_authorization',
};
const _rateCodes = {
  'over_request_rate_limit',
  'over_email_send_rate_limit',
  'over_sms_send_rate_limit',
};
const _duplicateCodes = {
  'user_already_exists',
  'email_exists',
  'phone_exists',
  'identity_already_exists',
};
const _validationCodes = {
  'invalid_credentials',
  'validation_failed',
  'email_address_invalid',
  'weak_password',
  'same_password',
};

(AppErrorKind, String?) _classifyAuth(AuthException e) {
  // Network failure: Supabase Auth gives no status code at all.
  if (e is AuthRetryableFetchException) {
    return (
      e.statusCode == null ? AppErrorKind.network : AppErrorKind.unknown,
      e.statusCode,
    );
  }
  if (e is AuthSessionMissingException) {
    return (AppErrorKind.sessionExpired, e.code);
  }
  final code = e.code;
  if (code != null) {
    if (_sessionCodes.contains(code)) {
      return (AppErrorKind.sessionExpired, code);
    }
    if (_rateCodes.contains(code)) return (AppErrorKind.rateLimited, code);
    if (_duplicateCodes.contains(code)) return (AppErrorKind.duplicate, code);
    if (_validationCodes.contains(code)) return (AppErrorKind.validation, code);
    if (code == 'user_not_found') return (AppErrorKind.notFound, code);
    if (code == 'user_banned') return (AppErrorKind.permission, code);
  }
  final kind = e.statusCode == '401'
      ? AppErrorKind.sessionExpired
      : _fromHttpStatus(e.statusCode);
  return (kind, code ?? e.statusCode);
}

(AppErrorKind, String?) _classifyPostgrest(PostgrestException e) {
  final code = e.code;
  if (code == null) return (AppErrorKind.unknown, null);
  final kind = switch (code) {
    '23505' => AppErrorKind.duplicate, // unique_violation
    '23503' => AppErrorKind.notFound, // foreign_key_violation: parent gone
    '23502' || // not_null_violation
    '23514' || // check_violation
    '22001' || // string_data_right_truncation
    '22003' || // numeric_value_out_of_range
    '22007' || // invalid_datetime_format
    '22008' || // datetime_field_overflow
    '22023' || // invalid_parameter_value
    '22P02' || // invalid_text_representation
    'P0001' || // raise_exception (a trigger refused the row)
    'SS005' => // a booking function refused the input (0005)
    AppErrorKind.validation,
    'SS001' || 'SS002' => AppErrorKind.unavailable, // full / not bookable
    'SS003' || 'SS004' => AppErrorKind.conflict, // changed meanwhile
    'SS006' => AppErrorKind.rateLimited, // per-user limit (0006)
    // delete_my_account: the sign-in is over 10 minutes old (0006). The
    // deletion flow checks the code and asks for the password again.
    'SS007' => AppErrorKind.permission,
    'SS008' => AppErrorKind.permission, // account banned (0007)
    'P0002' => AppErrorKind.notFound, // no_data_found (booking functions)
    '42501' => AppErrorKind.permission, // insufficient_privilege, RLS
    'PGRST116' => AppErrorKind.notFound, // .single() found no row
    'PGRST301' || 'PGRST302' || 'PGRST303' => AppErrorKind.sessionExpired,
    _ when code.startsWith('08') => AppErrorKind.network, // connection
    _ => _fromHttpStatus(code),
  };
  return (kind, code);
}

AppErrorKind _fromHttpStatus(String? status) => switch (status) {
  '400' || '422' => AppErrorKind.validation,
  '401' => AppErrorKind.sessionExpired,
  '403' => AppErrorKind.permission,
  '404' => AppErrorKind.notFound,
  '409' => AppErrorKind.duplicate,
  '429' => AppErrorKind.rateLimited,
  _ => AppErrorKind.unknown,
};
