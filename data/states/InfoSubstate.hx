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
import sys.io.File;
import sys.FileSystem;
import StringTools;
import Reflect;

var infoCam:FlxCamera;
var bbg:FlxSprite;
var uiGroup:FlxSpriteGroup;
var escapeText:FlxText;
var isClosing:Bool = false;

function create() {
    FlxG.state.persistentUpdate = false;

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

    var modTitle = "Unknown";
    var modDesc = "No description available.";
    var modAuthor = "Unknown";
    var modVersion = "1.0";

    if (modName != null) {
        var iniPath = "mods/" + modName + "/data/config/modpack.ini";
        if (FileSystem.exists(iniPath)) {
            var content = File.getContent(iniPath);
            var lines = content.split("\n");

            for (line in lines) {
                line = StringTools.trim(line);
                if (StringTools.startsWith(line, "NAME=")) {
                    modTitle = StringTools.replace(line.substring(5), "\"", "");
                } else if (StringTools.startsWith(line, "DESCRIPTION=")) {
                    modDesc = StringTools.replace(line.substring(12), "\"", "");
                } else if (StringTools.startsWith(line, "AUTHOR=")) {
                    modAuthor = StringTools.replace(line.substring(7), "\"", "");
                } else if (StringTools.startsWith(line, "VERSION=")) {
                    modVersion = StringTools.replace(line.substring(8), "\"", "");
                }
            }
        }
    } else {
        modTitle = "Disable Mods";
        modDesc = "base game without mods";
        modAuthor = "CNE & Friday Night Funkin' Team";
        modVersion = "Base";
    }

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

function getParentVar(name:String):Dynamic {
    try {
        if (FlxG.state != null) {
            var stateObj:Dynamic = FlxG.state;
            if (Reflect.field(stateObj, "script") != null) {
                var script = Reflect.field(stateObj, "script");
                if (Reflect.hasField(script, "get")) return script.get(name);
                if (Reflect.field(script, "variables") != null && script.variables.exists(name)) return script.variables.get(name);
            }
            if (Reflect.hasField(stateObj, "getVar")) return stateObj.getVar(name);
            if (Reflect.hasField(stateObj, name)) return Reflect.field(stateObj, name);
        }
    } catch (e:Dynamic) {}
    return null;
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
    if (!isClosing && (FlxG.keys.justPressed.ESCAPE || FlxG.keys.justPressed.BACK)) {
        isClosing = true;

        FlxG.keys.reset();

        FlxTween.tween(uiGroup, {alpha: 0}, 0.3, {
            ease: FlxEase.quartIn,
            onComplete: function(_) close()
        });

        FlxTween.tween(bbg, {alpha: 0}, 0.3, {
            ease: FlxEase.quartIn
        });
    }

    if (!isClosing && (FlxG.mouse.justPressed && FlxG.mouse.overlaps(escapeText))) {
        isClosing = true;

        FlxG.keys.reset();

        FlxTween.tween(uiGroup, {alpha: 0}, 0.3, {
            ease: FlxEase.quartIn,
            onComplete: function(_) close()
        });

        FlxTween.tween(bbg, {alpha: 0}, 0.3, {
            ease: FlxEase.quartIn
        });
    }
}

function destroy() {
    FlxG.state.persistentUpdate = true;
    FlxG.cameras.remove(infoCam);
}