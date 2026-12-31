import Toybox.Application;
import Toybox.Lang;

typedef SavedRoute as Dictionary<String, String or Number>;

class SavedRoutes {
    private const LIST_KEY = "routes";
    private const DECLINED_KEY = "declined";
    private const MOST_DECLINED = 20;
    private const ROUTE_KEY = "route";
    private const RELIEF_KEY = "relief";
    private const FAR_KEY = "far";
    private const FAR_LAYERS = ["far_roads", "far_paths", "far_streams", "far_water", "far_woods"] as Array<String>;
    private const RELIEF_LAYERS = ["contours", "mainContours", "cliffs", "places"] as Array<String>;
    private const OLD_ID = "";
    private const SAME_METRES = 2;

    var list as Array<SavedRoute> = [] as Array<SavedRoute>;

    function initialize() {
        var saved = Application.Storage.getValue(LIST_KEY) as Array<SavedRoute>?;
        var old = saved == null ? read(OLD_ID) : null;
        if (saved != null) {
            list = saved;
        } else if (old != null) {
            list = [describe(OLD_ID, old)] as Array<SavedRoute>;
        }
    }

    function open(route as SavedRoute) as RoutePack? {
        var id = route["id"] as String;
        var data = read(id);
        if (data == null) {
            return null;
        }
        addSaved(RELIEF_KEY + id, RELIEF_LAYERS, data);
        addSaved(FAR_KEY + id, FAR_LAYERS, data);
        return new RoutePack(data);
    }

    function find(id as String) as SavedRoute? {
        for (var i = 0; i < list.size(); i++) {
            if (id.equals(list[i]["id"] as String)) {
                return list[i];
            }
        }
        return null;
    }

    function ids() as Array<String> {
        var found = [] as Array<String>;
        for (var i = 0; i < list.size(); i++) {
            var id = list[i]["id"] as String;
            if (!id.equals(OLD_ID)) {
                found.add(id);
            }
        }
        return found;
    }

    function add(id as String, data as PackData) as Boolean {
        var route = describe(id, data);
        var relief = takeLayers(data, RELIEF_LAYERS);
        var far = takeLayers(data, FAR_LAYERS);
        try {
            write(ROUTE_KEY + id, data);
            if (relief.size() > 0) {
                write(RELIEF_KEY + id, relief);
            }
            if (far.size() > 0) {
                write(FAR_KEY + id, far);
            }
            saveList(([route] as Array<SavedRoute>).addAll(list) as Array<SavedRoute>);
        } catch (error instanceof Lang.StorageFullException) {
            erase(id);
            return false;
        }
        if (hasOldCopyOf(route)) {
            remove(OLD_ID);
        }
        if (isDeclined(id)) {
            saveDeclined(declinedExcept(id));
        }
        return true;
    }

    function decline(id as String) as Void {
        var ids = declinedExcept(id);
        ids.add(id);
        saveDeclined(ids.size() > MOST_DECLINED ? ids.slice(1, null) as Array<String> : ids);
    }

    function isDeclined(id as String) as Boolean {
        return declined().indexOf(id) >= 0;
    }

    private function declined() as Array<String> {
        var ids = Application.Storage.getValue(DECLINED_KEY) as Array<String>?;
        return ids != null ? ids : [] as Array<String>;
    }

    private function declinedExcept(id as String) as Array<String> {
        var ids = declined();
        ids.remove(id);
        return ids;
    }

    private function saveDeclined(ids as Array<String>) as Void {
        Application.Storage.setValue(DECLINED_KEY, ids as Array<Application.Storage.ValueType>);
    }

    function remove(id as String) as Void {
        var kept = [] as Array<SavedRoute>;
        for (var i = 0; i < list.size(); i++) {
            if (!id.equals(list[i]["id"] as String)) {
                kept.add(list[i]);
            }
        }
        saveList(kept);
        erase(id);
    }

    private function addSaved(key as String, layers as Array<String>, data as PackData) as Void {
        var saved = Application.Storage.getValue(key) as PackData?;
        for (var i = 0; saved != null && i < layers.size(); i++) {
            var layer = saved[layers[i]];
            if (layer != null) {
                data[layers[i]] = layer;
            }
        }
    }

    private function takeLayers(data as PackData, layers as Array<String>) as PackData {
        var taken = {} as PackData;
        for (var i = 0; i < layers.size(); i++) {
            var layer = data[layers[i]];
            if (layer != null) {
                taken[layers[i]] = layer;
                data.remove(layers[i]);
            }
        }
        return taken;
    }

    private function write(key as String, data as PackData) as Void {
        Application.Storage.setValue(key, data as Dictionary<Application.Storage.KeyType, Application.Storage.ValueType>);
    }

    private function erase(id as String) as Void {
        Application.Storage.deleteValue(ROUTE_KEY + id);
        Application.Storage.deleteValue(RELIEF_KEY + id);
        Application.Storage.deleteValue(FAR_KEY + id);
    }

    private function hasOldCopyOf(route as SavedRoute) as Boolean {
        for (var i = 0; i < list.size(); i++) {
            var other = list[i];
            var difference = ((other["metres"] as Number) - (route["metres"] as Number)).abs();
            if (OLD_ID.equals(other["id"] as String) && (route["name"] as String).equals(other["name"] as String) && difference <= SAME_METRES) {
                return true;
            }
        }
        return false;
    }

    private function saveList(routes as Array<SavedRoute>) as Void {
        Application.Storage.setValue(LIST_KEY, routes as Array<Application.Storage.ValueType>);
        list = routes;
    }

    private function read(id as String) as PackData? {
        return Application.Storage.getValue(ROUTE_KEY + id) as PackData?;
    }

    private function describe(id as String, data as PackData) as SavedRoute {
        var line = new RouteLine(data["route"] as Line);
        return {"id" => id, "name" => data["name"] as String, "metres" => line.length.toNumber()} as SavedRoute;
    }
}
