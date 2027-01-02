import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'catalog.dart';
import 'open_link.dart';
import 'playground/controls.dart';
import 'router.dart';
import 'shell.dart';
import 'theme.dart';
import 'widgets.dart';

/// One sample to use, with the code that makes it.
class SamplePage extends StatelessWidget {
  const SamplePage({super.key, required this.sample});

  final Sample sample;

  @override
  Widget build(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    final ValueChanged<String> go = GalleryNavigation.of(context);
    final int index = allSamples.indexOf(sample);
    final Widget live = Container(
      height: sample.height,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Builder(builder: sample.builder),
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // Whole screens need the width, so their code always goes below.
        final bool beside =
            constraints.maxWidth >= 1120 && !showcases.contains(sample);
        final Widget code = SampleCode(
          sources: sample.sources,
          height: beside ? sample.height : 480,
        );
        return ListView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 48),
          children: <Widget>[
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 24,
              runSpacing: 12,
              children: <Widget>[
                PageHeading(title: sample.title, summary: sample.summary),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    GalleryButton(
                      label: 'Read the docs',
                      onPressed: () => openLink('$docsSite${sample.docs}'),
                    ),
                    GalleryButton(
                      label: 'View on GitHub',
                      onPressed: () => openLink(
                        '$repository/blob/main/apps/gallery/'
                        '${sample.sources.first}',
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (beside)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(flex: 11, child: live),
                  const SizedBox(width: 16),
                  Expanded(flex: 9, child: code),
                ],
              )
            else ...<Widget>[live, const SizedBox(height: 16), code],
            const SizedBox(height: 24),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                if (index > 0)
                  GalleryButton(
                    label: 'Previous: ${allSamples[index - 1].title}',
                    onPressed: () => go(allSamples[index - 1].route),
                  )
                else
                  const SizedBox(),
                if (index < allSamples.length - 1)
                  GalleryButton(
                    label: 'Next: ${allSamples[index + 1].title}',
                    onPressed: () => go(allSamples[index + 1].route),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// The marks around the parts that the docs site shows.
final RegExp _mark = RegExp(r'^.*--8<--.*\n', multiLine: true);

/// A sample's [source] as the gallery shows it.
String shownSource(String source) => source.replaceAll(_mark, '').trimRight();

/// The code of a sample, a tab for each file when it has several.
class SampleCode extends StatefulWidget {
  const SampleCode({super.key, required this.sources, required this.height});

  final List<String> sources;
  final double height;

  @override
  State<SampleCode> createState() => _SampleCodeState();
}

class _SampleCodeState extends State<SampleCode> {
  late final List<Future<String>> _files = <Future<String>>[
    for (final String path in widget.sources)
      rootBundle.loadString(path).then(shownSource),
  ];
  int _shown = 0;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      if (widget.sources.length > 1)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (int i = 0; i < widget.sources.length; i++)
                GalleryButton(
                  label: widget.sources[i].split('/').last,
                  selected: i == _shown,
                  onPressed: () => setState(() => _shown = i),
                ),
            ],
          ),
        ),
      SizedBox(
        height: widget.height - (widget.sources.length > 1 ? 40 : 0),
        child: FutureBuilder<String>(
          key: ValueKey<int>(_shown),
          future: _files[_shown],
          builder: (BuildContext context, AsyncSnapshot<String> file) =>
              CodeView(
                code:
                    file.data ??
                    (file.hasError ? 'The code could not be loaded.' : ''),
                title: widget.sources[_shown].split('/').last,
                caption: 'The whole file, as it runs here.',
              ),
        ),
      ),
    ],
  );
}
