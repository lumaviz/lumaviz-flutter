import 'package:flutter/widgets.dart';

import 'catalog.dart';
import 'home.dart';
import 'open_link.dart';
import 'router.dart';
import 'theme.dart';
import 'widgets.dart';

/// The docs site, where `/demo/` is this gallery.
const String docsSite = 'https://lumaviz.github.io/lumaviz-flutter/';

/// The repository's files on GitHub.
const String repository = 'https://github.com/lumaviz/lumaviz-flutter';

/// The bar at the top, the menu at the side, and the page between them.
/// While the search holds text, its results take the page's place.
class Shell extends StatefulWidget {
  const Shell({
    super.key,
    required this.path,
    required this.onToggleTheme,
    required this.child,
  });

  final String path;
  final VoidCallback onToggleTheme;
  final Widget child;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final TextEditingController _search = TextEditingController();
  final FocusNode _searchFocus = FocusNode(debugLabel: 'Search samples');
  bool _menuOpen = false;

  @override
  void didUpdateWidget(Shell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) {
      _search.clear();
      _menuOpen = false;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// Goes to [path], or back to it from the search's results.
  void _go(String path) {
    _search.clear();
    _searchFocus.unfocus();
    setState(() => _menuOpen = false);
    GalleryNavigation.of(context)(path);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) {
      final bool wide = constraints.maxWidth >= 900;
      final Widget page = ListenableBuilder(
        listenable: _search,
        builder: (BuildContext context, Widget? child) {
          final String query = _search.text.trim();
          return query.isEmpty
              ? child!
              : SearchResults(query: query, onOpen: _go);
        },
        child: widget.child,
      );
      final Widget menu = _Menu(path: widget.path, onSelect: _go);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _TopBar(
            wide: wide,
            menuOpen: _menuOpen,
            onMenu: () => setState(() => _menuOpen = !_menuOpen),
            onHome: () => _go('/'),
            onToggleTheme: widget.onToggleTheme,
            search: SearchBox(
              controller: _search,
              focusNode: _searchFocus,
              hint: 'Search samples',
            ),
          ),
          Expanded(
            child: wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      SizedBox(width: 248, child: menu),
                      Expanded(child: page),
                    ],
                  )
                : _menuOpen
                ? menu
                : page,
          ),
        ],
      );
    },
  );
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.wide,
    required this.menuOpen,
    required this.onMenu,
    required this.onHome,
    required this.onToggleTheme,
    required this.search,
  });

  final bool wide;
  final bool menuOpen;
  final VoidCallback onMenu;
  final VoidCallback onHome;
  final VoidCallback onToggleTheme;
  final Widget search;

  @override
  Widget build(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    final bool dark = colors.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: FocusTraversalGroup(
        child: Row(
          children: <Widget>[
            if (!wide) ...<Widget>[
              GalleryButton(
                label: menuOpen ? 'Close' : 'Menu',
                onPressed: onMenu,
              ),
              const SizedBox(width: 12),
            ],
            Pressable(
              label: 'Lumaviz gallery home',
              onPressed: onHome,
              builder: (BuildContext context, bool active) => Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const LogoMark(size: 26),
                  if (wide) ...<Widget>[
                    const SizedBox(width: 10),
                    Text(
                      'Lumaviz',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: active ? colors.accent : colors.text,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(width: wide ? 32 : 12),
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: search,
                ),
              ),
            ),
            const SizedBox(width: 12),
            if (wide) ...<Widget>[
              GalleryButton(label: 'Docs', onPressed: () => openLink(docsSite)),
              const SizedBox(width: 8),
              GalleryButton(
                label: 'GitHub',
                onPressed: () => openLink(repository),
              ),
              const SizedBox(width: 8),
            ],
            GalleryButton(
              label: dark ? 'Light' : 'Dark',
              semanticLabel: dark ? 'Light theme' : 'Dark theme',
              onPressed: onToggleTheme,
            ),
          ],
        ),
      ),
    );
  }
}

class _Menu extends StatelessWidget {
  const _Menu({required this.path, required this.onSelect});

  final String path;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    Widget item(String title, String route) => _MenuItem(
      title: title,
      selected: path == route || (path == '/grid' && route == '/grid/million'),
      onPressed: () => onSelect(route),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: BorderDirectional(end: BorderSide(color: colors.border)),
      ),
      child: FocusTraversalGroup(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              item('Overview', '/'),
              _MenuItem(
                title: 'Playground',
                selected: path.startsWith('/playground'),
                onPressed: () => onSelect('/playground'),
              ),
              const _MenuHeading('Whole screens'),
              for (final Sample s in showcases) item(s.title, s.route),
              for (final SampleGroup group in groups) ...<Widget>[
                _MenuHeading(group.title),
                for (final Sample s in group.samples) item(s.title, s.route),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuHeading extends StatelessWidget {
  const _MenuHeading(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 18, 10, 6),
    child: Semantics(
      header: true,
      child: Text(
        title,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: GalleryTheme.of(context).muted,
        ),
      ),
    ),
  );
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.title,
    required this.selected,
    required this.onPressed,
  });

  final String title;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    return Pressable(
      label: title,
      selected: selected,
      onPressed: onPressed,
      builder: (BuildContext context, bool active) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? colors.selection
              : active
              ? colors.background
              : null,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected || active ? colors.accent : colors.text,
          ),
        ),
      ),
    );
  }
}
