import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Keeps the page shown and the browser's address the same, so links, the
/// back button and bookmarks work. A page is a path such as `/charts/line`.
class GalleryRouter extends RouterDelegate<Uri> with ChangeNotifier {
  GalleryRouter(this._location, this._builder);

  final Widget Function(BuildContext context, Uri location) _builder;
  Uri _location;

  /// The page shown.
  Uri get location => _location;

  @override
  Uri get currentConfiguration => _location;

  /// Shows the page at [path].
  void go(String path) {
    final Uri next = Uri.parse(path);
    if (next == _location) return;
    _location = next;
    notifyListeners();
  }

  @override
  Future<void> setNewRoutePath(Uri configuration) {
    _location = configuration;
    return SynchronousFuture<void>(null);
  }

  @override
  Future<bool> popRoute() {
    if (_location.path == '/') return SynchronousFuture<bool>(false);
    go('/');
    return SynchronousFuture<bool>(true);
  }

  @override
  Widget build(BuildContext context) => _builder(context, _location);
}

/// Reads and writes the address as it is.
class UriParser extends RouteInformationParser<Uri> {
  const UriParser();

  @override
  Future<Uri> parseRouteInformation(RouteInformation routeInformation) =>
      SynchronousFuture<Uri>(routeInformation.uri);

  @override
  RouteInformation restoreRouteInformation(Uri configuration) =>
      RouteInformation(uri: configuration);
}

/// Gives the widgets below a way to change the page.
class GalleryNavigation extends InheritedWidget {
  const GalleryNavigation({super.key, required this.go, required super.child});

  final ValueChanged<String> go;

  static ValueChanged<String> of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<GalleryNavigation>()!.go;

  @override
  bool updateShouldNotify(GalleryNavigation oldWidget) => false;
}
