import 'dart:math' as math;
import 'dart:typed_data';

/// Grid size and geometry shared by both candidates.
const int kRowCount = 1000000;
const int kColumnCount = 20;
const double kRowHeight = 36;
const double kHeaderHeight = 40;
const double kColumnWidth = 120;

/// Line height and vertical padding of a cell; see `cell.dart`.
const double kLineHeight = 18;
const double kCellVerticalPadding = 9;

/// Columns where `column % 4 == 3` hold notes of 1 to 8 words, which wrap
/// onto several lines when rows size to their content.
const List<String> _words = <String>[
  'alpha',
  'bravo',
  'calibrated',
  'delta',
  'echo',
  'foxtrot',
  'gauge',
  'harbor',
  'indigo',
  'juliet',
  'kilo',
  'lumen',
  'meter',
  'nova',
  'orbit',
  'pulse',
  'quartz',
  'radar',
  'sigma',
  'tango',
];

int _mix(int x) {
  x = (((x >> 16) ^ x) * 0x45d9f3b) & 0xFFFFFFFF;
  x = (((x >> 16) ^ x) * 0x45d9f3b) & 0xFFFFFFFF;
  return (x >> 16) ^ x;
}

int _hash(int dataRow, int column) => _mix(dataRow * kColumnCount + column);

bool isNoteColumn(int column) => column % 4 == 3;

/// The text of one cell. Computed from (row, column), so no table is stored
/// and memory differences between candidates come from the grid alone.
String cellText(int dataRow, int column) {
  final int h = _hash(dataRow, column);
  switch (column % 4) {
    case 0:
      return column == 0 ? 'Row $dataRow' : '#${h % 1000000}';
    case 1:
      return ((h % 1000000) / 100).toStringAsFixed(2);
    case 2:
      return _words[h % _words.length];
    default:
      final int n = 1 + h % 8;
      final StringBuffer b = StringBuffer();
      for (int i = 0; i < n; i++) {
        if (i > 0) b.write(' ');
        b.write(_words[(h >> (i * 3)) % _words.length]);
      }
      return b.toString();
  }
}

int _noteChars(int h) {
  final int n = 1 + h % 8;
  int length = n - 1;
  for (int i = 0; i < n; i++) {
    length += _words[(h >> (i * 3)) % _words.length].length;
  }
  return length;
}

/// A row height estimated from text length, without laying out text. This is
/// what an app has to hand TableView, which cannot measure content.
double estimateRowHeight(int dataRow) {
  int lines = 1;
  for (int column = 3; column < kColumnCount; column += 4) {
    // About 15 characters fit on one 104 px line at 13 px.
    lines = math.max(lines, (_noteChars(_hash(dataRow, column)) / 15).ceil());
  }
  return math.max(kRowHeight, lines * kLineHeight + 2 * kCellVerticalPadding);
}

/// Row order plus per-row height estimates, both indexed by data row.
class SpikeData {
  SpikeData._(this.order, this.estimatedHeights);

  factory SpikeData.create() {
    final Float64List heights = Float64List(kRowCount);
    for (int row = 0; row < kRowCount; row++) {
      heights[row] = estimateRowHeight(row);
    }
    return SpikeData._(identityOrder(), heights);
  }

  /// `order[displayRow]` is the data row shown at that position.
  final Int32List order;
  final Float64List estimatedHeights;

  SpikeData withOrder(Int32List order) => SpikeData._(order, estimatedHeights);

  double estimatedHeightAt(int displayRow) =>
      estimatedHeights[order[displayRow]];
}

Int32List identityOrder() {
  final Int32List order = Int32List(kRowCount);
  for (int i = 0; i < kRowCount; i++) {
    order[i] = i;
  }
  return order;
}

Int32List reversedOrder() {
  final Int32List order = Int32List(kRowCount);
  for (int i = 0; i < kRowCount; i++) {
    order[i] = kRowCount - 1 - i;
  }
  return order;
}

Int32List shuffledOrder(int seed) =>
    identityOrder()..shuffle(math.Random(seed));
