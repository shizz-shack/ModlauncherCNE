import funkin.backend.MusicBeatTransition;
import flixel.FlxG;
import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;
import flixel.sound.FlxSound;
import funkin.backend.ModState;
import openfl.display.BitmapData;
import openfl.system.Capabilities;

final DIRECTION_KEY:String = "__modlauncher_transition_direction__";
final MODLAUNCHER_TRANSITION_SCRIPT:String = 'data/transitions/transition.hx';
final DEFAULT_TRANSITION_SCRIPT_KEY:String = "__modlauncher_default_transition_script__";
static var prevGameBitmap:BitmapData = null;
static var transitionDuration:Float = 0.5;

public static var prevWidth:Int = 0;
public static var prevHeight:Int = 0;

var targetWidth:Int = 1280;
var targetHeight:Int = 720;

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
        var currentRes:String = FlxG.save.data.screenResolution;
        if (currentRes != null) {
            var parts:Array<String> = currentRes.split("x");
            if (parts.length == 2) {
                prevWidth = Std.parseInt(parts[0]);
                prevHeight = Std.parseInt(parts[1]);
            }
        }
        
        if (prevWidth <= 0) prevWidth = FlxG.width;
        if (prevHeight <= 0) prevHeight = FlxG.height;
        
        trace('[ModSwitchMenu] Saved previous resolution: ' + prevWidth + 'x' + prevHeight);

        applyResolution(targetWidth, targetHeight);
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

function applyResolution(w:Int, h:Int):Void {
    var resolutionString:String = w + "x" + h;

    FlxG.save.data.screenResolution = resolutionString;
    FlxG.save.data.lastWindowedResolution = resolutionString;

    if (FlxG.save.data.windowMode == null || FlxG.save.data.windowMode == "fullscreen") {
        FlxG.save.data.windowMode = "windowed";
        FlxG.save.data.fullscreen = false;
    }

    try {
        window.fullscreen = false;
        window.borderless = false;
        window.resize(w, h);
        window.x = Std.int((Capabilities.screenResolutionX - w) / 2);
        window.y = Std.int((Capabilities.screenResolutionY - h) / 2);
    } catch (e:Dynamic) {
        trace('[ModSwitchMenu] Failed to apply resolution: ' + e);
    }

    FlxG.initialWidth = w;
    FlxG.initialHeight = h;

    FlxG.save.flush();
}

function destroy()
{
    prevGameBitmap = null;
}