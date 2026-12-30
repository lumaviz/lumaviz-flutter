/// A data grid for a million rows, built on Flutter's widgets layer.
///
/// `LvDataGrid` reads the app's own list or an index callback, with typed
/// columns, formatters and cell builders, a pinned header row, pinned
/// leading columns and frozen rows, stacked headers, content-sized rows,
/// columns that resize and reorder, editable cells, keyboard focus on every
/// cell and a right-to-left layout, themed by `LvGridThemeData`. An
/// `LvGridController` holds the sort, the filters, the grouping, the
/// selection, the columns' widths and order, and the page shown, hears of
/// rows that change in place, and exports the rows shown as CSV; an
/// `LvGridPager` turns the pages.
library;

export 'src/data_grid.dart'
    show
        LvDataGrid,
        LvGridCellBuilder,
        LvGridCellEdit,
        LvGridCellValue,
        LvGridColumn,
        LvGridController,
        LvGridEditorBuilder,
        LvGridFilter,
        LvGridHeaderGroup,
        LvGridPager,
        LvGridPagerLabel,
        LvGridRowSizing,
        LvGridSelectionBehavior,
        LvGridSelectionMode,
        LvGridSort,
        LvGridTextMatch;
