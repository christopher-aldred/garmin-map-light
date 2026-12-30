import Toybox.Lang;
import Toybox.Test;

(:test)
function bendsTheArrowAroundTheTurn(logger as Logger) as Boolean {
    var arrow = new TurnArrow(new RouteLine([0, 0, 0, 100, 100, 100, 200, 100] as Line), [100, 1, 0] as Line);
    var line = arrow.lineBetween(80.0, 130.0);
    var expected = [0, 80, 0, 100, 30, 100] as Array<Number>;
    Test.assertEqual(line.size(), expected.size());
    for (var i = 0; i < expected.size(); i++) {
        Test.assert((line[i] - expected[i]).abs() < 0.01);
    }
    return true;
}

(:test)
function keepsTheArrowOnTheRoute(logger as Logger) as Boolean {
    var arrow = new TurnArrow(new RouteLine([0, 0, 0, 100, 10, 100] as Line), [100, 1, 0] as Line);
    var line = arrow.lineBetween(-20.0, 150.0);
    Test.assertEqual(line.size(), 6);
    Test.assert(line[1] == 0 && line[4] == 10);
    return true;
}

(:test)
function endsTheArrowAtTheTurnAfter(logger as Logger) as Boolean {
    var line = new RouteLine([0, 0, 0, 100, 25, 100, 25, 300] as Line);
    var arrow = new TurnArrow(line, [100, 1, 0, 125, -1, 0] as Line);
    var metresPerPixel = 1 / Layout.SCALE;
    Test.assert((arrow.endOf(0, metresPerPixel) - 125).abs() < 0.01);
    Test.assert((arrow.endOf(0, metresPerPixel * 2) - 140).abs() < 0.01);
    Test.assert((arrow.endOf(3, metresPerPixel) - 157).abs() < 0.01);
    return true;
}
