import Toybox.Activity;
import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class ChooseSportDelegate extends WatchUi.Menu2InputDelegate {
    private static const SPORT_KEY = "sport";

    private var _pack as RoutePack;

    static function makeMenu() as Menu2 {
        var sports = [Activity.SPORT_WALKING, Activity.SPORT_RUNNING, Activity.SPORT_CYCLING] as Array<Activity.Sport>;
        var names = [Rez.Strings.Walk, Rez.Strings.Run, Rez.Strings.Bike] as Array<ResourceId>;
        var menu = new WatchUi.Menu2({:title => Rez.Strings.RecordAs});
        var last = Application.Storage.getValue(SPORT_KEY);
        for (var i = 0; i < sports.size(); i++) {
            menu.addItem(new WatchUi.MenuItem(names[i], null, sports[i], null));
            if (last instanceof Number && (sports[i] as Number) == last) {
                menu.setFocus(i);
            }
        }
        return menu;
    }

    function initialize(pack as RoutePack) {
        Menu2InputDelegate.initialize();
        _pack = pack;
    }

    function onSelect(item as MenuItem) as Void {
        var sport = item.getId() as Activity.Sport;
        Application.Storage.setValue(SPORT_KEY, sport as Number);
        var walk = new Walk(_pack, sport);
        WatchUi.switchToView(walk.view, new MapDelegate(walk.view, walk), WatchUi.SLIDE_LEFT);
    }
}
