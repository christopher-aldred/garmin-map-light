import Toybox.Application;
import Toybox.Lang;
import Toybox.Test;

(:test)
function settingsStartWithTouchAndCompassOnThePositionLowAndDark(logger as Logger) as Boolean {
    Application.Storage.clearValues();
    Test.assert(Settings.allowsTouch() && Settings.usesCompass() && !Settings.centresPosition() && !Settings.isLight());
    return true;
}

(:test)
function settingsAreRemembered(logger as Logger) as Boolean {
    Application.Storage.clearValues();
    Settings.save(Settings.TOUCH_KEY, false);
    Settings.save(Settings.CENTRE_KEY, true);
    Settings.save(Settings.COMPASS_KEY, false);
    Test.assert(!Settings.allowsTouch() && Settings.centresPosition() && !Settings.usesCompass());
    Settings.save(Settings.TOUCH_KEY, true);
    Test.assert(Settings.allowsTouch());
    return true;
}

(:test)
function themeFollowsTheSetting(logger as Logger) as Boolean {
    Application.Storage.clearValues();
    Theme.load();
    Test.assert(Theme.background == 0x000000 && Theme.text == 0xFFFFFF);
    Settings.save(Settings.LIGHT_KEY, true);
    Theme.load();
    Test.assert(Theme.background > Theme.text);
    return true;
}
