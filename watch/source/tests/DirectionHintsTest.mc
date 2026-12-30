import Toybox.Lang;
import Toybox.Test;

(:test)
function hintsAreAheadAndClearOfTheTurnArrow(logger as Logger) as Boolean {
    var hints = new DirectionHints(new RouteLine([0, 0, 0, 1000] as Line));
    var places = hints.pick(200.0, [0.0, 400.0] as Array<Float>, 1.0);
    Test.assert(places.size() > 5);
    for (var i = 0; i < places.size(); i++) {
        Test.assert(places[i] > 200 && places[i] < 1000);
        Test.assert((places[i] - 400).abs() >= 26);
    }
    return true;
}

(:test)
function hintsDoNotPileUpOnTheWayBack(logger as Logger) as Boolean {
    var hints = new DirectionHints(new RouteLine([0, 0, 0, 200, 0, 0] as Line));
    var places = hints.pick(0.0, [] as Array<Float>, 1.0);
    for (var i = 1; i < places.size(); i++) {
        var there = places[i - 1] < 200 ? places[i - 1] : 400 - places[i - 1];
        var back = places[i] < 200 ? places[i] : 400 - places[i];
        Test.assert((there - back).abs() >= 26);
    }
    return true;
}

(:test)
function hintsStayOffBends(logger as Logger) as Boolean {
    var step = (50 * Layout.SCALE).toNumber();
    var hints = new DirectionHints(new RouteLine([0, 0, 0, step * 2, 500, step * 2] as Line));
    var places = hints.pick(0.0, [] as Array<Float>, 1.0);
    for (var i = 0; i < places.size(); i++) {
        Test.assert((places[i] - step * 2).abs() > 5);
    }
    return true;
}

(:test)
function hintsShowOnlyInTheNextFiveHundredMetres(logger as Logger) as Boolean {
    var hints = new DirectionHints(new RouteLine([0, 0, 0, 3000] as Line));
    var zooms = [0.4, 0.7, 1.3, 2.6, 3.8] as Array<Float>;
    for (var i = 0; i < zooms.size(); i++) {
        var places = hints.pick(1000.0, [] as Array<Float>, zooms[i]);
        Test.assert(places.size() >= 1);
        Test.assert(places[0] > 1000);
        var step = 50 * Layout.SCALE * zooms[i];
        var last = places[places.size() - 1];
        Test.assert(last > 1499 - step && last <= 1500);
    }
    return true;
}
