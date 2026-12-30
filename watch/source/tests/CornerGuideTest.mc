import Toybox.Lang;
import Toybox.Test;

(:debug)
class CornerWalk {
    var follower as RouteFollower = new RouteFollower([0, 0, 0, 100, 100, 100] as Line, [100, 1, 0] as Line);
    var guide as CornerGuide;
    private var _course as Course = new Course();

    function initialize() {
        guide = new CornerGuide(follower);
    }

    function go(x as Float, y as Float, heading as Float) as Void {
        follower.update(x, y);
        _course.update(heading, 1.4);
        guide.update(_course);
    }

    function goNorthTo(end as Float) as Void {
        for (var y = 40.0; y <= end; y += 2) {
            go(3.0, y, 0.1);
        }
    }
}

(:test)
function facesAlongTheRouteOnAStraight(logger as Logger) as Boolean {
    var walk = new CornerWalk();
    walk.goNorthTo(80.0);
    Test.assert(walk.guide.isGuiding);
    Test.assert(walk.guide.heading > -0.01 && walk.guide.heading < 0.01);
    return true;
}

(:test)
function turnsBeforeTheCornerAndStaysTurnedAfterIt(logger as Logger) as Boolean {
    var walk = new CornerWalk();
    walk.goNorthTo(92.0);
    Test.assert(walk.guide.heading > 0.6 && walk.guide.heading < 0.9);
    walk.goNorthTo(98.0);
    Test.assert(walk.guide.heading > 1.3);
    walk.go(4.0, 99.0, 0.3);
    walk.go(6.0, 99.0, 0.9);
    walk.go(8.0, 99.0, 1.5);
    Test.assert(walk.guide.isGuiding);
    Test.assert((walk.guide.heading - 1.57).abs() < 0.01);
    return true;
}

(:test)
function turnsBackWhenTheCornerIsMissed(logger as Logger) as Boolean {
    var walk = new CornerWalk();
    walk.goNorthTo(100.0);
    Test.assert(walk.guide.heading > 1.3);
    for (var y = 102.0; y <= 114; y += 2) {
        walk.go(3.0, y, 0.1);
    }
    Test.assert(!walk.guide.isGuiding);
    Test.assert(walk.guide.heading == 0.1);
    return true;
}

(:test)
function leavesTheHeadingAloneWhenGoingAnotherWay(logger as Logger) as Boolean {
    var walk = new CornerWalk();
    walk.goNorthTo(60.0);
    walk.go(1.0, 60.0, -1.57);
    walk.go(-1.0, 60.0, -1.57);
    Test.assert(walk.guide.isGuiding);
    walk.go(-2.0, 60.0, -1.57);
    Test.assert(!walk.guide.isGuiding);
    Test.assert(walk.guide.heading == -1.57);
    return true;
}

(:test)
function turnsOnceAtAHairpin(logger as Logger) as Boolean {
    var walk = new CornerWalk();
    walk.follower = new RouteFollower([0, 0, 0, 100, 8, 0] as Line, [100, 1, 0] as Line);
    walk.guide = new CornerGuide(walk.follower);
    walk.goNorthTo(98.0);
    walk.go(1.0, 99.0, 0.1);
    walk.go(2.0, 97.0, 0.1);
    walk.go(3.0, 95.0, 1.5);
    Test.assert(walk.guide.isGuiding);
    Test.assert(walk.guide.heading > 2.9);
    return true;
}
