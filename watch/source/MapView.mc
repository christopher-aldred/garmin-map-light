import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

class MapView extends WatchUi.View {
    private const ZOOM_WIDTHS = [300, 600, 1200] as Array<Number>;
    private const TURN_ZOOM_WIDTH = 170;
    private const BANNER_HEIGHT = 88;
    private const TEXT_LEFT = 100;
    private const ICON_X = 56;
    private const ICON_Y = 46;
    private const REDRAW_PIXELS = 2;
    private const REDRAW_RADIANS = 0.1;
    private const DIM_REDRAW_MILLIS = 10000;
    private const TURN_COLOUR = 0xFFD400;
    private const OFF_ROUTE_COLOUR = 0xD9431A;

    private var _pack as RoutePack;
    private var _follower as RouteFollower;
    private var _arrows as TurnArrows;
    private var _dataScreens as DataScreens;
    private var _page as Number = 0;
    private var _zoom as Number = 0;
    private var _x as Float = 0.0;
    private var _y as Float = 0.0;
    private var _heading as Float = 0.0;
    private var _located as Boolean = false;
    private var _goodFix as Boolean = false;
    private var _drawnX as Float = 0.0;
    private var _drawnY as Float = 0.0;
    private var _drawnHeading as Float = 0.0;
    private var _drawnFix as Boolean = false;
    private var _drawnMode as System.DisplayMode = System.DISPLAY_MODE_OFF;
    private var _drawnAt as Number = 0;
    private var _dataTimer as Timer.Timer = new Timer.Timer();

    function initialize(pack as RoutePack, follower as RouteFollower, showSpeed as Boolean) {
        View.initialize();
        _pack = pack;
        _follower = follower;
        _arrows = new TurnArrows(follower.line, pack.turns);
        _dataScreens = new DataScreens(follower, pack.heights, showSpeed);
    }

    function moveTo(x as Float, y as Float, heading as Float?) as Void {
        _x = x;
        _y = y;
        if (heading != null) {
            _heading = heading;
        }
        _located = true;
        _goodFix = true;
        refresh();
    }

    function loseFix() as Void {
        _goodFix = false;
        refresh();
    }

    function refresh() as Void {
        var mode = System.getDisplayMode();
        if (mode == System.DISPLAY_MODE_OFF) {
            _drawnMode = mode;
        } else if (mode != _drawnMode) {
            WatchUi.requestUpdate();
        } else if (mode == System.DISPLAY_MODE_LOW_POWER) {
            if (System.getTimer() - _drawnAt >= DIM_REDRAW_MILLIS) {
                WatchUi.requestUpdate();
            }
        } else if (_page == 0 && hasMoved()) {
            WatchUi.requestUpdate();
        }
    }

    function refreshData() as Void {
        if (System.getDisplayMode() == System.DISPLAY_MODE_HIGH_POWER && _dataScreens.hasNews(_page - 1)) {
            WatchUi.requestUpdate();
        }
    }

    function turnPage(step as Number) as Void {
        var pages = DataScreens.COUNT + 1;
        showPage((_page + step + pages) % pages);
    }

    function showMap() as Void {
        showPage(0);
    }

    function stop() as Void {
        _dataTimer.stop();
    }

    private function showPage(page as Number) as Void {
        if (page == 0) {
            _dataTimer.stop();
        } else if (_page == 0) {
            _dataTimer.start(method(:refreshData), 1000, true);
        }
        _page = page;
        WatchUi.requestUpdate();
    }

    private function widthInMetres() as Number {
        return isNearTurn() ? TURN_ZOOM_WIDTH : ZOOM_WIDTHS[_zoom];
    }

    private function hasMoved() as Boolean {
        if (_goodFix != _drawnFix) {
            return true;
        }
        var dx = _x - _drawnX;
        var dy = _y - _drawnY;
        var metres = REDRAW_PIXELS * widthInMetres() / System.getDeviceSettings().screenWidth.toFloat();
        var turned = Math.cos(_heading - _drawnHeading) < Math.cos(REDRAW_RADIANS);
        return turned || dx * dx + dy * dy >= metres * metres;
    }

    function zoomOrShowMap() as Void {
        if (_page > 0) {
            showMap();
            return;
        }
        _zoom = (_zoom + 1) % ZOOM_WIDTHS.size();
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Dc) as Void {
        _drawnX = _x;
        _drawnY = _y;
        _drawnHeading = _heading;
        _drawnFix = _goodFix;
        _drawnMode = System.getDisplayMode();
        _drawnAt = System.getTimer();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setAntiAlias(true);
        if (_page > 0) {
            _dataScreens.draw(dc, _page - 1);
        } else if (_located) {
            drawMap(dc);
            drawBanner(dc);
        } else {
            drawWaiting(dc);
        }
        drawPageDots(dc);
    }

    private function drawPageDots(dc as Dc) as Void {
        var x = dc.getWidth() - 9;
        for (var i = 0; i <= DataScreens.COUNT; i++) {
            var y = dc.getHeight() / 2 + i * 16 - DataScreens.COUNT * 8;
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, y, 6);
            dc.setColor(i == _page ? Graphics.COLOR_WHITE : Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, y, 4);
        }
    }

    private function drawWaiting(dc as Dc) as Void {
        var centreX = dc.getWidth() / 2;
        var centreY = dc.getHeight() / 2;
        dc.drawText(centreX, centreY - 50, Graphics.FONT_SMALL, _pack.name, Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(centreX, centreY + 5, Graphics.FONT_XTINY, "Waiting for GPS", Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(centreX, dc.getHeight() - 60, Graphics.FONT_XTINY, "© OpenStreetMap", Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function isNearTurn() as Boolean {
        return _follower.onRoute && !_follower.arrived && _follower.hasTurn() && _follower.metresToTurn() <= RouteFollower.SOON_METRES;
    }

    private function drawMap(dc as Dc) as Void {
        var metres = widthInMetres();
        var scale = dc.getWidth().toFloat() / metres;
        var centreY = _follower.onRoute ? 260 : 224;
        var bold = metres < ZOOM_WIDTHS[2];
        var painter = new MapPainter(dc, dc.getWidth() / 2, centreY, BANNER_HEIGHT, _x, _y, _heading, scale);
        painter.drawMap(_pack, bold, metres <= ZOOM_WIDTHS[0]);
        painter.drawRoute(_follower.line, _follower.match.along, bold);
        _arrows.draw(painter, _follower.match.along, 1 / scale);
        painter.drawDestination(_pack.route);
        if (!_follower.onRoute) {
            painter.drawWayBack(_follower.match.x, _follower.match.y);
        }
        painter.drawPosition();
    }

    private function drawBanner(dc as Dc) as Void {
        if (!_follower.onRoute) {
            var background = _follower.joined ? OFF_ROUTE_COLOUR : Graphics.COLOR_BLACK;
            clearBanner(dc, background, Graphics.COLOR_WHITE);
            drawWayBackArrow(dc);
            drawBannerText(dc, Distance.format(_follower.match.off), _follower.joined ? "Off route" : "To route", TEXT_LEFT);
        } else if (_follower.arrived) {
            clearBanner(dc, Graphics.COLOR_BLACK, Graphics.COLOR_WHITE);
            drawBannerText(dc, "Arrived", _pack.name, 40);
        } else if (_follower.hasTurn()) {
            drawTurnBanner(dc);
        } else {
            clearBanner(dc, Graphics.COLOR_BLACK, Graphics.COLOR_WHITE);
            drawArrow(dc, 0.0);
            drawBannerText(dc, Distance.format(_follower.metresLeft()), "To the end", TEXT_LEFT);
        }
    }

    private function drawTurnBanner(dc as Dc) as Void {
        var side = _follower.turnsRight() ? "Right" : "Left";
        var distance = Distance.format(_follower.metresToTurn());
        if (isNearTurn()) {
            clearBanner(dc, TURN_COLOUR, Graphics.COLOR_BLACK);
            drawBannerText(dc, side, "in " + distance, TEXT_LEFT);
        } else {
            clearBanner(dc, Graphics.COLOR_BLACK, Graphics.COLOR_WHITE);
            drawBannerText(dc, distance, side + (_follower.turnsOntoRoad() ? " on road" : " on path"), TEXT_LEFT);
        }
        drawTurnIcon(dc, _follower.turnsRight() ? 1 : -1);
    }

    private function clearBanner(dc as Dc, background as ColorType, foreground as ColorType) as Void {
        dc.setColor(background, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(0, 0, dc.getWidth(), BANNER_HEIGHT);
        dc.setColor(foreground, Graphics.COLOR_TRANSPARENT);
    }

    private function drawBannerText(dc as Dc, title as String, detail as String, left as Number) as Void {
        dc.drawText(left, 28, Graphics.FONT_MEDIUM, title, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(left, 66, Graphics.FONT_XTINY, _goodFix ? detail : "Weak GPS", Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function drawTurnIcon(dc as Dc, side as Number) as Void {
        var stem = ICON_X - side * 14;
        dc.setPenWidth(8);
        dc.drawLine(stem, ICON_Y + 24, stem, ICON_Y - 12);
        dc.drawLine(stem - side * 4, ICON_Y - 8, stem + side * 24, ICON_Y - 8);
        dc.fillPolygon([
            [stem + side * 42, ICON_Y - 8],
            [stem + side * 20, ICON_Y - 23],
            [stem + side * 20, ICON_Y + 7]
        ] as Array<Point2D>);
    }

    private function drawWayBackArrow(dc as Dc) as Void {
        var bearing = Math.atan2(_follower.match.x - _x, _follower.match.y - _y);
        drawArrow(dc, (bearing - _heading).toFloat());
    }

    private function drawArrow(dc as Dc, angle as Float) as Void {
        var forwardX = Math.sin(angle);
        var forwardY = -Math.cos(angle);
        dc.setPenWidth(8);
        dc.drawLine(ICON_X - forwardX * 24, ICON_Y - forwardY * 24, ICON_X + forwardX * 8, ICON_Y + forwardY * 8);
        dc.fillPolygon([
            [ICON_X + forwardX * 26, ICON_Y + forwardY * 26],
            [ICON_X + forwardX * 4 - forwardY * 15, ICON_Y + forwardY * 4 + forwardX * 15],
            [ICON_X + forwardX * 4 + forwardY * 15, ICON_Y + forwardY * 4 - forwardX * 15]
        ] as Array<Point2D>);
    }
}
