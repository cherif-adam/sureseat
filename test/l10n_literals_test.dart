// Every text a user can read comes from lib/l10n/*.arb.
//
// This test lexes every Dart file under lib/ (the generated lib/l10n/ aside)
// and fails on any string literal that looks like human text. It ignores:
// - literals with no letter ('+216', '•') and identifier-like ones
//   ('driver_id', 'assets/logo.png', 'pending'): keys, columns, paths;
//   a literal passed straight to Text(...) or to a text parameter
//   (label:, title:, hintText:, tooltip:...) still counts if it has a letter;
// - import/export/part directives;
// - arguments of calls whose text never reaches the screen: Log.*, assert,
//   RegExp, keys, error constructors (developer messages), Supabase query
//   builders;
// - a literal on a line with `// l10n-ignore: <reason>` (or just after such a
//   comment line), or between `// l10n-ignore-start: <reason>` and
//   `// l10n-ignore-end`: for the few literals that must stay (city names,
//   which are still data keys; the developer-only config screen).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no user-visible string literal outside the ARB files', () {
    final files =
        Directory('lib')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))
            .where((f) => !_norm(f.path).startsWith('lib/l10n/'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    expect(files, isNotEmpty);

    final findings = <String>[];
    for (final f in files) {
      findings.addAll(scanSource(_norm(f.path), f.readAsStringSync()));
    }
    expect(
      findings,
      isEmpty,
      reason:
          'Move these texts to lib/l10n/app_fr.arb (+ en, ar):\n'
          '${findings.join('\n')}',
    );
  });

  group('scanner', () {
    List<String> scan(String src) => scanSource('x.dart', src);

    test('flags French text in a widget', () {
      expect(scan("final w = Text('Bonjour');"), hasLength(1));
      expect(scan("final w = Text('ou');"), hasLength(1));
      expect(scan("x(label: 'ok');"), hasLength(1));
      expect(scan("x(tooltip: 'Retour');"), hasLength(1));
      expect(scan(r"final s = '$n place(s)';"), hasLength(1));
      expect(scan("final s = 'Réessayer';"), hasLength(1));
      expect(scan("final s = 'رحلة';"), hasLength(1));
      expect(scan(r"final s = '${a} → ${b}';"), isEmpty); // no letter
      expect(scan(r"final s = '${a} DT';"), hasLength(1));
    });

    test('flags literals nested in interpolations', () {
      expect(scan(r"final s = '${n > 1 ? 'Places' : 'Place'}';"), hasLength(2));
    });

    test('ignores keys, paths, logs and annotated lines', () {
      expect(scan("import 'package:a/b c.dart';"), isEmpty);
      expect(scan("final k = json['full_name'];"), isEmpty);
      expect(scan("Image.asset('assets/logo.png');"), isEmpty);
      expect(scan("Log.w('Could not load rides', e);"), isEmpty);
      expect(scan("assert(x, 'Must be set');"), isEmpty);
      expect(scan("q.select('*, driver:profiles(full_name)');"), isEmpty);
      expect(scan("final k = const Key('login_email');"), isEmpty);
      expect(scan("final f = DateFormat.MMMd('ar_TN');"), isEmpty);
      expect(scan("const l = Locale('ar', 'TN');"), isEmpty);
      expect(scan("m..['NAME'] = x;"), isEmpty);
      expect(
        scan("const i = IconData(1, fontFamily: 'MaterialIcons');"),
        isEmpty,
      );
      expect(scan("GoRoute(path: 'chat/:rideId/:passengerId');"), isEmpty);
      expect(scan("const cities = ['Le Kef'];"), hasLength(1));
      expect(scan("final s = 'Brand'; // l10n-ignore: brand"), isEmpty);
      expect(
        scan(
          "// l10n-ignore-start: data\nconst a = ['Le Kef'];\n"
          "// l10n-ignore-end\nfinal b = 'Le Kef';",
        ),
        hasLength(1),
      );
      expect(scan("/* Text('Bonjour') */ // Text('Salut')"), isEmpty);
    });

    test('reads raw, triple-quoted and escaped strings', () {
      expect(scan("final r = RegExp(r'^[A-Z] x\$');"), isEmpty);
      expect(scan("final s = '''Deux\nlignes''';"), hasLength(1));
      expect(scan(r"final s = '\u2192';"), isEmpty); // escaped arrow
      expect(scan(r"final s = 'l\'arrivée';"), hasLength(1));
    });
  });
}

String _norm(String path) => path.replaceAll(r'\', '/');

/// Calls whose string arguments never reach the screen.
const _skipCalls = {
  'assert', 'RegExp', 'Key', 'ValueKey', 'ObjectKey', 'GlobalObjectKey',
  'StateError', 'ArgumentError', 'UnimplementedError', 'UnsupportedError',
  'FormatException', 'Exception', 'AssertionError', 'FlutterError',
  'debugPrint', 'fromEnvironment', 'DateFormat', 'pragma', 'Deprecated',
  'Locale',
  // Services' operation names, written to the log only (lib/core/app_error.dart).
  'guard', 'guardStream',
};

/// Supabase query builder methods (`.select(...)`, `.order(...)`, ...).
const _queryMethods = {
  'select',
  'from',
  'eq',
  'neq',
  'gt',
  'gte',
  'lt',
  'lte',
  'order',
  'or',
  'inFilter',
  'filter',
  'match',
  'rpc',
  'channel',
  'ilike',
  'like',
  'contains',
  'not',
  'isFilter',
  'onPostgresChanges',
  'limit',
  'range',
};

/// Named parameters that put their text on screen.
const _textParams = {
  'label',
  'labelText',
  'hintText',
  'helperText',
  'errorText',
  'title',
  'subtitle',
  'tooltip',
  'semanticLabel',
  'semanticsLabel',
  'message',
  'text',
  'content',
  'prefixText',
  'suffixText',
  'counterText',
  'hint',
  'buttonLabel',
  'actionLabel',
  'emptyTitle',
  'emptyMessage',
};

/// Constructors whose first positional argument is on screen.
const _textWidgets = {'Text', 'SelectableText', 'TextSpan'};

final _letter = RegExp(r'\p{L}', unicode: true);
final _identifierLike = RegExp(r'^[a-z0-9_.\-/:{}*?=&%#+!,@]*$');

/// Error codes from the backend: '22P02', 'PGRST116'.
final _errorCode = RegExp(r'^[A-Z0-9]*[0-9][A-Z0-9]*$');

/// intl locale names: 'ar_TN', 'fr_FR'.
final _localeName = RegExp(r'^[a-z]{2,3}_[A-Z]{2}$');

/// Named parameters whose text is a name for the code, not for people
/// (`path:` is a go_router route template, `chat/:rideId`).
const _codeParams = {'fontFamily', 'package', 'restorationId', 'path'};

/// The findings for one file, as "path:line: text".
List<String> scanSource(String path, String src) {
  final lx = _Lexer(src)..run();
  final t = lx.tokens;
  final lines = src.split('\n');
  final ignored = <int>{};
  var inRegion = false;
  for (var n = 0; n < lines.length; n++) {
    final l = lines[n];
    final comment = l.indexOf('//');
    final c = comment < 0 ? '' : l.substring(comment);
    if (c.contains('l10n-ignore-start')) inRegion = true;
    if (inRegion) ignored.add(n + 1);
    if (c.contains('l10n-ignore-end')) {
      inRegion = false;
    } else if (c.contains('l10n-ignore') && !inRegion) {
      ignored.add(n + 1);
      // A comment-only line covers the line after it.
      if (l.trimLeft().startsWith('//')) ignored.add(n + 2);
    }
  }

  final findings = <String>[];
  final parens = <bool>[]; // per open '(': does it skip its literals?
  var directive = false;
  for (var k = 0; k < t.length; k++) {
    final tok = t[k];
    if (tok.kind == _Kind.ident &&
        const {'import', 'export', 'part'}.contains(tok.value) &&
        k + 1 < t.length &&
        t[k + 1].kind == _Kind.str) {
      directive = true;
      continue;
    }
    if (tok.kind == _Kind.punct) {
      if (tok.value == ';') directive = false;
      if (tok.value == '(') {
        parens.add((parens.isNotEmpty && parens.last) || _skips(t, k));
      } else if (tok.value == ')' && parens.isNotEmpty) {
        parens.removeLast();
      }
      continue;
    }
    if (tok.kind != _Kind.str) continue;
    if (directive || (parens.isNotEmpty && parens.last)) continue;
    if (ignored.contains(tok.line)) continue;

    final text = tok.value.replaceAll('\u0000', '');
    if (!_letter.hasMatch(text)) continue;
    final onScreen = _directTextArgument(t, k);
    if (!onScreen &&
        (_identifierLike.hasMatch(text) ||
            _errorCode.hasMatch(text) ||
            _localeName.hasMatch(text) ||
            _isMapKey(t, k) ||
            _isCodeArgument(t, k))) {
      continue;
    }
    findings.add(
      '$path:${tok.line}: ${tok.value.replaceAll('\u0000', r'${}')}',
    );
  }
  return findings;
}

bool _skips(List<_Tok> t, int open) {
  if (open < 1 || t[open - 1].kind != _Kind.ident) return false;
  final name = t[open - 1].value;
  if (_skipCalls.contains(name)) return true;
  final dotted = open >= 3 && t[open - 2].value == '.';
  if (dotted && t[open - 3].value == 'Log') return true;
  if (dotted && _queryMethods.contains(name)) return true;
  return false;
}

/// `map['key']`, `..['NAME']`: an index, never shown.
bool _isMapKey(List<_Tok> t, int k) {
  if (k < 2 || k + 1 >= t.length) return false;
  if (t[k - 1].value != '[' || t[k + 1].value != ']') return false;
  final before = t[k - 2];
  return before.kind == _Kind.ident ||
      const {']', ')', '.', '?'}.contains(before.value);
}

bool _isCodeArgument(List<_Tok> t, int k) =>
    k >= 2 && t[k - 1].value == ':' && _codeParams.contains(t[k - 2].value);

bool _directTextArgument(List<_Tok> t, int k) {
  if (k >= 2 &&
      t[k - 1].value == '(' &&
      _textWidgets.contains(t[k - 2].value)) {
    return true;
  }
  if (k >= 2 && t[k - 1].value == ':' && _textParams.contains(t[k - 2].value)) {
    return true;
  }
  return false;
}

enum _Kind { ident, str, punct, other }

class _Tok {
  _Tok(this.kind, this.value, this.line);
  final _Kind kind;
  final String value;
  final int line;
}

/// A small Dart lexer: comments, strings (raw, triple-quoted, escapes,
/// nested interpolations), identifiers, numbers and punctuation.
class _Lexer {
  _Lexer(this.src);
  final String src;
  int i = 0;
  int line = 1;
  final tokens = <_Tok>[];

  void run() => _lex(inInterpolation: false);

  void _lex({required bool inInterpolation}) {
    var depth = 0;
    while (i < src.length) {
      final c = src[i];
      if (c == '\n') {
        line++;
        i++;
      } else if (c == ' ' || c == '\t' || c == '\r') {
        i++;
      } else if (src.startsWith('//', i)) {
        final end = src.indexOf('\n', i);
        i = end < 0 ? src.length : end;
      } else if (src.startsWith('/*', i)) {
        _blockComment();
      } else if (c == "'" || c == '"') {
        _string(raw: false);
      } else if (_isIdentStart(c)) {
        final start = i;
        while (i < src.length && _isIdentPart(src[i])) {
          i++;
        }
        final word = src.substring(start, i);
        if (word == 'r' && i < src.length && (src[i] == "'" || src[i] == '"')) {
          _string(raw: true);
        } else {
          tokens.add(_Tok(_Kind.ident, word, line));
        }
      } else if (_isDigit(c)) {
        while (i < src.length && (_isIdentPart(src[i]) || src[i] == '.')) {
          if (src[i] == '.' && (i + 1 >= src.length || !_isDigit(src[i + 1]))) {
            break;
          }
          i++;
        }
        tokens.add(_Tok(_Kind.other, '0', line));
      } else {
        if (c == '{') depth++;
        if (c == '}') {
          if (inInterpolation && depth == 0) {
            i++;
            return;
          }
          depth--;
        }
        tokens.add(_Tok(_Kind.punct, c, line));
        i++;
      }
    }
  }

  void _blockComment() {
    var depth = 0;
    while (i < src.length) {
      if (src.startsWith('/*', i)) {
        depth++;
        i += 2;
      } else if (src.startsWith('*/', i)) {
        depth--;
        i += 2;
        if (depth == 0) return;
      } else {
        if (src[i] == '\n') line++;
        i++;
      }
    }
  }

  void _string({required bool raw}) {
    final startLine = line;
    final q = src[i];
    final delim = src.startsWith(q * 3, i) ? q * 3 : q;
    i += delim.length;
    final buf = StringBuffer();
    while (i < src.length) {
      if (src.startsWith(delim, i)) {
        i += delim.length;
        break;
      }
      final c = src[i];
      if (!raw && c == r'\' && i + 1 < src.length) {
        i = _escape(buf);
        continue;
      }
      if (!raw && c == r'$' && i + 1 < src.length) {
        if (src[i + 1] == '{') {
          i += 2;
          buf.write('\u0000');
          _lex(inInterpolation: true);
          continue;
        }
        if (_isIdentStart(src[i + 1])) {
          i++;
          while (i < src.length && _isIdentPart(src[i]) && src[i] != r'$') {
            i++;
          }
          buf.write('\u0000');
          continue;
        }
      }
      if (c == '\n') line++;
      buf.write(c);
      i++;
    }
    tokens.add(_Tok(_Kind.str, buf.toString(), startLine));
  }

  /// Decodes the escape at [i] into [buf]; returns the index after it.
  int _escape(StringBuffer buf) {
    final n = src[i + 1];
    int hex(int from, int to) =>
        int.tryParse(
          src.substring(from, to.clamp(from, src.length)),
          radix: 16,
        ) ??
        0x3F;
    switch (n) {
      case 'n':
        buf.write('\n');
        return i + 2;
      case 't':
        buf.write('\t');
        return i + 2;
      case 'x':
        buf.writeCharCode(hex(i + 2, i + 4));
        return i + 4;
      case 'u':
        if (i + 2 < src.length && src[i + 2] == '{') {
          final end = src.indexOf('}', i + 3);
          buf.writeCharCode(hex(i + 3, end));
          return end + 1;
        }
        buf.writeCharCode(hex(i + 2, i + 6));
        return i + 6;
      case '\n':
        line++;
        return i + 2;
      default:
        buf.write(n);
        return i + 2;
    }
  }

  static bool _isDigit(String c) =>
      c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57;

  static bool _isIdentStart(String c) {
    final u = c.codeUnitAt(0);
    return (u >= 65 && u <= 90) ||
        (u >= 97 && u <= 122) ||
        c == '_' ||
        c == r'$';
  }

  static bool _isIdentPart(String c) => _isIdentStart(c) || _isDigit(c);
}
