import Toybox.Lang;
import Toybox.WatchUi;

class SettingsDelegate extends WatchUi.Menu2InputDelegate {
    static function show() as Void {
        var menu = new WatchUi.Menu2({:title => Rez.Strings.Settings});
        var touch = {:enabled => Rez.Strings.On, :disabled => Rez.Strings.TouchOff};
        var centre = {:enabled => Rez.Strings.CentreOn, :disabled => Rez.Strings.CentreOff};
        var light = {:enabled => Rez.Strings.On, :disabled => Rez.Strings.Off};
        menu.addItem(new WatchUi.ToggleMenuItem(Rez.Strings.Touch, touch, Settings.TOUCH_KEY, Settings.allowsTouch(), null));
        menu.addItem(new WatchUi.ToggleMenuItem(Rez.Strings.Centre, centre, Settings.CENTRE_KEY, Settings.centresPosition(), null));
        menu.addItem(new WatchUi.ToggleMenuItem(Rez.Strings.Light, light, Settings.LIGHT_KEY, Settings.isLight(), null));
        if (Layout.SPINS_MAP) {
            var compass = {:enabled => Rez.Strings.On, :disabled => Rez.Strings.CompassOff};
            menu.addItem(new WatchUi.ToggleMenuItem(Rez.Strings.Compass, compass, Settings.COMPASS_KEY, Settings.usesCompass(), null));
        }
        WatchUi.pushView(menu, new SettingsDelegate(), WatchUi.SLIDE_LEFT);
    }

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as MenuItem) as Void {
        Settings.save(item.getId() as String, (item as ToggleMenuItem).isEnabled());
        Theme.load();
    }
}
