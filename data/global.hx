import funkin.backend.MusicBeatTransition;
import flixel.FlxG;
import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;
import flixel.sound.FlxSound;
import funkin.backend.ModState;
import openfl.display.BitmapData;

final DIRECTION_KEY:String = "__modlauncher_transition_direction__";
final MODLAUNCHER_TRANSITION_SCRIPT:String = 'data/transitions/transition.hx';
final DEFAULT_TRANSITION_SCRIPT_KEY:String = "__modlauncher_default_transition_script__";
final PREVIOUS_RESOLUTION_KEY:String = "__modlauncher_previous_resolution__";
final PREVIOUS_WINDOW_SIZE_KEY:String = "__modlauncher_previous_window_size__";
static var prevGameBitmap:BitmapData = null;
static var transitionDuration:Float = 0.5;

public static var prevWidth:Int = 0;
public static var prevHeight:Int = 0;
public static var prevWindowWidth:Int = 0;
public static var prevWindowHeight:Int = 0;

function useModlauncherTransition()
{
    if (Reflect.field(FlxG.save.data, DEFAULT_TRANSITION_SCRIPT_KEY) == null && MusicBeatTransition.script != MODLAUNCHER_TRANSITION_SCRIPT)
    {
        Reflect.setField(FlxG.save.data, DEFAULT_TRANSITION_SCRIPT_KEY, MusicBeatTransition.script);
    }
    MusicBeatTransition.script = MODLAUNCHER_TRANSITION_SCRIPT;
}

function restoreDefaultTransition()
{
    var defaultScript = Reflect.field(FlxG.save.data, DEFAULT_TRANSITION_SCRIPT_KEY);
    MusicBeatTransition.script = defaultScript == null ? "" : Std.string(defaultScript);
    Reflect.deleteField(FlxG.save.data, DEFAULT_TRANSITION_SCRIPT_KEY);
}

function update()
{
    if (FlxG.keys.justPressed.TAB)
    {
        savePreviousWindowState();
        
        trace('[ModSwitchMenu] Saved previous resolution: ' + prevWidth + 'x' + prevHeight + ', window size: ' + prevWindowWidth + 'x' + prevWindowHeight);

        useModlauncherTransition();
        Reflect.setField(FlxG.save.data, DIRECTION_KEY, -1);
        var currentMusic = FlxG.sound.music;
        if (currentMusic != null)
        {
            trace('[Modlauncher] global TAB -> set direction=-1, switch to Modlauncher');
            currentMusic.volume = 1;
            currentMusic.pitch = 1;
            FlxTween.tween(currentMusic, {volume: 0, pitch: 0}, 2, {ease: FlxEase.circOut});
            new FlxTimer().start(0.5, function(timer:FlxTimer) {FlxG.sound.music.pause();});
            new FlxTimer().start(0.5, function(timer:FlxTimer) {FlxG.switchState(new ModState("Modlauncher"));});
        }
    }
}

function savePreviousWindowState():Void {
    var currentRes:String = FlxG.save.data.screenResolution;
    var savedResolution = parseResolution(currentRes);

    if (savedResolution != null) {
        prevWidth = savedResolution[0];
        prevHeight = savedResolution[1];
    }

    if (prevWidth <= 0) prevWidth = FlxG.width;
    if (prevHeight <= 0) prevHeight = FlxG.height;

    var windowSize = getCurrentWindowSize();
    if (windowSize != null) {
        prevWindowWidth = windowSize[0];
        prevWindowHeight = windowSize[1];
    }

    if (prevWindowWidth <= 0) prevWindowWidth = prevWidth;
    if (prevWindowHeight <= 0) prevWindowHeight = prevHeight;

    Reflect.setField(FlxG.save.data, PREVIOUS_RESOLUTION_KEY, prevWidth + "x" + prevHeight);
    Reflect.setField(FlxG.save.data, PREVIOUS_WINDOW_SIZE_KEY, prevWindowWidth + "x" + prevWindowHeight);
    FlxG.save.flush();
}

function parseResolution(value:String):Array<Int> {
    if (value == null) return null;

    var parts:Array<String> = value.split("x");
    if (parts.length != 2) return null;

    var w = Std.parseInt(parts[0]);
    var h = Std.parseInt(parts[1]);
    if (w == null || h == null || w <= 0 || h <= 0) return null;

    return [w, h];
}

function getCurrentWindowSize():Array<Int> {
    var w:Int = 0;
    var h:Int = 0;

    try {
        w = Std.int(window.width);
        h = Std.int(window.height);
    } catch (e:Dynamic) {}

    if (w <= 0 || h <= 0) {
        try {
            w = Std.int(FlxG.stage.stageWidth);
            h = Std.int(FlxG.stage.stageHeight);
        } catch (e:Dynamic) {}
    }

    if (w <= 0 || h <= 0) return null;
    return [w, h];
}

function destroy()
{
    prevGameBitmap = null;
}
