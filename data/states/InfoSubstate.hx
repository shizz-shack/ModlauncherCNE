import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;
import flixel.group.FlxSpriteGroup;
import openfl.display.BitmapData;
import openfl.display.Shape;
import funkin.backend.paths.Paths;
import sys.FileSystem;
import StringTools;

var infoCam:FlxCamera;
var bbg:FlxSprite;
var uiGroup:FlxSpriteGroup;
var escapeText:FlxText;
var isClosing:Bool = false;

function create() {
    infoCam = new FlxCamera();
    infoCam.bgColor = FlxColor.TRANSPARENT;
    FlxG.cameras.add(infoCam, false);

    bbg = new FlxSprite();
    bbg.makeGraphic(FlxG.width * 2, FlxG.height * 2, FlxColor.BLACK);
    bbg.screenCenter();
    bbg.alpha = 0.5;
    bbg.cameras = [infoCam];
    add(bbg);

    uiGroup = new FlxSpriteGroup();
    uiGroup.alpha = 0;
    uiGroup.cameras = [infoCam];
    add(uiGroup);

    if (selection == null) selection = 0;

    var w = Std.int(FlxG.width * 0.8);
    var h = Std.int(FlxG.height * 0.8);
    var roundedRect = createRoundedRectangle(w, h, 20, FlxColor.fromRGB(20, 20, 20, 200));
    roundedRect.screenCenter();
    uiGroup.add(roundedRect);

    var modName:String = (mods != null && selection >= 0 && selection < mods.length) ? mods[selection] : null;
    if (modName == "__MODLAUNCHER_DISABLE_MODS__") modName = null;

    var metadata = readMetadata(modName);
    var modTitle = metadata.name;
    var modDesc = metadata.description;
    var modAuthor = metadata.author;
    var modVersion = metadata.version;

    var titleText = new FlxText(roundedRect.x + 20, roundedRect.y + 35, w - 40, modTitle + " (v " + modVersion + ")", 42);
    titleText.setFormat(Paths.font("vcr.ttf"), 42, FlxColor.WHITE, "center");
    while (titleText.width > w - 40 && titleText.size > 14) {
        titleText.size -= 1;
    }
    titleText.screenCenter(FlxAxes.X);
    uiGroup.add(titleText);

    var authorText = new FlxText(roundedRect.x + 20, titleText.y + titleText.height + 5, w - 40, "By: " + modAuthor, 26);
    authorText.setFormat(Paths.font("vcr.ttf"), 26, FlxColor.LIGHT_GRAY, "center");
    while (authorText.width > w - 40 && authorText.size > 12) {
        authorText.size -= 1;
    }
    authorText.screenCenter(FlxAxes.X);
    uiGroup.add(authorText);

    escapeText = new FlxText(0, roundedRect.y + h - 50, 0, "ESCAPE", 24);
    escapeText.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, "center");
    escapeText.screenCenter(FlxAxes.X);
    uiGroup.add(escapeText);

    var maxDescHeight = escapeText.y - (authorText.y + authorText.height) - 20;
    
    var descText = new FlxText(roundedRect.x + 30, authorText.y + authorText.height + 10, w - 60, modDesc, 26);
    descText.setFormat(Paths.font("vcr.ttf"), 26, FlxColor.WHITE, "center");

    while (descText.height > maxDescHeight && descText.size > 10) {
        descText.size -= 1;
    }

    descText.y = authorText.y + authorText.height + 10 + (maxDescHeight - descText.height) / 2;
    uiGroup.add(descText);

    FlxTween.tween(uiGroup, {alpha: 1}, 0.4, {ease: FlxEase.cubeOut});
}

function readMetadata(modName:String):Dynamic {
    var data = {
        name: modName == null ? "Disable Mods" : "Unknown",
        description: modName == null ? "base game without mods" : "No description available.",
        author: modName == null ? "CNE & Friday Night Funkin' Team" : "Unknown",
        version: modName == null ? "Base" : "1.0"
    };
    if (modName == null) return data;

    var path = 'mods/' + modName + '/data/config/modpack.ini';
    if (!FileSystem.exists(path)) return data;

    try {
        for (rawLine in sys.io.File.getContent(path).split("\n")) {
            var line = StringTools.trim(rawLine);
            var separator = line.indexOf("=");
            if (separator <= 0) continue;
            var key = StringTools.trim(line.substr(0, separator)).toUpperCase();
            var value = StringTools.replace(StringTools.trim(line.substr(separator + 1)), "\"", "");
            switch (key) {
                case "NAME": data.name = value;
                case "DESCRIPTION": data.description = value;
                case "AUTHOR": data.author = value;
                case "VERSION": data.version = value;
                default:
            }
        }
    } catch (e:Dynamic) {
        trace('[Modlauncher] Failed reading metadata ($path): $e');
    }
    return data;
}

function createRoundedRectangle(width:Int, height:Int, radius:Float, color:FlxColor):FlxSprite {
    var shape = new Shape();
    shape.graphics.beginFill(color, color.alphaFloat);
    shape.graphics.drawRoundRect(0, 0, width, height, radius * 2, radius * 2);
    shape.graphics.endFill();

    var bitmap = new BitmapData(width, height, true, 0x00000000);
    bitmap.draw(shape);

    var sprite = new FlxSprite();
    sprite.loadGraphic(bitmap);
    return sprite;
}

function update(elapsed:Float) {
    var shouldClose = FlxG.keys.justPressed.ESCAPE || FlxG.keys.justPressed.BACK
        || (FlxG.mouse.justPressed && FlxG.mouse.overlaps(escapeText));
    if (shouldClose) closeInfo();
}

function closeInfo() {
    if (isClosing) return;
    isClosing = true;
    FlxG.keys.reset();

    FlxTween.tween(uiGroup, {alpha: 0}, 0.3, {
        ease: FlxEase.quartIn,
        onComplete: function(_) close()
    });
    FlxTween.tween(bbg, {alpha: 0}, 0.3, {ease: FlxEase.quartIn});
}

function destroy() {
    if (infoCam != null && FlxG.cameras.list.contains(infoCam))
        FlxG.cameras.remove(infoCam);
}
