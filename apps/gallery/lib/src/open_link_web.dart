import 'dart:js_interop';

@JS('window.open')
external void _open(JSString url, JSString target);

/// Opens [url] in a new tab.
void openLink(String url) => _open(url.toJS, '_blank'.toJS);
