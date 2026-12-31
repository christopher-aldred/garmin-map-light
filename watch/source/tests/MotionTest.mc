import Toybox.Lang;
import Toybox.Math;
import Toybox.Test;

(:test)
function turnsTheShortWayPastNorth(logger as Logger) as Boolean {
    var beat = 33;
    var motion = new Motion();
    motion.turnTo(3.0);
    motion.finish();
    motion.turnTo(-3.0);
    motion.step(beat);
    Test.assert(motion.heading > 3.0);
    for (var i = 0; i < 200; i++) {
        motion.step(beat);
    }
    Test.assert(Math.cos(motion.heading + 3.0) > 0.9999);
    return true;
}

(:test)
function glidesToTheNextFix(logger as Logger) as Boolean {
    var beat = 33;
    var motion = new Motion();
    motion.moveTo(10.0, -20.0);
    motion.step(beat);
    Test.assert(motion.x > 0 && motion.x < 10 && motion.y < 0 && motion.y > -20);
    motion.finish();
    Test.assert(motion.x == 10 && motion.y == -20);
    return true;
}

(:test)
function takesThreeBeatsAtOnceLikeThreeSingleOnes(logger as Logger) as Boolean {
    var beat = 67;
    var single = new Motion();
    var triple = new Motion();
    single.turnTo(1.0);
    triple.turnTo(1.0);
    for (var i = 0; i < 3; i++) {
        single.step(beat);
    }
    triple.step(3 * beat);
    Test.assert((single.heading - triple.heading).abs() < 0.0001);
    return true;
}

(:test)
function isBusyOnlyWhileTurningOrMovingFast(logger as Logger) as Boolean {
    var beat = 33;
    var motion = new Motion();
    motion.turnTo(1.0);
    motion.step(beat);
    Test.assert(motion.isBusy);
    motion.finish();
    motion.moveTo(1.4, 0.0);
    motion.step(beat);
    Test.assert(!motion.isBusy);
    motion.moveTo(20.0, 0.0);
    motion.step(beat);
    Test.assert(motion.isBusy);
    return true;
}

(:test)
function holdsTheMapThroughSmallChangesOfDirection(logger as Logger) as Boolean {
    var beat = 33;
    var motion = new Motion();
    motion.moveTo(5.0, 6.0);
    motion.turnTo(0.1);
    Test.assert(!motion.hasTurnToMake());
    motion.finishMove();
    Test.assert(motion.x == 5 && motion.y == 6 && motion.heading == 0);
    motion.turnTo(0.5);
    Test.assert(motion.hasTurnToMake());
    motion.step(beat);
    Test.assert(motion.isTurning);
    motion.finish();
    Test.assert(!motion.hasTurnToMake());
    return true;
}

(:test)
function ignoresWobblesButFollowsRealTurns(logger as Logger) as Boolean {
    var beat = 33;
    var motion = new Motion();
    var widest = 0.0;
    for (var i = 0; i < 90; i++) {
        motion.turnTo((0.12 * Math.sin(i * 0.19)).toFloat());
        motion.step(beat);
        var swing = motion.heading;
        widest = swing.abs() > widest ? swing.abs() : widest;
    }
    Test.assert(widest < 0.04);
    motion.turnTo(1.57);
    for (var i = 0; i < 15; i++) {
        motion.step(beat);
    }
    Test.assert(motion.heading > 1.25);
    return true;
}

(:test)
function turnsAsFarHoweverTheFramesFall(logger as Logger) as Boolean {
    var beat = 33;
    var even = new Motion();
    var uneven = new Motion();
    even.turnTo(1.0);
    uneven.turnTo(1.0);
    for (var i = 0; i < 4; i++) {
        even.step(beat);
        even.step(beat);
        uneven.step(beat / 3);
        uneven.step(2 * beat - beat / 3);
    }
    Test.assert((even.heading - uneven.heading).abs() < 0.03);
    return true;
}
