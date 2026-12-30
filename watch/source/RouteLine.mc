import Toybox.Lang;
import Toybox.Math;

class RouteLine {
    var points as Line;
    var length as Float = 0.0;
    var starts as Array<Float> = [] as Array<Float>;

    function initialize(route as Line) {
        points = route;
        starts.add(0.0);
        for (var end = 2; end < route.size(); end += 2) {
            var dx = route[end] - route[end - 2];
            var dy = route[end + 1] - route[end - 1];
            length += Math.sqrt(dx * dx + dy * dy).toFloat();
            starts.add(length);
        }
    }

    function startOf(end as Number) as Float {
        return starts[end / 2 - 1];
    }

    function lengthOf(end as Number) as Float {
        return starts[end / 2] - starts[end / 2 - 1];
    }

    function findSegment(along as Float) as Number {
        var low = 1;
        var high = starts.size() - 1;
        while (low < high) {
            var middle = (low + high) / 2;
            if (starts[middle] < along) {
                low = middle + 1;
            } else {
                high = middle;
            }
        }
        return low * 2;
    }
}
