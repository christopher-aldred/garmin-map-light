import Toybox.Graphics;
import Toybox.Lang;

module Label {
    function draw(dc as Dc, y as Number, font as FontDefinition, text as String) as Void {
        var room = Layout.roomAt(y, dc.getFontHeight(font) * 2 / 3);
        var centred = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.drawText(dc.getWidth() / 2, y, font, fit(dc, font, text, room), centred);
    }

    function fit(dc as Dc, font as FontDefinition, text as String, room as Number) as String {
        var fitted = Graphics.fitTextToArea(text, font, room, dc.getFontHeight(font), true);
        return fitted != null ? fitted : text;
    }
}
