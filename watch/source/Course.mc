import Toybox.Lang;
import Toybox.Math;

class Course {
    private const WALKING_SPEED = 2.5 / 3.6;
    private const SAME_WAY_RADIANS = 0.5;
    private const STEADY_FIXES = 3;

    var heading as Float = 0.0;
    var speed as Float = 0.0;
    private var _fixesSameWay as Number = 0;

    function update(nextHeading as Float?, nextSpeed as Float?) as Void {
        if (nextHeading == null) {
            lose();
            return;
        }
        speed = nextSpeed != null ? nextSpeed : 0.0;
        if (speed <= WALKING_SPEED) {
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
