import Toybox.Activity;
import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class ChooseSportDelegate extends WatchUi.Menu2InputDelegate {
    private var _store as RouteStore;
    private var _route as SavedRoute;

    static function makeMenu(route as SavedRoute) as Menu2 {
        var sports = [Activity.SPORT_WALKING, Activity.SPORT_RUNNING, Activity.SPORT_CYCLING] as Array<Activity.Sport>;
        var names = [Rez.Strings.Walk, Rez.Strings.Run, Rez.Strings.Bike] as Array<ResourceId>;
        if (Layout.MOUNTAINEERS) {
            sports.add(Activity.SPORT_MOUNTAINEERING);
            names.add(Rez.Strings.Mountaineering);
        }
        var menu = new WatchUi.Menu2({:title => Rez.Strings.RecordAs});
        var last = Application.Storage.getValue(WalkStarter.SPORT_KEY);
        for (var i = 0; i < sports.size(); i++) {
            menu.addItem(new WatchUi.MenuItem(names[i], null, sports[i], null));
            if (last instanceof Number && (sports[i] as Number) == last) {
                menu.setFocus(i);
            }
        }
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.RemoveRoute, route["name"] as String, :remove, null));
        return menu;
    }

    function initialize(store as RouteStore, route as SavedRoute) {
        Menu2InputDelegate.initialize();
        _store = store;
        _route = route;
    }

    function onSelect(item as MenuItem) as Void {
        if (item.getId() == :remove) {
            WatchUi.switchToView(RemoveRouteDelegate.makeMenu(_route), new RemoveRouteDelegate(_store, _route), WatchUi.SLIDE_LEFT);
            return;
        }
        if (!WalkStarter.start(_store, _route, item.getId() as Activity.Sport)) {
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
        }
    }
}
