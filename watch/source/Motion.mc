import Toybox.Lang;
import Toybox.Math;

class Motion {
    private const TURN_SHARE = 0.21;
    private const MOVE_SHARE = 0.1;
    private const BUSY_RADIANS = 0.03;
    private const BUSY_METRES = 3;

    var x as Float = 0.0;
    var y as Float = 0.0;
    var heading as Float = 0.0;
    var isBusy as Boolean = false;

    private var _nextX as Float = 0.0;
    private var _nextY as Float = 0.0;
    private var _nextHeading as Float = 0.0;

    function moveTo(nextX as Float, nextY as Float) as Void {
        _nextX = nextX;
        _nextY = nextY;
    }

    function turnTo(nextHeading as Float) as Void {
        _nextHeading = nextHeading;
    }

    function step(beats as Number) as Void {
        var turn = _nextHeading - heading;
        var shortest = Math.atan2(Math.sin(turn), Math.cos(turn)).toFloat();
        var dx = _nextX - x;
        var dy = _nextY - y;
        var moveShare = shareAfter(beats, MOVE_SHARE);
        heading += shortest * shareAfter(beats, TURN_SHARE);
        x += dx * moveShare;
        y += dy * moveShare;
        isBusy = shortest.abs() > BUSY_RADIANS || dx.abs() + dy.abs() > BUSY_METRES;
    }

    private function shareAfter(beats as Number, share as Float) as Float {
        return beats == 1 ? share : (1 - Math.pow(1 - share, beats)).toFloat();
    }

    function finish() as Void {
        x = _nextX;
        y = _nextY;
        heading = _nextHeading;
    }
}
