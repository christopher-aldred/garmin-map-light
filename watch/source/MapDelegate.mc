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

    function onTap(event as ClickEvent) as Boolean {
        if (Settings.allowsTouch()) {
            _view.zoomOrShowMap();
        }
        return true;
    }

    function onSwipe(event as SwipeEvent) as Boolean {
        if (Settings.allowsTouch()) {
            var direction = event.getDirection();
            if (direction == WatchUi.SWIPE_UP) {
                _view.turnPage(1);
            } else if (direction == WatchUi.SWIPE_DOWN) {
                _view.turnPage(-1);
            } else if (direction == WatchUi.SWIPE_RIGHT) {
                askToFinish();
            }
        }
        return true;
    }

    function onMenu() as Boolean {
        SettingsDelegate.show();
        return true;
    }

    function onKey(event as KeyEvent) as Boolean {
        var key = event.getKey();
        if (key == WatchUi.KEY_ENTER) {
            if (Layout.HAS_ARROW_BUTTONS || Settings.allowsTouch()) {
                _view.zoomOrShowMap();
            } else {
                _view.zoomOrTurnPage();
            }
        } else if (key == WatchUi.KEY_DOWN) {
            _view.turnPage(1);
        } else if (key == WatchUi.KEY_UP) {
            _view.turnPage(-1);
        } else if (key == WatchUi.KEY_ESC) {
            askToFinish();
        } else {
            return false;
        }
        return true;
    }

    private function askToFinish() as Void {
        var menu = new WatchUi.Menu2({:title => Rez.Strings.EndWalk});
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.KeepGoing, null, :keepGoing, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.SaveAndExit, null, :save, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.DiscardAndExit, null, :discard, null));
        if (!Layout.HAS_ARROW_BUTTONS) {
            menu.addItem(new WatchUi.MenuItem(Rez.Strings.Settings, null, :settings, null));
        }
        WatchUi.pushView(menu, new EndWalkDelegate(_walk), WatchUi.SLIDE_UP);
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
        if (item.getId() == :settings) {
            SettingsDelegate.show();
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
