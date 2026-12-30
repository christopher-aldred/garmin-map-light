import Toybox.Lang;
import Toybox.Math;

class Course {
    private const SPEED_WITH_COMPASS = 3 / 3.6;
    private const SPEED_WITHOUT_COMPASS = 2 / 3.6;
    private const SAME_WAY_RADIANS = 0.5;
    private const STEADY_FIXES = 3;

    var heading as Float = 0.0;
    var speed as Float = 0.0;
    private var _fixesSameWay as Number = 0;
    private var _leastSpeed as Float = SPEED_WITHOUT_COMPASS;

    function shareWithCompass(hasCompass as Boolean) as Void {
        _leastSpeed = hasCompass ? SPEED_WITH_COMPASS : SPEED_WITHOUT_COMPASS;
    }

    function update(nextHeading as Float?, nextSpeed as Float?) as Void {
        if (nextHeading == null) {
            lose();
            return;
        }
        speed = nextSpeed != null ? nextSpeed : 0.0;
        if (speed <= _leastSpeed) {
            lose();
        } else {
            _fixesSameWay = isSameWay(nextHeading) ? _fixesSameWay + 1 : 1;
        }
        heading = nextHeading;
    }

    function lose() as Void {
        _fixesSameWay = 0;
    }

    function isMoving() as Boolean {
        return _fixesSameWay > 0;
    }

    function isSteady() as Boolean {
        return _fixesSameWay >= STEADY_FIXES;
    }

    private function isSameWay(nextHeading as Float) as Boolean {
        return Math.cos(nextHeading - heading) > Math.cos(SAME_WAY_RADIANS);
    }
}
