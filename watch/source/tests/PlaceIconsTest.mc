import Toybox.Lang;
import Toybox.Test;

(:test)
function showsPlacesWithRoomForTheirIcons(logger as Logger) as Boolean {
    if (Layout.PLACE_ICONS.size() == 0) {
        return true;
    }
    var places = [0, 0, 0, 9, 20, 0, 9, 40, 0, 9, 0, 100, 9, 500, 0] as Line;
    var icons = new PlaceIcons(places);
    var turn = [0.0, 110.0] as Array<Float>;
    var picked = icons.pick(0.0, 0.0, 1.0, false, turn);
    Test.assertEqual(picked.size(), 6);
    Test.assertEqual(picked[4], 40);
    return true;
}

(:test)
function showsOnlyPeaksAndTrigPointsZoomedOut(logger as Logger) as Boolean {
    if (Layout.PLACE_ICONS.size() == 0) {
        return true;
    }
    var icons = new PlaceIcons([0, 0, 0, 1, 100, 0, 2, 0, 100] as Line);
    var picked = icons.pick(0.0, 0.0, 1.0, true, [] as Array<Float>);
    Test.assertEqual(picked.size(), 6);
    Test.assertEqual(picked[3], 1);
    return true;
}
