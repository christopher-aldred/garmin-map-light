import Toybox.Lang;
import Toybox.Math;

class Motion {
    private const TURN_SHARE = 0.16;
    private const MOVE_SHARE = 0.08;

    var x as Float = 0.0;
    var y as Float = 0.0;
    var heading as Float = 0.0;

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

    function step() as Void {
        var turn = _nextHeading - heading;
        var shortest = Math.atan2(Math.sin(turn), Math.cos(turn)).toFloat();
        heading += shortest * TURN_SHARE;
        x += (_nextX - x) * MOVE_SHARE;
        y += (_nextY - y) * MOVE_SHARE;
    }

    function finish() as Void {
        x = _nextX;
        y = _nextY;
        heading = _nextHeading;
    }
}
