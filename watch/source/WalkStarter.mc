import Toybox.Activity;
import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

module WalkStarter {
    const SPORT_KEY = "sport";
    var current as Walk?;

    function start(store as RouteStore, route as SavedRoute, sport as Activity.Sport) as Boolean {
        return open(store, route, sport, null);
    }

    function resume(store as RouteStore, route as SavedRoute, paused as PausedState) as Boolean {
        return open(store, route, paused["sport"] as Activity.Sport, paused);
    }

    function keepForLater() as Void {
        var walk = current;
        if (Layout.RESUMES && walk != null) {
            walk.pause();
        }
    }

    function open(store as RouteStore, route as SavedRoute, sport as Activity.Sport, paused as PausedState?) as Boolean {
        store.cancel();
        var pack = store.saved.open(route);
        if (pack == null) {
            return false;
        }
        Application.Storage.setValue(SPORT_KEY, sport as Number);
        var id = route["id"] as String;
        var walk = new Walk(pack, id, sport, paused);
        current = walk;
        if (paused == null) {
            PausedWalk.forget(id);
        }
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
