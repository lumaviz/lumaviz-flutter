import 'package:flutter/services.dart';

/// Off the web, copies [url] instead: the gallery takes no dependency to
/// open a browser.
void openLink(String url) => Clipboard.setData(ClipboardData(text: url));
