/// Interactive preview tool for dvisiotui JSON UI descriptions.
/// Run: dub run --compiler=ldc2 --config=ui_preview -- [file.json]
import dvisiotui;
import std.algorithm : min, startsWith;
import std.datetime : SysTime;
import std.file : exists, getcwd, timeLastModified;
import std.format : format;
import std.path : baseName, dirName;
import std.stdio : writeln;
import std.string : replace;

private enum : int
{
  pvOpen = 900_001,
  pvReload,
  pvToggleWatch,
  pvExit,
  pvInspector,
  pvDialogs,
  pvReopenDialog,
  pvRawMode,
  pvCycleTheme,
  pvThemeBase = 900_100,
  pvShortcuts = 900_200,
  pvAbout,
  pvPickList = 900_300
}

private string clip(string s, size_t maxLen = 32)
{
  auto flat = s.replace("\n", "\\n").replace("\r", "");
  if (flat.length <= maxLen)
    return flat;
  return flat[0 .. maxLen - 3] ~ "...";
}

private string formatModel(Model m)
{
  if (auto t = cast(TextModel) m)
    return format("Text v%d = \"%s\"", t.version_, clip(t.text));
  if (auto b = cast(BoolModel) m)
    return format("Bool v%d = %s", b.version_, b.value ? "true" : "false");
  if (auto c = cast(ChoiceModel) m)
    return format("Choice v%d = %d", c.version_, c.selected);
  if (auto l = cast(ListModel) m)
    return format("List v%d = [%d/%d] \"%s\"",
        l.version_, l.length ? l.selected + 1 : 0, l.length,
        clip(l.current, 18));
  if (auto p = cast(ProgressModel) m)
    return format("Prog v%d = %d%% %s", p.version_,
        cast(int)(p.value * 100 + 0.5),
        p.label.length ? "(" ~ clip(p.label, 14) ~ ")" : "");
  if (auto a = cast(ActionModel) m)
    return format("Action v%d = count %d", a.version_, a.count);
  return format("Model v%d", m.version_);
}

private string kindName(UiDocument.Kind k)
{
  final switch (k)
  {
  case UiDocument.Kind.widget:
    return "widget";
  case UiDocument.Kind.dialog:
    return "dialog";
  case UiDocument.Kind.desktop:
    return "desktop";
  }
}

private void printUsage()
{
  writeln("Usage: ui_preview [options] [file.json]");
  writeln("Options:");
  writeln("  --theme=<name>   Initial theme"
      ~ " (turboVision, ascii, mono, midnight, gruvbox, catppuccin, nord,"
      ~ " solarized, amber)");
  writeln("  --no-watch       Disable automatic reload on file modification");
  writeln("  -h, --help       Show this help");
}

void main(string[] args)
{
  string filePath;
  bool autoReload = true;
  bool themePinned = false;
  Theme startTheme = turboVision();

  foreach (a; args[1 .. $])
  {
    if (a == "-h" || a == "--help")
    {
      printUsage();
      return;
    }
    else if (a == "--no-watch")
      autoReload = false;
    else if (a.startsWith("--theme="))
    {
      auto name = a[8 .. $];
      if (!themeByName(name, startTheme))
      {
        writeln("Unknown theme: ", name);
        return;
      }
      themePinned = true;
    }
    else if (filePath.length == 0)
      filePath = a;
  }

  auto themes = builtinThemes();
  size_t themeIdx = 0;
  foreach (i, t; themes)
    if (t.name == startTheme.name)
      themeIdx = i;

  auto app = new App(null, themes[themeIdx]);
  scope (exit)
    app.close();

  UiDocument doc;
  string loadError;
  bool hasMtime;
  SysTime lastMtime;
  bool showInspector = false;
  bool rawMode = false;
  string lastEventStr;
  string[] eventLog;
  uint[string] seenVersions;
  int reloadCount = 0;

  auto statusInfo = new TextModel;
  auto inspectorText = new TextModel;
  auto inspectorArea = new TextArea(inspectorText);
  inspectorArea.readOnly = true;
  auto inspectorPane = new Pane("Inspector (F2)", inspectorArea);
  auto dlgStatusText = new TextModel;

  MenuBar buildChromeMenu()
  {
    MenuItem[] themeItems;
    immutable hot = [
      "~T~urbo Vision", "Turbo Vision (~A~SCII)", "~M~onochrome", "Mi~d~night",
      "~G~ruvbox Dark", "~C~atppuccin Mocha", "~N~ord", "~S~olarized Light",
      "Am~b~er CRT"
    ];
    foreach (i, t; themes)
    {
      auto lbl = i < hot.length ? hot[i] : t.name;
      themeItems ~= MenuItem(lbl, pvThemeBase + cast(int) i);
    }
    return new MenuBar([
      Menu("~F~ile", [
        MenuItem("~O~pen JSON...", pvOpen, "F3"),
        MenuItem("~R~eload", pvReload, "F5"),
        MenuItem(autoReload ? "Auto-re~l~oad [x]" : "Auto-re~l~oad [ ]",
          pvToggleWatch),
        MenuItem.sep(),
        MenuItem("E~x~it", pvExit, "Alt+X")
      ]),
      Menu("~P~review", [
        MenuItem(showInspector ? "Hide ~I~nspector" : "Show ~I~nspector",
          pvInspector, "F2"),
        MenuItem("Launch ~D~ialog...", pvDialogs, "F7"),
        MenuItem("Re-open ~M~odal", pvReopenDialog, "F8"),
        MenuItem.sep(),
        MenuItem("Toggle ~R~aw Chrome", pvRawMode, "F12")
      ]),
      Menu("~T~heme", themeItems),
      Menu("~H~elp", [
        MenuItem("~S~hortcuts", pvShortcuts),
        MenuItem("~A~bout", pvAbout)
      ])
    ]);
  }

  StatusBar buildChromeStatus()
  {
    auto sb = new StatusBar([
      StatusItem("~F2~ Inspect", Key.f2, pvInspector),
      StatusItem("~F3~ Open", Key.f3, pvOpen),
      StatusItem("~F4~ Theme", Key.f4, pvCycleTheme),
      StatusItem("~F5~ Reload", Key.f5, pvReload),
      StatusItem("~F7~ Dialogs", Key.f7, pvDialogs),
      StatusItem("~F10~ Menu", Key.none, 0)
    ]);
    sb.info = statusInfo;
    return sb;
  }

  void pushEvent(string line)
  {
    lastEventStr = line;
    eventLog ~= line;
    if (eventLog.length > 12)
      eventLog = eventLog[$ - 12 .. $];
  }

  void updateStatusInfo()
  {
    string f = filePath.length ? baseName(filePath) : "(none)";
    string w = autoReload ? "W" : "-";
    string ev = lastEventStr.length ? " | " ~ clip(lastEventStr, 22) : "";
    statusInfo.text = format("%s [%s] %s%s ", f, w, themes[themeIdx].name, ev);
  }

  void updateInspector()
  {
    string s;
    s ~= format("File:   %s\n", filePath.length ? filePath : "(none)");
    s ~= format("Theme:  %s\n", themes[themeIdx].name);
    s ~= format("Watch:  %s (reloads: %d)\n",
        autoReload ? "on" : "off", reloadCount);
    if (loadError.length)
    {
      s ~= "\nERROR:\n" ~ loadError ~ "\n";
      inspectorText.text = s;
      return;
    }
    if (doc is null)
    {
      s ~= "\nPress F3 to open a JSON file.\n";
      inspectorText.text = s;
      return;
    }
    s ~= format("Kind:   %s\n", kindName(doc.kind));
    if (doc.kind == UiDocument.Kind.desktop
        && (doc.menu !is null || doc.status !is null))
      s ~= "Chrome: JSON menu/status (F12 raw)\n";

    auto mnames = doc.modelNames();
    s ~= format("\nModels (%d):\n", mnames.length);
    if (mnames.length == 0)
      s ~= "  (none)\n";
    foreach (mn; mnames)
    {
      auto m = doc.model(mn);
      s ~= format("  %s: %s\n", mn, formatModel(m));
      seenVersions[mn] = m.version_;
    }

    auto dnames = doc.dialogNames();
    if (dnames.length)
    {
      s ~= format("\nDialogs (%d, F7):\n", dnames.length);
      foreach (dn; dnames)
        s ~= "  " ~ dn ~ "\n";
    }

    auto wnames = doc.widgetNames();
    if (wnames.length)
    {
      s ~= format("\nNamed Widgets (%d):\n", wnames.length);
      foreach (wn; wnames)
        s ~= "  " ~ wn ~ "\n";
    }

    s ~= "\nRecent Events:\n";
    if (eventLog.length == 0)
      s ~= "  (none)\n";
    else
      foreach_reverse (line; eventLog)
        s ~= "  " ~ line ~ "\n";

    inspectorText.text = s;
  }

  Widget makePreviewBody()
  {
    if (loadError.length)
    {
      auto errModel = new TextModel(
          "Failed to load JSON UI:\n\n" ~ loadError
          ~ "\n\nFix the file and press F5 to reload"
          ~ (autoReload ? " (or save to auto-reload)." : "."));
      auto ta = new TextArea(errModel);
      ta.readOnly = true;
      return new Pane("JSON Error - "
          ~ (filePath.length ? baseName(filePath) : ""), ta);
    }
    if (doc is null)
    {
      return new Pane("dvisiotui JSON Preview", new Label(
          "No JSON UI loaded.\n\n"
          ~ "  F3         Open a JSON file\n"
          ~ "  F2         Toggle live model/event inspector\n"
          ~ "  F4         Cycle theme\n"
          ~ "  F5         Reload file (auto-reloads on save)\n"
          ~ "  F7         Launch a named dialog from JSON\n"
          ~ "  F12        Toggle raw JSON menu/status bar\n"
          ~ "  Alt+X      Exit"));
    }
    if (doc.kind == UiDocument.Kind.dialog)
    {
      auto box = vbox(1);
      box.add(new Label(dlgStatusText));
      box.add(new Button("Re-~o~pen Dialog (F8)", pvReopenDialog));
      return new Pane("Dialog Preview - " ~ baseName(filePath), box);
    }
    if (doc.root is null)
      return new Pane("Preview (empty root)", new Label("(no root widget)"));
    if (cast(Pane) doc.root !is null || cast(Split) doc.root !is null)
      return doc.root;
    return new Pane("Preview - " ~ baseName(filePath), doc.root);
  }

  void rebuildDesktop()
  {
    auto body_ = makePreviewBody();
    if (rawMode && doc !is null && loadError.length == 0
        && doc.kind == UiDocument.Kind.desktop)
    {
      app.desktop.menu = doc.menu;
      app.desktop.status = doc.status;
      app.desktop.root = body_;
    }
    else
    {
      rawMode = false;
      app.desktop.menu = buildChromeMenu();
      app.desktop.status = buildChromeStatus();
      app.desktop.root = showInspector
        ? cast(Widget) new Split(true, body_, inspectorPane, 0.68) : body_;
    }
    updateStatusInfo();
    updateInspector();
  }

  void showStandaloneDialog()
  {
    if (doc is null || doc.dialog is null || loadError.length)
      return;
    app.show(doc.dialog);
    if (doc.initialFocus.length)
      if (auto w = doc.widget(doc.initialFocus))
        app.ctx.focus(w);
  }

  void loadFile(string path, bool isReload)
  {
    filePath = path;
    loadError = "";
    seenVersions = null;
    if (app.desktop.modal !is null)
      app.closeDialog(Id.cancel);

    try
    {
      if (path.exists)
      {
        lastMtime = timeLastModified(path);
        hasMtime = true;
      }
      else
        hasMtime = false;
      doc = loadUiFile(path);
      if (isReload)
        reloadCount++;
      else
      {
        reloadCount = 0;
        eventLog = null;
        lastEventStr = "";
      }
      if (!themePinned && !isReload && doc.hasTheme)
      {
        foreach (i, t; themes)
          if (t.name == doc.theme.name)
          {
            themeIdx = i;
            app.theme = themes[themeIdx];
            break;
          }
      }
      dlgStatusText.text = format(
          "Loaded dialog \"%s\" from %s.\nPress F8 or click below to re-open.",
          doc.dialog !is null ? doc.dialog.title : "", baseName(path));
    }
    catch (Exception e)
    {
      doc = null;
      loadError = e.msg;
      rawMode = false;
    }

    rebuildDesktop();
    if (doc !is null && loadError.length == 0)
    {
      if (doc.kind == UiDocument.Kind.dialog)
        showStandaloneDialog();
      else if (doc.initialFocus.length)
        if (auto w = doc.widget(doc.initialFocus))
          app.ctx.focus(w);
    }
  }

  void setTheme(size_t idx)
  {
    themeIdx = idx % themes.length;
    themePinned = true;
    app.theme = themes[themeIdx];
    updateStatusInfo();
    updateInspector();
  }

  void launchNamedDialog()
  {
    if (doc is null || loadError.length)
      return;
    auto names = doc.dialogNames();
    if (names.length == 0)
    {
      app.messageBox("Dialogs", "No named dialogs in this JSON file.");
      return;
    }
    auto lm = new ListModel(names);
    auto lb = new ListBox(lm);
    lb.id = pvPickList;
    lb.prefWidth = 30;
    lb.prefHeight = min(10, cast(int) names.length + 1);
    auto box = vbox(0);
    box.add(new Label("Choose a ~d~ialog:", lb));
    box.add(lb, 1);
    auto picker = new Dialog("Named Dialogs", box);
    picker.addButton("~O~pen", Id.ok, true);
    picker.addButton("~C~ancel", Id.cancel);

    app.show(picker);
    app.ctx.focus(lb);
    bool picked = false;
    Event pev;
    while (!picker.done)
    {
      if (!app.poll(pev))
        return;
      if (pev.type == Event.Type.activated && pev.id == pvPickList)
      {
        picked = true;
        app.closeDialog(Id.ok);
      }
    }
    if (!picked && picker.result != Id.ok)
      return;
    auto chosen = lm.current;
    if (chosen.length == 0)
      return;
    try
    {
      auto dlg = doc.buildDialog(chosen);
      immutable res = app.runModal(dlg);
      auto rn = doc.idName(res);
      pushEvent(format("dialog(%s): %s(%d)", chosen,
          rn.length ? rn : "id", res));
    }
    catch (Exception e)
    {
      app.messageBox("Dialog Error", e.msg);
    }
    updateStatusInfo();
    updateInspector();
  }

  bool modelsChanged()
  {
    if (doc is null || loadError.length)
      return false;
    bool dirty = false;
    foreach (mn; doc.modelNames())
    {
      auto m = doc.model(mn);
      auto p = mn in seenVersions;
      if (p is null || *p != m.version_)
      {
        seenVersions[mn] = m.version_;
        dirty = true;
      }
    }
    return dirty;
  }

  if (filePath.length)
    loadFile(filePath, false);
  else
    rebuildDesktop();

  Event ev;
  while (app.poll(ev, 250))
  {
    if (ev.type == Event.Type.key && ev.key.isChar('x', Mod.alt))
      break;

    // F12 toggles Raw Desktop Mode even when JSON chrome is active.
    if (ev.type == Event.Type.key && ev.key.key == Key.f12)
    {
      if (doc !is null && loadError.length == 0
          && doc.kind == UiDocument.Kind.desktop)
      {
        rawMode = !rawMode;
        rebuildDesktop();
      }
      continue;
    }

    if (ev.type == Event.Type.key && ev.key.key == Key.f8 && !rawMode)
    {
      showStandaloneDialog();
      continue;
    }

    if (ev.type == Event.Type.timer)
    {
      if (autoReload && filePath.length && filePath.exists)
      {
        try
        {
          auto mt = timeLastModified(filePath);
          if (!hasMtime || mt != lastMtime)
            loadFile(filePath, true);
        }
        catch (Exception)
        {
        }
      }
      if (modelsChanged())
        updateInspector();
      continue;
    }

    if (ev.type == Event.Type.dialogClosed && doc !is null
        && doc.kind == UiDocument.Kind.dialog)
    {
      auto rn = doc.idName(ev.id);
      auto label = rn.length ? format("%s (%d)", rn, ev.id)
        : format("%d", ev.id);
      pushEvent("dialogClosed: " ~ label);
      dlgStatusText.text = format(
          "Dialog closed with result: %s\n\n"
          ~ "Press F8 or click below to re-open.",
          label);
      updateStatusInfo();
      updateInspector();
      continue;
    }

    if (modelsChanged())
      updateInspector();

    if (ev.type != Event.Type.activated)
      continue;

    if (ev.id == pvExit)
      break;
    else if (ev.id == pvOpen)
    {
      auto dir = filePath.length ? dirName(filePath) : getcwd();
      auto p = fileDialog(app, "Open JSON UI", dir, false, "", "*.json");
      if (p.length)
        loadFile(p, false);
    }
    else if (ev.id == pvReload)
    {
      if (filePath.length)
        loadFile(filePath, true);
    }
    else if (ev.id == pvToggleWatch)
    {
      autoReload = !autoReload;
      rebuildDesktop();
    }
    else if (ev.id == pvInspector)
    {
      showInspector = !showInspector;
      rebuildDesktop();
    }
    else if (ev.id == pvDialogs)
      launchNamedDialog();
    else if (ev.id == pvReopenDialog)
      showStandaloneDialog();
    else if (ev.id == pvRawMode)
    {
      if (doc !is null && loadError.length == 0
          && doc.kind == UiDocument.Kind.desktop)
      {
        rawMode = !rawMode;
        rebuildDesktop();
      }
      else
        app.messageBox("Raw Chrome",
            "Raw chrome mode applies to \"desktop\" JSON files.");
    }
    else if (ev.id == pvCycleTheme)
      setTheme(themeIdx + 1);
    else if (ev.id >= pvThemeBase
        && ev.id < pvThemeBase + cast(int) themes.length)
      setTheme(cast(size_t)(ev.id - pvThemeBase));
    else if (ev.id == pvShortcuts)
    {
      app.messageBox("Shortcuts",
          "F2   Toggle live model/event inspector\n"
          ~ "F3   Open JSON UI file\n"
          ~ "F4   Cycle built-in theme\n"
          ~ "F5   Reload JSON file\n"
          ~ "F7   Launch named dialog from JSON\n"
          ~ "F8   Re-open standalone dialog JSON\n"
          ~ "F12  Toggle raw JSON menu/status bar\n"
          ~ "Alt+X / Ctrl+C  Quit");
    }
    else if (ev.id == pvAbout)
    {
      app.messageBox("About ui_preview",
          "dvisiotui JSON UI Preview Tool\n\n"
          ~ "Load, inspect, and interact with\n"
          ~ "declarative JSON UI files live.");
    }
    else if (doc !is null)
    {
      // Event emitted by the previewed UI itself!
      auto nm = doc.idName(ev.id);
      pushEvent(nm.length ? format("activated: %s (%d)", nm, ev.id)
          : format("activated: %d", ev.id));
      updateStatusInfo();
      updateInspector();
    }
  }
}
