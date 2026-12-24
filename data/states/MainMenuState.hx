function onOpenSubState(event) {
    var requested = event != null ? event.substate : null;
    var requestedClass = requested != null ? Type.getClassName(Type.getClass(requested)) : "";
    if (requestedClass == "funkin.menus.ModSwitchMenu")
        event.substate = new ModSubState("Modlauncher");
}
