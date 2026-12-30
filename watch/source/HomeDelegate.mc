import Toybox.Lang;
import Toybox.WatchUi;

class HomeDelegate extends WatchUi.BehaviorDelegate {
    private var _view as HomeView;
    private var _store as RouteStore;
    private var _settingsButton as SettingsButton = new SettingsButton();

    static function show(store as RouteStore) as Void {
        var view = new HomeView(store);
        WatchUi.switchToView(view, new HomeDelegate(view, store), WatchUi.SLIDE_RIGHT);
    }

    function initialize(view as HomeView, store as RouteStore) {
        BehaviorDelegate.initialize();
        _view = view;
        _store = store;
    }

    function onTap(event as ClickEvent) as Boolean {
        var at = event.getCoordinates();
        if (Gear.isAt(at[0], at[1])) {
            SettingsDelegate.show();
        } else if (_view.selectAt(at[1])) {
            openSelected();
        }
        return true;
    }

    function onMenu() as Boolean {
        return _settingsButton.openSettings();
    }

    function onKeyPressed(event as KeyEvent) as Boolean {
        _settingsButton.onPressed(event);
        return false;
    }

    function onKey(event as KeyEvent) as Boolean {
        if (_settingsButton.openIfHeld(event)) {
            return true;
        }
        var key = event.getKey();
        if (key == WatchUi.KEY_ENTER) {
            openSelected();
        } else if (key == WatchUi.KEY_DOWN) {
            _view.move(1);
        } else if (key == WatchUi.KEY_UP) {
            _view.move(-1);
        } else {
            return false;
        }
        return true;
    }

    function onSwipe(event as SwipeEvent) as Boolean {
        var direction = event.getDirection();
        if (direction == WatchUi.SWIPE_UP) {
            _view.turnPage(1);
        } else if (direction == WatchUi.SWIPE_DOWN) {
            _view.turnPage(-1);
        } else {
            return false;
        }
        return true;
    }

    private function openSelected() as Void {
        var route = _view.selected();
        if (route != null) {
            WatchUi.pushView(ChooseSportDelegate.makeMenu(route), new ChooseSportDelegate(_store, route), WatchUi.SLIDE_LEFT);
        } else if (_view.isOnSettings()) {
            SettingsDelegate.show();
        } else {
            showSend();
        }
    }

    private function showSend() as Void {
        var view = new SendView(_store);
        WatchUi.switchToView(view, new SendDelegate(view, _store), WatchUi.SLIDE_LEFT);
    }
}
