import 'package:flutter_test/flutter_test.dart';
import 'package:orion/core/scoring/score_band.dart';

void main() {
  group('ScoreScale.shown', () {
    test('is the server decimal times ten, rounded once', () {
      expect(ScoreScale.shown(8.14), 81);
      expect(ScoreScale.shown(8.46), 85);
      expect(ScoreScale.shown(0.9), 9);
      expect(ScoreScale.shown(10), 100);
    });
  });

  group('ScoreBand', () {
    test('changes at 85, 70 and 50 on the shown figure', () {
      expect(ScoreBand.ofShown(100), ScoreBand.excellent);
      expect(ScoreBand.ofShown(85), ScoreBand.excellent);
      expect(ScoreBand.ofShown(84), ScoreBand.good);
      expect(ScoreBand.ofShown(70), ScoreBand.good);
      expect(ScoreBand.ofShown(69), ScoreBand.fair);
      expect(ScoreBand.ofShown(50), ScoreBand.fair);
      expect(ScoreBand.ofShown(49), ScoreBand.needsWork);
      expect(ScoreBand.ofShown(0), ScoreBand.needsWork);
    });

    test('reads the rounded figure, so number and word agree', () {
      // 8.46 shows as 85, which is Excellent. Judging the raw 84.6 would say
      // Good beside a 85.
      expect(ScoreScale.bandOf(8.46), ScoreBand.excellent);
      expect(ScoreScale.bandOf(8.44), ScoreBand.good);
    });
  });
}
