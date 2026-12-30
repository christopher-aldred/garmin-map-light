import Toybox.Activity;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;

class DataScreens {
    static const COUNT = 3;
    private const LABEL_COLOUR = 0xAAAAAA;
    private const VALUE_HEIGHT = 44;
    private const FIELD_GAP = 24;
    private const SLOWEST = 0.3;
    private const NOTHING = "--";

    private var _follower as RouteFollower;
    private var _showSpeed as Boolean;
    private var _profile as ElevationProfile;

    function initialize(follower as RouteFollower, heights as Line, showSpeed as Boolean) {
        _follower = follower;
        _showSpeed = showSpeed;
        _profile = new ElevationProfile(heights, follower);
    }

    function draw(dc as Dc, screen as Number) as Void {
        if (screen == 2) {
            _profile.draw(dc);
            return;
        }
        var info = Activity.getActivityInfo();
        drawGrid(dc);
        if (screen == 0) {
            drawWalk(dc, info);
        } else {
            drawRouteAhead(dc, info);
        }
    }

    function hasNews(screen as Number) as Boolean {
        return screen != 2 || _profile.hasMoved();
    }

    private function drawWalk(dc as Dc, info as Activity.Info) as Void {
        var time = info.timerTime;
        var distance = info.elapsedDistance;
        var heartRate = info.currentHeartRate;
        drawTop(dc, "Time", formatSeconds(time != null ? time / 1000 : 0));
        drawField(dc, 0, 0, "Distance km", formatKilometres(distance != null ? distance : 0.0));
        drawField(dc, 1, 0, _showSpeed ? "Speed km/h" : "Pace /km", formatSpeed(info.currentSpeed));
        drawField(dc, 0, 1, _showSpeed ? "Avg km/h" : "Avg pace /km", formatSpeed(info.averageSpeed));
        drawField(dc, 1, 1, "Heart rate", heartRate != null ? heartRate.toString() : NOTHING);
    }

    private function drawRouteAhead(dc as Dc, info as Activity.Info) as Void {
        var clock = System.getClockTime();
        var minutes = clock.hour * 60 + clock.min;
        var left = NOTHING;
        var arrival = NOTHING;
        var turn = NOTHING;
        var speed = info.averageSpeed;
        if (_follower.joined && speed != null && speed > SLOWEST) {
            var minutesLeft = Math.ceil(_follower.metresLeft() / speed / 60).toNumber();
            left = formatClock(minutesLeft);
            arrival = formatClock((minutes + minutesLeft) % 1440);
        }
        if (_follower.onRoute && !_follower.arrived && _follower.hasTurn()) {
            turn = Distance.format(_follower.metresToTurn());
        }
        drawTop(dc, "To go", _follower.joined ? Distance.format(_follower.metresLeft()) : NOTHING);
        drawField(dc, 0, 0, "Time left", left);
        drawField(dc, 1, 0, "Arrive at", arrival);
        drawField(dc, 0, 1, "Next turn", turn);
        drawField(dc, 1, 1, "Clock", formatClock(minutes));
    }

    private function drawGrid(dc as Dc) as Void {
        var middle = dc.getWidth() / 2;
        var top = Layout.GRID_TOP;
        var row = Layout.GRID_ROW;
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawLine(20, top, dc.getWidth() - 20, top);
        dc.drawLine(20, top + row, dc.getWidth() - 20, top + row);
        dc.drawLine(middle, top + 12, middle, top + 2 * row - 12);
    }

    private function drawTop(dc as Dc, label as String, value as String) as Void {
        var y = Layout.GRID_FIRST_VALUE;
        drawValue(dc, dc.getWidth() / 2, Layout.GRID_FIRST_LABEL, y, label, value, Layout.GRID_FIRST_FONTS, Layout.roomAt(y, VALUE_HEIGHT));
    }

    private function drawField(dc as Dc, column as Number, row as Number, label as String, value as String) as Void {
        var top = Layout.GRID_TOP + row * Layout.GRID_ROW;
        var x = dc.getWidth() / 2 + (2 * column - 1) * Layout.GRID_COLUMN;
        var y = top + Layout.GRID_VALUE;
        var inside = 2 * Layout.GRID_COLUMN - FIELD_GAP;
        var outside = Layout.roomAt(y, VALUE_HEIGHT) - 2 * Layout.GRID_COLUMN;
        drawValue(dc, x, top + Layout.GRID_LABEL, y, label, value, Layout.GRID_FONTS, outside < inside ? outside : inside);
    }

    private function drawValue(dc as Dc, x as Number, labelY as Number, valueY as Number, label as String, value as String, fonts as Array<FontDefinition>, room as Number) as Void {
        var centred = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.setColor(LABEL_COLOUR, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, labelY, Graphics.FONT_XTINY, label, centred);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, valueY, pickFont(dc, value, fonts, room), value, centred);
    }

    private function pickFont(dc as Dc, value as String, fonts as Array<FontDefinition>, room as Number) as FontDefinition {
        var hasLetters = value.find(" ") != null || value.equals(NOTHING);
        for (var i = 0; i < fonts.size(); i++) {
            var isNumberFont = fonts[i] == Graphics.FONT_NUMBER_MEDIUM || fonts[i] == Graphics.FONT_NUMBER_MILD;
            if (!(hasLetters && isNumberFont) && dc.getTextWidthInPixels(value, fonts[i]) <= room) {
                return fonts[i];
            }
        }
        return fonts[fonts.size() - 1];
    }

    private function formatSeconds(seconds as Number) as String {
        var minutes = seconds / 60;
        if (minutes < 60) {
            return minutes.format("%d") + ":" + (seconds % 60).format("%02d");
        }
        return formatClock(minutes) + ":" + (seconds % 60).format("%02d");
    }

    private function formatClock(minutes as Number) as String {
        return (minutes / 60).format("%d") + ":" + (minutes % 60).format("%02d");
    }

    private function formatKilometres(metres as Float) as String {
        return (metres / 1000).format("%.2f");
    }

    private function formatSpeed(speed as Float?) as String {
        if (speed == null || speed < SLOWEST) {
            return NOTHING;
        }
        if (_showSpeed) {
            return (speed * 3.6).format("%.1f");
        }
        return formatSeconds(Math.round(1000 / speed).toNumber());
    }
}
