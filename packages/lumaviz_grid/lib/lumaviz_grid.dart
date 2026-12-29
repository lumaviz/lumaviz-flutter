/// A data grid for a million rows, built on Flutter's widgets layer.
///
/// So far: `LvDataGrid` over the app's own list or an index callback, typed
/// columns with formatters and cell builders, a pinned header row, pinned
/// leading columns and frozen rows, stacked headers, content-sized rows,
/// columns that resize and reorder, editable cells, and keyboard focus on
/// every cell, themed by `LvGridThemeData`. An `LvGridController` holds the
/// sort, the filters, the grouping, the selection and the columns' widths
/// and order, hears of rows that change in place, and exports the rows
/// shown as CSV. Pagination comes next.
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
        LvGridRowSizing,
        LvGridSelectionBehavior,
        LvGridSelectionMode,
        LvGridSort,
        LvGridTextMatch;
