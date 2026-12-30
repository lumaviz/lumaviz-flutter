---
title: Group rows in a Flutter data grid
description: Group the rows of a Lumaviz Flutter data grid by a column's values, with a header row for each group that shows its count and collapses and expands, from touch, the keyboard or code.
image: grid-groups.png
---

# Groups

```dart
controller.groupBy('status');
controller.clearGroup();
```

Grouping puts the rows that pass the filters under a header row for each value of the column. The header shows the value as the column shows it, with how many rows the group holds.

![Orders grouped by status and searched for a city, two groups collapsed](../assets/images/grid-groups.png)

## Order

Groups follow the column's sort order: ascending, or descending while the grid is sorted that way by that column. Blank cells make a last group. Rows keep the grid's sort within their group.

## Collapse and expand

Groups start expanded. A tap on a header, Space, Enter, or Left and Right on it collapse and expand it. In code:

```dart
controller.setGroupCollapsed('Delivered', true);
controller.collapseAllGroups();
controller.expandAllGroups();
final bool collapsed = controller.isGroupCollapsed('Delivered');
```

A group is named by its value, as the column reads it.

## How it works

Values are read once, in slices after frames, and the grouped rows are the same `Int32List` of row indices with each header as a negative entry. Collapsing a group needs no new read.

Headers span the grid, stay put as it scrolls sideways, keep `rowHeight` with either row sizing, and tell screen readers the value, the count and whether the group is expanded. Right to left, the chevron sits on the right and points left when collapsed.

While [paged](pages-and-csv.md), a group's header row counts as a row, and a collapsed group's rows take no room. A [CSV export](pages-and-csv.md#csv-export) includes the rows of collapsed groups, without the header rows.

One level of grouping for now. Nested groups and group summaries, such as sums, are next.
