import Toybox.Lang;
import Toybox.Test;

(:test)
function coloursTheProfileFromGreenToRed(logger as Test.Logger) as Boolean {
    var line = new RouteFollower([0, 0, 0, 100] as Line, [] as Line);
    var profile = new ElevationProfile([1000, 1000, 900] as Line, line);
    Test.assertEqual(profile.steepnessColour(profile.steepness(0, 50.0)), 0x00C800);
    Test.assertEqual(profile.steepnessColour(profile.steepness(1, 50.0)), 0xFF0000);
    Test.assertEqual(profile.steepnessColour(0.1), 0xFFC800);
    return true;
}
