import Toybox.Activity;
import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class ChooseSportDelegate extends WatchUi.Menu2InputDelegate {
    private var _store as RouteStore;
    private var _route as SavedRoute;

    static function makeMenu(route as SavedRoute) as Menu2 {
        var sports = [Activity.SPORT_WALKING, Activity.SPORT_HIKING, Activity.SPORT_RUNNING, Activity.SPORT_CYCLING] as Array<Activity.Sport>;
        var names = [Rez.Strings.Walk, Rez.Strings.Hike, Rez.Strings.Run, Rez.Strings.Bike] as Array<ResourceId>;
        if (Layout.MOUNTAINEERS) {
            sports.add(Activity.SPORT_MOUNTAINEERING);
            names.add(Rez.Strings.Mountaineering);
        }
        var menu = new WatchUi.Menu2({:title => Rez.Strings.RecordAs});
        var paused = PausedWalk.find(route["id"] as String);
        if (paused != null) {
            menu.addItem(new WatchUi.MenuItem(Rez.Strings.Resume, PausedWalk.describe(paused, route["metres"] as Number), :resume, null));
        }
        var last = Application.Storage.getValue(WalkStarter.SPORT_KEY);
        for (var i = 0; i < sports.size(); i++) {
            menu.addItem(new WatchUi.MenuItem(names[i], null, sports[i], null));
            if (paused == null && last instanceof Number && (sports[i] as Number) == last) {
                menu.setFocus(i);
            }
        }
        return menu;
    }

    function initialize(store as RouteStore, route as SavedRoute) {
        Menu2InputDelegate.initialize();
        _store = store;
        _route = route;
    }

    function onSelect(item as MenuItem) as Void {
        var paused = item.getId() == :resume ? PausedWalk.find(_route["id"] as String) : null;
        var opened = paused != null
            ? WalkStarter.resume(_store, _route, paused)
            : WalkStarter.start(_store, _route, item.getId() as Activity.Sport);
        if (!opened) {
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
        }
    }
}
