import Toybox.Lang;

module Theme {
    var background as Number = 0;
    var text as Number = 0;
    var faintText as Number = 0;
    var line as Number = 0;
    var selected as Number = 0;
    var action as Number = 0;
    var route as Number = 0;
    var walked as Number = 0;
    var wayBack as Number = 0;
    var road as Number = 0;
    var path as Number = 0;
    var stream as Number = 0;
    var water as Number = 0;
    var wood as Number = 0;
    var contour as Number = 0;
    var mainContour as Number = 0;
    var cliff as Number = 0;

    function load() as Void {
        var isLight = Settings.isLight();
        background = isLight ? 0xF4F1E6 : 0x000000;
        text = isLight ? 0x000000 : 0xFFFFFF;
        faintText = isLight ? 0x555555 : 0xAAAAAA;
        line = isLight ? 0xAAAAAA : 0x555555;
        selected = isLight ? 0xD9D3BD : 0x333333;
        action = isLight ? 0x1F6B3A : 0xFFD400;
        route = isLight ? 0xC2185B : 0xFFD400;
        walked = isLight ? 0xD9A3B8 : 0x777777;
        wayBack = isLight ? 0xD9431A : 0xFF6A3D;
        road = isLight ? 0x8C8C8C : 0xC9C9C9;
        path = isLight ? 0x7A5533 : 0xA89A80;
        stream = isLight ? 0x4A90C8 : 0x2468A8;
        water = isLight ? 0x9CCBE6 : 0x17497C;
        wood = isLight ? 0xC5E0BB : 0x12351D;
        contour = isLight ? 0xDEC39E : 0x5F4A33;
        mainContour = isLight ? 0xC4955A : 0x8F6C3C;
        cliff = isLight ? 0x333333 : 0xE0E0E0;
    }
}
