import Toybox.Activity;
import Toybox.Application;
import Toybox.Lang;
import Toybox.Test;

(:test)
function resumesALoopWhereItWasPaused(logger as Logger) as Boolean {
    var loop = [0, 0, 0, 300, 300, 300, 300, 0, 0, 0] as Line;
    var follower = new RouteFollower(loop, [300, 1, 0, 600, 1, 0, 900, 1, 0] as Line);
    follower.resumeFrom(1000.0, 0.0);
    Test.assertEqual(follower.metresLeft(), 200.0);
    Test.assert(!follower.hasTurn());
    follower.update(150.0, 2.0);
    Test.assert(follower.onRoute);
    Test.assertEqual(follower.metresLeft(), 150.0);
    var last = EVENT_NONE;
    for (var x = 145; x >= 5 && last == EVENT_NONE; x -= 5) {
        last = follower.update(x.toFloat(), 0.0);
    }
    Test.assertEqual(last, EVENT_ARRIVED);
    return true;
}

(:test)
function carriesTimeAndDistanceOver(logger as Logger) as Boolean {
    var info = new Activity.Info();
    info.timerTime = 60000;
    info.elapsedDistance = 100.0;
    info.averageSpeed = 1.7;
    var fresh = new WalkTotals(null);
    Test.assertEqual(fresh.millis(info), 60000);
    Test.assertEqual(fresh.averageSpeed(info) as Float, 1.7);
    var resumed = new WalkTotals({"millis" => 540000, "metres" => 500.0} as PausedState);
    Test.assertEqual(resumed.millis(info), 600000);
    Test.assertEqual(resumed.metres(info), 600.0);
    Test.assertEqual(resumed.averageSpeed(info) as Float, 1.0);
    return true;
}

(:test)
function remembersOnlyThePausedRoute(logger as Logger) as Boolean {
    var follower = new RouteFollower([0, 0, 0, 1000] as Line, [] as Line);
    follower.update(0.0, 400.0);
    PausedWalk.save("abc", Activity.SPORT_HIKING, new WalkTotals(null), follower);
    var paused = PausedWalk.find("abc");
    Test.assertEqual(paused != null, Layout.RESUMES);
    Test.assert(PausedWalk.find("other") == null);
    if (paused != null) {
        Test.assertEqual(PausedWalk.describe(paused, 1000), "Paused, 600 m to go");
    }
    PausedWalk.forget("other");
    Test.assertEqual(PausedWalk.find("abc") != null, Layout.RESUMES);
    PausedWalk.forget("abc");
    Test.assert(PausedWalk.find("abc") == null);
    Application.Storage.deleteValue(PausedWalk.KEY);
    return true;
}
