part of 'data_grid.dart';

/// Builds the editor of a cell in place of the built-in one, from [edit].
///
/// The editor fills the cell. Give [LvGridCellEdit.focusNode] to the
/// editor's focusable widget: the grid focuses it when the edit starts, and
/// commits when focus leaves it. Set [LvGridCellEdit.value] as the user
/// changes the value. Enter and Tab commit and Escape cancels, unless the
/// editor handles those keys itself.
typedef LvGridEditorBuilder<V> = Widget Function(
  BuildContext context,
  LvGridCellEdit<V> edit,
);

/// The edit of one cell, from when it starts until it is committed or
/// cancelled, for an [LvGridColumn.editorBuilder].
final class LvGridCellEdit<V> {
  LvGridCellEdit._(this._edit, this.initialValue);

  final _Edit _edit;

  /// The row's index in the data, which a sort does not change.
  int get row => _edit.row;

  /// The cell's value when the edit started.
  final V initialValue;

  /// The text typed on the cell to start the edit, for the editor to put in
  /// place of the value; `null` when the edit started another way.
  String? get typed => _edit.typed;

  /// The value the editor holds. Set it as the user changes the value: a
  /// commit commits it.
  V get value => _edit.value as V;
  set value(V value) => _edit.value = value;

  /// Why the last commit was not accepted, from [LvGridColumn.validate];
  /// `null` while none was refused. The grid shows it below the cell.
  String? get error => _edit.error;

  /// The focus node for the editor's focusable widget.
  FocusNode get focusNode => _edit.focus;

  /// Checks [value] with [LvGridColumn.validate] and, when it is accepted,
  /// hands it to [LvGridColumn.onCommit] and closes the editor. Otherwise
  /// the editor stays open with [error].
  void commit() => _edit.onCommit?.call();

  /// Closes the editor and leaves the cell's value as it was.
  void cancel() => _edit.onCancel?.call();
}

/// The editors the grid builds for a column's type of values.
enum _EditorKind { text, number, check, custom }

/// The cell being edited, from when its edit starts until it is committed
/// or cancelled.
final class _Edit {
  _Edit({
    required this.row,
    required this.columnId,
    required this.kind,
    required this.value,
    this.typed,
    String? text,
  }) : text = text == null
           ? null
           : TextEditingController.fromValue(
               TextEditingValue(
                 text: text,
                 selection: TextSelection.collapsed(offset: text.length),
               ),
             );

  /// The data row, kept up to date as rows come and go.
  int row;
  final String columnId;
  final _EditorKind kind;
  final String? typed;

  /// The value a check or custom editor holds.
  Object? value;

  /// The text of a text or number editor.
  final TextEditingController? text;

  final FocusNode focus = FocusNode(debugLabel: 'LvDataGrid editor');

  /// Why the last commit was not accepted.
  String? error;

  /// How many commits were not accepted, so a message said again is read
  /// out again.
  int rejections = 0;

  /// Whether the editor takes focus when it is built: false after focus
  /// left it with a value that was not accepted.
  bool wantsFocus = true;

  /// How many editors for this edit are in the tree: one, or none while its
  /// cell is out of view. A row that moves has two for a moment.
  int mounted = 0;

  VoidCallback? onCommit;
  VoidCallback? onCancel;

  /// What a custom editor is built from.
  LvGridCellEdit<Object?>? public;

  void dispose() {
    focus.dispose();
    text?.dispose();
  }
}

/// The border around a cell being edited, the keys that commit and cancel,
/// and the message under the cell when a value was not accepted.
class _EditorFrame extends StatefulWidget {
  const _EditorFrame({
    required this.edit,
    required this.theme,
    required this.onKey,
    required this.onGone,
    required this.child,
  });

  final _Edit edit;
  final LvGridThemeData theme;
  final KeyEventResult Function(KeyEvent event) onKey;

  /// Called when the editor leaves the tree: its node loses focus without
  /// telling anyone.
  final ValueChanged<_Edit> onGone;
  final Widget child;

  @override
  State<_EditorFrame> createState() => _EditorFrameState();
}

class _EditorFrameState extends State<_EditorFrame> {
  final OverlayPortalController _portal = OverlayPortalController(
    debugLabel: 'LvDataGrid edit message',
  );
  final LayerLink _link = LayerLink();
  int _announced = 0;

  @override
  void initState() {
    super.initState();
    _portal.show();
    widget.edit.mounted++;
    // The editor's focus node joins the tree as the editor is built.
    if (widget.edit.wantsFocus) widget.edit.focus.requestFocus();
  }

  @override
  void didUpdateWidget(_EditorFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.edit, widget.edit)) {
      oldWidget.edit.mounted--;
      widget.onGone(oldWidget.edit);
      widget.edit.mounted++;
      if (widget.edit.wantsFocus) widget.edit.focus.requestFocus();
    }
  }

  @override
  void dispose() {
    widget.edit.mounted--;
    widget.onGone(widget.edit);
    super.dispose();
  }

  void _announce(String message) {
    // Android and the web read the message's live region; iOS and macOS
    // need an announcement.
    if (defaultTargetPlatform != TargetPlatform.iOS &&
        defaultTargetPlatform != TargetPlatform.macOS) {
      return;
    }
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        message,
        Directionality.of(context),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final LvGridThemeData theme = widget.theme;
    final String? error = widget.edit.error;
    if (widget.edit.rejections != _announced) {
      _announced = widget.edit.rejections;
      if (error != null) _announce(error);
    }
    final Widget frame = DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: Border.all(
          color: error == null ? theme.focusColor : theme.errorColor,
          width: 2,
        ),
      ),
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: (FocusNode _, KeyEvent event) => widget.onKey(event),
        child: widget.child,
      ),
    );
    if (Overlay.maybeOf(context) == null) return frame;
    final TextDirection direction = Directionality.of(context);
    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: (BuildContext context) => error == null
          ? const SizedBox.shrink()
          : Align(
              alignment: Alignment.topLeft,
              child: CompositedTransformFollower(
                link: _link,
                showWhenUnlinked: false,
                targetAnchor: AlignmentDirectional.bottomStart.resolve(
                  direction,
                ),
                followerAnchor: AlignmentDirectional.topStart.resolve(
                  direction,
                ),
                child: IgnorePointer(
                  child: _ErrorMessage(message: error, theme: theme),
                ),
              ),
            ),
      child: CompositedTransformTarget(link: _link, child: frame),
    );
  }
}

/// Why an edit was not accepted, below the cell.
class _ErrorMessage extends StatelessWidget {
  const _ErrorMessage({required this.message, required this.theme});

  final String message;
  final LvGridThemeData theme;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 280),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: theme.headerColor,
        border: Border.all(color: theme.errorColor),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Semantics(
          liveRegion: true,
          child: Text(
            message,
            style: theme.cellTextStyle.copyWith(color: theme.errorColor),
          ),
        ),
      ),
    ),
  );
}

/// The text field of a text or number cell, on [EditableText].
class _TextEditor extends StatefulWidget {
  const _TextEditor({
    required this.edit,
    required this.theme,
    required this.alignment,
    required this.keyboardType,
    required this.onSubmitted,
  });

  final _Edit edit;
  final LvGridThemeData theme;
  final AlignmentGeometry alignment;
  final TextInputType keyboardType;
  final VoidCallback onSubmitted;

  @override
  State<_TextEditor> createState() => _TextEditorState();
}

class _TextEditorState extends State<_TextEditor>
    implements TextSelectionGestureDetectorBuilderDelegate {
  @override
  final GlobalKey<EditableTextState> editableTextKey =
      GlobalKey<EditableTextState>();

  @override
  bool get forcePressEnabled => false;

  @override
  bool get selectionEnabled => true;

  late final TextSelectionGestureDetectorBuilder _gestures =
      TextSelectionGestureDetectorBuilder(delegate: this);

  @override
  Widget build(BuildContext context) {
    final LvGridThemeData theme = widget.theme;
    final double x = widget.alignment.resolve(Directionality.of(context)).x;
    final Color text = theme.cellTextStyle.color ?? const Color(0xFF1F2937);
    return Padding(
      padding: theme.cellPadding,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: _gestures.buildGestureDetector(
          behavior: HitTestBehavior.translucent,
          child: EditableText(
            key: editableTextKey,
            controller: widget.edit.text!,
            focusNode: widget.edit.focus,
            style: theme.cellTextStyle,
            cursorColor: text,
            backgroundCursorColor: theme.gridLineColor,
            selectionColor: theme.selectionColor,
            textAlign: x < 0
                ? TextAlign.left
                : x > 0
                ? TextAlign.right
                : TextAlign.center,
            keyboardType: widget.keyboardType,
            textInputAction: TextInputAction.done,
            // As in a spreadsheet, the cursor goes after the value, or
            // after what was typed to start the edit, on every platform.
            selectAllOnFocus: false,
            // Keeps focus on submit: the grid moves it.
            onEditingComplete: () {},
            onSubmitted: (String _) => widget.onSubmitted(),
            rendererIgnoresPointer: true,
          ),
        ),
      ),
    );
  }
}

/// The check box of a cell of `bool` values. Space or a tap flips it.
class _CheckEditor extends StatelessWidget {
  const _CheckEditor({
    required this.edit,
    required this.theme,
    required this.alignment,
    required this.onToggle,
  });

  final _Edit edit;
  final LvGridThemeData theme;
  final AlignmentGeometry alignment;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final bool on = edit.value == true;
    final double size = (theme.cellTextStyle.fontSize ?? 13) + 3;
    return Focus(
      focusNode: edit.focus,
      onKeyEvent: (FocusNode _, KeyEvent event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.space) {
          onToggle();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Semantics(
        checked: on,
        onTap: onToggle,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onToggle,
          child: Padding(
            padding: theme.cellPadding,
            child: Align(
              alignment: alignment,
              child: CustomPaint(
                size: Size.square(size),
                painter: _CheckPainter(
                  on: on,
                  color: theme.cellTextStyle.color ?? const Color(0xFF1F2937),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CheckPainter extends CustomPainter {
  const _CheckPainter({required this.on, required this.color});

  final bool on;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(0.75),
        const Radius.circular(2),
      ),
      stroke,
    );
    if (!on) return;
    final double s = size.width;
    canvas.drawPath(
      Path()
        ..moveTo(s * 0.22, s * 0.52)
        ..lineTo(s * 0.42, s * 0.72)
        ..lineTo(s * 0.78, s * 0.3),
      stroke..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter oldDelegate) =>
      oldDelegate.on != on || oldDelegate.color != color;
}

/// Offered to screen readers on the cells of editable columns.
const CustomSemanticsAction _editAction = CustomSemanticsAction(label: 'Edit');
