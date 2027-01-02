part of 'data_grid.dart';

/// The column an [LvDataGrid] is sorted by, and in which direction.
@immutable
final class LvGridSort {
  /// Sorts by the column whose [LvGridColumn.id] is [columnId].
  const LvGridSort(this.columnId, {this.ascending = true});

  /// The [LvGridColumn.id] of the column the rows are sorted by.
  final String columnId;

  /// Smallest first when true; largest first when false.
  final bool ascending;

  @override
  bool operator ==(Object other) =>
      other is LvGridSort &&
      other.columnId == columnId &&
      other.ascending == ascending;

  @override
  int get hashCode => Object.hash(columnId, ascending);

  @override
  String toString() =>
      'LvGridSort($columnId, ${ascending ? 'ascending' : 'descending'})';
}

/// The state of an [LvDataGrid] that the app can read and drive: the sort,
/// the filters, the selected rows, and how the data it shows has changed.
///
/// ![Orders sorted by total](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/grid-sort_filter.webp)
///
/// **Sort.** [sortBy] and [clearSort] set the order; a tap on a sortable
/// header goes from ascending to descending to no sort. The grid computes
/// the new order as an index array, off the UI isolate for numbers and
/// dates and for large string columns, and keeps the app's list as it is.
///
/// **Filter.** [filterBy] sets an [LvGridFilter] on a column, and [search]
/// looks for words in the text columns ([LvGridColumn.searchable]). A row
/// is shown when it meets every filter and contains every word. The grid
/// keeps the rows that pass as an index array, sorts only those, and says
/// how many there are in [shownRowCount].
///
/// **Group.** [groupBy] groups the rows that pass by one column's values,
/// under a header row each, which shows the value and how many rows the
/// group holds. Groups start expanded; [setGroupCollapsed],
/// [collapseAllGroups] and [expandAllGroups] change that, as do taps and
/// keys on a group's header.
///
/// **Columns.** [columnWidths] and [columnOrder] hold the widths and the
/// order the user gave the columns by dragging, or the app by
/// [setColumnWidth] and [columnOrder]. They go by column id, so an app can
/// save and restore them, and they outlive changes to the column list.
///
/// **Selection.** [selectedRows] holds data rows, so a sort keeps them.
/// A filter keeps them too, even for rows it hides.
/// The grid selects through taps and keys when it has an
/// [LvGridSelectionBehavior]; [selectRows], [selectRange], [setSelected]
/// and [clearSelection] do it in code, with or without one. Rows inserted
/// or removed move the selection with them, and [reset] clears it.
///
/// **Pages.** With a [pageSize], the grid shows one [page] of the rows at a
/// time, counted in the order shown, a group's header row as one; an
/// [LvGridPager] turns the pages. A new sort, filter, search or grouping
/// goes back to the first page.
///
/// **Export.** [csv] writes the rows the grid shows as CSV text, in their
/// order and with the columns in theirs, a chunk after each frame.
///
/// **Changes.** The grid reads the app's rows in place and never diffs
/// whole lists. After changing the list (or whatever answers `cellValue`),
/// call the method that says what changed. The grid then reads the row
/// count again and rebuilds the cells on screen. While unsorted, rows
/// inserted or removed above the first row on screen keep that row where it
/// is, so live data does not move what the user is reading; at the very
/// top, inserted rows come into view. While sorted or filtered, the grid
/// sorts and filters again; until it has, inserted rows show at the end.
///
/// A controller drives one grid at a time. Without one, the grid keeps its
/// own.
///
/// ```dart
/// final LvGridController controller = LvGridController();
///
/// controller.sortBy('total', ascending: false);
/// controller.filterBy('status', const LvGridFilter.values(<Object?>{'Paid'}));
/// controller.groupBy('city');
/// ```
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/grid/#the-controller).
class LvGridController extends ChangeNotifier {
  /// Creates a controller, sorted by [sort] if given.
  LvGridController({this._sort});

  final List<_RowChange> _pending = <_RowChange>[];
  final _RowBits _selected = _RowBits();
  final Map<String, LvGridFilter> _filters = <String, LvGridFilter>{};
  String? _groupedBy;
  bool _collapsedByDefault = false;

  /// The groups that are not as [_collapsedByDefault] says.
  final Set<Object?> _toggled = <Object?>{};

  /// Goes up whenever a group collapses or expands.
  int _collapseVersion = 0;
  final ValueNotifier<int?> _shownRows = ValueNotifier<int?>(null);
  String _search = '';
  List<String> _terms = const <String>[];

  /// Goes up whenever a filter, the search or the grouping changes.
  int _filterVersion = 0;

  final Map<String, double> _widths = <String, double>{};
  List<String>? _columnOrder;

  /// Goes up whenever a column's width or the column order changes.
  int _columnVersion = 0;

  /// The grid this controller drives, which [csv] reads.
  _LvDataGridState<Object?>? _grid;

  int? _pageSize;
  int _page = 0;
  final ValueNotifier<int> _pageCount = ValueNotifier<int>(1);

  /// The current sort, or `null` for the data's own order.
  LvGridSort? get sort => _sort;
  LvGridSort? _sort;

  /// Sorts the rows by the column [columnId].
  void sortBy(String columnId, {bool ascending = true}) {
    final LvGridSort next = LvGridSort(columnId, ascending: ascending);
    if (next == _sort) return;
    _sort = next;
    _page = 0;
    notifyListeners();
  }

  /// Shows the rows in the data's own order.
  void clearSort() {
    if (_sort == null) return;
    _sort = null;
    _page = 0;
    notifyListeners();
  }

  /// The filters by column id. Filters on ids the grid has no column for
  /// are kept, and do nothing.
  Map<String, LvGridFilter> get filters =>
      UnmodifiableMapView<String, LvGridFilter>(_filters);

  /// Shows only the rows that meet [filter] on the column [columnId], and
  /// every other filter. It takes the place of that column's filter.
  void filterBy(String columnId, LvGridFilter filter) {
    if (_filters[columnId] == filter) return;
    _filters[columnId] = filter;
    _filterChanged();
  }

  /// Removes the filter on the column [columnId].
  void clearFilter(String columnId) {
    if (_filters.remove(columnId) == null) return;
    _filterChanged();
  }

  /// Removes every filter. The search stays.
  void clearFilters() {
    if (_filters.isEmpty) return;
    _filters.clear();
    _filterChanged();
  }

  /// Words to look for, as typed into a search box: a row is shown when
  /// each word, without case, is in the text of one of its searchable
  /// columns ([LvGridColumn.searchable]). Empty, or only spaces, for no
  /// search.
  String get search => _search;
  set search(String value) {
    if (value == _search) return;
    _search = value;
    final List<String> terms = _searchTerms(value);
    if (listEquals(terms, _terms)) return;
    _terms = terms;
    _filterChanged();
  }

  /// How many rows the grid shows once filtered: `null` until a grid has
  /// laid out with this controller. Updated after the frame that shows
  /// them. Grouped, it counts the data rows that pass, those in collapsed
  /// groups too, and not the groups' header rows.
  ValueListenable<int?> get shownRowCount => _shownRows;

  /// How many rows a page holds, or `null` to show every row at once, the
  /// default.
  ///
  /// Pages hold the rows in the order shown, after the filters, the search
  /// and the sort; while grouped, a group's header row counts as a row, and
  /// a collapsed group's rows take no room. The grid's frozen rows are the
  /// first rows of each page. Setting it goes back to the first page.
  int? get pageSize => _pageSize;
  set pageSize(int? value) {
    assert(value == null || value > 0, 'A page holds at least one row.');
    if (value == _pageSize) return;
    _pageSize = value;
    _page = 0;
    notifyListeners();
  }

  /// The page shown, from 0, while [pageSize] is set.
  ///
  /// A page past the last shows the last one, and the grid sets [page] to
  /// it after the frame. A new sort, filter, search or grouping goes back
  /// to 0; rows inserted or removed keep the page.
  int get page => _page;
  set page(int value) {
    assert(value >= 0, 'Pages count from 0.');
    if (value == _page) return;
    _page = value;
    notifyListeners();
  }

  /// How many pages the rows shown make: 1 without a [pageSize] or with no
  /// rows. Updated after the frame that shows them, like [shownRowCount].
  ValueListenable<int> get pageCount => _pageCount;

  /// Shows the next page, if there is one.
  void nextPage() {
    if (_page < _pageCount.value - 1) page = _page + 1;
  }

  /// Shows the page before, if there is one.
  void previousPage() {
    if (_page > 0) page = _page - 1;
  }

  /// Shows the first page.
  void firstPage() => page = 0;

  /// Shows the last page.
  void lastPage() => page = _pageCount.value - 1;

  /// The column the rows are grouped by, or `null`.
  String? get groupedBy => _groupedBy;

  /// Groups the rows by the values of the column [columnId], one level
  /// deep. Groups are ordered by value, as an ascending sort of that column
  /// would order them (descending while the grid is sorted that way by
  /// it), with blank cells in a last group; rows keep the grid's sort
  /// within their group. Every group starts expanded.
  void groupBy(String columnId) {
    if (_groupedBy == columnId) return;
    _groupedBy = columnId;
    _collapsedByDefault = false;
    _toggled.clear();
    _filterChanged();
  }

  /// Shows the rows ungrouped.
  void clearGroup() {
    if (_groupedBy == null) return;
    _groupedBy = null;
    _collapsedByDefault = false;
    _toggled.clear();
    _filterChanged();
  }

  /// Whether the group of [value] is collapsed: its header shows, its rows
  /// don't. [value] is the group's value as the column reads it, and
  /// `null` for the group of blank cells.
  bool isGroupCollapsed(Object? value) =>
      _collapsedByDefault != _toggled.contains(_groupKey(value));

  /// Collapses or expands the group of [value].
  void setGroupCollapsed(Object? value, bool collapsed) {
    if (isGroupCollapsed(value) == collapsed) return;
    final Object? key = _groupKey(value);
    if (collapsed == _collapsedByDefault) {
      _toggled.remove(key);
    } else {
      _toggled.add(key);
    }
    _collapseChanged();
  }

  /// Collapses every group, those to come included.
  void collapseAllGroups() {
    if (_collapsedByDefault && _toggled.isEmpty) return;
    _collapsedByDefault = true;
    _toggled.clear();
    _collapseChanged();
  }

  /// Expands every group, those to come included.
  void expandAllGroups() {
    if (!_collapsedByDefault && _toggled.isEmpty) return;
    _collapsedByDefault = false;
    _toggled.clear();
    _collapseChanged();
  }

  /// Blank values share one group, as the grid makes them.
  static Object? _groupKey(Object? value) => _isBlank(value) ? null : value;

  void _collapseChanged() {
    _collapseVersion++;
    notifyListeners();
  }

  /// The widths set by column id, by a resize or [setColumnWidth]. Columns
  /// without one have their [LvGridColumn.width].
  Map<String, double> get columnWidths =>
      UnmodifiableMapView<String, double>(_widths);

  /// Makes the column [columnId] [width] wide, within its
  /// [LvGridColumn.minWidth] and [LvGridColumn.maxWidth].
  void setColumnWidth(String columnId, double width) {
    assert(width > 0, 'A column must have a positive width.');
    if (_widths[columnId] == width) return;
    _widths[columnId] = width;
    _columnsChanged();
  }

  /// Gives the column [columnId] its [LvGridColumn.width] again.
  void clearColumnWidth(String columnId) {
    if (_widths.remove(columnId) == null) return;
    _columnsChanged();
  }

  /// Gives every column its [LvGridColumn.width] again.
  void clearColumnWidths() {
    if (_widths.isEmpty) return;
    _widths.clear();
    _columnsChanged();
  }

  /// The column ids in the order the columns are shown, or `null` for the
  /// order of [LvDataGrid.columns].
  ///
  /// Ids the grid has no column for are passed over, and columns it leaves
  /// out keep their place after the others. Columns stay on their side of
  /// [LvDataGrid.pinnedColumns]: the first columns of [LvDataGrid.columns]
  /// stay pinned, in the order this gives them.
  List<String>? get columnOrder =>
      _columnOrder == null ? null : List<String>.unmodifiable(_columnOrder!);
  set columnOrder(List<String>? ids) {
    if (ids == null ? _columnOrder == null : listEquals(ids, _columnOrder)) {
      return;
    }
    _columnOrder = ids == null ? null : List<String>.of(ids);
    _columnsChanged();
  }

  void _columnsChanged() {
    _columnVersion++;
    notifyListeners();
  }

  /// Whether a filter or a search may hide rows.
  bool get _filtering => _filters.isNotEmpty || _terms.isNotEmpty;

  void _filterChanged() {
    _filterVersion++;
    _page = 0;
    notifyListeners();
  }

  /// Whether data row [row] is selected.
  bool isSelected(int row) => _selected[row];

  /// The selected data rows, in ascending order.
  Iterable<int> get selectedRows => _selected.rows;

  /// How many rows are selected.
  int get selectedCount => _selected.count;

  /// Selects exactly [rows], data rows, and deselects the rest.
  void selectRows(Iterable<int> rows) {
    _selected.clear();
    for (final int row in rows) {
      _selected.set(row, true);
    }
    notifyListeners();
  }

  /// Selects exactly data rows [start] (inclusive) to [end] (exclusive),
  /// such as every row with `selectRange(0, rows.length)`.
  void selectRange(int start, int end) {
    assert(start >= 0 && end >= start);
    _selected
      ..clear()
      ..addRange(start, end);
    notifyListeners();
  }

  /// Selects or deselects data row [row], and leaves the others as they are.
  void setSelected(int row, bool selected) {
    assert(row >= 0);
    if (_selected.set(row, selected)) notifyListeners();
  }

  /// Deselects every row.
  void clearSelection() {
    if (_selected.clear()) notifyListeners();
  }

  /// The rows the grid shows, as CSV text in chunks, to write out one by
  /// one or to join: `await controller.csv().join()`.
  ///
  /// The rows come in the grid's order, after the filters and the search,
  /// with the rows of collapsed groups and without the group header rows,
  /// from every page; with [pageOnly], only the rows of the page shown, and
  /// with [selectedOnly], only the selected ones among them. The columns
  /// come in the order shown, under a header line of their labels. A sort,
  /// filter or grouping still being worked out is waited for.
  ///
  /// Each value is written as [LvGridColumn.csv] says. Fields are
  /// separated by commas and quoted when they hold a comma, a quote or a
  /// line break, and each line ends with CRLF, as RFC 4180 has it.
  ///
  /// Values are read on the UI isolate in slices, one after each frame,
  /// each as long as the frame leaves free (2 to 10 ms) and each a chunk,
  /// so the grid keeps scrolling while a long export runs; pausing the
  /// subscription pauses it. Rows inserted or removed
  /// during the export, and the grid going away, end the stream with a
  /// [StateError].
  ///
  /// Spreadsheets may run a field that starts with `=`, `+`, `-` or `@` as
  /// a formula. When the data comes from people you don't trust, escape
  /// such text with [LvGridColumn.csv].
  ///
  /// Throws a [StateError] when no grid is using this controller.
  Stream<String> csv({bool selectedOnly = false, bool pageOnly = false}) {
    final _LvDataGridState<Object?>? grid = _grid;
    if (grid == null) {
      throw StateError('No LvDataGrid is using this controller.');
    }
    return grid._csv(selectedOnly: selectedOnly, pageOnly: pageOnly);
  }

  /// [count] rows were inserted, the first of them at [index].
  void rowsInserted(int index, int count) {
    assert(index >= 0 && count >= 0);
    if (count == 0) return;
    _selected.insert(index, count);
    _pending.add(_RowChange(_ChangeKind.insert, index, count));
    notifyListeners();
  }

  /// [count] rows were removed, starting at [index].
  void rowsRemoved(int index, int count) {
    assert(index >= 0 && count >= 0);
    if (count == 0) return;
    _selected.remove(index, count);
    _pending.add(_RowChange(_ChangeKind.remove, index, count));
    notifyListeners();
  }

  /// The values in row [index] changed.
  void rowChanged(int index) {
    assert(index >= 0);
    _pending.add(_RowChange(_ChangeKind.change, index, 1));
    notifyListeners();
  }

  /// Anything may have changed: the grid reads its rows again, and the
  /// selection is cleared.
  void reset() {
    _selected.clear();
    _pending
      ..clear()
      ..add(const _RowChange(_ChangeKind.reset, 0, 0));
    notifyListeners();
  }

  @override
  void dispose() {
    _shownRows.dispose();
    _pageCount.dispose();
    super.dispose();
  }

  /// Takes the changes since the last call, in order.
  List<_RowChange> _takePending() {
    if (_pending.isEmpty) return const <_RowChange>[];
    final List<_RowChange> changes = List<_RowChange>.of(_pending);
    _pending.clear();
    return changes;
  }
}

enum _ChangeKind { insert, remove, change, reset }

/// One change to the rows: [count] rows at [index].
@immutable
final class _RowChange {
  const _RowChange(this.kind, this.index, this.count);

  final _ChangeKind kind;
  final int index;
  final int count;
}
