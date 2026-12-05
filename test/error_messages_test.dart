import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sure_seat/core/app_error.dart';
import 'package:sure_seat/core/error_messages.dart';
import 'package:sure_seat/core/logger.dart';
import 'package:sure_seat/l10n/app_localizations.dart';

AppErrorKind kindOf(Object error) => AppException.from(error).kind;

PostgrestException pg(String code) =>
    PostgrestException(message: 'm', code: code);

void main() {
  group('AppException.from classifies', () {
    test('network failures', () {
      expect(
        kindOf(const SocketException('Failed host lookup')),
        AppErrorKind.network,
      );
      expect(
        kindOf(ClientException('Connection closed')),
        AppErrorKind.network,
      );
      expect(kindOf(TimeoutException('slow')), AppErrorKind.network);
      expect(kindOf(const HttpException('reset')), AppErrorKind.network);
      expect(
        kindOf(AuthRetryableFetchException(message: 'offline')),
        AppErrorKind.network,
      );
      expect(kindOf(pg('08006')), AppErrorKind.network);
    });

    test('a 5xx from Supabase Auth is not "offline"', () {
      expect(
        kindOf(AuthRetryableFetchException(message: 'x', statusCode: '503')),
        AppErrorKind.unknown,
      );
    });

    test('Postgres and PostgREST codes', () {
      expect(kindOf(pg('23505')), AppErrorKind.duplicate);
      expect(kindOf(pg('23503')), AppErrorKind.notFound);
      expect(kindOf(pg('23514')), AppErrorKind.validation);
      expect(kindOf(pg('22P02')), AppErrorKind.validation);
      expect(kindOf(pg('P0001')), AppErrorKind.validation);
      // Booking functions (migration 0005).
      expect(kindOf(pg('SS001')), AppErrorKind.unavailable);
      expect(kindOf(pg('SS002')), AppErrorKind.unavailable);
      expect(kindOf(pg('SS003')), AppErrorKind.conflict);
      expect(kindOf(pg('SS004')), AppErrorKind.conflict);
      expect(kindOf(pg('SS005')), AppErrorKind.validation);
      expect(kindOf(pg('P0002')), AppErrorKind.notFound);
      expect(kindOf(pg('42501')), AppErrorKind.permission);
      expect(kindOf(pg('PGRST116')), AppErrorKind.notFound);
      expect(kindOf(pg('PGRST301')), AppErrorKind.sessionExpired);
      expect(kindOf(pg('429')), AppErrorKind.rateLimited);
      expect(kindOf(pg('401')), AppErrorKind.sessionExpired);
      expect(kindOf(pg('403')), AppErrorKind.permission);
      expect(kindOf(pg('500')), AppErrorKind.unknown);
      expect(
        kindOf(const PostgrestException(message: 'm')),
        AppErrorKind.unknown,
      );
    });

    test('Supabase Auth codes and statuses', () {
      expect(
        kindOf(
          const AuthApiException(
            'x',
            statusCode: '400',
            code: 'invalid_credentials',
          ),
        ),
        AppErrorKind.validation,
      );
      expect(
        kindOf(
          const AuthApiException(
            'x',
            statusCode: '422',
            code: 'user_already_exists',
          ),
        ),
        AppErrorKind.duplicate,
      );
      expect(
        kindOf(
          const AuthApiException(
            'x',
            statusCode: '429',
            code: 'over_request_rate_limit',
          ),
        ),
        AppErrorKind.rateLimited,
      );
      expect(
        kindOf(
          const AuthApiException(
            'x',
            statusCode: '403',
            code: 'session_not_found',
          ),
        ),
        AppErrorKind.sessionExpired,
      );
      expect(
        kindOf(
          AuthWeakPasswordException(
            message: 'x',
            statusCode: '422',
            reasons: const ['length'],
          ),
        ),
        AppErrorKind.validation,
      );
      expect(
        kindOf(AuthSessionMissingException()),
        AppErrorKind.sessionExpired,
      );
      expect(
        kindOf(const AuthException('x', statusCode: '429')),
        AppErrorKind.rateLimited,
      );
      expect(
        kindOf(const AuthException('x', statusCode: '401')),
        AppErrorKind.sessionExpired,
      );
    });

    test('anything else is unknown; an AppException is kept as is', () {
      expect(kindOf(const FormatException('bad json')), AppErrorKind.unknown);
      expect(kindOf(StateError('x')), AppErrorKind.unknown);
      const original = AppException(AppErrorKind.permission, code: 'x');
      expect(identical(AppException.from(original), original), isTrue);
    });

    test('keeps the backend code and the cause', () {
      final cause = pg('23505');
      final e = AppException.from(cause);
      expect(e.code, '23505');
      expect(e.cause, same(cause));
    });
  });

  group('guard', () {
    final lines = <String>[];
    setUp(() {
      lines.clear();
      Log.sink = lines.add;
    });

    test('rethrows any error as an AppException and logs it', () async {
      await expectLater(
        guard('Load rides', () async => throw pg('42501')),
        throwsA(
          isA<AppException>().having(
            (e) => e.kind,
            'kind',
            AppErrorKind.permission,
          ),
        ),
      );
      expect(lines.single, contains('Load rides'));
    });

    test('returns the value when nothing fails', () async {
      expect(await guard('x', () async => 42), 42);
      expect(lines, isEmpty);
    });

    test('guardStream turns stream errors into AppExceptions', () async {
      final stream = guardStream<int>(
        'Messages',
        Stream.error(const SocketException('offline')),
      );
      await expectLater(
        stream,
        emitsError(
          isA<AppException>().having(
            (e) => e.kind,
            'kind',
            AppErrorKind.network,
          ),
        ),
      );
    });
  });

  group('errorMessage', () {
    final fr = lookupAppLocalizations(const Locale('fr'));
    final en = lookupAppLocalizations(const Locale('en'));
    final ar = lookupAppLocalizations(const Locale('ar'));

    test('every kind has a non-empty, distinct message in FR, EN and AR', () {
      for (final loc in [fr, en, ar]) {
        final messages = AppErrorKind.values
            .map((k) => messageForKind(loc, k))
            .toList();
        expect(messages.every((m) => m.trim().isNotEmpty), isTrue);
        expect(
          messages.toSet().length,
          AppErrorKind.values.length,
          reason: '${loc.localeName}: two kinds share a message',
        );
      }
    });

    test('the three languages differ', () {
      for (final kind in AppErrorKind.values) {
        final texts = {
          messageForKind(fr, kind),
          messageForKind(en, kind),
          messageForKind(ar, kind),
        };
        expect(texts.length, 3, reason: kind.name);
      }
    });

    test('Arabic messages are written in Arabic script', () {
      final arabic = RegExp(r'[؀-ۿ]');
      for (final kind in AppErrorKind.values) {
        expect(
          arabic.hasMatch(messageForKind(ar, kind)),
          isTrue,
          reason: kind.name,
        );
      }
    });

    test('maps raw errors through their kind', () {
      expect(errorMessage(fr, const SocketException('x')), fr.errorNetwork);
      expect(errorMessage(en, pg('23505')), en.errorDuplicate);
      expect(errorMessage(ar, pg('PGRST301')), ar.errorSessionExpired);
      expect(errorMessage(fr, StateError('x')), fr.errorUnknown);
    });

    test('overrides replace only their own kind', () {
      final overrides = {AppErrorKind.duplicate: fr.errorBookingDuplicate};
      expect(
        errorMessage(fr, pg('23505'), overrides: overrides),
        fr.errorBookingDuplicate,
      );
      expect(
        errorMessage(fr, pg('42501'), overrides: overrides),
        fr.errorPermission,
      );
    });

    test('never shows the raw backend text', () {
      final raw = pg('23505');
      for (final loc in [fr, en, ar]) {
        expect(errorMessage(loc, raw), isNot(contains('23505')));
      }
    });
  });
}
