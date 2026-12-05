import 'package:flutter/widgets.dart';

/// Material icons that point in the reading direction but don't mirror
/// themselves in right-to-left screens. These copies do
/// (`matchTextDirection`), so in Arabic the arrow goes the other way.
///
/// Same code points as `Icons.login_rounded` and `Icons.logout_rounded`;
/// const, so the icon font is still tree-shaken.
abstract final class DirectionalIcons {
  static const IconData login = IconData(
    0xf88a,
    fontFamily: 'MaterialIcons',
    matchTextDirection: true,
  );
  static const IconData logout = IconData(
    0xf88b,
    fontFamily: 'MaterialIcons',
    matchTextDirection: true,
  );
}
