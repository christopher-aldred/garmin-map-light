import Toybox.Graphics;
import Toybox.Lang;

class QrCode {
    static const MAX_TEXT = 53;
    static const SIZE = 29;
    private const DATA_CODEWORDS = 55;
    private const CHECK_CODEWORDS = 15;
    private const FIELD_SIZE = 255;
    private const FIELD_POLYNOMIAL = 0x11D;
    private const BYTE_MODE = 4;
    private const FORMAT_LOW_MASK_0 = 0x77C4;
    private const ALIGNMENT_CENTRE = 22;

    private var _rows as Array<Number>;
    private var _fixed as Array<Number>;
    private var _powers as Array<Number>;
    private var _logs as Array<Number>;

    function initialize(text as String) {
        _rows = zeros(SIZE);
        _fixed = zeros(SIZE);
        _powers = zeros(FIELD_SIZE * 2);
        _logs = zeros(FIELD_SIZE + 1);
        fillFieldTables();
        placePatterns();
        placeCodewords(addCheckCodewords(encodeText(text)));
    }

    function isDark(x as Number, y as Number) as Boolean {
        return ((_rows[y] >> x) & 1) == 1;
    }

    function draw(dc as Dc, left as Number, top as Number, scale as Number) as Void {
        for (var y = 0; y < SIZE; y++) {
            var x = 0;
            while (x < SIZE) {
                var from = x;
                while (x < SIZE && isDark(x, y)) {
                    x += 1;
                }
                if (x > from) {
                    dc.fillRectangle(left + from * scale, top + y * scale, (x - from) * scale, scale);
                }
                x += 1;
            }
        }
    }

    private function zeros(size as Number) as Array<Number> {
        var values = [] as Array<Number>;
        for (var i = 0; i < size; i++) {
            values.add(0);
        }
        return values;
    }

    private function fillFieldTables() as Void {
        var value = 1;
        for (var i = 0; i < FIELD_SIZE; i++) {
            _powers[i] = value;
            _powers[i + FIELD_SIZE] = value;
            _logs[value] = i;
            value = value << 1;
            if (value > FIELD_SIZE) {
                value = value ^ FIELD_POLYNOMIAL;
            }
        }
    }

    private function encodeText(text as String) as Array<Number> {
        var letters = text.toUtf8Array();
        var words = zeros(DATA_CODEWORDS);
        var count = letters.size();
        words[0] = (BYTE_MODE << 4) | (count >> 4);
        words[1] = (count & 15) << 4;
        for (var i = 0; i < count; i++) {
            words[i + 1] = words[i + 1] | (letters[i] >> 4);
            words[i + 2] = (letters[i] & 15) << 4;
        }
        for (var i = count + 2; i < DATA_CODEWORDS; i++) {
            words[i] = (i - count) % 2 == 0 ? 0xEC : 0x11;
        }
        return words;
    }

    private function addCheckCodewords(words as Array<Number>) as Array<Number> {
        var generator = zeros(CHECK_CODEWORDS + 1);
        generator[0] = 1;
        for (var i = 0; i < CHECK_CODEWORDS; i++) {
            for (var j = i + 1; j > 0; j--) {
                generator[j] = generator[j] ^ multiply(generator[j - 1], _powers[i]);
            }
        }
        var rest = zeros(CHECK_CODEWORDS);
        for (var i = 0; i < DATA_CODEWORDS; i++) {
            var factor = words[i] ^ rest[0];
            for (var j = 0; j < CHECK_CODEWORDS; j++) {
                var next = j + 1 < CHECK_CODEWORDS ? rest[j + 1] : 0;
                rest[j] = next ^ multiply(generator[j + 1], factor);
            }
        }
        for (var i = 0; i < CHECK_CODEWORDS; i++) {
            words.add(rest[i]);
        }
        return words;
    }

    private function multiply(a as Number, b as Number) as Number {
        if (a == 0 || b == 0) {
            return 0;
        }
        return _powers[_logs[a] + _logs[b]];
    }

    private function placePatterns() as Void {
        for (var i = 0; i < SIZE; i++) {
            place(i, 6, i % 2 == 0);
            place(6, i, i % 2 == 0);
        }
        placeRings(3, 3, 4);
        placeRings(SIZE - 4, 3, 4);
        placeRings(3, SIZE - 4, 4);
        placeRings(ALIGNMENT_CENTRE, ALIGNMENT_CENTRE, 2);
        for (var i = 0; i < 15; i++) {
            var dark = ((FORMAT_LOW_MASK_0 >> i) & 1) == 1;
            if (i < 8) {
                place(8, i < 6 ? i : i + 1, dark);
                place(SIZE - 1 - i, 8, dark);
            } else {
                place(i == 8 ? 7 : 14 - i, 8, dark);
                place(8, SIZE - 15 + i, dark);
            }
        }
        place(8, SIZE - 8, true);
    }

    private function placeRings(centreX as Number, centreY as Number, reach as Number) as Void {
        for (var dy = -reach; dy <= reach; dy++) {
            for (var dx = -reach; dx <= reach; dx++) {
                var x = centreX + dx;
                var y = centreY + dy;
                if (x >= 0 && x < SIZE && y >= 0 && y < SIZE) {
                    var ring = dx.abs() > dy.abs() ? dx.abs() : dy.abs();
                    place(x, y, reach == 2 ? ring != 1 : ring != 2 && ring != 4);
                }
            }
        }
    }

    private function place(x as Number, y as Number, dark as Boolean) as Void {
        var bit = 1 << x;
        _fixed[y] = _fixed[y] | bit;
        _rows[y] = dark ? _rows[y] | bit : _rows[y] & ~bit;
    }

    private function placeCodewords(words as Array<Number>) as Void {
        var position = 0;
        var total = words.size() * 8;
        for (var right = SIZE - 1; right > 0; right -= 2) {
            if (right == 6) {
                right = 5;
            }
            var upwards = ((right + 1) & 2) == 0;
            for (var step = 0; step < SIZE; step++) {
                var y = upwards ? SIZE - 1 - step : step;
                for (var x = right; x > right - 2; x--) {
                    if (((_fixed[y] >> x) & 1) == 0) {
                        var dark = position < total ? (words[position >> 3] >> (7 - (position & 7))) & 1 : 0;
                        if ((x + y) % 2 == 0) {
                            dark = 1 - dark;
                        }
                        _rows[y] = _rows[y] | (dark << x);
                        position += 1;
                    }
                }
            }
        }
    }
}
