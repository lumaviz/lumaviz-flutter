/// Maps Material themes (`material_ui`) onto Lumaviz theme tokens, so Lumaviz
/// components follow a Material app's look.
///
/// [LvMaterialTheme] gives the components below it tokens built from the
/// ambient Material `Theme`, and keeps them in step as it changes.
/// [LvMaterialTokens] builds the same tokens from a `ColorScheme` and
/// `TextTheme` directly.
///
/// The adapter only maps colours and text styles. It never wraps or forks a
/// Lumaviz component, and the components themselves don't depend on
/// Material.
library;

import 'src/material_theme.dart';
import 'src/material_tokens.dart';

export 'src/material_theme.dart';
export 'src/material_tokens.dart';
