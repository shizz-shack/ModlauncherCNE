import flixel.FlxG;

function update(elapsed:Float) {
    if (!FlxG.keys.justPressed.TAB) return;
    var current = FlxG.state;
    if (current == null || current.subState != null) return;
    // MainMenuState routes SWITCHMOD through onOpenSubState.
    if (Std.isOfType(current, MainMenuState)) return;

    openLauncher(current);
}

function openLauncher(state:Dynamic) {
    state.persistentUpdate = false;
    state.persistentDraw = true;
    state.openSubState(new ModSubState("Modlauncher"));
}
