import Toybox.Lang;
import Toybox.Math;

class CornerGuide {
    private const SECONDS_AHEAD = 4;
    private const LEAST_METRES = 15.0;
    private const MOST_METRES = 40.0;
    private const SAME_WAY_RADIANS = 1.05;
    private const MISSED_METRES = 8;
    private const OTHER_WAY_FIXES = 3;

    var heading as Float = 0.0;
    var isGuiding as Boolean = false;

    private var _follower as RouteFollower;
    private var _usualOff as Float = 0.0;
    private var _otherWayFixes as Number = 0;

    function initialize(follower as RouteFollower) {
        _follower = follower;
    }

    function update(course as Course) as Void {
        if (!_follower.onRoute || !course.isMoving() || !(isGuiding || course.isSteady())) {
            stop(course);
            return;
        }
        var reach = metresAhead(course.speed);
        var along = _follower.match.along;
        var behind = directionBetween(along - reach, along);
        var ahead = directionBetween(along, along + reach);
        if (ahead != null && isSameWay(course.heading, ahead)) {
            _usualOff = _follower.match.off;
            _otherWayFixes = 0;
        } else if (hasLeft(course.heading, behind)) {
            stop(course);
            return;
        }
        if (ahead != null) {
            heading = ahead;
        } else if (!isGuiding) {
            heading = course.heading;
        }
        isGuiding = true;
    }

    private function hasLeft(heading as Float, behind as Float?) as Boolean {
        if (_follower.match.off > _usualOff + MISSED_METRES) {
            return true;
        }
        var isOtherWay = behind == null || !isSameWay(heading, behind);
        _otherWayFixes = isOtherWay ? _otherWayFixes + 1 : 0;
        return isOtherWay && (!isGuiding || _otherWayFixes >= OTHER_WAY_FIXES);
    }

    function stop(course as Course) as Void {
        isGuiding = false;
        _otherWayFixes = 0;
        heading = course.heading;
    }

    private function metresAhead(speed as Float) as Float {
        var metres = speed * SECONDS_AHEAD;
        if (metres < LEAST_METRES) {
            return LEAST_METRES;
        }
        return metres > MOST_METRES ? MOST_METRES : metres;
    }

    private function directionBetween(from as Float, to as Float) as Float? {
        var start = _follower.line.pointAt(from);
        var end = _follower.line.pointAt(to);
        var dx = end[0] - start[0];
        var dy = end[1] - start[1];
        var least = LEAST_METRES / 2;
        if (dx * dx + dy * dy < least * least) {
            return null;
        }
        return Math.atan2(dx, dy).toFloat();
    }

    private function isSameWay(one as Float, other as Float) as Boolean {
        return Math.cos(one - other) > Math.cos(SAME_WAY_RADIANS);
    }
}
