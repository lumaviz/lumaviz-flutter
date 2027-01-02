---
title: Pagination and CSV export for a Flutter data grid
description: Show a Lumaviz Flutter data grid a page at a time with a ready-made pager, and export the rows shown as CSV, streamed without blocking the UI.
image: grid.png
---

# Pages and CSV

## Pages

```dart
controller.pageSize = 50;

Column(
  children: <Widget>[
    Expanded(child: LvDataGrid<Order>(rows: orders, columns: columns, controller: controller)),
    LvGridPager(controller: controller),
  ],
)
```

`pageSize` shows the rows that many at a time; `null` turns pages off. `page` (from 0), `nextPage`, `previousPage`, `firstPage` and `lastPage` turn them, and `pageCount` says how many there are, after the frame that shows them.

Pages hold the rows in the order shown, after the filters, the search and the sort. Grouped, a group's header row counts as a row, and a collapsed group's rows take no room. Each page starts at its top, and its first rows are the frozen ones.

A new sort, filter, search or grouping goes back to the first page. Rows inserted or removed keep the page, and a page past the last shows the last.

### The pager

`LvGridPager` has first, previous, next and last buttons around "Page 3 of 20". Place it under the grid or anywhere else. Its buttons take focus and are pressed with Enter or Space, it mirrors right to left, and screen readers hear the page as a live region. `label` gives other text:

```dart
LvGridPager(
  controller: controller,
  label: (int page, int pageCount) => 'Seite ${page + 1} von $pageCount',
)
```

## CSV export

`controller.csv()` gives the rows the grid shows as a `Stream<String>` of CSV text:

```dart
import 'dart:convert';
import 'dart:io';

// Write the chunks to a file as they come…
final IOSink sink = File(path).openWrite();
await sink.addStream(controller.csv().transform(utf8.encoder));
await sink.close();

// …or join them.
final String text = await controller.csv().join();
```

- **Rows:** in the order shown, after the filters and the search, from every page, including the rows of collapsed groups and without the group header rows. `pageOnly: true` keeps the page shown, and `selectedOnly: true` the selected rows.
- **Columns:** in the order shown, under a header line of their labels.
- **Values:** numbers as Dart writes them, without a trailing `.0` and the same on the web; dates in ISO 8601; `true` and `false`; empty for blanks; strings as they are; other types through the column's formatter. A column's `csv: (value) => ...` writes its own text.
- **Format:** fields quoted as RFC 4180 has it, and lines that end with CRLF.

Values are read on the UI isolate in slices, one after each frame and as long as the frame leaves free (2 to 10 ms), so the grid keeps scrolling during a long export. Pausing the subscription pauses it. A sort or filter still being worked out is waited for. Rows inserted or removed during the export, or the grid going away, end it with a `StateError`.

!!! warning "Formulas"
    Spreadsheets may run a field that starts with `=`, `+`, `-` or `@` as a formula. When the data comes from people you don't trust, escape such text in the column's `csv`.
