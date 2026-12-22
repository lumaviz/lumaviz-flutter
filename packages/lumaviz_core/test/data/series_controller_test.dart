import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

void main() {
  test('needs a capacity of at least 1', () {
    expect(() => LvSeriesController(capacity: 0), throwsArgumentError);
  });

  testWidgets('notifies once per frame, however many points arrive', (
    WidgetTester tester,
  ) async {
    final LvSeriesController live = LvSeriesController(capacity: 100);
    addTearDown(live.dispose);
    int calls = 0;
    live.addListener(() => calls++);
    for (int i = 0; i < 50; i++) {
      live.append(i.toDouble(), 0);
    }
    live.appendAll(<double>[50, 51], <double>[0, 0]);
    expect(live.data.length, 52, reason: 'points show at once');
    expect(calls, 0, reason: 'listeners hear at the next frame');
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pump();
    expect(calls, 1);
    await tester.pump();
    expect(calls, 1);
    live.clear();
    await tester.pump();
    expect(calls, 2);
  });

  testWidgets('an append from an animation callback shows in that frame', (
    WidgetTester tester,
  ) async {
    final LvSeriesController live = LvSeriesController(capacity: 100);
    addTearDown(live.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ListenableBuilder(
          listenable: live,
          builder: (BuildContext context, Widget? _) =>
              Text('${live.data.length}'),
        ),
      ),
    );
    expect(find.text('0'), findsOneWidget);
    SchedulerBinding.instance.scheduleFrameCallback((Duration _) {
      live
        ..append(0, 0)
        ..append(1, 0);
    });
    await tester.pump();
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('a listener that appends again hears of it a frame later', (
    WidgetTester tester,
  ) async {
    final LvSeriesController live = LvSeriesController(capacity: 100);
    addTearDown(live.dispose);
    int calls = 0;
    live.addListener(() {
      calls++;
      if (live.data.length < 3) live.append(live.data.length.toDouble(), 0);
    });
    SchedulerBinding.instance.scheduleFrameCallback((Duration _) {
      live.append(0, 0);
    });
    await tester.pump();
    expect(calls, 1);
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pump();
    expect(calls, 3, reason: 'the second append is told from the animation');
    await tester.pump();
    expect(calls, 3);
    expect(live.data.length, 3);
  });

  testWidgets('an append during build is told once the frame is done', (
    WidgetTester tester,
  ) async {
    final LvSeriesController live = LvSeriesController(capacity: 100);
    addTearDown(live.dispose);
    int calls = 0;
    live.addListener(() => calls++);
    await tester.pumpWidget(
      Builder(
        builder: (BuildContext context) {
          live.append(0, 0);
          expect(calls, 0);
          return const SizedBox();
        },
      ),
    );
    expect(tester.takeException(), isNull);
    expect(calls, 1);
    expect(live.data.length, 1);
  });

  testWidgets('a batch needs equal lengths; empty changes nothing', (
    WidgetTester tester,
  ) async {
    final LvSeriesController live = LvSeriesController(capacity: 10);
    addTearDown(live.dispose);
    expect(
      () => live.appendAll(<double>[1, 2], <double>[1]),
      throwsArgumentError,
    );
    live
      ..appendAll(<double>[], <double>[])
      ..clear();
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(live.data.revision, 0);
  });

  testWidgets('dispose drops a pending notification', (
    WidgetTester tester,
  ) async {
    final LvSeriesController idle = LvSeriesController(capacity: 10);
    int calls = 0;
    idle
      ..addListener(() => calls++)
      ..append(0, 0)
      ..dispose();
    await tester.pump();
    expect(calls, 0);

    // From an animation callback, the notification is a microtask.
    final LvSeriesController animated = LvSeriesController(capacity: 10);
    SchedulerBinding.instance.scheduleFrameCallback((Duration _) {
      animated
        ..append(0, 0)
        ..dispose();
    });
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
