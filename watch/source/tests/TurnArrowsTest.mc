import Toybox.Lang;
import Toybox.Test;

(:test)
function bendsTheArrowAroundTheTurn(logger as Logger) as Boolean {
    var arrows = new TurnArrows(new RouteLine([0, 0, 0, 100, 100, 100, 200, 100] as Line), [100, 1, 0] as Line);
    var line = arrows.lineBetween(80.0, 130.0);
    var expected = [0, 80, 0, 100, 30, 100] as Array<Number>;
    Test.assertEqual(line.size(), expected.size());
    for (var i = 0; i < expected.size(); i++) {
        Test.assert((line[i] - expected[i]).abs() < 0.01);
    }
    return true;
}

(:test)
function keepsTheArrowOnTheRoute(logger as Logger) as Boolean {
    var arrows = new TurnArrows(new RouteLine([0, 0, 0, 100, 10, 100] as Line), [100, 1, 0] as Line);
    var line = arrows.lineBetween(-20.0, 150.0);
    Test.assertEqual(line.size(), 6);
    Test.assert(line[1] == 0 && line[4] == 10);
    return true;
}

(:test)
function drawsOneArrowThroughCloseTurns(logger as Logger) as Boolean {
    var line = new RouteLine([0, 0, 0, 100, 40, 100, 40, 300] as Line);
    var turns = [100, 1, 0, 140, -1, 0] as Line;
    var arrows = new TurnArrows(line, turns);
    var metresPerPixel = 1 / Layout.SCALE;
    Test.assertEqual(arrows.lastTogether(0, turns.size(), metresPerPixel), 0);
    Test.assertEqual(arrows.lastTogether(0, turns.size(), metresPerPixel * 2), 3);
    return true;
}
