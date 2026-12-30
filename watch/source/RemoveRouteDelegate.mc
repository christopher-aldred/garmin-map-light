import Toybox.Lang;
import Toybox.WatchUi;

class RemoveRouteDelegate extends WatchUi.Menu2InputDelegate {
    private var _store as RouteStore;
    private var _route as SavedRoute;

    static function makeMenu(route as SavedRoute) as Menu2 {
        var menu = new WatchUi.Menu2({:title => Rez.Strings.RemoveQuestion});
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.Keep, null, :keep, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.Remove, route["name"] as String, :remove, null));
        return menu;
    }

    function initialize(store as RouteStore, route as SavedRoute) {
        Menu2InputDelegate.initialize();
        _store = store;
        _route = route;
    }

    function onSelect(item as MenuItem) as Void {
        if (item.getId() == :remove) {
            _store.remove(_route);
        }
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}
