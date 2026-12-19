/// Loads a full desktop UI and modal dialogs from JSON and wires pull-based
/// versioned models.
/// Run: dub run --compiler=ldc2 --config=json_app
import dvisiotui;
import std.array : join;
import std.file : exists, thisExePath;
import std.format : format;
import std.path : buildPath, dirName;

private string resolveUiPath(string[] args)
{
  if (args.length > 1)
    return args[1];
  if ("examples/json_app.json".exists)
    return "examples/json_app.json";
  auto near = buildPath(dirName(thisExePath()), "examples", "json_app.json");
  if (near.exists)
    return near;
  return "examples/json_app.json";
}

void main(string[] args)
{
  // Pre-bind one model in code to demonstrate hybrid wiring; all other models
  // are created from JSON defaults and retrieved by name.
  auto statusInfo = new TextModel("Ready ");
  UiBindings bindings;
  bindings.bind("statusInfo", statusInfo);

  auto ui = loadUiFile(resolveUiPath(args), bindings);

  auto app = new App;
  scope (exit)
    app.close();
  ui.applyTo(app);

  // Retrieve JSON-declared models by name.
  auto project = ui.textModel("project");
  auto mode = ui.choiceModel("mode");
  auto runTests = ui.boolModel("runTests");
  auto verbose = ui.boolModel("verbose");
  auto strip = ui.boolModel("strip");
  auto presets = ui.listModel("presets");
  auto progress = ui.progressModel("progress");
  auto summary = ui.textModel("summary");
  auto endpoint = ui.textModel("endpoint");
  auto token = ui.textModel("token");
  auto dryRun = ui.boolModel("dryRun");
  auto runAction = ui.actionModel("runAction");

  immutable cmdRun = ui.id("run");
  immutable cmdReset = ui.id("reset");
  immutable cmdSettings = ui.id("settings");
  immutable cmdPreset = ui.id("applyPreset");
  immutable cmdAbout = ui.id("about");
  immutable cmdQuit = ui.id("quit");

  bool running;
  auto wProject = watch(project);
  auto wMode = watch(mode);
  auto wTests = watch(runTests);
  auto wVerbose = watch(verbose);
  auto wStrip = watch(strip);
  auto wEndpoint = watch(endpoint);
  auto wToken = watch(token);
  auto wDry = watch(dryRun);
  auto wRun = watch(runAction);

  void applyPreset(int idx)
  {
    switch (idx)
    {
    case 0: // Fast Debug
      mode.selected = 0;
      runTests.value = false;
      verbose.value = false;
      strip.value = false;
      break;
    case 1: // Standard Dev
      mode.selected = 1;
      runTests.value = true;
      verbose.value = false;
      strip.value = false;
      break;
    case 2: // Release Build
      mode.selected = 2;
      runTests.value = true;
      verbose.value = false;
      strip.value = true;
      break;
    case 3: // Minimal Strip
      mode.selected = 2;
      runTests.value = false;
      verbose.value = false;
      strip.value = true;
      break;
    default:
      break;
    }
    statusInfo.text = "Preset: " ~ presets.current ~ " ";
  }

  void refreshSummary()
  {
    string[] opts;
    if (runTests.value)
      opts ~= "tests";
    if (verbose.value)
      opts ~= "verbose";
    if (strip.value)
      opts ~= "strip";
    immutable modeNames = ["Debug", "RelWithDebInfo", "Release"];
    immutable mname = mode.selected >= 0 && mode.selected < modeNames.length
      ? modeNames[mode.selected] : "?";
    summary.text = format(
        "Project:  %s\nMode:     %s\nOptions:  %s\n"
        ~ "Endpoint: %s\nToken:    %d chars (%s)\nRuns:     %d",
        project.text, mname, opts.length ? opts.join(", ") : "none",
        endpoint.text, token.text.length,
        dryRun.value ? "dry-run" : "live", runAction.count);
  }

  Event ev;
  do
  {
    bool dirty = wProject.changed() | wMode.changed() | wTests.changed()
      | wVerbose.changed() | wStrip.changed() | wEndpoint.changed()
      | wToken.changed() | wDry.changed() | wRun.changed();
    if (dirty)
      refreshSummary();

    if (ev.type == Event.Type.key && ev.key.isChar('x', Mod.alt))
      break;

    if (ev.type == Event.Type.timer && running)
    {
      immutable next = progress.value + 0.08;
      if (next >= 1.0)
      {
        progress.value = 1.0;
        progress.label = "Done!";
        running = false;
        statusInfo.text = "Build finished ";
      }
      else
      {
        progress.value = next;
        progress.label = "";
      }
    }

    if (ev.type != Event.Type.activated)
      continue;

    if (ev.id == cmdQuit)
      break;
    else if (ev.id == cmdRun)
    {
      running = true;
      progress.value = 0.0;
      progress.label = "";
      statusInfo.text = "Building... ";
    }
    else if (ev.id == cmdReset)
    {
      running = false;
      project.text = "dvisiotui-demo";
      applyPreset(1);
      progress.value = 0.0;
      progress.label = "Idle";
      statusInfo.text = "Reset defaults ";
    }
    else if (ev.id == cmdPreset)
      applyPreset(presets.selected);
    else if (ev.id == cmdSettings)
    {
      // Open a named modal dialog from JSON with local copies on Cancel.
      auto epCopy = new TextModel(endpoint.text);
      auto tkCopy = new TextModel(token.text);
      auto drCopy = new BoolModel(dryRun.value);
      UiBindings dlgBind;
      dlgBind.bind("endpoint", epCopy);
      dlgBind.bind("token", tkCopy);
      dlgBind.bind("dryRun", drCopy);
      auto dlg = ui.buildDialog("settings", dlgBind);
      if (app.runModal(dlg) == Id.ok)
      {
        endpoint.text = epCopy.text;
        token.text = tkCopy.text;
        dryRun.value = drCopy.value;
        statusInfo.text = "Settings saved ";
      }
    }
    else if (ev.id == cmdAbout)
      app.runModal(ui.buildDialog("about"));
  }
  while (app.poll(ev, running ? 80 : 250));
}
