import Toybox.Graphics;
import Toybox.WatchUi;
import Toybox.Lang;

module Layout {
    const SCALE = 1.0;
    const SPINS_MAP = false;
    const SHOWS_RELIEF = false;
    const BEEPS = false;
    const MOUNTAINEERS = false;
    const RESUMES = false;
    const CANVAS_SIZES = [] as Array<Number>;
    const PLACE_ICONS = [] as Array<ResourceId>;
    const CANVAS_SPARE = 0;
    const REDRAW_PIXELS = 2.0;
    const REDRAW_RADIANS = 0.1;
    const DOT_RIGHT = 9;
    const HOME_TOP = 0;
    const HOME_ROW = 90;
    const HOME_NAME = 32;
    const HOME_LENGTH = 65;
    const HOME_ACTION = 315;
    const HOME_ACTION_X = 138;
    const GEAR = [284, 315] as Array<Number>;
    const HAS_ARROW_BUTTONS = false;
    const MENU_KEY = WatchUi.KEY_ESC;
    const QR_MODULE = 8;
    const QR_TOP = 32;
    const QR_FOOTER = 304;
    const QR_MESSAGE = 329;
    const BANNER_HEIGHT = 88;
    const BANNER_TITLE = 28;
    const BANNER_DETAIL = 66;
    const BANNER_TEXT_LEFT = 100;
    const BANNER_ARRIVED_LEFT = 40;
    const BANNER_ICON_X = 56;
    const BANNER_ICON_Y = 46;
    const MAP_CENTRE = 316;
    const MAP_CENTRE_SMALL_CANVAS = 316;
    const MAP_CENTRE_MIDDLE = 224;
    const WAITING_NAME = 150;
    const WAITING_CREDIT = 313;
    const GRID_TOP = 118;
    const GRID_ROW = 108;
    const GRID_COLUMN = 80;
    const GRID_LABEL = 24;
    const GRID_VALUE = 72;
    const GRID_FIRST_LABEL = 28;
    const GRID_FIRST_VALUE = 76;
    const PROFILE_LEFT = 20;
    const PROFILE_RIGHT = 24;
    const PROFILE_TOP = 104;
    const PROFILE_BOTTOM = 294;
    const PROFILE_TITLE = 28;
    const PROFILE_PLACE = 66;
    const PROFILE_RANGE = 322;
    const PROFILE_FONT = Graphics.FONT_SMALL;
    const GRID_FIRST_FONTS = [Graphics.FONT_NUMBER_MEDIUM, Graphics.FONT_NUMBER_MILD, Graphics.FONT_LARGE] as Array<FontDefinition>;
    const GRID_FONTS = [Graphics.FONT_NUMBER_MILD, Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL] as Array<FontDefinition>;

    function roomAt(y as Number, height as Number) as Number {
        return 276;
    }
}
