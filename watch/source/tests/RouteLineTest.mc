import Toybox.Lang;
import Toybox.Test;

(:test)
function findsTheSegmentAtADistance(logger as Test.Logger) as Boolean {
    var line = new RouteLine([0, 0, 0, 100, 50, 100, 50, 300] as Line);
    Test.assertEqual(line.length, 350.0);
    Test.assertEqual(line.findSegment(-20.0), 2);
    Test.assertEqual(line.findSegment(60.0), 2);
    Test.assertEqual(line.findSegment(120.0), 4);
    Test.assertEqual(line.findSegment(200.0), 6);
    Test.assertEqual(line.findSegment(999.0), 6);
    return true;
}
