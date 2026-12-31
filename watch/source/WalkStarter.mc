import Toybox.Activity;
import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

module WalkStarter {
    const SPORT_KEY = "sport";

    function start(store as RouteStore, route as SavedRoute, sport as Activity.Sport) as Boolean {
        store.cancel();
        var pack = store.saved.open(route);
        if (pack == null) {
            return false;
        }
        Application.Storage.setValue(SPORT_KEY, sport as Number);
        var walk = new Walk(pack, sport);
        WatchUi.switchToView(walk.view, new MapDelegate(walk.view, walk), WatchUi.SLIDE_LEFT);
        return true;
    }

    function findSport(name as String) as Activity.Sport {
        if (name.equals("hike")) {
            return Activity.SPORT_HIKING;
        }
        if (name.equals("run")) {
            return Activity.SPORT_RUNNING;
        }
        if (name.equals("mountaineer")) {
            return Layout.MOUNTAINEERS ? Activity.SPORT_MOUNTAINEERING : Activity.SPORT_WALKING;
        }
        return name.equals("bike") ? Activity.SPORT_CYCLING : Activity.SPORT_WALKING;
    }
}
