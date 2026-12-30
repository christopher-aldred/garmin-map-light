import Toybox.Lang;
import Toybox.Test;

(:test)
function alertsOncePerTurnAndArrivesOnce(logger as Logger) as Boolean {
    var follower = new RouteFollower([0, 0, 0, 200, 200, 200] as Line, [200, 1, 0] as Line);
    var events = [] as Array<RouteEvent>;
    for (var y = 0; y <= 200; y += 5) {
        addEvent(events, follower.update(2.0, y.toFloat()));
    }
    for (var x = 5; x <= 200; x += 5) {
        addEvent(events, follower.update(x.toFloat(), 198.0));
    }
    Test.assertEqual(events.size(), 3);
    Test.assertEqual(events[0], EVENT_TURN_SOON);
    Test.assertEqual(events[1], EVENT_TURN_NOW);
    Test.assertEqual(events[2], EVENT_ARRIVED);
    return true;
}

(:test)
function needsThreeStrayFixesToLeaveTheRoute(logger as Logger) as Boolean {
    var follower = new RouteFollower([0, 0, 0, 400] as Line, [] as Line);
    follower.update(0.0, 100.0);
    Test.assertEqual(follower.update(40.0, 105.0), EVENT_NONE);
    Test.assertEqual(follower.update(40.0, 110.0), EVENT_NONE);
    Test.assert(follower.onRoute);
    Test.assertEqual(follower.update(40.0, 115.0), EVENT_OFF_ROUTE);
    Test.assert(!follower.onRoute);
    Test.assertEqual(follower.update(25.0, 120.0), EVENT_NONE);
    Test.assertEqual(follower.update(18.0, 125.0), EVENT_BACK_ON_ROUTE);
    return true;
}

(:test)
function pointsToTheRouteBeforeJoiningWithoutAnAlert(logger as Logger) as Boolean {
    var follower = new RouteFollower([0, 0, 0, 400] as Line, [] as Line);
    Test.assertEqual(follower.update(300.0, 100.0), EVENT_NONE);
    Test.assert(!follower.joined);
    Test.assertEqual(follower.match.off, 300.0);
    Test.assertEqual(follower.update(10.0, 100.0), EVENT_NONE);
    Test.assert(follower.joined);
    return true;
}

(:test)
function staysInOrderOnAnOutAndBackRoute(logger as Logger) as Boolean {
    var follower = new RouteFollower([0, 0, 0, 500, 5, 500, 5, 0] as Line, [] as Line);
    for (var y = 0; y <= 500; y += 10) {
        Test.assertEqual(follower.update(4.0, y.toFloat()), EVENT_NONE);
    }
    Test.assert(!follower.arrived);
    for (var y = 500; y >= 250; y -= 2) {
        follower.update(1.0, y.toFloat());
    }
    Test.assert(follower.metresLeft() < 260);
    Test.assert(follower.metresLeft() > 240);
    return true;
}

(:debug)
function addEvent(events as Array<RouteEvent>, event as RouteEvent) as Void {
    if (event != EVENT_NONE) {
        events.add(event);
    }
}

(:test)
function searchesTheWholeRouteEveryFifthFixWhenFarAway(logger as Logger) as Boolean {
    var follower = new RouteFollower([0, 0, 0, 1000] as Line, [] as Line);
    follower.update(500.0, 100.0);
    for (var i = 1; i <= 4; i++) {
        follower.update(400.0, 100.0 + i * 100);
        Test.assertEqual(follower.match.y, 100.0);
        Test.assert(follower.match.off >= 400);
    }
    follower.update(400.0, 600.0);
    Test.assertEqual(follower.match.y, 600.0);
    Test.assertEqual(follower.match.off, 400.0);
    return true;
}

(:test)
function warnsOnceWhenGoingTheWrongWay(logger as Logger) as Boolean {
    var follower = new RouteFollower([0, 0, 0, 500] as Line, [150, 1, 0, 400, 1, 0] as Line);
    var events = [] as Array<RouteEvent>;
    follower.update(2.0, 220.0);
    for (var y = 220; y > 198; y -= 2) {
        addEvent(events, follower.update(2.0, y.toFloat()));
    }
    Test.assertEqual(events.size(), 0);
    for (var y = 198; y > 100; y -= 2) {
        addEvent(events, follower.update(2.0, y.toFloat()));
    }
    Test.assertEqual(events.size(), 1);
    Test.assertEqual(events[0], EVENT_WRONG_WAY);
    Test.assert(follower.wrongWay);
    for (var y = 100; y < 130; y += 2) {
        addEvent(events, follower.update(2.0, y.toFloat()));
    }
    Test.assert(!follower.wrongWay);
    Test.assertEqual(events.size(), 2);
    return true;
}

(:test)
function doesNotWarnWhenStandingStillOrTurningBackAtTheFarEnd(logger as Logger) as Boolean {
    var follower = new RouteFollower([0, 0, 0, 500, 5, 500, 5, 0] as Line, [] as Line);
    for (var i = 0; i < 100; i++) {
        Test.assertEqual(follower.update(0.0, 200.0 + (i * 7) % 15), EVENT_NONE);
    }
    for (var y = 200; y <= 480; y += 2) {
        Test.assertEqual(follower.update(1.0, y.toFloat()), EVENT_NONE);
    }
    for (var y = 480; y >= 100; y -= 2) {
        Test.assertEqual(follower.update(3.0, y.toFloat()), EVENT_NONE);
    }
    return true;
}

(:test)
function doesNotWarnAfterArriving(logger as Logger) as Boolean {
    var follower = new RouteFollower([0, 0, 0, 200] as Line, [] as Line);
    for (var y = 150; y <= 200; y += 5) {
        follower.update(0.0, y.toFloat());
    }
    Test.assert(follower.arrived);
    for (var y = 200; y >= 50; y -= 5) {
        Test.assertEqual(follower.update(0.0, y.toFloat()), EVENT_NONE);
    }
    return true;
}

(:debug)
function walkSquare(follower as RouteFollower, side as Number, events as Array<RouteEvent>) as Void {
    for (var y = 0; y <= side; y += 4) {
        addEvent(events, follower.update(0.0, y.toFloat()));
    }
    for (var x = 0; x <= side; x += 4) {
        addEvent(events, follower.update(x.toFloat(), side.toFloat()));
    }
    for (var y = side; y >= 0; y -= 4) {
        addEvent(events, follower.update(side.toFloat(), y.toFloat()));
    }
    Test.assert(!follower.arrived);
    for (var x = side; x >= 0; x -= 4) {
        addEvent(events, follower.update(x.toFloat(), 0.0));
    }
}

(:test)
function startsALoopFromBesideItsLastStretch(logger as Logger) as Boolean {
    var starts = [[25.0, 0.0], [12.0, -8.0], [40.0, 5.0], [0.0, 0.0]] as Array<Array<Float>>;
    for (var i = 0; i < starts.size(); i++) {
        var follower = new RouteFollower([0, 0, 0, 400, 400, 400, 400, 0, 0, 0] as Line, [] as Line);
        var events = [] as Array<RouteEvent>;
        for (var fix = 0; fix < 5; fix++) {
            addEvent(events, follower.update(starts[i][0], starts[i][1]));
        }
        Test.assertEqual(events.size(), 0);
        Test.assert(follower.metresLeft() > 1500);
        walkSquare(follower, 400, events);
        Test.assertEqual(events.size(), 1);
        Test.assertEqual(events[0], EVENT_ARRIVED);
    }
    return true;
}

(:test)
function followsATinyLoopInOrder(logger as Logger) as Boolean {
    var follower = new RouteFollower([0, 0, 0, 32, 32, 32, 32, 0, 0, 0] as Line, [] as Line);
    var events = [] as Array<RouteEvent>;
    follower.update(15.0, 1.0);
    walkSquare(follower, 32, events);
    Test.assertEqual(events.size(), 1);
    Test.assertEqual(events[0], EVENT_ARRIVED);
    return true;
}

(:test)
function startsALoopReachedAlongItsLastStretch(logger as Logger) as Boolean {
    var follower = new RouteFollower([0, 0, 0, 400, 400, 400, 400, 0, 0, 0] as Line, [] as Line);
    var events = [] as Array<RouteEvent>;
    for (var x = 150; x > 0; x -= 3) {
        addEvent(events, follower.update(x.toFloat(), 2.0));
    }
    Test.assertEqual(events.size(), 0);
    walkSquare(follower, 400, events);
    Test.assertEqual(events.size(), 1);
    Test.assertEqual(events[0], EVENT_ARRIVED);
    return true;
}

(:test)
function goesBackToTheStartAfterStrayingFromIt(logger as Logger) as Boolean {
    var follower = new RouteFollower([0, 0, 0, 400, 400, 400, 400, 0, 0, 0] as Line, [] as Line);
    follower.update(0.0, 0.0);
    for (var fix = 0; fix < 4; fix++) {
        follower.update(30.0, -38.0);
    }
    Test.assert(!follower.onRoute);
    follower.update(25.0, -5.0);
    Test.assert(!follower.arrived);
    Test.assert(follower.metresLeft() > 1500);
    return true;
}

(:test)
function arrivesAfterCuttingTheRouteShort(logger as Logger) as Boolean {
    var follower = new RouteFollower([0, 0, 0, 400, 400, 400, 400, 0, 0, 0] as Line, [] as Line);
    for (var y = 0; y <= 300; y += 5) {
        follower.update(0.0, y.toFloat());
    }
    for (var i = 0; i <= 60; i++) {
        follower.update(i * 5.0, 300.0 - i * 5);
    }
    for (var x = 300; x >= 0; x -= 5) {
        follower.update(x.toFloat(), 0.0);
    }
    Test.assert(follower.arrived);
    return true;
}
