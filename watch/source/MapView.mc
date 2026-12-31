import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Sensor;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

class MapView extends WatchUi.View {
    private const ZOOM_WIDTHS = [300, 600, 1200] as Array<Number>;
    private const TURN_ZOOM_WIDTH = 170;
    private const BEAT_MILLIS = 67;
    private const OFFBEAT_MILLIS = 100;
    private const LEAST_TIMER_MILLIS = 50;
    private const REST_MILLIS = 100;
    private const CALM_CHECKS = 30;
    private const DIM_REDRAW_MILLIS = 10000;
    private const TURN_COLOUR = 0xFFD400;
    private const OFF_ROUTE_COLOUR = 0xD9431A;
    private const TURN_ICON = [-19, 24, -19, -4, -17, -10, -11, -12, 6, -12, 6, -24, 28, -7, 6, 10, 6, -2, -9, -2, -9, 24] as Array<Number>;
    private const BACK_ICON = [24, 24, 24, -6, 20, -17, 10, -24, 2, -24, -8, -17, -12, -6, -12, 4, -23, 4, -7, 23, 9, 4, -2, 4, -2, -5, 0, -11, 4, -14, 8, -14, 12, -11, 14, -5, 14, 24] as Array<Number>;
    private const STRAIGHT_ICON = [-5, 25, -5, -3, -17, -3, 0, -26, 17, -3, 5, -3, 5, 25] as Array<Number>;

    private var _pack as RoutePack;
    private var _follower as RouteFollower;
    private var _arrow as TurnArrow;
    private var _hints as DirectionHints;
    private var _corners as CornerGuide;
    private var _icons as PlaceIcons;
    private var _dataScreens as DataScreens;
    private var _page as Number = 0;
    private var _zoom as Number = 0;
    private var _motion as Motion = new Motion();
    private var _canvas as MapCanvas?;
    private var _pixels as Float;
    private var _shown as Boolean = false;
    private var _centred as Boolean = false;
    private var _usesCompass as Boolean = true;
    private var _movingHeading as Float = 0.0;
    private var _course as Course = new Course();
    private var _beatDue as Number = 0;
    private var _offbeatDue as Number = 0;
    private var _steppedAt as Number = 0;
    private var _spinning as Boolean = false;
    private var _resting as Boolean = false;
    private var _calmChecks as Number = 0;
    private var _located as Boolean = false;
    private var _goodFix as Boolean = false;
    private var _drawnX as Float = 0.0;
    private var _drawnY as Float = 0.0;
    private var _drawnHeading as Float = 0.0;
    private var _drawnFix as Boolean = false;
    private var _drawnMode as System.DisplayMode = System.DISPLAY_MODE_OFF;
    private var _drawnAt as Number = 0;
    private var _timer as Timer.Timer = new Timer.Timer();
    private var _offbeatTimer as Timer.Timer = new Timer.Timer();

    function initialize(pack as RoutePack, follower as RouteFollower, showSpeed as Boolean) {
        View.initialize();
        _pack = pack;
        _follower = follower;
        _arrow = new TurnArrow(follower.line, pack.turns);
        _hints = new DirectionHints(follower.line);
        _corners = new CornerGuide(follower);
        _icons = new PlaceIcons(pack.places);
        _dataScreens = new DataScreens(follower, pack.heights, showSpeed);
        _pixels = System.getDeviceSettings().screenWidth.toFloat();
        _canvas = Layout.SPINS_MAP ? makeCanvas() : null;
    }

    private function makeCanvas() as MapCanvas? {
        var sizes = Layout.CANVAS_SIZES;
        for (var i = 0; i < sizes.size(); i++) {
            try {
                return new MapCanvas(sizes[i]);
            } catch (error) {
                System.println(error.getErrorMessage());
            }
        }
        return null;
    }

    private function mapCentre() as Number {
        if (_centred || !_follower.onRoute || _follower.wrongWay) {
            return Layout.MAP_CENTRE_MIDDLE;
        }
        var canvas = _canvas;
        var isSmall = canvas != null && canvas.size < Layout.CANVAS_SIZES[0];
        return isSmall ? Layout.MAP_CENTRE_SMALL_CANVAS : Layout.MAP_CENTRE;
    }

    function moveTo(x as Float, y as Float, heading as Float?, speed as Float?) as Void {
        _course.update(heading, speed);
        _corners.update(_course);
        if (_course.isMoving()) {
            _movingHeading = _corners.heading;
        }
        _motion.moveTo(x, y);
        if (!_located || (!_spinning && !turnsOnlyAtCorners())) {
            settle();
        } else if (!_spinning) {
            _motion.finishMove();
            _motion.turnTo(findHeading());
        }
        _located = true;
        _goodFix = true;
        refresh();
    }

    function loseFix() as Void {
        _goodFix = false;
        _course.lose();
        _corners.stop(_course);
        refresh();
    }

    function refresh() as Void {
        var mode = System.getDisplayMode();
        if (mode == System.DISPLAY_MODE_OFF) {
            _drawnMode = mode;
        } else if (mode != _drawnMode) {
            WatchUi.requestUpdate();
        } else if (mode == System.DISPLAY_MODE_LOW_POWER && _canvas == null) {
            if (System.getTimer() - _drawnAt >= DIM_REDRAW_MILLIS) {
                WatchUi.requestUpdate();
            }
        } else if (_page == 0 && !isAnimating() && hasMoved()) {
            WatchUi.requestUpdate();
        }
        resumeSpinning();
    }

    private function isAnimating() as Boolean {
        return _spinning && !_resting;
    }

    private function resumeSpinning() as Void {
        if (!_shown || _canvas == null || _page > 0 || _spinning || System.getDisplayMode() == System.DISPLAY_MODE_OFF) {
            return;
        }
        if (_usesCompass) {
            startTimer();
        } else if (_motion.hasTurnToMake()) {
            startSpinning();
        }
    }

    private function turnsOnlyAtCorners() as Boolean {
        return _canvas != null && !_usesCompass && System.getDisplayMode() != System.DISPLAY_MODE_OFF;
    }

    function spin() as Void {
        if (System.getDisplayMode() == System.DISPLAY_MODE_OFF) {
            stop();
            return;
        }
        _motion.turnTo(findHeading());
        var now = System.getTimer();
        _motion.step(now - _steppedAt);
        _steppedAt = now;
        if (_located && hasMoved()) {
            WatchUi.requestUpdate();
        }
        var isBusy = _usesCompass ? _motion.isBusy : _motion.isTurning;
        _calmChecks = isBusy ? 0 : _calmChecks + 1;
        if (_resting && _motion.isBusy) {
            startSpinning();
        } else if (!_resting && _calmChecks >= CALM_CHECKS) {
            if (_usesCompass) {
                rest();
            } else {
                stop();
            }
        }
    }

    function onShow() as Void {
        _shown = true;
        _centred = Settings.centresPosition();
        _usesCompass = Settings.usesCompass();
        _course.hasCompass = _canvas != null && _usesCompass;
        startTimer();
    }

    function onHide() as Void {
        _shown = false;
        stop();
    }

    private function startTimer() as Void {
        stop();
        if (_page > 0) {
            _timer.start(method(:refreshData), 1000, true);
        } else if (_canvas != null) {
            settle();
            if (_usesCompass) {
                startSpinning();
            }
        }
    }

    private function startSpinning() as Void {
        stop();
        _spinning = true;
        _resting = false;
        _calmChecks = 0;
        var now = System.getTimer();
        _steppedAt = now;
        _beatDue = now + BEAT_MILLIS;
        _offbeatDue = now + OFFBEAT_MILLIS;
        _timer.start(method(:onBeat), BEAT_MILLIS, false);
        _offbeatTimer.start(method(:onOffbeat), OFFBEAT_MILLIS, false);
    }

    private function rest() as Void {
        stop();
        _spinning = true;
        _resting = true;
        _steppedAt = System.getTimer();
        _timer.start(method(:spin), REST_MILLIS, true);
    }

    function onBeat() as Void {
        _beatDue = nextBeat(_beatDue);
        _timer.start(method(:onBeat), millisUntil(_beatDue), false);
        spin();
    }

    function onOffbeat() as Void {
        _offbeatDue = nextBeat(_offbeatDue);
        _offbeatTimer.start(method(:onOffbeat), millisUntil(_offbeatDue), false);
        spin();
    }

    private function nextBeat(due as Number) as Number {
        var late = System.getTimer() - due;
        var missed = late > 0 ? late - late % BEAT_MILLIS : 0;
        return due + missed + BEAT_MILLIS;
    }

    private function millisUntil(due as Number) as Number {
        var millis = due - System.getTimer();
        return millis > LEAST_TIMER_MILLIS ? millis : LEAST_TIMER_MILLIS;
    }

    private function settle() as Void {
        _motion.turnTo(findHeading());
        _motion.finish();
    }

    private function findHeading() as Float {
        if (!_usesCompass) {
            return _movingHeading;
        }
        var compass = needsCompass() ? Sensor.getInfo().heading : null;
        return compass != null ? compass : _corners.heading;
    }

    private function needsCompass() as Boolean {
        return _canvas != null && _page == 0 && !_course.isSteady() && !_corners.isGuiding && System.getDisplayMode() != System.DISPLAY_MODE_OFF;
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
        _timer.stop();
        _offbeatTimer.stop();
        _spinning = false;
    }

    private function showPage(page as Number) as Void {
        _page = page;
        startTimer();
        WatchUi.requestUpdate();
    }

    private function widthInMetres() as Number {
        return isNearTurn() ? TURN_ZOOM_WIDTH : ZOOM_WIDTHS[_zoom];
    }

    private function hasMoved() as Boolean {
        if (_goodFix != _drawnFix) {
            return true;
        }
        var dx = _motion.x - _drawnX;
        var dy = _motion.y - _drawnY;
        var metres = Layout.REDRAW_PIXELS * widthInMetres() / _pixels;
        var turned = Math.sin((_motion.heading - _drawnHeading) / 2).abs() > Layout.REDRAW_RADIANS / 2;
        return turned || dx * dx + dy * dy >= metres * metres;
    }

    function zoomOrShowMap() as Void {
        if (_page > 0) {
            showMap();
        } else {
            zoom();
        }
    }

    function zoomOrTurnPage() as Void {
        if (_page == 0) {
            zoom();
        }
        if (_page > 0 || _zoom == 0) {
            turnPage(1);
        }
    }

    private function zoom() as Void {
        _zoom = (_zoom + 1) % ZOOM_WIDTHS.size();
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Dc) as Void {
        resumeSpinning();
        _drawnX = _motion.x;
        _drawnY = _motion.y;
        _drawnHeading = _motion.heading;
        _drawnFix = _goodFix;
        _drawnMode = System.getDisplayMode();
        _drawnAt = System.getTimer();
        dc.setColor(Theme.text, Theme.background);
        if (_canvas == null || _page > 0 || !_located) {
            dc.clear();
        }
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
        return _follower.onRoute && !_follower.arrived && !_follower.wrongWay && _follower.hasTurn() && _follower.metresToTurn() <= RouteFollower.SOON_METRES;
    }

    private function drawMap(dc as Dc) as Void {
        var x = _motion.x;
        var y = _motion.y;
        var heading = _motion.heading;
        var scale = dc.getWidth().toFloat() / widthInMetres();
        var centreX = dc.getWidth() / 2;
        var centreY = mapCentre();
        dc.setClip(0, Layout.BANNER_HEIGHT, dc.getWidth(), dc.getHeight() - Layout.BANNER_HEIGHT);
        var painter = new MapPainter(dc, centreX, centreY, Layout.BANNER_HEIGHT, x, y, heading, scale);
        var canvas = _canvas;
        if (canvas == null) {
            paintMap(painter, scale);
        } else {
            if (canvas.isStale(x, y, scale, _follower.turnIndex)) {
                paintMap(canvas.startPainting(x, y, scale, _follower.turnIndex), scale);
            }
            canvas.draw(dc, centreX, centreY, x, y, heading);
        }
        _icons.draw(dc, painter);
        if (!_follower.onRoute) {
            painter.drawWayBack(_follower.match.x, _follower.match.y);
        }
        painter.drawPosition();
        dc.clearClip();
    }

    private function paintMap(painter as MapPainter, scale as Float) as Void {
        var metres = widthInMetres();
        var bold = metres < ZOOM_WIDTHS[2];
        painter.drawMap(_pack, bold, metres <= ZOOM_WIDTHS[0]);
        painter.drawRoute(_follower.line, _follower.match.along, bold);
        var route = _pack.route;
        var taken = [route[route.size() - 2].toFloat(), route[route.size() - 1].toFloat()] as Array<Float>;
        if (_follower.hasTurn()) {
            taken.addAll(_arrow.draw(painter, _follower.turnIndex, 1 / scale));
        }
        _hints.draw(painter, _follower.match.along, taken, 1 / scale, bold);
        painter.drawDestination(route);
        _icons.pick(_motion.x, _motion.y, scale, !bold, taken);
    }

    private function drawBanner(dc as Dc) as Void {
        if (!_follower.onRoute) {
            if (_follower.joined) {
                clearBanner(dc, OFF_ROUTE_COLOUR, Graphics.COLOR_WHITE);
            } else {
                clearBanner(dc, Theme.background, Theme.text);
            }
            drawWayBackArrow(dc);
            drawBannerText(dc, Distance.format(_follower.match.off), _follower.joined ? "Off route" : "To route", Layout.BANNER_TEXT_LEFT);
        } else if (_follower.arrived) {
            clearBanner(dc, Theme.background, Theme.text);
            drawBannerText(dc, "Arrived", _pack.name, Layout.BANNER_ARRIVED_LEFT);
        } else if (_follower.wrongWay) {
            clearBanner(dc, OFF_ROUTE_COLOUR, Graphics.COLOR_WHITE);
            fillIcon(dc, BACK_ICON, 1, 0.0);
            drawBannerText(dc, "U-turn", "Wrong way", Layout.BANNER_TEXT_LEFT);
        } else if (_follower.hasTurn()) {
            drawTurnBanner(dc);
        } else {
            clearBanner(dc, Theme.background, Theme.text);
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
            clearBanner(dc, Theme.background, Theme.text);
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
        fillIcon(dc, TURN_ICON, side, 0.0);
    }

    private function drawWayBackArrow(dc as Dc) as Void {
        var bearing = Math.atan2(_follower.match.x - _motion.x, _follower.match.y - _motion.y);
        drawArrow(dc, (bearing - _motion.heading).toFloat());
    }

    private function drawArrow(dc as Dc, angle as Float) as Void {
        fillIcon(dc, STRAIGHT_ICON, 1, angle);
    }

    private function fillIcon(dc as Dc, icon as Array<Number>, side as Number, angle as Float) as Void {
        var cos = Math.cos(angle) * Layout.SCALE;
        var sin = Math.sin(angle) * Layout.SCALE;
        var points = [] as Array<Point2D>;
        for (var i = 0; i < icon.size(); i += 2) {
            var x = icon[i] * side;
            var y = icon[i + 1];
            points.add([Layout.BANNER_ICON_X + x * cos - y * sin, Layout.BANNER_ICON_Y + x * sin + y * cos] as Point2D);
        }
        dc.fillPolygon(points);
    }
}
