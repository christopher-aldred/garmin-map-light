import Toybox.Lang;
import Toybox.Math;

class Motion {
    private const LEAST_TURN_SHARE = 0.03;
    private const MOST_TURN_SHARE = 0.35;
    private const FOLLOW_SHARE = 0.3;
    private const MOVE_SHARE = 0.1;
    private const BEAT_MILLIS = 33.5;
    private const MOST_BEATS = 6.0;
    private const BUSY_RADIANS = 0.03;
    private const BUSY_METRES = 3;
    private const REAL_TURN_RADIANS = 0.15;

    var x as Float = 0.0;
    var y as Float = 0.0;
    var heading as Float = 0.0;
    var isBusy as Boolean = false;
    var isTurning as Boolean = false;

    private var _nextX as Float = 0.0;
    private var _nextY as Float = 0.0;
    private var _nextHeading as Float = 0.0;
    private var _steadyHeading as Float = 0.0;

    function moveTo(nextX as Float, nextY as Float) as Void {
        _nextX = nextX;
        _nextY = nextY;
    }

    function turnTo(nextHeading as Float) as Void {
        _nextHeading = nextHeading;
    }

    function step(millis as Number) as Void {
        var beats = millis / BEAT_MILLIS;
        if (beats > MOST_BEATS) {
            beats = MOST_BEATS;
        }
        var dx = _nextX - x;
        var dy = _nextY - y;
        var moveShare = shareAfter(beats, MOVE_SHARE);
        for (var left = beats; left > 0; left -= 1) {
            turnALittle(left < 1 ? left : 1.0);
        }
        x += dx * moveShare;
        y += dy * moveShare;
        isTurning = shortestTurn(heading, _nextHeading).abs() > BUSY_RADIANS;
        isBusy = isTurning || dx.abs() + dy.abs() > BUSY_METRES;
    }

    private function turnALittle(beats as Float) as Void {
        var turn = shortestTurn(_steadyHeading, _nextHeading);
        var share = LEAST_TURN_SHARE + turn * turn;
        _steadyHeading += turn * shareAfter(beats, share < MOST_TURN_SHARE ? share : MOST_TURN_SHARE);
        heading += shortestTurn(heading, _steadyHeading) * shareAfter(beats, FOLLOW_SHARE);
    }

    private function shortestTurn(from as Float, to as Float) as Float {
        var turn = to - from;
        return Math.atan2(Math.sin(turn), Math.cos(turn)).toFloat();
    }

    private function shareAfter(beats as Float, share as Float) as Float {
        return beats == 1.0 ? share : (1 - Math.pow(1 - share, beats)).toFloat();
    }

    function hasTurnToMake() as Boolean {
        return shortestTurn(heading, _nextHeading).abs() > REAL_TURN_RADIANS;
    }

    function finishMove() as Void {
        x = _nextX;
        y = _nextY;
    }

    function finish() as Void {
        finishMove();
        heading = _nextHeading;
        _steadyHeading = _nextHeading;
    }
}
