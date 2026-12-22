import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

void main() {
  final List<String> quarters = <String>['Q1', 'Q2', 'Q3', 'Q4'];

  test('without padding, bands fill the range edge to edge', () {
    final LvCategoryScale<String> x = LvCategoryScale<String>(
      domain: quarters,
      range: (0, 400),
    );
    expect(x.step, 100);
    expect(x.bandwidth, 100);
    expect(x.map('Q1'), 0);
    expect(x.map('Q4'), 300);
    expect(x.center('Q2'), 150);
  });

  test('padding leaves gaps between and around bands', () {
    final LvCategoryScale<String> x = LvCategoryScale<String>(
      domain: quarters,
      range: (0, 400),
      paddingInner: 0.2,
      paddingOuter: 0.1,
    );
    expect(x.step, 100);
    expect(x.bandwidth, 80);
    expect(x.map('Q1'), 10);
    expect(x.map('Q2'), 110);
    expect(x.map('Q4'), 310);
  });

  test('align places the bands in leftover space', () {
    LvCategoryScale<String> aligned(double align) => LvCategoryScale<String>(
      domain: <String>['a', 'b'],
      range: (0, 400),
      paddingOuter: 1,
      align: align,
    );
    expect(aligned(0).map('a'), 0);
    expect(aligned(0.5).map('a'), 100);
    expect(aligned(1).map('a'), 200);
  });

  test('a reversed range puts the first category at the end', () {
    final LvCategoryScale<String> y = LvCategoryScale<String>(
      domain: quarters,
      range: (400, 0),
    );
    expect(y.map('Q1'), 300);
    expect(y.map('Q4'), 0);
    expect(y.invert(50), 'Q4');
    expect(y.invert(350), 'Q1');
  });

  group('invert', () {
    final LvCategoryScale<String> x = LvCategoryScale<String>(
      domain: quarters,
      range: (0, 400),
      paddingInner: 0.2,
      paddingOuter: 0.1,
    );

    test('finds the category whose step holds the position', () {
      expect(x.invert(10), 'Q1');
      expect(x.invert(95), 'Q1', reason: 'the gap after a band is its own');
      expect(x.invert(150), 'Q2');
      expect(x.invert(389), 'Q4');
    });

    test('returns null outside every step', () {
      expect(x.invert(5), isNull);
      expect(x.invert(395), isNull, reason: 'past the last band');
      expect(x.invert(-1), isNull);
    });
  });

  test('unknown categories map to null', () {
    final LvCategoryScale<String> x = LvCategoryScale<String>(domain: quarters);
    expect(x.map('Q5'), isNull);
    expect(x.center('Q5'), isNull);
  });

  test('a repeated category keeps its first band', () {
    final LvCategoryScale<String> x = LvCategoryScale<String>(
      domain: <String>['a', 'b', 'a'],
      range: (0, 300),
    );
    expect(x.map('a'), 0);
  });

  test('an empty domain inverts to null', () {
    final LvCategoryScale<String> x = LvCategoryScale<String>(
      domain: const <String>[],
      range: (0, 100),
    );
    expect(x.invert(50), isNull);
    expect(x.map('a'), isNull);
  });

  test('copies the domain, so later changes to the list do not leak in', () {
    final List<String> source = <String>['a', 'b'];
    final LvCategoryScale<String> x = LvCategoryScale<String>(domain: source);
    source.add('c');
    expect(x.domain, <String>['a', 'b']);
    expect(() => x.domain.add('d'), throwsUnsupportedError);
  });

  test('has value equality, copyWith and a readable toString', () {
    LvCategoryScale<String> make() => LvCategoryScale<String>(
      domain: quarters,
      range: (0, 400),
      paddingInner: 0.1,
    );
    expect(make(), make());
    expect(make().hashCode, make().hashCode);
    expect(make(), isNot(make().copyWith(align: 0)));
    expect(make(), isNot(make().copyWith(domain: <String>['Q1'])));
    expect(
      make(),
      isNot(make().copyWith(domain: <String>['Q1', 'Q2', 'Q3', 'X'])),
    );
    expect(make().copyWith(range: (0, 800)).step, closeTo(800 / 3.9, 1e-9));
    expect(make().copyWith(paddingOuter: 1).paddingOuter, 1);
    expect(make().copyWith(paddingInner: 0).bandwidth, 100);
    expect(make().toString(), contains('4 categories'));
  });
}
