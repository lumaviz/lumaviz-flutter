---
title: Sort, filter and search a Flutter data grid
description: Sort a million rows off the UI isolate, filter with conditions as plain data, and search across columns in a Lumaviz Flutter data grid. The app's list is never copied.
image: images/grid.png
---

# Sort, filter and search

[[sample grid/sort_filter:controller]]

All three live in the grid's [controller](index.md#the-controller).

## Sort

A tap on a header sorts by its column: ascending, then descending, then the data's own order. In code:

```dart
controller.sortBy('total', ascending: false);
controller.clearSort();
final LvGridSort? sort = controller.sort;
```

The order is an `Int32List` of row indices; your list is never copied or reordered. Text compares without case, ties keep the data's order, and blank values go last.

Numbers, dates and booleans sort in a background isolate. A text column over 5,000 rows sorts in runs of a quarter of it, each in its own background isolate as soon as it is read, and one more isolate merges them. Smaller text columns sort on the UI isolate, so the order shows on the next frame. The values are read on the UI isolate in slices, one after each frame and as long as the frame leaves free (2 to 10 ms), so the grid keeps scrolling while a million rows sort.

`sortable: false` turns a column's sort off, and `compare: (a, b) => ...` gives it an order of its own, run on the UI isolate.

!!! note "On the web"
    Browsers give Flutter no background isolate, so on the web the sort itself runs on the UI thread: a text sort over a million rows pauses the page for a moment. Reading the values still comes in slices.

## Filter

Filters are plain data, one per column, and every one must match:

```dart
controller.filterBy('total', const LvGridFilter.range(min: 100));
controller.filterBy('status', const LvGridFilter.values(<Object?>{'Paid', 'Shipped'}));
controller.filterBy('customer', const LvGridFilter.text('ada', match: LvGridTextMatch.startsWith));
controller.clearFilter('total');
controller.clearFilters();
```

| Filter | Keeps the rows whose cell |
| --- | --- |
| `LvGridFilter.text(text, match: ...)` | Text, as the column shows it, contains, equals, starts with or ends with `text`, without case |
| `LvGridFilter.range(min: ..., max: ...)` | Value lies from `min` to `max`, both included; numbers and dates |
| `LvGridFilter.values({...})` | Value is one of a set; put `null` in it to keep blanks |
| `LvGridFilter.blank()` | Is blank: `null`, empty or NaN; `blank: false` for the others |
| `LvGridFilter.where((value) => ...)` | Passes your own test |

A funnel in the header marks a filtered column. `controller.shownRowCount` says how many rows pass:

```dart
ValueListenableBuilder<int?>(
  valueListenable: controller.shownRowCount,
  builder: (context, shown, _) => Text('${shown ?? orders.length} rows'),
)
```

## Search

```dart
controller.search = 'lima 10';
```

A search keeps the rows that contain every word, without case, in their text columns. `searchable: true` adds a number or date column's formatted text, and `searchable: false` leaves a text column out.

Text is matched on the UI isolate up to 5,000 rows, and in a background isolate above that. Only the rows that pass are sorted.

## Changes and order

A new sort, filter or search goes back to the first [page](pages-and-csv.md). Rows inserted or removed while sorted or filtered are sorted and filtered again; until the new order arrives, inserted rows show at the end.
