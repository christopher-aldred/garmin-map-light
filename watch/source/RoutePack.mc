import Toybox.Lang;
import Toybox.Math;

typedef Line as Array<Number>;
typedef Layer as Array<Line>;
typedef PackData as Dictionary<String, String or Line or Layer>;

class RoutePack {
    private const METRES_PER_DEGREE = 111195.0;

    var name as String;
    var route as Line;
    var turns as Line;
    var heights as Line;
    var roads as Layer;
    var paths as Layer;
    var streams as Layer;
    var water as Layer;
    var woods as Layer;
    var farRoads as Layer;
    var farPaths as Layer;
    var farStreams as Layer;
    var farWater as Layer;
    var farWoods as Layer;
    var contours as Layer;
    var mainContours as Layer;
    var cliffs as Layer;
    var places as Line;
    private var _origin as Line;

    function initialize(data as PackData) {
        name = data["name"] as String;
        route = data["route"] as Line;
        turns = data["turns"] as Line;
        heights = optionalLine(data["heights"] as Line?);
        roads = data["roads"] as Layer;
        paths = data["paths"] as Layer;
        streams = data["streams"] as Layer;
        water = data["water"] as Layer;
        woods = data["woods"] as Layer;
        farRoads = optionalLayer(data["far_roads"] as Layer?);
        farPaths = optionalLayer(data["far_paths"] as Layer?);
        farStreams = optionalLayer(data["far_streams"] as Layer?);
        farWater = optionalLayer(data["far_water"] as Layer?);
        farWoods = optionalLayer(data["far_woods"] as Layer?);
        contours = optionalLayer(data["contours"] as Layer?);
        mainContours = optionalLayer(data["mainContours"] as Layer?);
        cliffs = optionalLayer(data["cliffs"] as Layer?);
        places = optionalLine(data["places"] as Line?);
        _origin = data["origin"] as Line;
    }

    private function optionalLine(line as Line?) as Line {
        return line != null ? line : [] as Line;
    }

    private function optionalLayer(layer as Layer?) as Layer {
        return layer != null ? layer : [] as Layer;
    }

    function toMetres(degrees as Array<Double>) as Array<Float> {
        var originLat = _origin[0] / 1000000.0d;
        var originLon = _origin[1] / 1000000.0d;
        var lonScale = METRES_PER_DEGREE * Math.cos(Math.toRadians(originLat));
        return [
            ((degrees[1] - originLon) * lonScale).toFloat(),
            ((degrees[0] - originLat) * METRES_PER_DEGREE).toFloat()
        ] as Array<Float>;
    }
}
