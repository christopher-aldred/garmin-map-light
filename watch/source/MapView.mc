import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

class MapView extends WatchUi.View {
    private const ZOOM_WIDTHS = [300, 600, 1200] as Array<Number>;
    private const TURN_ZOOM_WIDTH = 170;
    private const REDRAW_PIXELS = 2 * Layout.SCALE;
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
        PageDots.draw(dc, DataScreens.COUNT + 1, _page);
    }

    private function drawWaiting(dc as Dc) as Void {
        Label.draw(dc, Layout.WAITING_NAME, Graphics.FONT_SMALL, _pack.name);
        Label.draw(dc, dc.getHeight() / 2 + 20, Graphics.FONT_XTINY, "Waiting for GPS");
        Label.draw(dc, Layout.WAITING_CREDIT, Graphics.FONT_XTINY, "© OpenStreetMap");
    }

    private function isNearTurn() as Boolean {
        return _follower.onRoute && !_follower.arrived && _follower.hasTurn() && _follower.metresToTurn() <= RouteFollower.SOON_METRES;
    }

    private function drawMap(dc as Dc) as Void {
        var metres = widthInMetres();
        var scale = dc.getWidth().toFloat() / metres;
        var centreY = _follower.onRoute ? Layout.MAP_CENTRE : Layout.MAP_CENTRE_OFF_ROUTE;
        var bold = metres < ZOOM_WIDTHS[2];
        var painter = new MapPainter(dc, dc.getWidth() / 2, centreY, Layout.BANNER_HEIGHT, _x, _y, _heading, scale);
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
            drawBannerText(dc, Distance.format(_follower.match.off), _follower.joined ? "Off route" : "To route", Layout.BANNER_TEXT_LEFT);
        } else if (_follower.arrived) {
            clearBanner(dc, Graphics.COLOR_BLACK, Graphics.COLOR_WHITE);
            drawBannerText(dc, "Arrived", _pack.name, Layout.BANNER_ARRIVED_LEFT);
        } else if (_follower.hasTurn()) {
            drawTurnBanner(dc);
        } else {
            clearBanner(dc, Graphics.COLOR_BLACK, Graphics.COLOR_WHITE);
            drawArrow(dc, 0.0);
            drawBannerText(dc, Distance.format(_follower.metresLeft()), "To the end", Layout.BANNER_TEXT_LEFT);
        }
    }

    private function drawTurnBanner(dc as Dc) as Void {
        var side = _follower.turnsRight() ? "Right" : "Left";
        var distance = Distance.format(_follower.metresToTurn());
        if (isNearTurn()) {
            clearBanner(dc, TURN_COLOUR, Graphics.COLOR_BLACK);
            drawBannerText(dc, side, "in " + distance, Layout.BANNER_TEXT_LEFT);
        } else {
            clearBanner(dc, Graphics.COLOR_BLACK, Graphics.COLOR_WHITE);
            drawBannerText(dc, distance, side + (_follower.turnsOntoRoad() ? " on road" : " on path"), Layout.BANNER_TEXT_LEFT);
        }
        drawTurnIcon(dc, _follower.turnsRight() ? 1 : -1);
    }

    private function clearBanner(dc as Dc, background as ColorType, foreground as ColorType) as Void {
        dc.setColor(background, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(0, 0, dc.getWidth(), Layout.BANNER_HEIGHT);
        dc.setColor(foreground, Graphics.COLOR_TRANSPARENT);
    }

    private function drawBannerText(dc as Dc, title as String, detail as String, left as Number) as Void {
        var aligned = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
        var font = Graphics.FONT_XTINY;
        var room = (dc.getWidth() + Layout.roomAt(Layout.BANNER_DETAIL, 0)) / 2 - left;
        dc.drawText(left, Layout.BANNER_TITLE, Graphics.FONT_MEDIUM, title, aligned);
        dc.drawText(left, Layout.BANNER_DETAIL, font, Label.fit(dc, font, _goodFix ? detail : "Weak GPS", room), aligned);
    }

    private function drawTurnIcon(dc as Dc, side as Number) as Void {
        var size = Layout.SCALE;
        var across = side * size;
        var stem = Layout.BANNER_ICON_X - across * 14;
        var y = Layout.BANNER_ICON_Y;
        dc.setPenWidth(8 * size);
        dc.drawLine(stem, y + 24 * size, stem, y - 12 * size);
        dc.drawLine(stem - across * 4, y - 8 * size, stem + across * 24, y - 8 * size);
        dc.fillPolygon([
            [stem + across * 42, y - 8 * size],
            [stem + across * 20, y - 23 * size],
            [stem + across * 20, y + 7 * size]
        ] as Array<Point2D>);
    }

    private function drawWayBackArrow(dc as Dc) as Void {
        var bearing = Math.atan2(_follower.match.x - _x, _follower.match.y - _y);
        drawArrow(dc, (bearing - _heading).toFloat());
    }

    private function drawArrow(dc as Dc, angle as Float) as Void {
        var forwardX = Math.sin(angle) * Layout.SCALE;
        var forwardY = -Math.cos(angle) * Layout.SCALE;
        var x = Layout.BANNER_ICON_X;
        var y = Layout.BANNER_ICON_Y;
        dc.setPenWidth(8 * Layout.SCALE);
        dc.drawLine(x - forwardX * 24, y - forwardY * 24, x + forwardX * 8, y + forwardY * 8);
        dc.fillPolygon([
            [x + forwardX * 26, y + forwardY * 26],
            [x + forwardX * 4 - forwardY * 15, y + forwardY * 4 + forwardX * 15],
            [x + forwardX * 4 + forwardY * 15, y + forwardY * 4 - forwardX * 15]
        ] as Array<Point2D>);
    }
}
