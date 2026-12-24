import funkin.backend.assets.ModsFolder;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.text.FlxText.FlxTextAlign;
import flixel.addons.display.FlxBackdrop;
import funkin.backend.paths.Paths;
import openfl.display.BitmapData;
import flixel.sound.FlxSound;
import flixel.util.FlxTimer;
import sys.FileSystem;
import sys.io.File;
import haxe.Json;
import haxe.ds.StringMap;
import haxe.io.Path;
import openfl.media.Sound;
import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;
import flixel.graphics.frames.FlxAtlasFrames;
import funkin.backend.system.framerate.Framerate;
import funkin.backend.shaders.FunkinShader;
import hscript.Parser;
import hscript.Interp;
import funkin.menus.ModSubState;

final ADDON_DIRECTORY:String = "addons/Modlauncher";
final DEFAULT_BG_SCRIPT_PATH:String = 'data/scripts/default_bg.hxs';
final TRANSITION_TIME:Float = 0.65;
final DISABLE_MODS_ENTRY:String = "__MODLAUNCHER_DISABLE_MODS__";

public static var mods:Array<String> = [];
public static var selection:Int = 0;

var menuMusic:FlxSound;
var currentBgScript:Dynamic = null;
var isDestroyingBgScript:Bool = false;

var subCam:FlxCamera = null;
var transitionTween:FlxTween = null;
var transitioning:Bool = false;
var closing:Bool = false;
var parentMusic:FlxSound = null;
var parentMusicVolume:Float = 1;
var parentMusicPitch:Float = 1;
var parentMusicTween:FlxTween = null;
var showFps:Bool = true;
var showMemory:Bool = true;
var showBuild:Bool = true;
var showFramerateInstance:Bool = true;
var showFramerate:Bool = true;

var bgmain:FlxSprite;
var grid:FlxBackdrop;
var middleBar:FlxSprite;
var modBgOverlay:FlxSprite;
var modBgAnim:FlxSprite;
var modBgIntroAnim:FlxSprite;
var selectorLeft:FlxSprite;
var selectorRight:FlxSprite;
var infoText:FlxText;
var escapeText:FlxText;
var modlauncherText:FlxText;
var modNameText:FlxText;
var modIcon:FlxSprite;
var modBgShadow:FlxSprite;
var shine:FlxSprite;

var acceptingInput:Bool = true;
var introDelay:Float = 0.3;
var hasIcon:Bool = true;
var playingIntro:Bool = false;
var enterSound:FlxSound;
var currentIntroScript:Dynamic = null;
var originalIconScaleX:Float = 1;
var originalIconScaleY:Float = 1;
var safetyTimer:FlxTimer = null;
var useScreenResSystem:Bool = false;
var rescaleClass:Dynamic = null;
var wantedMod:String = null;
var bgScriptPrograms:StringMap<Dynamic> = new StringMap();
var scriptLayer:Array<Dynamic> = [];
var addons:Array<String> = [];
var addonDisabled:Array<Bool> = [];
var addonRows:Array<FlxText> = [];
var addonSelection:Int = 0;
var inAddons:Bool = false;
var addonTitle:FlxText;

function getUiScale():Float {
    try {
        var getFit = rescaleClass != null ? Reflect.field(rescaleClass, "getFit") : null;
        if (useScreenResSystem && Reflect.isFunction(getFit)) {
            var value:Dynamic = Reflect.callMethod(null, getFit, []);
            if (value != null && value > 0) return value;
        }
    } catch (e:Dynamic) {
        trace('[Modlauncher] ScreenRes scale query failed: $e');
    }

    return Math.max(0.5, Math.min(3.0, Math.min(FlxG.width / 1280, FlxG.height / 720)));
}

function create() {
    var parentState = FlxG.state;
    if (parentState != null) {
        parentState.persistentUpdate = false;
        parentState.persistentDraw = true;
    }

    // === ScreenResSystem integration ===
    useScreenResSystem = false;
    rescaleClass = Type.resolveClass("funkin.backend.Rescale");
    try {
        var screenApi:Dynamic = ScreenRes;
        if (screenApi != null && screenApi.enabled == true && rescaleClass != null) {
            useScreenResSystem = true;
            Reflect.callMethod(null, Reflect.field(rescaleClass, "update"), []);
            trace("[Modlauncher] ScreenResSystem detected and enabled");
        }
    } catch (e:Dynamic) {
        useScreenResSystem = false;
        trace("[Modlauncher] ScreenResSystem not available, using fallback");
    }

    scrubLeakedLayers();
    hideFramerate();
    setupSubCamera();

    FlxG.mouse.useSystemCursor = true;
    FlxG.mouse.visible = true;
    mods = ModsFolder.getModsList({descending: false, mode: "CLEAN"});
    mods = mods == null ? [] : mods;
    appendDisableModsEntry();
    loadAddonEntries();

    // Новый переход: Grid вылетает снизу вверх + saturation предыдущего состояния.
    // bg.png больше не используется как основной фон в переходе.

    // === Серый оверлей (более плотный, как просили) ===
    bgmain = new FlxSprite(0, 0);
    bgmain.makeGraphic(Std.int(FlxG.width), Std.int(FlxG.height), FlxColor.fromRGB(120, 120, 128));
    bgmain.alpha = 0.8;
    add(bgmain);

    grid = new FlxBackdrop(Paths.image("grid"));
    grid.scale.set(1.8, 1.8);
    grid.velocity.set(0, -22);
    grid.alpha = 0.12;
    add(grid);

    // === УЛУЧШЕННАЯ ВЕРСТКА: большой центральный прямоугольник ===
    var barHeight = Std.int(FlxG.height * 0.54);
    var barY = (FlxG.height - barHeight) * 0.5;

    middleBar = new FlxSprite(0, barY);
    middleBar.makeGraphic(FlxG.width, barHeight, FlxColor.WHITE);
    middleBar.alpha = 0.92;
    add(middleBar);

    modBgOverlay = new FlxSprite(middleBar.x, middleBar.y);
    add(modBgOverlay);

    modBgAnim = new FlxSprite();
    modBgAnim.visible = false;
    add(modBgAnim);

    modBgIntroAnim = new FlxSprite();
    modBgIntroAnim.visible = false;
    add(modBgIntroAnim);

    modBgShadow = new FlxSprite().makeGraphic(1, 1, FlxColor.GRAY);
    modBgShadow.alpha = 0.1;
    add(modBgShadow);

    modIcon = new FlxSprite();
    modIcon.screenCenter();
    add(modIcon);

    shine = new FlxSprite();
    shine.loadGraphic(Paths.image("shine"));
    shine.scale.set(1, 0.5);
    shine.visible = false;
    add(shine);

    // Логотип "modlauncher" справа с адаптивным размером
    var logoScale = getUiScale();
    modlauncherText = new FlxText(0, 18, FlxG.width - 35, "modlauncher");
    modlauncherText.setFormat(Paths.font("badpiggiesglowing.ttf"), Std.int(46 * logoScale), FlxColor.BLACK, FlxTextAlign.RIGHT);
    add(modlauncherText);

    modNameText = new FlxText(0, FlxG.height * 0.82, FlxG.width, "");
    modNameText.setFormat(Paths.font("jetbrains.ttf"), 28, FlxColor.BLACK, FlxTextAlign.CENTER);
    add(modNameText);

    var selectorScale = getUiScale() * 0.22;

    selectorLeft = new FlxSprite(30, 0).loadGraphic(Paths.image("selectorLEFT"));
    selectorLeft.scale.set(selectorScale, selectorScale);
    selectorLeft.updateHitbox();
    selectorLeft.y = (FlxG.height - selectorLeft.height) * 0.5;
    selectorLeft.alpha = 0.85;
    add(selectorLeft);

    selectorRight = new FlxSprite(0, 0).loadGraphic(Paths.image("selectorRIGHT"));
    selectorRight.scale.set(selectorScale, selectorScale);
    selectorRight.updateHitbox();
    selectorRight.x = FlxG.width - selectorRight.width - 30;
    selectorRight.y = (FlxG.height - selectorRight.height) * 0.5;
    selectorRight.alpha = 0.85;
    add(selectorRight);

    var bottomY = Std.int(modNameText.y + 75);

    infoText = new FlxText(FlxG.width * 0.5 - 180, bottomY, 160, "INFO");
    infoText.setFormat(Paths.font("badpiggiesglowing.ttf"), 26, FlxColor.BLACK, FlxTextAlign.CENTER);
    add(infoText);

    escapeText = new FlxText(FlxG.width * 0.5 + 20, bottomY, 180, "ESCAPE");
    escapeText.setFormat(Paths.font("badpiggiesglowing.ttf"), 26, FlxColor.BLACK, FlxTextAlign.CENTER);
    add(escapeText);

    addonTitle = new FlxText(0, FlxG.height * 0.27, FlxG.width, "ADDONS");
    addonTitle.setFormat(Paths.font("jetbrains.ttf"), 26, FlxColor.BLACK, FlxTextAlign.CENTER);
    addonTitle.visible = false;
    add(addonTitle);
    refreshAddonRows();

    menuMusic = new FlxSound();
    menuMusic.loadEmbedded(Paths.music("mlmusic"), true, true);
    menuMusic.volume = 0;
    menuMusic.pitch = 0.5;
    menuMusic.persist = false;
    menuMusic.play();
    FlxG.sound.list.add(menuMusic);
    FlxTween.tween(menuMusic, {volume: 0.7, pitch: 1}, TRANSITION_TIME, {ease: FlxEase.sineOut});

    preloadBgScripts();
    updateSelection();
    ensureCurrentBg();
    pinBackgroundLayers();
    for (member in members)
        assignSubCamera(member);

    fadeParentMusicOut();
    startCameraTransition(true);
}

function appendDisableModsEntry() {
    if (mods == null) mods = [];
    while (mods.remove(null)) {}
    while (mods.remove(DISABLE_MODS_ENTRY)) {}
    mods.unshift(DISABLE_MODS_ENTRY);
    selection = 0;
}

function getSelectedMod():String {
    var entry:String = mods != null && selection >= 0 && selection < mods.length ? mods[selection] : DISABLE_MODS_ENTRY;
    return entry == DISABLE_MODS_ENTRY ? null : entry;
}

function update(elapsed:Float) {
    if (subCam == null || selectorLeft == null || selectorRight == null) return;

    if (transitioning) {
        if (!closing && (FlxG.keys.justPressed.ESCAPE || controls.BACK)) {
            startExit();
        }
        return;
    }

    if (currentBgScript != null)
        callBgScriptFunction(currentBgScript, ["update", "ONUPDATE"], [elapsed]);
    var selectedMod = getSelectedMod();
    if (wantedMod != selectedMod && !isDestroyingBgScript)
        loadModBg(selectedMod);

    if (playingIntro && currentIntroScript != null) {
        try {
            callIntroScriptFunction(["update", "ONUPDATE"], [elapsed], true);
        } catch (e:Dynamic) {
            cancelIntro();
            return;
        }
    }

    if (FlxG.keys.justPressed.ESCAPE || controls.BACK) {
        var backAction = playingIntro ? "intro" : inAddons ? "addons" : closing ? "closing" : "exit";
        switch (backAction) {
            case "intro": cancelIntro();
            case "addons": toggleMenuMode();
            case "exit": startExit();
            default:
        }
        return;
    }

    if (!acceptingInput) return;
    if (handlePointerInput()) return;
    if (!FlxG.mouse.overlaps(selectorLeft)) {
        selectorLeft.scale.set(0.2, 0.2);
    }
    if (!FlxG.mouse.overlaps(selectorRight)) {
        selectorRight.scale.set(0.2, 0.2);
    }

    if (controls.CHANGE_MODE && addons.length > 0) {
        toggleMenuMode();
        return;
    }

    if (inAddons) {
        updateAddonControls();
        return;
    }

    if (FlxG.keys.justPressed.I) {
        openInfoSubstate();
    }
    if (controls.RIGHT_P || FlxG.keys.justPressed.RIGHT)
        changeSelectionAnimated(1);

    if (controls.LEFT_P || FlxG.keys.justPressed.LEFT)
        changeSelectionAnimated(-1);

    if (controls.ACCEPT || FlxG.keys.justPressed.ENTER) {
        selectCurrentMod();
    }
}

function handlePointerInput():Bool {
    if (!FlxG.mouse.justPressed) return false;

    if (inAddons) {
        for (i in 0...addonRows.length) {
            if (!FlxG.mouse.overlaps(addonRows[i])) continue;
            addonSelection = i;
            addonDisabled[i] = !addonDisabled[i];
            updateAddonRows();
            CoolUtil.playMenuSFX(addonDisabled[i] ? UNCHECKED : CHECKED);
            return true;
        }
        return false;
    }

    if (FlxG.mouse.overlaps(selectorLeft)) {
        changeSelectionAnimated(-1);
        selectorLeft.scale.set(0.25, 0.25);
        return true;
    }

    if (FlxG.mouse.overlaps(selectorRight)) {
        changeSelectionAnimated(1);
        selectorRight.scale.set(0.25, 0.25);
        return true;
    }

    if (FlxG.mouse.overlaps(infoText)) {
        openInfoSubstate();
        return true;
    }

    if (FlxG.mouse.overlaps(escapeText)) {
        startExit();
        return true;
    }

    if (FlxG.mouse.overlaps(modIcon)) {
        selectCurrentMod();
        return true;
    }

    return false;
}

function openInfoSubstate() {
    openSubState(new ModSubState("InfoSubstate"));
}

function selectCurrentMod() {
    commitAddonSelection();
    acceptingInput = false;
    var selectedMod = getSelectedMod();
    playEnterSound(selectedMod);
    playSelectAnimation(selectedMod);
}

function setIntroScriptGlobals(interp:Interp, path:String, ?modName:String) {
    var overlayBounds = getIntroOverlayBounds();
    var parentBridge = {
        modName: modName,
        state: this,
        overlayBounds: overlayBounds,
        introDuration: getIntroDuration(0),
        add: function(object:Dynamic) {
            return ownAndAdd(object);
        },
        insert: function(position:Int, object:Dynamic) {
            return ownAndInsert(object, position);
        },
        insertBehindOverlay: function(object:Dynamic) {
            return insertBehindOverlay(object);
        },
        remove: function(object:Dynamic, splice:Bool) {
            if (object == null) return null;
            try {
                return remove(object, splice == null ? true : splice);
            } catch (e:Dynamic) {
                trace('[Modlauncher] safe remove failed: ' + e);
                return null;
            }
        },
        finishIntro: function(name:String) {
            return finishIntro(name);
        },
        cancelIntro: function() {
            return cancelIntro();
        },
        fadeMenuBackgroundsForOutro: function() {
            return fadeMenuBackgroundsForOutro();
        },
        resolveAddonFile: function(relativePath:String) {
            return resolveAddonFile(relativePath);
        },
        resolveModFile: function(relativePath:String, ?name:String) {
            return resolveModFile(relativePath, name != null ? name : modName);
        },
        loadModShader: function(shaderName:String, ?name:String, ?glslVersion:String):Dynamic {
            return loadModShader(shaderName, name != null ? name : modName, glslVersion);
        },
        getIntroDuration: function(minDuration:Float = 0) {
            return getIntroDuration(minDuration);
        }
    };

    interp.variables.set("parent", parentBridge);
    interp.variables.set("modName", modName);
    interp.variables.set("scriptPath", path);
    interp.variables.set("resolveModFile", function(relativePath:String, ?name:String) {
        return resolveModFile(relativePath, name != null ? name : modName);
    });
    interp.variables.set("loadModShader", function(shaderName:String, ?name:String, ?glslVersion:String):Dynamic {
        return loadModShader(shaderName, name != null ? name : modName, glslVersion);
    });
    interp.variables.set("finishIntro", function(name:String) {
        return finishIntro(name);
    });
    interp.variables.set("cancelIntro", function() {
        return cancelIntro();
    });
    interp.variables.set("FlxG", FlxG);
    interp.variables.set("FlxSprite", FlxSprite);
    interp.variables.set("FlxColor", FlxColor);
    interp.variables.set("FlxTween", FlxTween);
    interp.variables.set("FlxEase", FlxEase);
    interp.variables.set("FlxTimer", FlxTimer);
    interp.variables.set("Paths", Paths);
    interp.variables.set("FileSystem", FileSystem);
    interp.variables.set("File", File);
    interp.variables.set("BitmapData", BitmapData);
    interp.variables.set("Sound", Sound);
    interp.variables.set("sys", {
        FileSystem: FileSystem,
        io: {
            File: File
        }
    });
    interp.variables.set("openfl", {
        display: {
            BitmapData: BitmapData
        },
        media: {
            Sound: Sound
        }
    });
    interp.variables.set("StringTools", StringTools);
    interp.variables.set("Math", Math);
    interp.variables.set("Std", Std);
    interp.variables.set("Reflect", Reflect);
}

function createIntroScript(path:String, ?modName:String):Dynamic {
    if (!FileSystem.exists(path)) return null;

    var parser = new Parser();
    parser.allowJSON = true;
    parser.allowMetadata = true;
    parser.allowTypes = true;

    var interp = new Interp();
    setIntroScriptGlobals(interp, path, modName);

    var scriptContent = File.getContent(path);
    var expr = parser.parseString(scriptContent, path);

    interp.execute(expr);

    return {
        path: path,
        parser: parser,
        interp: interp,
        expr: expr
    };
}

function hasIntroScriptFunction(name:String):Bool {
    if (currentIntroScript == null || currentIntroScript.interp == null) return false;

    var value = currentIntroScript.interp.variables.get(name);
    return value != null && Reflect.isFunction(value);
}

function callIntroScriptFunction(names:Array<String>, ?parameters:Array<Dynamic>, rethrowErrors:Bool = false):Bool {
    if (currentIntroScript == null || currentIntroScript.interp == null) return false;

    if (parameters == null) {
        parameters = [];
    }

    for (name in names) {
        var func = currentIntroScript.interp.variables.get(name);
        if (func != null && Reflect.isFunction(func)) {
            try {
                Reflect.callMethod(null, func, parameters);
                return true;
            } catch (e:Dynamic) {
                trace('[Modlauncher] intro script call failed (' + currentIntroScript.path + ' -> ' + name + '): ' + e);
                if (rethrowErrors) {
                    throw e;
                }
                return false;
            }
        }
    }

    return false;
}

function loadIntroScript(path:String, ?modName:String) {
    if (!FileSystem.exists(path)) return null;

    try {
        var script = createIntroScript(path, modName);
        trace('[Modlauncher] loaded intro script: ' + path);
        return script;
    } catch(e:Dynamic) {
        trace('[Modlauncher] intro script error (' + path + '): ' + e);
        return null;
    }
}

function getIntroOverlayBounds():Dynamic {
    var x:Float = middleBar != null ? middleBar.x : 0;
    var y:Float = middleBar != null ? middleBar.y : 0;
    var width:Float = middleBar != null ? middleBar.width : FlxG.width;
    var height:Float = middleBar != null ? middleBar.height : FlxG.height;

    return {
        x: x,
        y: y,
        width: width,
        height: height,
        centerX: x + width * 0.5,
        centerY: y + height * 0.5
    };
}

function getIntroDuration(minDuration:Float = 0):Float {
    var duration = Math.max(minDuration, introDelay);

    if (enterSound != null && enterSound.length > 0) {
        duration = Math.max(duration, enterSound.length / 1000);
    }

    return duration;
}

function ownSprite(object:Dynamic) {
    if (object == null) return null;
    assignSubCamera(object);
    if (scriptLayer.indexOf(object) < 0)
        scriptLayer.push(object);
    return object;
}

function ownAndAdd(object:Dynamic) {
    ownSprite(object);
    add(object);
    pinBackgroundLayers();
    return object;
}

function ownAndInsert(object:Dynamic, position:Int) {
    ownSprite(object);
    var barIndex = middleBar != null ? members.indexOf(middleBar) : 2;
    if (position <= barIndex)
        position = barIndex + 1;
    insert(position, object);
    pinBackgroundLayers();
    return object;
}

function insertBehindOverlay(object:Dynamic) {
    ownSprite(object);
    var barIndex = middleBar != null ? members.indexOf(middleBar) : -1;
    var insertAt = barIndex >= 0 ? barIndex + 1 : 3;
    if (members != null && members.indexOf(object) >= 0)
        remove(object, true);
    if (insertAt > members.length) insertAt = members.length;
    insert(insertAt, object);
    pinBackgroundLayers();
    return object;
}

function moveToIndex(object:Dynamic, index:Int) {
    if (object == null || members == null) return;
    assignSubCamera(object);
    var current = members.indexOf(object);
    if (current < 0) return;
    if (index < 0) index = 0;
    if (index > members.length - 1) index = members.length - 1;
    if (current == index) return;
    remove(object, true);
    insert(index, object);
    assignSubCamera(object);
}

function pinBackgroundLayers() {
    moveToIndex(bgmain, 0);
    moveToIndex(grid, 1);
    moveToIndex(middleBar, 2);
    var index = 3;
    for (sprite in scriptLayer) {
        if (sprite == null || members == null || members.indexOf(sprite) < 0) continue;
        moveToIndex(sprite, index);
        index++;
    }
}

function releaseOwned(sprite:Dynamic) {
    if (sprite == null) return;
    try { sprite.cameras = []; } catch (e:Dynamic) {}
    try {
        if (members != null && members.indexOf(sprite) >= 0)
            remove(sprite, true);
    } catch (e:Dynamic) {}
    try {
        var parentState = FlxG.state;
        if (parentState != null && parentState.members != null && parentState.members.indexOf(sprite) >= 0)
            parentState.remove(sprite, true);
    } catch (e:Dynamic) {}
    try { sprite.destroy(); } catch (e:Dynamic) {}
}

function clearScriptLayer() {
    var copy = scriptLayer.copy();
    scriptLayer = [];
    for (sprite in copy)
        releaseOwned(sprite);
}

function scrubLeakedLayers() {
    var states = [];
    if (FlxG.state != null) states.push(FlxG.state);
    if (FlxG.state != null && FlxG.state.subState != null) states.push(FlxG.state.subState);
    for (state in states) {
        if (state == null || state.members == null) continue;
        var doomed = [];
        for (member in state.members) {
            if (member != null && scriptLayer.indexOf(member) >= 0)
                doomed.push(member);
        }
        for (member in doomed) {
            try {
                member.cameras = [];
                state.remove(member, true);
                member.destroy();
            } catch (e:Dynamic) {}
        }
    }
}

function resolveAddonFile(relativePath:String):String {
    var normalized = StringTools.replace(relativePath, "\\", "/");
    if (StringTools.startsWith(normalized, "/")) {
        normalized = normalized.substr(1);
    }

    var candidates = [
        ADDON_DIRECTORY + "/" + normalized,
        "./" + ADDON_DIRECTORY + "/" + normalized,
        normalized
    ];

    for (candidate in candidates) {
        if (FileSystem.exists(candidate)) {
            return candidate;
        }
    }

    return candidates[0];
}

function normalizeRelativePath(relativePath:String):String {
    var normalized = StringTools.replace(relativePath, "\\", "/");
    while (StringTools.startsWith(normalized, "/")) {
        normalized = normalized.substr(1);
    }
    return normalized;
}

function resolveModFile(relativePath:String, ?targetModName:String):String {
    if (targetModName == null) targetModName = getSelectedMod();
    if (targetModName == null) return null;

    var normalized = normalizeRelativePath(relativePath);
    var candidates = [
        'mods/' + targetModName + '/' + normalized,
        './mods/' + targetModName + '/' + normalized
    ];

    for (candidate in candidates) {
        if (FileSystem.exists(candidate)) {
            return candidate;
        }
    }

    return candidates[0];
}

function resolveModShaderFile(name:String, extension:String, ?targetModName:String):String {
    var shaderName = normalizeRelativePath(name);
    if (StringTools.endsWith(shaderName, ".frag") || StringTools.endsWith(shaderName, ".vert")) {
        shaderName = shaderName.substr(0, shaderName.length - 5);
    }
    return resolveModFile("shaders/" + shaderName + "." + extension, targetModName);
}

function inlineModShaderImports(source:String, shaderDir:String, sourcePath:String, visited:Array<String>):String {
    if (source == null) return null;

    var importRegex = new EReg("#import\\s+<(.*)>", "");
    var processed = source;

    while (importRegex.match(processed)) {
        var importName = normalizeRelativePath(importRegex.matched(1));
        var importPath = shaderDir + "/" + importName;
        var replacement = "";

            switch (visited.indexOf(importPath) >= 0) {
                case true:
                    trace('[Modlauncher] shader import cycle skipped: ' + importPath);
                case false:
                    switch (FileSystem.exists(importPath)) {
                        case true:
                            visited.push(importPath);
                            replacement = inlineModShaderImports(File.getContent(importPath), shaderDir, importPath, visited);
                        case false:
                            trace('[Modlauncher] shader import not found (' + sourcePath + '): ' + importPath);
                    }
        }

        processed = StringTools.replace(processed, importRegex.matched(0), replacement);
    }

    return processed;
}

function readModShaderSource(path:String, shaderDir:String, visited:Array<String>):String {
    if (path == null || !FileSystem.exists(path)) return null;
    if (visited.indexOf(path) < 0) visited.push(path);
    return inlineModShaderImports(File.getContent(path), shaderDir, path, visited);
}

function loadModShader(name:String, ?targetModName:String, ?glslVersion:String):Dynamic {
    if (targetModName == null) targetModName = getSelectedMod();
    if (targetModName == null) {
        trace('[Modlauncher] shader "' + name + '" has no mod context');
        return null;
    }

    var fragPath = resolveModShaderFile(name, "frag", targetModName);
    var vertPath = resolveModShaderFile(name, "vert", targetModName);
    var hasFrag = fragPath != null && FileSystem.exists(fragPath);
    var hasVert = vertPath != null && FileSystem.exists(vertPath);

    if (!hasFrag && !hasVert) {
        trace('[Modlauncher] shader "' + name + '" not found in mods/' + targetModName + '/shaders');
        return null;
    }

    var shaderDir = 'mods/' + targetModName + '/shaders';
    var fragCode = hasFrag ? readModShaderSource(fragPath, shaderDir, []) : null;
    var vertCode = hasVert ? readModShaderSource(vertPath, shaderDir, []) : null;
    var shader = new FunkinShader(fragCode, vertCode, glslVersion);

    shader.fileName = name;
    shader.fragFileName = hasFrag ? fragPath : "";
    shader.vertFileName = hasVert ? vertPath : "";

    return shader;
}

function assignSubCamera(object:Dynamic) {
    if (object != null && subCam != null)
        object.cameras = [subCam];
    return object;
}

function setupSubCamera() {
    var w = Std.int(FlxG.width);
    var h = Std.int(FlxG.height);
    
    subCam = new FlxCamera(0, 0, w, h);
    subCam.bgColor = 0;
    FlxG.cameras.add(subCam, false);
    cameras = [subCam];
}

function hideFramerate() {
    showFps = Framerate.fpsCounter.visible;
    showMemory = Framerate.memoryCounter.visible;
    showBuild = Framerate.codenameBuildField.visible;
    showFramerateInstance = Framerate.instance.visible;
    showFramerate = Framerate.visible;

    Framerate.fpsCounter.visible = false;
    Framerate.memoryCounter.visible = false;
    Framerate.codenameBuildField.visible = false;
    Framerate.instance.visible = false;
    Framerate.visible = false;
}

function restoreFramerate() {
    Framerate.fpsCounter.visible = showFps;
    Framerate.memoryCounter.visible = showMemory;
    Framerate.codenameBuildField.visible = showBuild;
    Framerate.instance.visible = showFramerateInstance;
    Framerate.visible = showFramerate;
}

function fadeParentMusicOut() {
    parentMusic = FlxG.sound.music;
    if (parentMusic == null) return;

    parentMusicVolume = parentMusic.volume;
    parentMusicPitch = parentMusic.pitch;
    if (parentMusicTween != null)
        parentMusicTween.cancel();

    parentMusicTween = FlxTween.tween(parentMusic, {volume: 0, pitch: 0}, TRANSITION_TIME, {
        ease: FlxEase.sineOut,
        onComplete: function(_) {
            parentMusicTween = null;
            if (!closing && parentMusic != null)
                parentMusic.pause();
        }
    });
}

function fadeParentMusicIn() {
    if (parentMusic == null) return;
    if (parentMusicTween != null) {
        parentMusicTween.cancel();
        parentMusicTween = null;
    }

    parentMusic.resume();
    FlxTween.tween(parentMusic, {volume: parentMusicVolume, pitch: parentMusicPitch}, TRANSITION_TIME, {ease: FlxEase.sineOut});
}

function startCameraTransition(entering:Bool) {
    if (subCam == null) {
        if (!entering) finishClose();
        return;
    }

    if (transitionTween != null) {
        transitionTween.cancel();
        transitionTween = null;
    }

    transitioning = true;
    acceptingInput = false;
    bgmain.alpha = 0.8;

    entering ? playEnterTransition() : playExitTransition();
}

function playEnterTransition() {
    grid.y = FlxG.height + 50;
    grid.alpha = 0;

    transitionTween = tween(grid, {y: 0, alpha: 0.12}, TRANSITION_TIME, FlxEase.cubeOut, function() {
        transitionTween = null;
        transitioning = false;
        acceptingInput = !closing;
        ensureCurrentBg();
    });

    fadeGroup([middleBar, modBgShadow, modBgOverlay, modlauncherText, selectorLeft, selectorRight, infoText, escapeText, modNameText, modIcon], 1, 0.45, TRANSITION_TIME * 0.45);
}

function playExitTransition() {
    if (menuMusic != null)
        tween(menuMusic, {volume: 0, pitch: 0.6}, TRANSITION_TIME * 0.9, FlxEase.sineIn, null);
    fadeParentMusicIn();
    fadeGroup([middleBar, modBgShadow, modBgOverlay, modlauncherText, selectorLeft, selectorRight, infoText, escapeText, modNameText, modIcon], 0, TRANSITION_TIME * 0.7, 0);
    transitionTween = tween(grid, {y: FlxG.height + 100, alpha: 0}, TRANSITION_TIME, FlxEase.cubeIn, function() {
        transitionTween = null;
        finishClose();
    });
}

function tween(target:Dynamic, values:Dynamic, time:Float, ease:Dynamic, onComplete:Dynamic) {
    if (target == null) {
        if (onComplete != null) onComplete();
        return null;
    }
    return FlxTween.tween(target, values, time, {
        ease: ease,
        onComplete: function(_) {
            if (onComplete != null) onComplete();
        }
    });
}

function fadeGroup(objects:Array<Dynamic>, alpha:Float, time:Float, delay:Float) {
    for (obj in objects) {
        if (obj == null) continue;
        obj.alpha = delay > 0 ? 0 : obj.alpha;
        FlxTween.tween(obj, {alpha: alpha}, time, {startDelay: delay, ease: FlxEase.quadOut});
    }
}

function startExit() {
    if (closing) return;
    closing = true;
    acceptingInput = false;
    startCameraTransition(false);
}

function finishClose() {
    // ScreenResSystem сам управляет разрешением — не возвращаем старое окно
    close();
}

function fadeMenuForegroundForIntro() {
    var tweenTime = 0.25;
    var ease = FlxEase.cubeOut;

    FlxTween.cancelTweensOf(modlauncherText);
    FlxTween.cancelTweensOf(selectorLeft);
    FlxTween.cancelTweensOf(selectorRight);
    FlxTween.cancelTweensOf(infoText);
    FlxTween.cancelTweensOf(escapeText);
    FlxTween.cancelTweensOf(modNameText);
    FlxTween.cancelTweensOf(modIcon);
    FlxTween.tween(modlauncherText, { alpha: 0 }, tweenTime, { ease: ease });
    FlxTween.tween(selectorLeft, { alpha: 0 }, tweenTime, { ease: ease });
    FlxTween.tween(selectorRight, { alpha: 0 }, tweenTime, { ease: ease });
    FlxTween.tween(infoText, { alpha: 0 }, tweenTime, { ease: ease });
    FlxTween.tween(escapeText, { alpha: 0 }, tweenTime, { ease: ease });
    FlxTween.tween(modNameText, { alpha: 0 }, tweenTime, { ease: ease });
    FlxTween.tween(modIcon, { alpha: 0 }, tweenTime, { ease: ease });

    if (menuMusic != null) {
        FlxTween.cancelTweensOf(menuMusic);
        FlxTween.tween(menuMusic, { volume: 0 }, tweenTime, { ease: ease });
    }
}

function fadeMenuBackgroundsForOutro() {
    // Эта функция больше не используется в новом переходе
    // (всё обрабатывается в startCameraTransition(false))
}

function playSelectAnimation(modName:String) {
    acceptingInput = false;
    playingIntro = true;

    if (modName == null) {
        ModsFolder.switchMod(null);
        resetIntroState();
        return;
    }

    var introPath = 'mods/' + modName + '/meta/intro.hxs';
    var defaultIntroPath = resolveAddonFile('data/scripts/default_intro.hxs');
    var scriptPath:String = null;

    trace('[Modlauncher] checking intro path: ' + introPath);
    switch (FileSystem.exists(introPath)) {
        case true:
            scriptPath = introPath;
        case false:
            switch (FileSystem.exists(defaultIntroPath)) {
                case true: scriptPath = defaultIntroPath;
                case false:
                    ModsFolder.switchMod(modName);
                    resetIntroState();
                    return;
            }
    }

    fadeMenuForegroundForIntro();
    showIntroAnimatedBg(modName);

    try {
        currentIntroScript = loadIntroScript(scriptPath, modName);
        if (currentIntroScript == null) {
            throw 'Failed to load intro script: ' + scriptPath;
        }

        var createSucceeded = true;
        var startSucceeded = true;

        switch (hasIntroScriptFunction('create')) {
            case true:
                createSucceeded = callIntroScriptFunction(['create']);
            case false:
                switch (hasIntroScriptFunction('ONCREATE')) {
                    case true: createSucceeded = callIntroScriptFunction(['ONCREATE'], [modName]);
                    case false:
                        switch (hasIntroScriptFunction('new')) {
                            case true: createSucceeded = callIntroScriptFunction(['new']);
                            case false:
                        }
                }
        }

        if (!createSucceeded) {
            throw 'Intro create phase failed: ' + scriptPath;
        }

        switch (hasIntroScriptFunction('start')) {
            case true:
                startSucceeded = callIntroScriptFunction(['start']);
            case false:
                switch (hasIntroScriptFunction('ONSTART')) {
                    case true: startSucceeded = callIntroScriptFunction(['ONSTART'], [modName]);
                    case false:
                }
        }

        if (!startSucceeded) {
            throw 'Intro start phase failed: ' + scriptPath;
        }

    } catch(e:Dynamic) {
        trace('[Modlauncher] intro script error: ' + e);
        ModsFolder.switchMod(modName);
        resetIntroState();
        return;
    }

    startIntroSafety(modName);
}

function startIntroSafety(modName:String) {
    if (safetyTimer != null) {
        safetyTimer.cancel();
    }
    
    safetyTimer = new FlxTimer();
    safetyTimer.start(30, function(_) {
        if (playingIntro) {
            finishIntro(modName);
        }
    });
}

function finishIntro(modName:String) {
    playingIntro = false;

    if (currentIntroScript != null) {
        callIntroScriptFunction(['finish', 'ONCOMPLETE']);
        callIntroScriptFunction(['cancel', 'ONCANCEL', 'DESTROY']);
        currentIntroScript = null;
    }

    new FlxTimer().start(0.05, function(_) {
        trace('[Modlauncher] switching mod: ' + modName);
        Framerate.fpsCounter.visible = false;
        Framerate.memoryCounter.visible = false;
        Framerate.codenameBuildField.visible = false;
        Framerate.instance.visible = false;
        Framerate.visible = false;
        Framerate.codenameBuildField.text = '';
        ModsFolder.switchMod(modName);
        resetIntroState();
    });
}

function resetIntroState() {
    playingIntro = false;
    acceptingInput = true;
    currentIntroScript = null;

    if (safetyTimer != null) {
        safetyTimer.cancel();
        safetyTimer = null;
    }
}

function cancelIntro() {
    playingIntro = false;

    if (currentIntroScript != null) {
        callIntroScriptFunction(['cancel', 'ONCANCEL', 'DESTROY']);
        currentIntroScript = null;
    }

    if (safetyTimer != null) {
        safetyTimer.cancel();
        safetyTimer = null;
    }

    var tweenTime = 0.25;
    var ease = FlxEase.cubeIn;

    FlxTween.cancelTweensOf(grid);
    FlxTween.cancelTweensOf(middleBar);
    FlxTween.cancelTweensOf(modBgShadow);
    FlxTween.cancelTweensOf(modlauncherText);
    FlxTween.cancelTweensOf(selectorLeft);
    FlxTween.cancelTweensOf(selectorRight);
    FlxTween.cancelTweensOf(infoText);
    FlxTween.cancelTweensOf(escapeText);
    FlxTween.cancelTweensOf(modNameText);
    FlxTween.cancelTweensOf(modBgOverlay);
    FlxTween.cancelTweensOf(modIcon);
    FlxTween.cancelTweensOf(modBgAnim);
    FlxTween.cancelTweensOf(modBgIntroAnim);

    if (enterSound != null) {
        FlxTween.tween(enterSound, { volume: 0 }, tweenTime + 0.45, {
            onComplete: (_) -> {
                enterSound.stop();
            }
        });
    }

    menuMusic.volume = 0;
    menuMusic.resume();
    FlxTween.tween(menuMusic, { volume: 0.7 }, tweenTime + 0.6);

    shine.visible = false;

    FlxTween.tween(bgmain, { alpha: 0.8 }, tweenTime, { ease: ease });
    FlxTween.tween(grid, { alpha: 0.12 }, tweenTime, { ease: ease });
    FlxTween.tween(middleBar, { alpha: 1 }, tweenTime, { ease: ease });
    FlxTween.tween(modBgShadow, { alpha: 0.1 }, tweenTime, { ease: ease });
    FlxTween.tween(modlauncherText, { alpha: 1 }, tweenTime, { ease: ease });
    FlxTween.tween(selectorLeft, { alpha: 0.85 }, tweenTime, { ease: ease });
    FlxTween.tween(selectorRight, { alpha: 0.85 }, tweenTime, { ease: ease });
    FlxTween.tween(infoText, { alpha: 1 }, tweenTime, { ease: ease });
    FlxTween.tween(escapeText, { alpha: 1 }, tweenTime, { ease: ease });
    FlxTween.tween(modNameText, { alpha: 1 }, tweenTime, { ease: ease });
    FlxTween.tween(modIcon, { alpha: 1 }, tweenTime, { ease: ease });
    FlxTween.tween(modBgOverlay, { alpha: 1 }, tweenTime, { ease: ease });
    FlxTween.color(modBgOverlay, tweenTime, modBgOverlay.color, FlxColor.WHITE, { ease: ease });
    FlxTween.tween(modBgAnim, { alpha: modBgAnim.visible ? 1 : 0 }, tweenTime, { ease: ease});
    FlxTween.tween(modBgIntroAnim, { alpha: 0 }, tweenTime, {
        ease: ease,
        onComplete: (_) -> {
            modBgIntroAnim.visible = false;
        }
    });

    modIcon.screenCenter();
    FlxTween.tween(modIcon.scale, { x: originalIconScaleX, y: originalIconScaleY }, tweenTime, {
        ease: ease,
        onComplete: (_) -> {
            modIcon.scale.set(originalIconScaleX, originalIconScaleY);
            acceptingInput = true;
            updateSelection();
            modIcon.updateHitbox();
            modIcon.screenCenter();
        }
    });
}

function changeSelectionAnimated(change:Int) {
    acceptingInput = false;

    selection += change;
    if (selection < 0) selection = mods.length - 1;
    if (selection >= mods.length) selection = 0;

    FlxG.sound.play(Paths.sound("switch"));

    var direction = change > 0 ? -1 : 1;
    var moveDistance = FlxG.width * 0.5;

    updateSelection();

    var targetIconX = modIcon.x;
    var targetIconY = modIcon.y;
    var targetOverlayX = modBgOverlay.x;
    var targetOverlayY = modBgOverlay.y;
    var targetAnimX = modBgAnim.x;
    var targetAnimY = modBgAnim.y;

    modIcon.x = targetIconX - direction * moveDistance;
    modIcon.y = targetIconY;
    modBgOverlay.x = targetOverlayX - direction * moveDistance;
    modBgOverlay.y = targetOverlayY;
    modBgAnim.x = targetAnimX - direction * moveDistance;
    modBgAnim.y = targetAnimY;

    FlxTween.tween(modIcon, { x: targetIconX }, 0.25, { ease: FlxEase.quadOut });
    FlxTween.tween(modBgOverlay, { x: targetOverlayX }, 0.25, {
        ease: FlxEase.quadOut,
        onComplete: function() acceptingInput = true
    });
    FlxTween.tween(modBgAnim, { x: targetAnimX }, 0.25, { ease: FlxEase.quadOut });
}

function updateSelection() {
    var entry:String = mods[selection];
    var selectedMod = getSelectedMod();
    modNameText.text = entry == DISABLE_MODS_ENTRY ? "Disable Mods" : getModDisplayName(selectedMod);
    loadModIcon(selectedMod);
    loadModBg(selectedMod);
}

function getModDisplayName(modName:String):String {
    if (Options.legacyModMenuNames) return modName;
    try {
        var conf:Dynamic = ModsFolder.getModConfig(modName);
        var common:Dynamic = conf != null && conf.exists("Common") ? conf.get("Common") : null;
        var configuredName:String = common != null && common.exists("NAME") ? common.get("NAME") : modName;
        return configuredName == null || configuredName == "" || configuredName == "YOUR MOD NAME HERE" ? modName : configuredName;
    } catch (e:Dynamic) {
        trace('[Modlauncher] Could not read display name for "$modName": $e');
        return modName;
    }
}

function getLoopPrefixFromFrameName(frameName:String):String {
    var prefix = frameName;

    while (prefix.length > 1) {
        var lastChar = prefix.charAt(prefix.length - 1);
        var isDigit = lastChar >= "0" && lastChar <= "9";

        if (!isDigit && lastChar != " " && lastChar != "_" && lastChar != "-") {
            break;
        }

        prefix = prefix.substr(0, prefix.length - 1);
    }

    return prefix.length > 0 ? prefix : frameName;
}

function setupBgSprite(sprite:FlxSprite) {
    if (sprite == null || middleBar == null) return;

    var bounds = getIntroOverlayBounds();
    sprite.clipRect = null;
    sprite.setGraphicSize(Std.int(bounds.width), Std.int(bounds.height));
    sprite.updateHitbox();
    sprite.setPosition(bounds.x, bounds.y);
}

function clearAnimatedBgSprite(sprite:FlxSprite) {
    sprite.visible = false;
    sprite.alpha = 0;
    sprite.animation.destroyAnimations();
}

function loadAnimatedBgSprite(sprite:FlxSprite, basePaths:Array<String>):Bool {
    clearAnimatedBgSprite(sprite);

    for (basePath in basePaths) {
        var animImagePath = basePath + '.png';
        var animXmlPath = basePath + '.xml';

        if (!FileSystem.exists(animImagePath) || !FileSystem.exists(animXmlPath)) {
            continue;
        }

        sprite.frames = FlxAtlasFrames.fromSparrow(BitmapData.fromFile(animImagePath), File.getContent(animXmlPath));

        var frameNames:Array<String> = [];
        for (frame in sprite.frames.frames) {
            if (frame.name != null) {
                frameNames.push(frame.name);
            }
        }

        if (frameNames.length > 0) {
            var animPrefix = getLoopPrefixFromFrameName(frameNames[0]);
            sprite.animation.addByPrefix("loop", animPrefix, 18, true);
            sprite.animation.play("loop", true);
            sprite.visible = true;
            sprite.alpha = 1;
            setupBgSprite(sprite);
            return true;
        }
    }

    return false;
}

function showIntroAnimatedBg(modName:String) {
    if (!modBgAnim.visible) {
        clearAnimatedBgSprite(modBgIntroAnim);
        return;
    }

    modBgAnim.visible = false;
    modBgAnim.alpha = 0;
    loadAnimatedBgSprite(modBgIntroAnim, ['mods/' + modName + '/meta/bg-anim-intro', 'mods/' + modName + '/bg-anim-intro']);
}

function loadModIcon(modName:String) {
    var sizeX = 200;
    var sizeY = 200;
    introDelay = 0.3;
    hasIcon = true;

    var isMain = false;
    var isNoIcon = false;

    if (modName != null) {
        var infoPath = 'mods/' + modName + '/meta/info.json';
        if (FileSystem.exists(infoPath)) {
            var data = Json.parse(File.getContent(infoPath));
            if (data.iconSize != null) {
                sizeX = data.iconSize.x;
                sizeY = data.iconSize.y;
            }
            if (data.introDelay != null)
                introDelay = data.introDelay;
        }
    }

    switch (modName) {
        case null:
            try {
                modIcon.loadGraphic(Paths.image("main"));
            } catch (e:Dynamic) {
                modIcon.makeGraphic(200, 200, FlxColor.GRAY);
            }
            isMain = true;
        default:
            var loaded = false;
            for (p in ['mods/' + modName + '/meta/icon.png', 'mods/' + modName + '/icon.png']) {
                if (FileSystem.exists(p)) {
                    modIcon.loadGraphic(BitmapData.fromFile(p));
                    loaded = true;
                    break;
                }
            }
            if (!loaded) {
                try {
                    modIcon.loadGraphic(Paths.image("no-icon"));
                } catch (e:Dynamic) {
                    trace("[Modlauncher] Failed to load no-icon.png, using empty graphic");
                    modIcon.makeGraphic(200, 200, FlxColor.TRANSPARENT);
                }
                hasIcon = false;
                isNoIcon = true;
            }
    }

    modIcon.offset.set(0, 0);
    modIcon.setGraphicSize(sizeX, sizeY);
    modIcon.updateHitbox();
    modIcon.screenCenter();

    originalIconScaleX = modIcon.scale.x;
    originalIconScaleY = modIcon.scale.y;
}

function preloadBgScripts() {
    bgScriptPrograms = new StringMap();
    for (mod in mods) {
        if (mod == null || mod == DISABLE_MODS_ENTRY) continue;
        var modPath = 'mods/' + mod + '/meta/bg.hxs';
        var path = FileSystem.exists(modPath) ? modPath : DEFAULT_BG_SCRIPT_PATH;
        try {
            if (!FileSystem.exists(path)) continue;
            var parser = new Parser();
            parser.allowJSON = true;
            parser.allowMetadata = true;
            parser.allowTypes = true;
            bgScriptPrograms.set(mod, {
                path: path,
                expr: parser.parseString(File.getContent(path), path)
            });
        } catch (e:Dynamic) {
            trace('[Modlauncher] bg preload failed (' + path + '): ' + e);
        }
    }
}

function safeLoadGraphic(sprite:FlxSprite, path:String):Bool {
    if (sprite == null || path == null) return false;
    try {
        if (!FileSystem.exists(path)) return false;
        sprite.loadGraphic(BitmapData.fromFile(path));
        return sprite.graphic != null;
    } catch (e:Dynamic) {
        trace('[Modlauncher] safeLoadGraphic failed (' + path + '): ' + e);
        return false;
    }
}

function createBgScript(path:String, ?modName:String):Dynamic {
    var program = modName != null ? bgScriptPrograms.get(modName) : null;
    var scriptPath:String = program != null ? program.path : path;
    if (scriptPath == null || (!FileSystem.exists(scriptPath) && program == null)) return null;

    var interp = new Interp();
    setBgScriptGlobals(interp, scriptPath, modName);
    var expr:Dynamic = program != null ? program.expr : null;
    if (expr == null) {
        var parser = new Parser();
        parser.allowJSON = true;
        parser.allowMetadata = true;
        parser.allowTypes = true;
        expr = parser.parseString(File.getContent(scriptPath), scriptPath);
    }

    interp.execute(expr);

    return {
        path: scriptPath,
        interp: interp,
        expr: expr
    };
}

function setBgScriptGlobals(interp:Interp, path:String, ?modName:String) {
    var overlayBounds = getIntroOverlayBounds();
    var parentBridge = {
        modName: modName,
        state: this,
        overlayBounds: overlayBounds,
        middleBar: middleBar,
        modBgOverlay: modBgOverlay,
        modBgAnim: modBgAnim,
        add: function(object:Dynamic) {
            return ownAndAdd(object);
        },
        insert: function(position:Int, object:Dynamic) {
            return ownAndInsert(object, position);
        },
        insertBehindOverlay: function(object:Dynamic) {
            return insertBehindOverlay(object);
        },
        remove: function(object:Dynamic, splice:Bool) {
            if (object == null) return null;
            try {
                return remove(object, splice == null ? true : splice);
            } catch (e:Dynamic) {
                trace('[Modlauncher] safe remove failed: ' + e);
                return null;
            }
        },
        safeLoadGraphic: function(sprite:FlxSprite, path:String):Bool {
            return safeLoadGraphic(sprite, path);
        },
        resolveAddonFile: function(relativePath:String) {
            return resolveAddonFile(relativePath);
        },
        resolveModFile: function(relativePath:String, ?name:String) {
            return resolveModFile(relativePath, name != null ? name : modName);
        },
        loadModShader: function(shaderName:String, ?name:String, ?glslVersion:String):Dynamic {
            return loadModShader(shaderName, name != null ? name : modName, glslVersion);
        },
        setupBgSprite: function(sprite:FlxSprite) {
            return setupBgSprite(sprite);
        },
        clearAnimatedBgSprite: function(sprite:FlxSprite) {
            return clearAnimatedBgSprite(sprite);
        },
        loadAnimatedBgSprite: function(sprite:FlxSprite, basePaths:Array<String>):Bool {
            return loadAnimatedBgSprite(sprite, basePaths);
        }
    };

    interp.variables.set("parent", parentBridge);
    interp.variables.set("modName", modName);
    interp.variables.set("scriptPath", path);
    interp.variables.set("resolveModFile", function(relativePath:String, ?name:String) {
        return resolveModFile(relativePath, name != null ? name : modName);
    });
    interp.variables.set("loadModShader", function(shaderName:String, ?name:String, ?glslVersion:String):Dynamic {
        return loadModShader(shaderName, name != null ? name : modName, glslVersion);
    });
    interp.variables.set("FlxG", FlxG);
    interp.variables.set("FlxSprite", FlxSprite);
    interp.variables.set("FlxColor", FlxColor);
    interp.variables.set("FlxTween", FlxTween);
    interp.variables.set("FlxEase", FlxEase);
    interp.variables.set("FlxTimer", FlxTimer);
    interp.variables.set("Paths", Paths);
    interp.variables.set("FileSystem", FileSystem);
    interp.variables.set("File", File);
    interp.variables.set("BitmapData", BitmapData);
    interp.variables.set("Sound", Sound);
    interp.variables.set("sys", {
        FileSystem: FileSystem,
        io: { File: File }
    });
    interp.variables.set("openfl", {
        display: { BitmapData: BitmapData },
        media: { Sound: Sound }
    });
    interp.variables.set("StringTools", StringTools);
    interp.variables.set("Math", Math);
    interp.variables.set("Std", Std);
    interp.variables.set("Reflect", Reflect);
}

function loadBgScript(path:String, ?modName:String) {
    if (!FileSystem.exists(path)) return null;

    try {
        var script = createBgScript(path, modName);
        trace('[Modlauncher] loaded bg script: ' + path);
        return script;
    } catch(e:Dynamic) {
        trace('[Modlauncher] bg script error (' + path + '): ' + e);
        return null;
    }
}

function hasBgScriptFunction(script:Dynamic, name:String):Bool {
    if (script == null || script.interp == null) return false;
    var value = script.interp.variables.get(name);
    return value != null && Reflect.isFunction(value);
}

function callBgScriptFunction(script:Dynamic, names:Array<String>, ?parameters:Array<Dynamic>, rethrowErrors:Bool = false):Bool {
    if (script == null || script.interp == null) return false;

    if (parameters == null) parameters = [];

    for (name in names) {
        var func = script.interp.variables.get(name);
        if (func != null && Reflect.isFunction(func)) {
            try {
                Reflect.callMethod(null, func, parameters);
                return true;
            } catch (e:Dynamic) {
                trace('[Modlauncher] bg script call failed (' + script.path + ' -> ' + name + '): ' + e);
                if (rethrowErrors) throw e;
                return false;
            }
        }
    }
    return false;
}

// === УЛУЧШЕННАЯ АСИНХРОННАЯ ОЧИСТКА СКРИПТОВ ===
function cleanupBgScript(?onComplete:Void->Void) {
    if (currentBgScript == null) {
        if (onComplete != null) onComplete();
        return;
    }

    isDestroyingBgScript = true;

    var scriptToDestroy = currentBgScript;
    currentBgScript = null;

    var destroyed = false;

    // Пытаемся вызвать destroy / ONDESTROY
    switch (hasBgScriptFunction(scriptToDestroy, 'destroy')) {
        case true:
            destroyed = callBgScriptFunction(scriptToDestroy, ['destroy']);
        case false:
            switch (hasBgScriptFunction(scriptToDestroy, 'ONDESTROY')) {
                case true: destroyed = callBgScriptFunction(scriptToDestroy, ['ONDESTROY']);
                case false:
            }
    }

    if (!destroyed) {
        trace('[Modlauncher] bg script had no destroy/ONDESTROY, forcing cleanup: ' + scriptToDestroy.path);
    }

    // Очистка
    scriptToDestroy = null;
    isDestroyingBgScript = false;

    if (onComplete != null) onComplete();
}

function loadModBg(modName:String) {
    wantedMod = modName;
    if (isDestroyingBgScript) return;

    cleanupBgScript(function() {
        var name = wantedMod;
        try {
            _loadModBgInternal(name);
        } catch (e:Dynamic) {
            trace('[Modlauncher] loadModBg crashed (' + name + '): ' + e);
            currentBgScript = null;
            try { loadModBgFallback(name); } catch (e2:Dynamic) {
                trace('[Modlauncher] bg fallback crashed: ' + e2);
            }
        }
        if (wantedMod != name)
            loadModBg(wantedMod);
    });
}

function ensureCurrentBg() {
    var hasArt = (modBgOverlay != null && modBgOverlay.visible && modBgOverlay.graphic != null)
        || (modBgAnim != null && modBgAnim.visible)
        || currentBgScript != null;
    if (!hasArt)
        loadModBg(getSelectedMod());
}

function _loadModBgInternal(modName:String) {
    clearScriptLayer();
    modBgOverlay.visible = false;
    modBgOverlay.alpha = 1.0;
    clearAnimatedBgSprite(modBgAnim);
    clearAnimatedBgSprite(modBgIntroAnim);
    modBgShadow.visible = false;
    modBgShadow.alpha = 0.1;

    switch (modName) {
        case null:
            modBgOverlay.visible = true;
            modBgOverlay.makeGraphic(Std.int(middleBar.width - 40), Std.int(middleBar.height - 40), FlxColor.fromRGB(240, 240, 245));
        default:
            var scriptPath:String = null;
            var customBgPath = 'mods/' + modName + '/meta/bg.hxs';

            switch (FileSystem.exists(customBgPath)) {
                case true:
                    scriptPath = customBgPath;
                case false:
                    switch (FileSystem.exists(DEFAULT_BG_SCRIPT_PATH)) {
                        case true: scriptPath = DEFAULT_BG_SCRIPT_PATH;
                        case false:
                    }
            }

            switch (scriptPath) {
                case null:
                    loadModBgFallback(modName);
                default:
                    var memberCount = members.length;
                    currentBgScript = loadBgScript(scriptPath, modName);
                    var createSucceeded = currentBgScript != null;

                    switch (createSucceeded) {
                        case true:
                            switch (hasBgScriptFunction(currentBgScript, 'create')) {
                                case true: createSucceeded = callBgScriptFunction(currentBgScript, ['create']);
                                case false:
                                    switch (hasBgScriptFunction(currentBgScript, 'ONCREATE')) {
                                        case true: createSucceeded = callBgScriptFunction(currentBgScript, ['ONCREATE'], [modName]);
                                        case false:
                                    }
                            }
                        case false:
                    }

                    if (!createSucceeded || (members.length == memberCount && !modBgOverlay.visible && !modBgAnim.visible)) {
                        trace('[Modlauncher] bg create produced no art, using fallback: ' + scriptPath);
                        currentBgScript = null;
                        loadModBgFallback(modName);
                    }
            }
    }

    var bgTarget = modBgAnim.visible ? modBgAnim : modBgOverlay;
    if (bgTarget != null && bgTarget.visible) {
        setupBgSprite(bgTarget);
    }

    modBgShadow.visible = true;
    modBgShadow.setGraphicSize(Std.int(middleBar.width + 65), Std.int(middleBar.height + 70));
    modBgShadow.updateHitbox();
    modBgShadow.x = middleBar.x - 32;
    modBgShadow.y = middleBar.y - 35;
    modBgShadow.alpha = 0.22;
    pinBackgroundLayers();
}

function loadModBgFallback(modName:String) {
    var loadedAnim = loadAnimatedBgSprite(modBgAnim, ['mods/' + modName + '/meta/bg-anim', 'mods/' + modName + '/bg-anim']);

    if (!loadedAnim) {
        var loaded = false;
        for (p in ['mods/' + modName + '/meta/bg.png', 'mods/' + modName + '/bg.png']) {
            if (safeLoadGraphic(modBgOverlay, p)) {
                modBgOverlay.visible = true;
                loaded = true;
                break;
            }
        }

        if (!loaded) {
            // Если нет bg.png — используем чистый цветной прямоугольник
            modBgOverlay.makeGraphic(
                Std.int(middleBar.width - 40),
                Std.int(middleBar.height - 40),
                FlxColor.fromRGB(245, 245, 250)
            );
            modBgOverlay.visible = true;
        }
    }

}

function playEnterSound(modName:String) {
    if (modName == null) return;

    var folderPath = 'mods/' + modName + '/meta/enter/';
    var defaultPath = 'mods/' + modName + '/meta/default.ogg';

    if (!FileSystem.exists(folderPath)) {
        if (FileSystem.exists(defaultPath)) {
            enterSound = FlxG.sound.play(Sound.fromFile(defaultPath));
        }
        return;
    }

    var soundFiles:Array<String> = [];
    
    for (file in FileSystem.readDirectory(folderPath)) {
        if (StringTools.endsWith(file, ".ogg")) {
            var name = file.substr(0, file.length - 4);
            if (Std.parseInt(name) != null)
                soundFiles.push(file);
        }
    }

    if (soundFiles.length == 0) {
        if (FileSystem.exists(defaultPath)) {
            enterSound = FlxG.sound.play(Sound.fromFile(defaultPath));
        }
        return;
    }

    var randomFile = soundFiles[FlxG.random.int(0, soundFiles.length - 1)];
    enterSound = FlxG.sound.play(Sound.fromFile(folderPath + randomFile));
}

function destroy() {
    if (transitionTween != null) {
        transitionTween.cancel();
        transitionTween = null;
    }
    if (parentMusicTween != null) {
        parentMusicTween.cancel();
        parentMusicTween = null;
    }

    restoreFramerate();

    if (subCam != null) {
        if (FlxG.cameras.list.contains(subCam))
            FlxG.cameras.remove(subCam);
        subCam = null;
    }

    if (menuMusic != null) {
        FlxTween.cancelTweensOf(menuMusic);
        menuMusic.stop();
        menuMusic.destroy();
        menuMusic = null;
    }

    if (safetyTimer != null) {
        safetyTimer.cancel();
        safetyTimer = null;
    }

    if (currentIntroScript != null) {
        callIntroScriptFunction(['cancel', 'ONCANCEL', 'DESTROY']);
        currentIntroScript = null;
    }

    clearScriptLayer();
    scrubLeakedLayers();
    cleanupBgScript();
    isDestroyingBgScript = false;
}

function loadAddonEntries() {
    addons = [];
    addonDisabled = [];
    var root = ModsFolder.addonsPath;
    if (root == null || !FileSystem.exists(root) || !FileSystem.isDirectory(root)) return;

    for (entry in FileSystem.readDirectory(root)) {
        var path = root + entry;
        var valid = FileSystem.isDirectory(path) || Flags.ALLOWED_ZIP_EXTENSIONS.contains(Path.extension(entry));
        if (!valid) continue;
        addons.push(entry);
        addonDisabled.push(Options.disabledAddons != null && Options.disabledAddons.contains(entry));
    }
}

function refreshAddonRows() {
    for (row in addonRows) {
        remove(row, true);
        row.destroy();
    }
    addonRows = [];

    var scale = getUiScale();
    var rowHeight = 42 * scale;
    var startY = FlxG.height * 0.34;
    for (i in 0...addons.length) {
        var displayName = Path.withoutExtension(addons[i]);
        if (StringTools.startsWith(displayName, "[LOW]") || StringTools.startsWith(displayName, "[HIGH]"))
            displayName = displayName.substr(displayName.indexOf("]") + 1);
        var row = new FlxText(0, startY + i * rowHeight, FlxG.width, "", Std.int(24 * scale));
        row.setFormat(Paths.font("jetbrains.ttf"), Std.int(24 * scale), FlxColor.BLACK, FlxTextAlign.CENTER);
        row.scrollFactor.set();
        addonRows.push(row);
        add(row);
    }
    updateAddonRows();
}

function updateAddonRows() {
    var scale = getUiScale();
    var rowHeight = 42 * scale;
    var firstVisible = Math.max(0, Math.min(addonSelection - Std.int(FlxG.height / rowHeight / 2), addons.length - Std.int(FlxG.height / rowHeight)));
    var visibleCount = Std.int(FlxG.height / rowHeight);
    var startY = FlxG.height * 0.34;

    for (i in 0...addonRows.length) {
        var marker = addonDisabled[i] ? "[ ]  " : "[X]  ";
        addonRows[i].text = marker + Path.withoutExtension(addons[i]);
        addonRows[i].alpha = i == addonSelection ? 1 : 0.58;
        addonRows[i].visible = inAddons && i >= firstVisible && i < firstVisible + visibleCount;
        addonRows[i].y = startY + (i - firstVisible) * rowHeight;
    }
}

function updateAddonControls() {
    var delta = (controls.DOWN_P ? 1 : 0) - (controls.UP_P ? 1 : 0) - FlxG.mouse.wheel;
    if (addons.length > 0 && delta != 0) {
        addonSelection = FlxMath.wrap(addonSelection + delta, 0, addons.length - 1);
        CoolUtil.playMenuSFX(SCROLL, 0.7);
        updateAddonRows();
    }

    if (addons.length == 0 || !controls.ACCEPT) return;
    addonDisabled[addonSelection] = !addonDisabled[addonSelection];
    updateAddonRows();
    CoolUtil.playMenuSFX(addonDisabled[addonSelection] ? UNCHECKED : CHECKED);
}

function toggleMenuMode() {
    inAddons = !inAddons;
    addonTitle.visible = inAddons;
    modIcon.visible = !inAddons;
    modNameText.visible = !inAddons;
    modBgOverlay.visible = !inAddons && modBgOverlay.graphic != null;
    modBgAnim.visible = !inAddons && modBgAnim.graphic != null;
    for (sprite in scriptLayer)
        if (sprite != null) sprite.visible = !inAddons;
    for (row in addonRows) {
        row.visible = inAddons;
    }
    updateAddonRows();
    CoolUtil.playMenuSFX(SCROLL, 0.7);
}

function commitAddonSelection() {
    var disabled:Array<String> = [];
    for (i in 0...addons.length)
        if (addonDisabled[i]) disabled.push(addons[i]);
    Options.disabledAddons = disabled;
}
