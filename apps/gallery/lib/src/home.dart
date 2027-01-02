import 'package:flutter/widgets.dart';

import '../samples/charts/live.dart';
import 'catalog.dart';
import 'open_link.dart';
import 'router.dart';
import 'shell.dart';
import 'theme.dart';
import 'widgets.dart';

/// What Lumaviz is, whole screens made with it, and a card for every sample.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final ValueChanged<String> go = GalleryNavigation.of(context);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth - 48;
        final List<Widget> children = <Widget>[
          _Hero(wide: width >= 820),
          const _Heading(
            'Whole screens',
            'Every component at work together. Open one to use it.',
          ),
          ..._cards(showcases, width, onOpen: go, tall: true),
          for (final SampleGroup group in groups) ...<Widget>[
            _Heading(group.title, group.summary),
            ..._cards(group.samples, width, onOpen: go),
          ],
        ];
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 48),
          itemCount: children.length,
          itemBuilder: (BuildContext context, int i) => children[i],
        );
      },
    );
  }
}

/// The samples a search finds.
class SearchResults extends StatelessWidget {
  const SearchResults({super.key, required this.query, required this.onOpen});

  final String query;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final List<Sample> found = <Sample>[
      for (final Sample sample in allSamples)
        if (sample.matches(query)) sample,
    ];
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final List<Widget> children = <Widget>[
          Semantics(
            liveRegion: true,
            child: _Heading(
              switch (found.length) {
                0 => 'No samples for "$query"',
                1 => '1 sample for "$query"',
                final int n => '$n samples for "$query"',
              },
              found.isEmpty
                  ? 'Try a component or a feature, such as axis or export.'
                  : '',
              first: true,
            ),
          ),
          ..._cards(found, constraints.maxWidth - 48, onOpen: onOpen),
        ];
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 48),
          itemCount: children.length,
          itemBuilder: (BuildContext context, int i) => children[i],
        );
      },
    );
  }
}

/// Rows of cards, as many across as fit in [width].
List<Widget> _cards(
  List<Sample> samples,
  double width, {
  required ValueChanged<String> onOpen,
  bool tall = false,
}) {
  const double gap = 16;
  final int columns = ((width + gap) / ((tall ? 420 : 250) + gap))
      .floor()
      .clamp(1, tall ? 2 : 4);
  return <Widget>[
    for (int i = 0; i < samples.length; i += columns)
      Padding(
        padding: const EdgeInsets.only(bottom: gap),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int c = 0; c < columns; c++) ...<Widget>[
                if (c > 0) const SizedBox(width: gap),
                Expanded(
                  child: i + c < samples.length
                      ? SampleCard(
                          sample: samples[i + c],
                          width: (width - gap * (columns - 1)) / columns,
                          scene: tall
                              ? const Size(1120, 620)
                              : const Size(520, 320),
                          onPressed: () => onOpen(samples[i + c].route),
                        )
                      : const SizedBox(),
                ),
              ],
            ],
          ),
        ),
      ),
  ];
}

class _Hero extends StatelessWidget {
  const _Hero({required this.wide});

  final bool wide;

  @override
  Widget build(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    final ValueChanged<String> go = GalleryNavigation.of(context);
    final Widget words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            'Flutter charts, data grid and gauges',
            style: TextStyle(
              fontSize: wide ? 36 : 28,
              height: 1.15,
              fontWeight: FontWeight.w700,
              color: colors.text,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Free and open source, and quick with a million points or rows. '
          'Everything here runs live: open a sample, try it, copy its code.',
          style: TextStyle(fontSize: 16, color: colors.muted),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: <Widget>[
            GalleryButton(
              label: 'Get started',
              filled: true,
              onPressed: () => openLink('${docsSite}getting-started/'),
            ),
            GalleryButton(
              label: 'Open the playground',
              onPressed: () => go('/playground'),
            ),
          ],
        ),
      ],
    );
    final Widget chart = Container(
      height: 340,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const LiveSample(),
    );
    return wide
        ? Row(
            children: <Widget>[
              Expanded(flex: 4, child: words),
              const SizedBox(width: 32),
              Expanded(flex: 5, child: chart),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[words, const SizedBox(height: 24), chart],
          );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.summary, {this.first = false});

  final String title;
  final String summary;
  final bool first;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: first ? 0 : 36, bottom: 16),
    child: PageHeading(title: title, summary: summary, size: 20),
  );
}

/// A small live picture of a sample, its title and what it shows.
class SampleCard extends StatelessWidget {
  const SampleCard({
    super.key,
    required this.sample,
    required this.width,
    required this.scene,
    required this.onPressed,
  });

  final Sample sample;

  /// How wide the card is.
  final double width;

  /// The size the sample is laid out at, before it is scaled to the card.
  final Size scene;

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    return Pressable(
      label: '${sample.title}. ${sample.summary}',
      onPressed: onPressed,
      radius: 12,
      builder: (BuildContext context, bool active) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border.all(color: active ? colors.accent : colors.border),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              height: width * scene.height / scene.width,
              child: _Picture(sample: sample, scene: scene),
            ),
            Container(height: 1, color: colors.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    sample.title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: active ? colors.accent : colors.text,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    sample.summary,
                    style: TextStyle(fontSize: 13, color: colors.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The sample itself, scaled down. It can't be used here, and it stands
/// still, so a page of cards costs one paint each.
class _Picture extends StatelessWidget {
  const _Picture({required this.sample, required this.scene});

  final Sample sample;
  final Size scene;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ExcludeFocus(
      child: IgnorePointer(
        child: TickerMode(
          enabled: false,
          child: RepaintBoundary(
            child: FittedBox(
              child: SizedBox.fromSize(
                size: scene,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Builder(builder: sample.thumbnail ?? sample.builder),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
