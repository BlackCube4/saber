import 'package:dart_quill_delta/dart_quill_delta.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/quill/tab_embed.dart';

const _cell = 40.0;

/// Pretends every character is 10 wide, so the sums are easy to read.
double _measure(Leaf leaf) => leaf.toPlainText().length * 10;

/// The tabs in a line built from [delta], in the order they appear.
List<Embed> _tabsIn(Delta delta) =>
    Document.fromDelta(delta).root.children
        .whereType<Line>()
        .expand((line) => line.children)
        .whereType<Embed>()
        .where((embed) => embed.value.type == TabEmbed.kType)
        .toList();

Delta _line(List<Object> parts) {
  final delta = Delta();
  for (final part in parts) {
    delta.insert(part is String ? part : const TabEmbed().toJson());
  }
  return delta..insert('\n');
}

void main() {
  group('How wide a tab is:', () {
    test('reaches from where it starts to the next cell', () {
      expect(TabStops.widthAt(0, _cell), _cell);
      expect(TabStops.widthAt(10, _cell), 30);
      expect(TabStops.widthAt(35, _cell), 5);
    });

    test('still moves a whole cell when it is already on one', () {
      expect(
        TabStops.widthAt(_cell, _cell),
        _cell,
        reason: 'otherwise pressing tab twice would get you nowhere',
      );
      expect(TabStops.widthAt(2 * _cell, _cell), _cell);
    });

    test('does nothing without a grid to land on', () {
      expect(TabStops.widthAt(13, 0), 0);
    });
  });

  group('Where a tab sits in its line:', () {
    test('at the very start, it sits at nothing', () {
      final tab = _tabsIn(_line([const TabEmbed()])).single;
      expect(TabStops.offsetOf(tab, cell: _cell, measure: _measure), 0);
    });

    test('after text, it sits past that text', () {
      final tab = _tabsIn(_line(['abc', const TabEmbed()])).single;
      expect(TabStops.offsetOf(tab, cell: _cell, measure: _measure), 30);
    });

    test('a second tab counts what the first one took', () {
      // 'ab' is 20 wide, the first tab reaches 40, then 'c' reaches 50.
      final tabs = _tabsIn(
        _line(['ab', const TabEmbed(), 'c', const TabEmbed()]),
      );
      expect(tabs, hasLength(2));
      expect(TabStops.offsetOf(tabs[1], cell: _cell, measure: _measure), 50);
    });

    test('so the second tab lands on the next cell after that', () {
      final tabs = _tabsIn(
        _line(['ab', const TabEmbed(), 'c', const TabEmbed()]),
      );
      final x = TabStops.offsetOf(tabs[1], cell: _cell, measure: _measure);
      expect(x + TabStops.widthAt(x, _cell), 80);
    });

    test('text after a tab does not move what came before it', () {
      final tab = _tabsIn(_line(['ab', const TabEmbed(), 'cdef'])).single;
      expect(TabStops.offsetOf(tab, cell: _cell, measure: _measure), 20);
    });
  });
}
