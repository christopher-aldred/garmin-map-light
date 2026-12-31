import Toybox.Application;
import Toybox.Lang;
import Toybox.Test;

(:debug)
function makePack(name as String) as PackData {
    return {"name" => name, "route" => [0, 0, 0, 100] as Line} as PackData;
}

(:test)
function keepsSeveralRoutesNewestFirst(logger as Logger) as Boolean {
    Application.Storage.clearValues();
    var routes = new SavedRoutes();
    Test.assert(routes.add("a", makePack("First")));
    Test.assert(routes.add("b", makePack("Second")));
    var saved = new SavedRoutes().list;
    Test.assertEqual(saved.size(), 2);
    Test.assert((saved[0]["name"] as String).equals("Second"));
    Test.assertEqual(saved[1]["metres"] as Number, 100);
    return true;
}

(:test)
function removesOnlyTheChosenRoute(logger as Logger) as Boolean {
    Application.Storage.clearValues();
    var routes = new SavedRoutes();
    routes.add("a", makePack("First"));
    routes.add("b", makePack("Second"));
    routes.remove("a");
    var ids = new SavedRoutes().ids();
    Test.assertEqual(ids.size(), 1);
    Test.assert(ids[0].equals("b"));
    Test.assert(Application.Storage.getValue("routea") == null);
    return true;
}

(:test)
function keepsTheRouteFromBeforeTheListUntilItsReloaded(logger as Logger) as Boolean {
    Application.Storage.clearValues();
    Application.Storage.setValue("route", makePack("Old") as Dictionary<Application.Storage.KeyType, Application.Storage.ValueType>);
    var routes = new SavedRoutes();
    Test.assertEqual(routes.list.size(), 1);
    Test.assertEqual(routes.ids().size(), 0);
    routes.add("a", makePack("Other"));
    Test.assertEqual(routes.list.size(), 2);
    routes.add("b", makePack("Old"));
    Test.assertEqual(routes.list.size(), 2);
    Test.assertEqual(routes.ids().size(), 2);
    return true;
}

(:test)
function keepsExtrasApartAndRemovesThemWithTheRoute(logger as Logger) as Boolean {
    Application.Storage.clearValues();
    var pack = makePack("Hill");
    var layers = ["roads", "paths", "streams", "water", "woods"] as Array<String>;
    for (var i = 0; i < layers.size(); i++) {
        pack[layers[i]] = [] as Layer;
    }
    pack["turns"] = [] as Line;
    pack["origin"] = [53000000, -1600000] as Line;
    pack["contours"] = [[0, 0, 5, 5, 0, 0, 5, 5]] as Layer;
    pack["mainContours"] = [] as Layer;
    pack["cliffs"] = [[1, 1, 6, 6, 1, 1, 6, 6]] as Layer;
    pack["places"] = [0, 7, 8] as Line;
    pack["far_roads"] = [[2, 2, 9, 9, 2, 2, 9, 9]] as Layer;
    var routes = new SavedRoutes();
    routes.add("a", pack);
    var stored = Application.Storage.getValue("routea") as PackData;
    Test.assert(stored["contours"] == null && stored["cliffs"] == null && stored["places"] == null);
    var opened = routes.open(routes.list[0]) as RoutePack;
    Test.assertEqual(opened.contours.size(), 1);
    Test.assertEqual(opened.cliffs[0][0], 1);
    Test.assertEqual(opened.places[1], 7);
    Test.assert(stored["far_roads"] == null);
    Test.assertEqual(opened.farRoads[0][0], 2);
    Test.assertEqual(opened.farWoods.size(), 0);
    routes.remove("a");
    Test.assert(Application.Storage.getValue("reliefa") == null);
    Test.assert(Application.Storage.getValue("fara") == null);
    return true;
}

(:test)
function remembersWhichRoutesWereTurnedDown(logger as Logger) as Boolean {
    Application.Storage.clearValues();
    var routes = new SavedRoutes();
    routes.decline("a");
    routes.decline("b");
    Test.assert(new SavedRoutes().isDeclined("a"));
    routes.add("a", makePack("Loop"));
    Test.assert(!routes.isDeclined("a") && routes.isDeclined("b"));
    for (var i = 0; i < 20; i++) {
        routes.decline("other" + i);
    }
    Test.assert(!routes.isDeclined("b") && routes.isDeclined("other0"));
    return true;
}
