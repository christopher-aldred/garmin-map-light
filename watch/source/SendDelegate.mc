import Toybox.Lang;
import Toybox.WatchUi;

class SendDelegate extends WatchUi.BehaviorDelegate {
    private var _view as SendView;
    private var _store as RouteStore;
    private var _settingsButton as SettingsButton = new SettingsButton();

    function initialize(view as SendView, store as RouteStore) {
        BehaviorDelegate.initialize();
        _view = view;
        _store = store;
    }

    function onSelect() as Boolean {
        _view.getRoute();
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
        if (event.getKey() != WatchUi.KEY_ENTER) {
            return false;
        }
        _view.getRoute();
        return true;
    }

    function onBack() as Boolean {
        HomeDelegate.show(_store);
        return true;
    }
}
