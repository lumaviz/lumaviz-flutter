import 'package:flutter/widgets.dart';

import '../samples/charts/area.dart';
import '../samples/charts/axis_fit_visible.dart';
import '../samples/charts/axis_format.dart';
import '../samples/charts/axis_log.dart';
import '../samples/charts/axis_time.dart';
import '../samples/charts/bar.dart';
import '../samples/charts/bar_labels.dart';
import '../samples/charts/bar_negative.dart';
import '../samples/charts/candlestick.dart';
import '../samples/charts/combination.dart';
import '../samples/charts/dashed_line.dart';
import '../samples/charts/gradient_area.dart';
import '../samples/charts/legend.dart';
import '../samples/charts/line.dart';
import '../samples/charts/live.dart';
import '../samples/charts/lollipop.dart';
import '../samples/charts/scatter.dart';
import '../samples/charts/sparkline.dart';
import '../samples/charts/step.dart';
import '../samples/charts/synced.dart';
import '../samples/charts/trackball.dart';
import '../samples/charts/zoom_pan.dart';
import '../samples/gauges/custom_needle.dart';
import '../samples/gauges/half_circle.dart';
import '../samples/gauges/linear_levels.dart';
import '../samples/gauges/progress_ring.dart';
import '../samples/gauges/slider.dart';
import '../samples/gauges/speedometer.dart';
import '../samples/gauges/thermometer.dart';
import '../samples/gauges/thermostat.dart';
import '../samples/gauges/two_scales.dart';
import '../samples/grid/basic.dart';
import '../samples/grid/cell_builders.dart';
import '../samples/grid/csv.dart';
import '../samples/grid/editing.dart';
import '../samples/grid/groups.dart';
import '../samples/grid/pages.dart';
import '../samples/grid/pinned.dart';
import '../samples/grid/right_to_left.dart';
import '../samples/grid/row_heights.dart';
import '../samples/grid/selection.dart';
import '../samples/grid/sort_filter.dart';
import '../samples/grid/stacked_headers.dart';
import '../samples/showcase/plant_monitor.dart';
import '../samples/showcase/shop_dashboard.dart';
import '../samples/theming/brand.dart';
import 'demos/grid.dart';

/// One example in the gallery. Its [id] is its route (`#/charts/line`), its
/// source file (`lib/samples/charts/line.dart`) and its picture in the docs
/// (`samples/charts-line.webp`).
@immutable
class Sample {
  const Sample(
    this.id,
    this.title,
    this.summary,
    this.builder, {
    required this.docs,
    this.source,
    this.extraSources = const <String>[],
    this.keywords = '',
    this.height = 440,
    this.thumbnail,
  });

  final String id;
  final String title;
  final String summary;
  final WidgetBuilder builder;

  /// The page of the docs site about it, such as `charts/line/`.
  final String docs;

  /// The file shown as its code, when it isn't `lib/samples/<id>.dart`.
  final String? source;

  /// Other files the sample needs, shown after its own.
  final List<String> extraSources;

  /// More words that find it in the search.
  final String keywords;

  /// How tall the sample is on its page.
  final double height;

  /// What its card shows, when the sample itself is too heavy for that.
  final WidgetBuilder? thumbnail;

  String get route => '/$id';

  List<String> get sources => <String>[
    source ?? 'lib/samples/$id.dart',
    ...extraSources,
  ];

  /// Whether every word of [query] is somewhere in its texts.
  bool matches(String query) {
    final String text = '$title $summary $keywords $id'.toLowerCase();
    return query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .every((String word) => text.contains(word));
  }
}

/// Samples under one heading of the menu and the home page.
@immutable
class SampleGroup {
  const SampleGroup(this.title, this.summary, this.samples);

  final String title;
  final String summary;
  final List<Sample> samples;
}

const String _orders = 'lib/samples/grid/orders.dart';
const String _panel = 'lib/samples/showcase/panel.dart';

/// Whole screens, made of every component.
final List<Sample> showcases = <Sample>[
  Sample(
    'showcase/shop_dashboard',
    'Shop dashboard',
    'KPIs with sparklines, revenue, a target gauge and the latest orders.',
    (_) => const ShopDashboard(),
    docs: 'catalogue/',
    extraSources: const <String>[_panel, _orders],
    keywords: 'sales business kpi analytics',
    height: 872,
  ),
  Sample(
    'showcase/plant_monitor',
    'Plant monitor',
    'Three pumps streaming live, with gauges, a setpoint and an event log.',
    (_) => const PlantMonitor(),
    docs: 'catalogue/',
    extraSources: const <String>[_panel],
    keywords: 'iot sensor real-time industrial',
    height: 980,
  ),
];

/// Every sample, in the order of the menu.
final List<SampleGroup> groups = <SampleGroup>[
  SampleGroup(
    'Chart types',
    'The built-in series. Any of them can share a chart.',
    <Sample>[
      Sample(
        'charts/line',
        'Line',
        'Three series on a category axis, with a legend and a trackball.',
        (_) => const LineSample(),
        docs: 'charts/line/',
        keywords: 'trend series',
      ),
      Sample(
        'charts/area',
        'Area',
        'Filled down to a baseline, one series over another.',
        (_) => const AreaSample(),
        docs: 'charts/area/',
        keywords: 'fill',
      ),
      Sample(
        'charts/step',
        'Step line',
        'A value that holds until it changes, on a date-time axis.',
        (_) => const StepSample(),
        docs: 'charts/step/',
        keywords: 'price stairs',
      ),
      Sample(
        'charts/bar',
        'Bar',
        'One bar for each category, with a tooltip.',
        (_) => const BarSample(),
        docs: 'charts/bar/',
        keywords: 'column category',
      ),
      Sample(
        'charts/scatter',
        'Scatter',
        'Two groups of points in any order. Zoom and pan both ways.',
        (_) => const ScatterSample(),
        docs: 'charts/scatter/',
        keywords: 'dots bubble correlation',
      ),
      Sample(
        'charts/combination',
        'Combination',
        'Bars, a moving average and a target line in one chart.',
        (_) => const CombinationSample(),
        docs: 'charts/combination/',
        keywords: 'mixed combo',
      ),
      Sample(
        'charts/sparkline',
        'Sparklines',
        'Small line, area and bar charts for tiles, tables and text.',
        (_) => const SparklineSample(),
        docs: 'charts/sparklines/',
        keywords: 'kpi micro inline',
        height: 340,
      ),
    ],
  ),
  SampleGroup(
    'Custom drawing',
    'A renderer draws a series your own way, in a few lines.',
    <Sample>[
      Sample(
        'charts/candlestick',
        'Candlestick',
        'Open, high, low and close, from a renderer of 30 lines.',
        (_) => const CandlestickSample(),
        docs: 'charts/custom-renderers/',
        keywords: 'ohlc finance stock trading',
      ),
      Sample(
        'charts/dashed_line',
        'Dashed line',
        'A forecast in dashes, after the actual values.',
        (_) => const DashedLineSample(),
        docs: 'charts/custom-renderers/',
        keywords: 'dotted forecast',
      ),
      Sample(
        'charts/gradient_area',
        'Gradient area',
        'An area that fades towards the bottom of the plot.',
        (_) => const GradientAreaSample(),
        docs: 'charts/custom-renderers/',
        keywords: 'shader fade',
      ),
      Sample(
        'charts/lollipop',
        'Lollipop',
        'A chart type of your own: a stem and a dot.',
        (_) => const LollipopSample(),
        docs: 'charts/custom-renderers/',
      ),
      Sample(
        'charts/bar_negative',
        'Gains and losses',
        'Rounded bars, coloured by their sign.',
        (_) => const BarNegativeSample(),
        docs: 'charts/bar/',
        keywords: 'negative profit column rounded',
      ),
      Sample(
        'charts/bar_labels',
        'Value labels',
        'The built-in bars, with each value written above.',
        (_) => const BarLabelsSample(),
        docs: 'charts/bar/',
        keywords: 'data labels text column',
      ),
    ],
  ),
  SampleGroup('Axes', 'Numbers, dates, categories and powers of ten.', <Sample>[
    Sample(
      'charts/axis_time',
      'Date-time axis',
      'A year of readings. Zoom in, and months turn into days.',
      (_) => const AxisTimeSample(),
      docs: 'charts/axes/',
      keywords: 'calendar timeline',
    ),
    Sample(
      'charts/axis_log',
      'Log axis',
      'Growth over six orders of magnitude.',
      (_) => const AxisLogSample(),
      docs: 'charts/axes/',
      keywords: 'logarithmic exponential',
    ),
    Sample(
      'charts/axis_format',
      'Label formats',
      'Labels such as \$241k, from a formatter of your own.',
      (_) => const AxisFormatSample(),
      docs: 'charts/axes/',
      keywords: 'currency number intl',
    ),
    Sample(
      'charts/axis_fit_visible',
      'Fit the visible points',
      'The y-axis follows the points in view as you zoom and pan.',
      (_) => const AxisFitVisibleSample(),
      docs: 'charts/axes/',
      keywords: 'auto scale range',
    ),
  ]),
  SampleGroup(
    'Interaction and live data',
    'Touch, mouse, keyboard, and a thousand points a second.',
    <Sample>[
      Sample(
        'charts/zoom_pan',
        'Zoom and pan',
        'A million points. Scroll or pinch to zoom, drag to pan.',
        (_) => const ZoomPanSample(),
        docs: 'charts/zoom-and-pan/',
        keywords: 'large big data performance',
      ),
      Sample(
        'charts/trackball',
        'Trackball with your own box',
        'Hover to read every series, in a widget of your own.',
        (_) => const TrackballSample(),
        docs: 'charts/trackball-and-tooltip/',
        keywords: 'tooltip crosshair hover builder',
      ),
      Sample(
        'charts/legend',
        'Legend',
        'Tap an item to hide its series. One starts hidden.',
        (_) => const LegendSample(),
        docs: 'charts/legend/',
        keywords: 'toggle hide',
      ),
      Sample(
        'charts/synced',
        'Charts in step',
        'Two charts share a controller: zoom one, and both move.',
        (_) => const SyncedSample(),
        docs: 'charts/zoom-and-pan/',
        keywords: 'sync linked controller',
      ),
      Sample(
        'charts/live',
        'Live data',
        'Three sensors at 1,000 points a second each.',
        (_) => const LiveSample(),
        docs: 'charts/real-time/',
        keywords: 'real-time streaming socket',
      ),
    ],
  ),
  SampleGroup(
    'Data grid',
    'Rows read in place, and a million of them if you need it.',
    <Sample>[
      Sample(
        'grid/basic',
        'Basics',
        'Your own list, typed columns and formats.',
        (_) => const GridBasicSample(),
        docs: 'grid/data-and-columns/',
        keywords: 'table datatable',
        height: 380,
      ),
      Sample(
        'grid/million',
        'A million rows',
        'Sort, search, group, select, edit and export up to 1M orders.',
        (_) => const GridDemo(),
        docs: 'grid/performance/',
        source: 'lib/src/demos/grid.dart',
        keywords: 'large big data performance',
        height: 640,
        thumbnail: (_) => const _MillionThumbnail(),
      ),
      Sample(
        'grid/sort_filter',
        'Sort, filter and search',
        'From the headers, and from code through the controller.',
        (_) => const GridSortFilterSample(),
        docs: 'grid/sort-filter-search/',
        extraSources: const <String>[_orders],
        keywords: 'order query',
      ),
      Sample(
        'grid/groups',
        'Groups',
        'Rows under a header for each value, which collapse.',
        (_) => const GridGroupsSample(),
        docs: 'grid/groups/',
        extraSources: const <String>[_orders],
        keywords: 'collapse expand',
      ),
      Sample(
        'grid/pinned',
        'Pinned columns and frozen rows',
        'The first column and the totals row stay in view.',
        (_) => const GridPinnedSample(),
        docs: 'grid/columns-and-headers/',
        keywords: 'freeze sticky',
      ),
      Sample(
        'grid/stacked_headers',
        'Stacked headers',
        'Headers over groups of columns, in levels.',
        (_) => const GridStackedHeadersSample(),
        docs: 'grid/columns-and-headers/',
        keywords: 'multi level span',
        height: 420,
      ),
      Sample(
        'grid/cell_builders',
        'Widgets in cells',
        'Chips, meters and sparklines, still sorted by value.',
        (_) => const GridCellBuildersSample(),
        docs: 'grid/data-and-columns/',
        keywords: 'custom template builder',
        height: 420,
      ),
      Sample(
        'grid/editing',
        'Editing',
        'Text, number and check box editors, with validation.',
        (_) => const GridEditingSample(),
        docs: 'grid/editing/',
        keywords: 'input form validate',
        height: 380,
      ),
      Sample(
        'grid/selection',
        'Selection',
        'Select rows by mouse, touch or keyboard, and add them up.',
        (_) => const GridSelectionSample(),
        docs: 'grid/selection-and-keyboard/',
        extraSources: const <String>[_orders],
        keywords: 'multi select',
      ),
      Sample(
        'grid/row_heights',
        'Rows that fit their text',
        'Each row is as tall as its text needs.',
        (_) => const GridRowHeightsSample(),
        docs: 'grid/data-and-columns/',
        keywords: 'wrap auto height',
      ),
      Sample(
        'grid/pages',
        'Pages',
        'Twenty rows at a time, with a pager below.',
        (_) => const GridPagesSample(),
        docs: 'grid/pages-and-csv/',
        extraSources: const <String>[_orders],
        keywords: 'pagination paginated',
      ),
      Sample(
        'grid/csv',
        'CSV export',
        'The rows as shown, or only the selected ones.',
        (_) => const GridCsvSample(),
        docs: 'grid/pages-and-csv/',
        extraSources: const <String>[_orders],
        keywords: 'excel spreadsheet download',
        height: 520,
      ),
      Sample(
        'grid/right_to_left',
        'Right to left',
        'Columns, pinning and keys follow the text direction.',
        (_) => const GridRightToLeftSample(),
        docs: 'grid/theming/',
        extraSources: const <String>[_orders],
        keywords: 'rtl arabic hebrew',
      ),
    ],
  ),
  SampleGroup(
    'Radial gauges',
    'Dials, rings and arcs, with needles, markers and bars.',
    <Sample>[
      Sample(
        'gauges/speedometer',
        'Speedometer',
        'Coloured ranges and a needle that animates to new values.',
        (_) => const SpeedometerSample(),
        docs: 'gauges/radial-gauge/',
        keywords: 'dial needle range',
      ),
      Sample(
        'gauges/thermostat',
        'Thermostat',
        'A handle to drag, in steps of half a degree.',
        (_) => const ThermostatSample(),
        docs: 'gauges/pointers/',
        keywords: 'drag slider input',
      ),
      Sample(
        'gauges/progress_ring',
        'Progress rings',
        'Three full circles, one inside the other.',
        (_) => const ProgressRingSample(),
        docs: 'gauges/radial-gauge/',
        keywords: 'activity circular goal',
      ),
      Sample(
        'gauges/half_circle',
        'Half circle',
        'A score on coloured bands, with a triangle marker.',
        (_) => const HalfCircleSample(),
        docs: 'gauges/radial-gauge/',
        keywords: 'score semi',
        height: 360,
      ),
      Sample(
        'gauges/two_scales',
        'Two scales',
        'One needle, read in bar and in psi.',
        (_) => const TwoScalesSample(),
        docs: 'gauges/radial-gauge/',
        keywords: 'multiple axes pressure',
      ),
      Sample(
        'gauges/custom_needle',
        'Custom needle',
        'A compass: a painted needle, and letters around the dial.',
        (_) => const CustomNeedleSample(),
        docs: 'gauges/pointers/',
        keywords: 'compass painter',
      ),
    ],
  ),
  SampleGroup(
    'Linear gauges',
    'Levels, scales and sliders, across or up and down.',
    <Sample>[
      Sample(
        'gauges/linear_levels',
        'Level',
        'A battery with a low range and a charging limit.',
        (_) => const LinearLevelsSample(),
        docs: 'gauges/linear-gauge/',
        keywords: 'battery bar progress',
        height: 260,
      ),
      Sample(
        'gauges/slider',
        'Range slider',
        'Two handles to drag, with the range between them.',
        (_) => const GaugeSliderSample(),
        docs: 'gauges/pointers/',
        keywords: 'drag input price',
        height: 260,
      ),
      Sample(
        'gauges/thermometer',
        'Thermometer',
        'Upright, with Celsius on one side and Fahrenheit on the other.',
        (_) => const ThermometerSample(),
        docs: 'gauges/linear-gauge/',
        keywords: 'vertical temperature',
      ),
    ],
  ),
  SampleGroup('Theming', 'One theme for every component.', <Sample>[
    Sample(
      'theming/brand',
      'Your own theme',
      'Colours, lines and text styles from one LvTheme.',
      (_) => const BrandSample(),
      docs: 'theming/',
      keywords: 'dark brand colour palette style',
      height: 380,
    ),
  ]),
];

/// Every sample and showcase.
final List<Sample> allSamples = <Sample>[
  ...showcases,
  for (final SampleGroup group in groups) ...group.samples,
];

/// The sample whose route is [path], or null.
Sample? sampleAt(String path) {
  for (final Sample sample in allSamples) {
    if (sample.route == path) return sample;
  }
  return null;
}

class _MillionThumbnail extends StatelessWidget {
  const _MillionThumbnail();

  static final OrderData _data = OrderData(40);

  @override
  Widget build(BuildContext context) => OrdersGrid(data: _data);
}
