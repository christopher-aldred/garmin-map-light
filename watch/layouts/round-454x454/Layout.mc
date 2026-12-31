import Toybox.Graphics;
import Toybox.WatchUi;
import Toybox.Lang;
import Toybox.Math;

module Layout {
    const SCALE = 1.35;
    const SPINS_MAP = true;
    const SHOWS_RELIEF = true;
    const BEEPS = true;
    const MOUNTAINEERS = true;
    const RESUMES = true;
    const CANVAS_SIZES = [708, 600] as Array<Number>;
    const PLACE_ICONS = [
        Rez.Drawables.Peak,
        Rez.Drawables.Trig,
        Rez.Drawables.Lighthouse,
        Rez.Drawables.Fort,
        Rez.Drawables.Ruins,
        Rez.Drawables.Cave,
        Rez.Drawables.Viewpoint,
        Rez.Drawables.Campsite,
        Rez.Drawables.Church,
        Rez.Drawables.Parking
    ] as Array<ResourceId>;
    const CANVAS_SPARE = 20;
    const REDRAW_PIXELS = 0.5;
    const REDRAW_RADIANS = 0.002;
    const DOT_RIGHT = 14;
    const HOME_TOP = 48;
    const HOME_ROW = 102;
    const HOME_NAME = 36;
    const HOME_LENGTH = 76;
    const HOME_ACTION = 392;
    const HOME_ACTION_X = 227;
    const GEAR = [] as Array<Number>;
    const HAS_ARROW_BUTTONS = true;
    const MENU_KEY = WatchUi.KEY_UP;
    const QR_MODULE = 8;
    const QR_TOP = 60;
    const QR_FOOTER = 326;
    const QR_MESSAGE = 364;
    const BANNER_HEIGHT = 134;
    const BANNER_TITLE = 66;
    const BANNER_DETAIL = 109;
    const BANNER_TEXT_LEFT = 184;
    const BANNER_ARRIVED_LEFT = 140;
    const BANNER_ICON_X = 134;
    const BANNER_ICON_Y = 82;
    const MAP_CENTRE = 394;
    const MAP_CENTRE_SMALL_CANVAS = 318;
    const MAP_CENTRE_MIDDLE = 290;
    const WAITING_NAME = 186;
    const WAITING_CREDIT = 372;
    const GRID_TOP = 146;
    const GRID_ROW = 110;
    const GRID_COLUMN = 103;
    const GRID_LABEL = 24;
    const GRID_VALUE = 74;
    const GRID_FIRST_LABEL = 40;
    const GRID_FIRST_VALUE = 98;
    const PROFILE_LEFT = 40;
    const PROFILE_RIGHT = 40;
    const PROFILE_TOP = 136;
    const PROFILE_BOTTOM = 334;
    const PROFILE_TITLE = 46;
    const PROFILE_PLACE = 98;
    const PROFILE_RANGE = 368;
    const PROFILE_FONT = Graphics.FONT_TINY;
    const RADIUS = 227;
    const MARGIN = 6;
    const MOST_ROOM = 392;
    const GRID_FIRST_FONTS = [Graphics.FONT_NUMBER_MILD, Graphics.FONT_LARGE] as Array<FontDefinition>;
    const GRID_FONTS = [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL] as Array<FontDefinition>;

    function roomAt(y as Number, height as Number) as Number {
        var reach = (y - RADIUS).abs() + height / 2;
        if (reach >= RADIUS) {
            return 0;
        }
        var room = 2 * (Math.sqrt(RADIUS * RADIUS - reach * reach).toNumber() - MARGIN);
        return room > MOST_ROOM ? MOST_ROOM : room;
    }
}
