/// Maps Cupertino themes (`cupertino_ui`) onto Lumaviz theme tokens, so
/// Lumaviz components follow an iOS-style app's look.
///
/// [LvCupertinoTheme] gives the components below it tokens built from the
/// ambient `CupertinoTheme` and Apple's system colours, and keeps them in
/// step with the theme, light and dark appearance, and increased contrast.
/// [LvCupertinoTokens] builds the same tokens from a `CupertinoThemeData`
/// directly.
///
/// The adapter only maps colours and text styles. It never wraps or forks a
/// Lumaviz component, and the components themselves don't depend on
/// Cupertino.
library;

import 'src/cupertino_theme.dart';
import 'src/cupertino_tokens.dart';

export 'src/cupertino_theme.dart';
export 'src/cupertino_tokens.dart';
