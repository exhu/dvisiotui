/// Ready-made dialogs built from the public widget API.
module dvisiotui.dialogs;

import dvisiotui.app, dvisiotui.ui.widget, dvisiotui.ui.layout,
  dvisiotui.ui.pane;
import dvisiotui.ui.widgets.basic, dvisiotui.ui.widgets.textinput,
  dvisiotui.ui.widgets.listbox;
import dvisiotui.model.models;
import std.algorithm : sort, endsWith;
import std.file, std.path, std.array : array;

// Not @safe: touches the file system.

private enum : int
{
  listId = 1000,
  okId = 1001
}

/// Modal file open/save dialog. Returns the chosen path, or "" if cancelled.
/// `filter` is a glob such as "*.d" (empty = everything).
string fileDialog(App app, string title, string startDir,
    bool save = false, string defaultName = "", string filter = "*")
{
  string cwd = buildNormalizedPath(
    absolutePath(startDir.length ? startDir : "."));
  if (!cwd.exists || !cwd.isDir)
    cwd = getcwd();
  auto pathM = new TextModel(cwd);
  auto nameM = new TextModel(defaultName);
  auto filterM = new TextModel(filter);
  auto listM = new ListModel;
  auto statusM = new TextModel;
  string confirmPath;
  string[] names;
  bool[] isDirs;

  void refresh()
  {
    string[] dirs, files;
    try
    {
      foreach (e; dirEntries(cwd, SpanMode.shallow))
      {
        auto n = baseName(e.name);
        bool d;
        try
        {
          d = e.isDir;
        }
        catch (Exception)
        {
        }
        if (d)
          dirs ~= n;
        else if (filterM.text.length == 0 || globMatch(n, filterM.text))
          files ~= n;
      }
    }
    catch (Exception)
    {
    }
    sort(dirs);
    sort(files);
    names = [".."] ~ dirs ~ files;
    isDirs.length = names.length;
    string[] shown;
    foreach (i, n; names)
    {
      isDirs[i] = i <= dirs.length;
      shown ~= isDirs[i] ? n ~ "/" : n;
    }
    listM.items = shown;
    listM.selected = 0;
    pathM.text = cwd;
  }

  bool go(string p)
  {
    auto np = buildNormalizedPath(absolutePath(p, cwd));
    if (np.exists && np.isDir)
    {
      cwd = np;
      refresh();
      return true;
    }
    return false;
  }

  refresh();

  auto pathIn = new TextInput(pathM);
  pathIn.prefWidth = 52;
  auto nameIn = new TextInput(nameM);
  auto filterIn = new TextInput(filterM);
  filterIn.prefWidth = 12;
  filterIn.weightX = 0;
  auto list = new ListBox(listM);
  list.id = listId;
  list.prefHeight = 12;
  auto body_ = vbox(0);
  body_.add(new Label("~D~irectory:", pathIn));
  body_.add(pathIn);
  auto fl = hbox(1);
  fl.add(new Label("~F~iles:", list));
  fl.add(new Spacer(0, 0, 1));
  fl.add(new Label("Fi~l~ter:", filterIn));
  fl.add(filterIn);
  body_.add(fl);
  body_.add(list, 1);
  body_.add(new Label("File ~n~ame:", nameIn));
  body_.add(nameIn);
  body_.add(new Label(statusM));

  auto d = new Dialog(title, body_);
  d.addButton(save ? "~S~ave" : "~O~pen", okId, true, false);
  d.addButton("Cancel", Id.cancel);
  app.show(d);
  // focus the file list for opening, name for saving
  app.ctx.focus(save ? cast(Widget) nameIn : cast(Widget) list);

  auto filterW = watch(filterM);
  filterW.changed();
  string result;
  Event ev;
  while (!d.done)
  {
    if (!app.poll(ev))
      return "";
    if (filterW.changed())
      refresh();
    if (ev.type != Event.Type.activated)
      continue;
    if (ev.id == listId)
    {
      immutable i = listM.selected;
      if (i < 0 || i >= names.length)
        continue;
      if (isDirs[i])
        go(names[i]);
      else
      {
        nameM.text = names[i];
        app.closeDialog(Id.ok);
        result = buildPath(cwd, names[i]);
      }
    }
    else if (ev.id == okId)
    {
      string target = nameM.text.length ? nameM.text : pathM.text;
      if (go(target))
      {
        nameM.text = "";
        continue;
      }
      auto full = buildNormalizedPath(absolutePath(target, cwd));
      if (!save && !full.exists)
      {
        statusM.text = "File not found: " ~ baseName(full);
        continue;
      }
      if (save && full.exists && confirmPath != full)
      {
        confirmPath = full;
        statusM.text = baseName(full)
          ~ " exists - press Save again to overwrite";
        continue;
      }
      result = full;
      app.closeDialog(Id.ok);
    }
  }
  return d.result == Id.ok ? result : "";
}
