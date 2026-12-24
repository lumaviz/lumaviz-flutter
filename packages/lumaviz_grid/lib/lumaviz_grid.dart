/// A data grid for a million rows, built on Flutter's widgets layer.
///
/// So far: `LvDataGrid` over the app's own list or an index callback, typed
/// columns with formatters and cell builders, a pinned header row and
/// pinned leading columns, row stripes and grid lines from
/// `LvGridThemeData`, and an `LvGridController` for rows that change in
/// place. Sort, filter, group, content-sized rows, selection and keyboard
/// navigation come next.
library;

export 'src/data_grid.dart'
    show
        LvDataGrid,
        LvGridCellBuilder,
        LvGridCellValue,
        LvGridColumn,
        LvGridController;
