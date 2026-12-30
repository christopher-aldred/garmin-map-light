import Toybox.Lang;
import Toybox.Math;
import Toybox.Test;

(:test)
function turnsTheShortWayPastNorth(logger as Logger) as Boolean {
    var motion = new Motion();
    motion.turnTo(3.0);
    motion.finish();
    motion.turnTo(-3.0);
    motion.step();
    Test.assert(motion.heading > 3.0);
    for (var i = 0; i < 80; i++) {
        motion.step();
    }
    Test.assert(Math.cos(motion.heading + 3.0) > 0.9999);
    return true;
}

(:test)
function glidesToTheNextFix(logger as Logger) as Boolean {
    var motion = new Motion();
    motion.moveTo(10.0, -20.0);
    motion.step();
    Test.assert(motion.x > 0 && motion.x < 10 && motion.y < 0 && motion.y > -20);
    motion.finish();
    Test.assert(motion.x == 10 && motion.y == -20);
    return true;
}
