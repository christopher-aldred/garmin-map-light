import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

class SettingsButton {
    private const HOLD_MILLIS = 700;

    private var _pressedAt as Number = 0;

    function openSettings() as Boolean {
        _pressedAt = 0;
        SettingsDelegate.show();
        return true;
    }

    function onPressed(event as KeyEvent) as Void {
        _pressedAt = event.getKey() == Layout.MENU_KEY ? System.getTimer() : 0;
    }

    function openIfHeld(event as KeyEvent) as Boolean {
        var held = event.getKey() == Layout.MENU_KEY && _pressedAt != 0 && System.getTimer() - _pressedAt >= HOLD_MILLIS;
        _pressedAt = 0;
        return held && openSettings();
    }
}
