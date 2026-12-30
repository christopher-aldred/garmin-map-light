import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

class MapDelegate extends WatchUi.BehaviorDelegate {
    private var _view as MapView;
    private var _walk as Walk;

    function initialize(view as MapView, walk as Walk) {
        BehaviorDelegate.initialize();
        _view = view;
        _walk = walk;
    }

    function onSelect() as Boolean {
        _view.zoomOrShowMap();
        return true;
    }

    function onKey(event as KeyEvent) as Boolean {
        if (event.getKey() != WatchUi.KEY_ENTER) {
            return false;
        }
        _view.zoomOrShowMap();
        return true;
    }

    function onNextPage() as Boolean {
        _view.turnPage(1);
        return true;
    }

    function onPreviousPage() as Boolean {
        _view.turnPage(-1);
        return true;
    }

    function onBack() as Boolean {
        var menu = new WatchUi.Menu2({:title => Rez.Strings.EndWalk});
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.KeepGoing, null, :keepGoing, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.SaveAndExit, null, :save, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.DiscardAndExit, null, :discard, null));
        WatchUi.pushView(menu, new EndWalkDelegate(_walk), WatchUi.SLIDE_UP);
        return true;
    }
}

class EndWalkDelegate extends WatchUi.Menu2InputDelegate {
    private var _walk as Walk;

    function initialize(walk as Walk) {
        Menu2InputDelegate.initialize();
        _walk = walk;
    }

    function onSelect(item as MenuItem) as Void {
        if (item.getId() == :keepGoing) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            return;
        }
        if (item.getId() == :save) {
            _walk.save();
        } else {
            _walk.discard();
        }
        System.exit();
    }
}
