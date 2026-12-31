import Toybox.Lang;
import Toybox.Math;

class Course {
    private const GPS_ON_SPEED = 4.0 / 3.6;
    private const GPS_OFF_SPEED = 2.0 / 3.6;
    private const SAME_WAY_RADIANS = 0.5;
    private const STEADY_FIXES = 3;

    var heading as Float = 0.0;
    var speed as Float = 0.0;
    var hasCompass as Boolean = true;
    private var _fixesSameWay as Number = 0;
    private var _fastFixes as Number = 0;
    private var _trustsGps as Boolean = false;

    function update(nextHeading as Float?, nextSpeed as Float?) as Void {
        if (nextHeading == null) {
            lose();
            return;
        }
        speed = nextSpeed != null ? nextSpeed : 0.0;
        if (speed <= GPS_OFF_SPEED) {
            lose();
        } else {
            _fixesSameWay = isSameWay(nextHeading) ? _fixesSameWay + 1 : 1;
            _fastFixes = speed > GPS_ON_SPEED ? _fastFixes + 1 : 0;
            _trustsGps = _trustsGps || _fastFixes >= STEADY_FIXES;
        }
        heading = nextHeading;
    }

    function lose() as Void {
        _fixesSameWay = 0;
        _fastFixes = 0;
        _trustsGps = false;
    }

    function isMoving() as Boolean {
        return _fixesSameWay > 0;
    }

    function isSteady() as Boolean {
        return (_trustsGps || !hasCompass) && _fixesSameWay >= STEADY_FIXES;
    }

    private function isSameWay(nextHeading as Float) as Boolean {
        return Math.cos(nextHeading - heading) > Math.cos(SAME_WAY_RADIANS);
    }
}
