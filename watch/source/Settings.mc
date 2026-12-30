import Toybox.Application;
import Toybox.Lang;

module Settings {
    const TOUCH_KEY = "touch";
    const CENTRE_KEY = "centre";
    const LIGHT_KEY = "light";
    const COMPASS_KEY = "compass";

    function allowsTouch() as Boolean {
        return isNotOff(TOUCH_KEY);
    }

    function usesCompass() as Boolean {
        return isNotOff(COMPASS_KEY);
    }

    function isNotOff(key as String) as Boolean {
        var saved = Application.Storage.getValue(key) as Boolean?;
        return saved == null || saved;
    }

    function centresPosition() as Boolean {
        return isOn(CENTRE_KEY);
    }

    function isLight() as Boolean {
        return isOn(LIGHT_KEY);
    }

    function isOn(key as String) as Boolean {
        var saved = Application.Storage.getValue(key) as Boolean?;
        return saved != null && saved;
    }

    function save(key as String, value as Boolean) as Void {
        Application.Storage.setValue(key, value);
    }
}
