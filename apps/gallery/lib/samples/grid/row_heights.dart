import 'package:flutter/widgets.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

class Review {
  const Review(this.author, this.stars, this.text);

  final String author;
  final int stars;
  final String text;
}

const _reviews = <Review>[
  Review('Farah', 5, 'Exactly what I needed.'),
  Review(
    'Mateo',
    3,
    'The colour is a little darker than the photo, and the box arrived with '
        'a dent, but the lamp itself works and looks good on the desk.',
  ),
  Review('Nia', 4, 'Good value. I would buy it again, in another colour.'),
  Review(
    'Omar',
    2,
    'It took two weeks to arrive. Support answered within a day and sent a '
        'new cable, because the first one was too short to reach the socket '
        'behind the sofa.',
  ),
  Review('Lena', 5, 'Bright, quiet and easy to put together.'),
];

class GridRowHeightsSample extends StatelessWidget {
  const GridRowHeightsSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:grid]
    return LvDataGrid<Review>(
      rows: _reviews,
      rowSizing: LvGridRowSizing.content, // as tall as the tallest cell
      rowHeight: 40, // and at least this tall
      columns: [
        LvGridColumn<Review, String>(
          id: 'author',
          label: 'Author',
          width: 110,
          value: (r) => r.author,
          sizesRow: false, // never wraps, so skip measuring it
        ),
        LvGridColumn<Review, int>(
          id: 'stars',
          label: 'Stars',
          width: 90,
          value: (r) => r.stars,
          sizesRow: false,
        ),
        LvGridColumn<Review, String>(
          id: 'text',
          label: 'Review',
          width: 420,
          value: (r) => r.text,
          maxLines: null, // wrap, with no limit
        ),
      ],
    );
    // --8<-- [end:grid]
  }
}
