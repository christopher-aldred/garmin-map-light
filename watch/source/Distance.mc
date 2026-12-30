import Toybox.Lang;
import Toybox.Math;

module Distance {
    function format(metres as Float) as String {
        if (metres >= 1000) {
            return (metres / 1000).format("%.1f") + " km";
        }
        var step = metres < 100 ? 5 : 10;
        return (Math.round(metres / step) * step).format("%d") + " m";
    }
}
