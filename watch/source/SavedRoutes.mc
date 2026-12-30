import Toybox.Application;
import Toybox.Lang;

typedef SavedRoute as Dictionary<String, String or Number>;

class SavedRoutes {
    private const LIST_KEY = "routes";
    private const ROUTE_KEY = "route";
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
        var data = read(route["id"] as String);
        return data != null ? new RoutePack(data) : null;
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
        try {
            Application.Storage.setValue(ROUTE_KEY + id, data as Dictionary<Application.Storage.KeyType, Application.Storage.ValueType>);
            saveList(([route] as Array<SavedRoute>).addAll(list) as Array<SavedRoute>);
        } catch (error instanceof Lang.StorageFullException) {
            Application.Storage.deleteValue(ROUTE_KEY + id);
            return false;
        }
        if (hasOldCopyOf(route)) {
            remove(OLD_ID);
        }
        return true;
    }

    function remove(id as String) as Void {
        var kept = [] as Array<SavedRoute>;
        for (var i = 0; i < list.size(); i++) {
            if (!id.equals(list[i]["id"] as String)) {
                kept.add(list[i]);
            }
        }
        saveList(kept);
        Application.Storage.deleteValue(ROUTE_KEY + id);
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
