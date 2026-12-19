/// Optional declarative UI construction from JSON with pull-based model wiring.
module dvisiotui.ui.json;

import dvisiotui.app;
import dvisiotui.input.keys;
import dvisiotui.model.models;
import dvisiotui.theme.builtin;
import dvisiotui.theme.theme;
import dvisiotui.ui.layout;
import dvisiotui.ui.pane;
import dvisiotui.ui.widget;
import dvisiotui.ui.widgets.basic;
import dvisiotui.ui.widgets.listbox;
import dvisiotui.ui.widgets.menubar;
import dvisiotui.ui.widgets.textarea;
import dvisiotui.ui.widgets.textinput;
import std.algorithm : max, min, sort;
import std.conv : to;
import std.format : format;
import std.json;
import std.uni : toLower;

@safe:

/// Thrown when a JSON UI description cannot be parsed or validated.
final class UiBuildException : Exception
{
  this(string msg, string file = __FILE__, size_t line = __LINE__)
  {
    super(msg, file, line);
  }
}

/// Optional pre-bound models and symbolic command IDs passed to the loader.
struct UiBindings
{
  Model[string] models;
  int[string] ids;

  void bind(string name, Model m)
  {
    models[name] = m;
  }

  void bindId(string name, int id)
  {
    ids[name] = id;
  }
}

/// Result of parsing a JSON UI description: constructed widgets, models,
/// symbolic IDs, and validated named dialog templates.
final class UiDocument
{
  enum Kind : ubyte
  {
    widget,
    dialog,
    desktop
  }

  Kind kind;
  Widget root;
  MenuBar menu;
  StatusBar status;
  Dialog dialog;
  bool hasTheme;
  Theme theme;
  string initialFocus;

  private Model[string] models_;
  private Widget[string] widgets_;
  private int[string] ids_;
  private string[int] idNames_;
  private JSONValue[string] dialogTemplates_;
  private int nextAutoId_ = 1000;

  /// Apply this document to an App (theme, desktop root/menu/status or
  /// standalone modal dialog, and optional initial focus).
  void applyTo(App app)
  {
    if (hasTheme)
      app.theme = theme;
    final switch (kind)
    {
    case Kind.desktop:
      app.desktop.root = root;
      app.desktop.menu = menu;
      app.desktop.status = status;
      break;
    case Kind.dialog:
      if (dialog !is null)
        app.show(dialog);
      break;
    case Kind.widget:
      app.desktop.root = root;
      break;
    }
    if (initialFocus.length)
    {
      if (auto w = widget(initialFocus))
        app.ctx.focus(w);
    }
  }

  /// Return the named model, or null if not found.
  Model model(string name)
  {
    if (auto p = name in models_)
      return *p;
    return null;
  }

  /// Return a typed model by name; throws UiBuildException if missing or of
  /// another type.
  M modelAs(M : Model)(string name)
  {
    auto p = name in models_;
    if (p is null)
      throw new UiBuildException(format("unknown model \"%s\"", name));
    auto m = cast(M) *p;
    if (m is null)
      throw new UiBuildException(format(
          "model \"%s\" is %s, expected %s",
          name, modelTypeName(*p), M.stringof));
    return m;
  }

  TextModel textModel(string name)
  {
    return modelAs!TextModel(name);
  }

  BoolModel boolModel(string name)
  {
    return modelAs!BoolModel(name);
  }

  ChoiceModel choiceModel(string name)
  {
    return modelAs!ChoiceModel(name);
  }

  ListModel listModel(string name)
  {
    return modelAs!ListModel(name);
  }

  ProgressModel progressModel(string name)
  {
    return modelAs!ProgressModel(name);
  }

  ActionModel actionModel(string name)
  {
    return modelAs!ActionModel(name);
  }

  string[] modelNames() const
  {
    string[] r;
    foreach (k; models_.byKey())
      r ~= k;
    sort(r);
    return r;
  }

  /// Return the named widget, or null if not found.
  Widget widget(string name)
  {
    if (auto p = name in widgets_)
      return *p;
    return null;
  }

  /// Return a typed widget by name; throws UiBuildException if missing or of
  /// another type.
  T widget(T : Widget)(string name)
  {
    auto p = name in widgets_;
    if (p is null)
      throw new UiBuildException(format("unknown widget \"%s\"", name));
    auto w = cast(T) *p;
    if (w is null)
      throw new UiBuildException(format(
          "widget \"%s\" is not %s", name, T.stringof));
    return w;
  }

  string[] widgetNames() const
  {
    string[] r;
    foreach (k; widgets_.byKey())
      r ~= k;
    sort(r);
    return r;
  }

  /// Look up a symbolic command ID; throws UiBuildException if unknown.
  int id(string name) const
  {
    int val;
    if (!tryId(name, val))
      throw new UiBuildException(format("unknown command id \"%s\"", name));
    return val;
  }

  bool tryId(string name, out int value) const
  {
    if (auto p = name in ids_)
    {
      value = *p;
      return true;
    }
    return false;
  }

  /// Reverse lookup of a command ID to its symbolic name ("" if unnamed).
  string idName(int value) const
  {
    if (auto p = value in idNames_)
      return *p;
    return "";
  }

  string[] idNames() const
  {
    string[] r;
    foreach (k; ids_.byKey())
      r ~= k;
    sort(r);
    return r;
  }

  string[] dialogNames() const
  {
    string[] r;
    foreach (k; dialogTemplates_.byKey())
      r ~= k;
    sort(r);
    return r;
  }

  /// Instantiate a fresh Dialog from a named template in `"dialogs"`,
  /// sharing this document's models and symbolic IDs.
  Dialog buildDialog(string name)
  {
    return buildDialog(name, UiBindings.init);
  }

  /// Instantiate a fresh Dialog from a named template in `"dialogs"`,
  /// overlaying `extraBindings` on top of this document's models and IDs.
  Dialog buildDialog(string name, UiBindings extraBindings)
  {
    auto p = name in dialogTemplates_;
    if (p is null)
      throw new UiBuildException(format("unknown dialog \"%s\"", name));
    Builder b;
    b.initFromDoc(this, extraBindings);
    auto d = b.buildDialogNode(*p, "$.dialogs." ~ name);
    b.resolveTargets();
    // Persist any newly allocated models/ids when no overrides masked them.
    foreach (k, v; b.models)
      if (k !in extraBindings.models && k !in models_)
        models_[k] = v;
    foreach (k, v; b.ids)
      if (k !in extraBindings.ids && k !in ids_)
        registerId(k, v);
    nextAutoId_ = max(nextAutoId_, b.nextAutoId);
    return d;
  }

  private void registerId(string name, int val)
  {
    ids_[name] = val;
    if (val !in idNames_)
      idNames_[val] = name;
  }
}

/// Parse JSON text into a constructed `UiDocument`.
UiDocument parseUi(string jsonText, UiBindings bindings = UiBindings.init)
{
  JSONValue j;
  try
  {
    j = parseJSON(jsonText);
  }
  catch (JSONException e)
  {
    throw new UiBuildException("invalid JSON: " ~ e.msg);
  }
  return buildUi(j, bindings);
}

/// Build a `UiDocument` from a parsed `JSONValue`.
UiDocument buildUi(JSONValue root, UiBindings bindings = UiBindings.init)
{
  Builder b;
  return b.buildDocument(root, bindings);
}

/// Read a JSON file from disk and construct a `UiDocument`.
UiDocument loadUiFile(string path, UiBindings bindings = UiBindings.init)
  @system
{
  import std.file : readText;

  string txt;
  try
  {
    txt = readText(path);
  }
  catch (Exception e)
  {
    throw new UiBuildException(format("cannot read \"%s\": %s", path, e.msg));
  }
  return parseUi(txt, bindings);
}

private string modelTypeName(const Model m)
{
  if (cast(const TextModel) m !is null)
    return "TextModel";
  if (cast(const BoolModel) m !is null)
    return "BoolModel";
  if (cast(const ChoiceModel) m !is null)
    return "ChoiceModel";
  if (cast(const ListModel) m !is null)
    return "ListModel";
  if (cast(const ProgressModel) m !is null)
    return "ProgressModel";
  if (cast(const ActionModel) m !is null)
    return "ActionModel";
  return "Model";
}

private struct PendingTarget
{
  Label label;
  string targetName;
  string path;
}

private struct Builder
{
  Model[string] models;
  bool[string] prebound;
  Widget[string] widgets;
  PendingTarget[] pendingTargets;
  int[string] ids;
  string[int] idNames;
  bool[int] usedIds;
  int nextAutoId = 1000;

  void initFresh(UiBindings bindings)
  {
    registerId("none", Id.none);
    registerId("ok", Id.ok);
    registerId("cancel", Id.cancel);
    registerId("yes", Id.yes);
    registerId("no", Id.no);
    registerId("close", Id.close);
    foreach (k, v; bindings.ids)
      registerId(k, v);
    foreach (k, m; bindings.models)
    {
      if (m !is null)
      {
        models[k] = m;
        prebound[k] = true;
      }
    }
  }

  void initFromDoc(UiDocument doc, UiBindings extra)
  {
    foreach (k, v; doc.ids_)
      registerId(k, v);
    foreach (k, v; doc.idNames_)
      idNames[k] = v;
    nextAutoId = doc.nextAutoId_;
    foreach (k, m; doc.models_)
    {
      models[k] = m;
      prebound[k] = true;
    }
    foreach (k, v; extra.ids)
      registerId(k, v);
    foreach (k, m; extra.models)
    {
      if (m !is null)
      {
        models[k] = m;
        prebound[k] = true;
      }
    }
  }

  void registerId(string name, int val)
  {
    ids[name] = val;
    usedIds[val] = true;
    if (val !in idNames)
      idNames[val] = name;
  }

  int allocId(string name)
  {
    if (auto p = name in ids)
      return *p;
    immutable lc = name.toLower();
    if (auto p = lc in ids)
      return *p;
    while (nextAutoId in usedIds)
      nextAutoId++;
    immutable v = nextAutoId++;
    registerId(name, v);
    return v;
  }

  UiDocument buildDocument(JSONValue j, UiBindings bindings)
  {
    initFresh(bindings);
    auto obj = reqObject(j, "$");
    auto doc = new UiDocument;

    if (auto p = "theme" in obj)
    {
      auto name = reqString(*p, "$.theme");
      if (!themeByName(name, doc.theme))
        fail("$.theme", format("unknown theme \"%s\"", name));
      doc.hasTheme = true;
    }
    if (auto p = "ids" in obj)
      parseIds(*p, "$.ids");
    if (auto p = "models" in obj)
      parseModels(*p, "$.models");

    string typeName;
    if (auto p = "type" in obj)
      typeName = reqString(*p, "$.type").toLower();
    else if ("root" in obj || "menu" in obj || "status" in obj
        || "dialogs" in obj)
      typeName = "desktop";
    else
      fail("$", "missing \"type\" (or desktop fields root/menu/status)");

    if (typeName == "desktop")
    {
      doc.kind = UiDocument.Kind.desktop;
      if (auto p = "menu" in obj)
        doc.menu = parseMenuBar(*p, "$.menu");
      if (auto p = "status" in obj)
        doc.status = parseStatusBar(*p, "$.status");
      if (auto p = "root" in obj)
        doc.root = buildWidget(*p, "$.root");
      if (auto p = "focus" in obj)
        doc.initialFocus = reqString(*p, "$.focus");
    }
    else if (typeName == "dialog")
    {
      doc.kind = UiDocument.Kind.dialog;
      doc.dialog = buildDialogNode(j, "$");
      doc.root = doc.dialog;
      if (auto p = "focus" in obj)
        doc.initialFocus = reqString(*p, "$.focus");
    }
    else
    {
      doc.kind = UiDocument.Kind.widget;
      doc.root = buildWidget(j, "$");
      if (auto p = "focus" in obj)
        doc.initialFocus = reqString(*p, "$.focus");
    }

    resolveTargets();
    if (doc.initialFocus.length && doc.initialFocus !in widgets)
      fail("$.focus", format("unknown focus widget \"%s\"", doc.initialFocus));

    // Validate any named dialog templates eagerly in isolated widget scopes.
    if (auto p = "dialogs" in obj)
    {
      auto dobj = reqObject(*p, "$.dialogs");
      foreach (dname, dj; dobj)
      {
        auto savedWidgets = widgets;
        auto savedTargets = pendingTargets;
        widgets = null;
        pendingTargets = null;
        auto dpath = "$.dialogs." ~ dname;
        buildDialogNode(dj, dpath);
        resolveTargets();
        if (dj.type == JSONType.object)
        {
          if (auto fp = "focus" in dj.objectNoRef)
          {
            auto fn = reqString(*fp, dpath ~ ".focus");
            if (fn !in widgets)
              fail(dpath ~ ".focus", format("unknown focus widget \"%s\"", fn));
          }
        }
        widgets = savedWidgets;
        pendingTargets = savedTargets;
        doc.dialogTemplates_[dname] = dj;
      }
    }

    doc.models_ = models;
    doc.widgets_ = widgets;
    doc.ids_ = ids;
    doc.idNames_ = idNames;
    doc.nextAutoId_ = nextAutoId;
    return doc;
  }

  void parseIds(JSONValue j, string path)
  {
    auto obj = reqObject(j, path);
    foreach (k, v; obj)
      registerId(k, reqInt(v, path ~ "." ~ k));
  }

  void parseModels(JSONValue j, string path)
  {
    auto obj = reqObject(j, path);
    foreach (name, spec; obj)
    {
      auto mpath = path ~ "." ~ name;
      auto mobj = reqObject(spec, mpath);
      auto t = reqString(reqField(mobj, "type", mpath), mpath ~ ".type")
        .toLower();
      bool created;
      switch (t)
      {
      case "text":
        auto m = getOrCreate!TextModel(name, mpath, created);
        if (created)
        {
          if (auto vp = "value" in mobj)
            m.text = reqString(*vp, mpath ~ ".value");
          else if (auto tp = "text" in mobj)
            m.text = reqString(*tp, mpath ~ ".text");
        }
        break;
      case "bool":
        auto m = getOrCreate!BoolModel(name, mpath, created);
        if (created)
          if (auto vp = "value" in mobj)
            m.value = reqBool(*vp, mpath ~ ".value");
        break;
      case "choice":
        auto m = getOrCreate!ChoiceModel(name, mpath, created);
        if (created)
        {
          if (auto sp = "selected" in mobj)
            m.selected = reqInt(*sp, mpath ~ ".selected");
          else if (auto vp = "value" in mobj)
            m.selected = reqInt(*vp, mpath ~ ".value");
        }
        break;
      case "list":
        auto m = getOrCreate!ListModel(name, mpath, created);
        if (created)
        {
          if (auto ip = "items" in mobj)
            m.items = reqStringArray(*ip, mpath ~ ".items");
          if (auto sp = "selected" in mobj)
            m.selected = reqInt(*sp, mpath ~ ".selected");
        }
        break;
      case "progress":
        auto m = getOrCreate!ProgressModel(name, mpath, created);
        if (created)
        {
          if (auto vp = "value" in mobj)
            m.value = reqDouble(*vp, mpath ~ ".value");
          if (auto lp = "label" in mobj)
            m.label = reqString(*lp, mpath ~ ".label");
        }
        break;
      case "action":
        getOrCreate!ActionModel(name, mpath, created);
        break;
      default:
        fail(mpath ~ ".type", format("unknown model type \"%s\"", t));
      }
    }
  }

  M getOrCreate(M : Model)(string name, string path, out bool created)
  {
    if (auto p = name in models)
    {
      auto m = cast(M) *p;
      if (m is null)
        fail(path, format("model \"%s\" already bound as %s, expected %s",
            name, modelTypeName(*p), M.stringof));
      created = false;
      return m;
    }
    auto m = new M;
    models[name] = m;
    created = true;
    return m;
  }

  MenuBar parseMenuBar(JSONValue j, string path)
  {
    auto arr = reqArray(j, path);
    Menu[] menus;
    foreach (i, mv; arr)
    {
      auto mp = format("%s[%d]", path, i);
      auto mo = reqObject(mv, mp);
      Menu menu;
      menu.title = reqString(reqField(mo, "title", mp), mp ~ ".title");
      if (auto ip = "items" in mo)
      {
        auto itemsArr = reqArray(*ip, mp ~ ".items");
        foreach (k, iv; itemsArr)
        {
          auto ipath = format("%s.items[%d]", mp, k);
          if (iv.type == JSONType.string)
          {
            if (iv.str == "---" || iv.str == "-")
            {
              menu.items ~= MenuItem.sep();
              continue;
            }
            fail(ipath, "expected menu item object or \"---\"");
          }
          auto io = reqObject(iv, ipath);
          if (optBool(io, "separator", false, ipath)
              || optBool(io, "sep", false, ipath))
          {
            menu.items ~= MenuItem.sep();
            continue;
          }
          MenuItem it;
          if (auto tp = "text" in io)
            it.text = reqString(*tp, ipath ~ ".text");
          else if (auto lp = "label" in io)
            it.text = reqString(*lp, ipath ~ ".label");
          else
            fail(ipath, "menu item missing \"text\"");
          it.id = optId(io, "id", Id.none, ipath);
          it.shortcut = optString(io, "shortcut", "", ipath);
          it.enabled = optBool(io, "enabled", true, ipath);
          menu.items ~= it;
        }
      }
      menus ~= menu;
    }
    return new MenuBar(menus);
  }

  StatusBar parseStatusBar(JSONValue j, string path)
  {
    JSONValue[] itemsArr;
    string infoModel;
    if (j.type == JSONType.array)
      itemsArr = j.arrayNoRef;
    else
    {
      auto obj = reqObject(j, path);
      if (auto ip = "items" in obj)
        itemsArr = reqArray(*ip, path ~ ".items");
      infoModel = optString(obj, "info", "", path);
    }
    StatusItem[] items;
    foreach (i, iv; itemsArr)
    {
      auto ipath = format("%s[%d]", path, i);
      auto io = reqObject(iv, ipath);
      StatusItem it;
      if (auto tp = "text" in io)
        it.text = reqString(*tp, ipath ~ ".text");
      else if (auto lp = "label" in io)
        it.text = reqString(*lp, ipath ~ ".label");
      else
        fail(ipath, "status item missing \"text\"");
      auto ks = optString(io, "key", "", ipath);
      if (ks.length)
        it.key = parseKey(ks, ipath ~ ".key");
      it.id = optId(io, "id", Id.none, ipath);
      items ~= it;
    }
    auto sb = new StatusBar(items);
    if (infoModel.length)
    {
      bool created;
      sb.info = getOrCreate!TextModel(infoModel, path ~ ".info", created);
    }
    return sb;
  }

  Dialog buildDialogNode(JSONValue j, string path)
  {
    auto obj = reqObject(j, path);
    if (auto tp = "type" in obj)
    {
      auto t = reqString(*tp, path ~ ".type").toLower();
      if (t != "dialog")
        fail(path ~ ".type", format("expected \"dialog\", got \"%s\"", t));
    }
    auto title = optString(obj, "title", "", path);
    Widget content;
    if (auto cp = "content" in obj)
      content = buildWidget(*cp, path ~ ".content");
    auto d = new Dialog(title, content);
    if (auto px = "padX" in obj)
      d.padX = reqInt(*px, path ~ ".padX");
    if (auto py = "padY" in obj)
      d.padY = reqInt(*py, path ~ ".padY");
    d.escCancels = optBool(obj, "escCancels", true, path);
    if (auto bp = "buttons" in obj)
    {
      auto barr = reqArray(*bp, path ~ ".buttons");
      foreach (i, bv; barr)
      {
        auto bpath = format("%s.buttons[%d]", path, i);
        auto bo = reqObject(bv, bpath);
        string lbl;
        if (auto lp = "label" in bo)
          lbl = reqString(*lp, bpath ~ ".label");
        else if (auto tp = "text" in bo)
          lbl = reqString(*tp, bpath ~ ".text");
        else
          fail(bpath, "dialog button missing \"label\"");
        immutable bid = optId(bo, "id", Id.none, bpath);
        immutable def = optBool(bo, "default",
            optBool(bo, "isDefault", false, bpath), bpath);
        immutable closes = optBool(bo, "closes", true, bpath);
        auto btn = d.addButton(lbl, bid, def, closes);
        if (auto ap = "action" in bo)
        {
          bool created;
          btn.action = getOrCreate!ActionModel(
              reqString(*ap, bpath ~ ".action"), bpath ~ ".action", created);
        }
        applyCommon(btn, bo, bpath, false);
      }
    }
    applyCommon(d, obj, path, false);
    return d;
  }

  Widget buildWidget(JSONValue j, string path)
  {
    auto obj = reqObject(j, path);
    auto t = reqString(reqField(obj, "type", path), path ~ ".type").toLower();
    Widget w;
    switch (t)
    {
    case "vbox":
    case "hbox":
      w = buildBox(t == "vbox", obj, path);
      break;
    case "grid":
      w = buildGrid(obj, path);
      break;
    case "spacer":
      w = buildSpacer(obj, path);
      break;
    case "pane":
      w = buildPane(obj, path);
      break;
    case "split":
      w = buildSplit(obj, path);
      break;
    case "dialog":
      return buildDialogNode(j, path);
    case "label":
      w = buildLabel(obj, path);
      break;
    case "separator":
      w = new Separator;
      break;
    case "button":
      w = buildButton(obj, path);
      break;
    case "checkbox":
      w = buildCheckbox(obj, path);
      break;
    case "radio":
    case "radiogroup":
      w = buildRadio(obj, path);
      break;
    case "progress":
    case "progressbar":
      w = buildProgress(obj, path);
      break;
    case "textinput":
      w = buildTextInput(obj, path);
      break;
    case "listbox":
      w = buildListBox(obj, path);
      break;
    case "textarea":
      w = buildTextArea(obj, path);
      break;
    default:
      fail(path ~ ".type", format("unknown widget type \"%s\"", t));
    }
    applyCommon(w, obj, path, true);
    return w;
  }

  Widget buildBox(bool vertical, JSONValue[string] obj, string path)
  {
    immutable gap = optInt(obj, "gap", vertical ? 0 : 1, path);
    auto box = new Box(vertical, gap);
    box.padX = optInt(obj, "padX", 0, path);
    box.padY = optInt(obj, "padY", 0, path);
    auto al = optString(obj, "align",
        optString(obj, "mainAlign", "", path), path);
    if (al.length)
      box.mainAlign = parseAlign(al, path ~ ".align");
    if (auto cp = "children" in obj)
    {
      auto arr = reqArray(*cp, path ~ ".children");
      foreach (i, cv; arr)
      {
        auto cpath = format("%s.children[%d]", path, i);
        auto child = buildWidget(cv, cpath);
        int weight = -1;
        if (cv.type == JSONType.object)
        {
          if (auto wp = "weight" in cv.objectNoRef)
            weight = reqInt(*wp, cpath ~ ".weight");
        }
        box.add(child, weight);
      }
    }
    return box;
  }

  Widget buildGrid(JSONValue[string] obj, string path)
  {
    immutable cols = reqInt(reqField(obj, "cols", path), path ~ ".cols");
    if (cols < 1)
      fail(path ~ ".cols", "grid \"cols\" must be >= 1");
    auto g = new Grid(cols);
    g.gapX = optInt(obj, "gapX", 1, path);
    g.gapY = optInt(obj, "gapY", 0, path);
    if (auto cp = "children" in obj)
    {
      auto arr = reqArray(*cp, path ~ ".children");
      foreach (i, cv; arr)
        g.add(buildWidget(cv, format("%s.children[%d]", path, i)));
    }
    return g;
  }

  Widget buildSpacer(JSONValue[string] obj, string path)
  {
    immutable w = optInt(obj, "w", 0, path);
    immutable h = optInt(obj, "h", 0, path);
    immutable weight = optInt(obj, "weight", 0, path);
    return new Spacer(w, h, weight);
  }

  Widget buildPane(JSONValue[string] obj, string path)
  {
    auto title = optString(obj, "title", "", path);
    Widget child;
    if (auto cp = "child" in obj)
      child = buildWidget(*cp, path ~ ".child");
    auto p = new Pane(title, child);
    p.padX = optInt(obj, "padX", 1, path);
    p.padY = optInt(obj, "padY", 0, path);
    return p;
  }

  Widget buildSplit(JSONValue[string] obj, string path)
  {
    bool sideBySide = true;
    if (auto op = "orientation" in obj)
      sideBySide = parseOrientation(reqString(*op, path ~ ".orientation"),
          path ~ ".orientation");
    else if (auto dp = "direction" in obj)
      sideBySide = parseOrientation(reqString(*dp, path ~ ".direction"),
          path ~ ".direction");
    else if (auto sp = "sideBySide" in obj)
      sideBySide = reqBool(*sp, path ~ ".sideBySide");

    double ratio = optDouble(obj, "ratio", 0.5, path);
    ratio = max(0.1, min(0.9, ratio));

    Widget a, b;
    if (auto cp = "children" in obj)
    {
      auto arr = reqArray(*cp, path ~ ".children");
      if (arr.length != 2)
        fail(path ~ ".children", "split requires exactly 2 children");
      a = buildWidget(arr[0], path ~ ".children[0]");
      b = buildWidget(arr[1], path ~ ".children[1]");
    }
    else if ("a" in obj && "b" in obj)
    {
      a = buildWidget(obj["a"], path ~ ".a");
      b = buildWidget(obj["b"], path ~ ".b");
    }
    else
      fail(path, "split requires \"children\" (2 items) or \"a\" and \"b\"");
    return new Split(sideBySide, a, b, ratio);
  }

  Widget buildLabel(JSONValue[string] obj, string path)
  {
    Label lbl;
    if (auto mp = "model" in obj)
    {
      bool created;
      auto m = getOrCreate!TextModel(reqString(*mp, path ~ ".model"),
          path ~ ".model", created);
      if (created)
      {
        if (auto tp = "text" in obj)
          m.text = reqString(*tp, path ~ ".text");
      }
      lbl = new Label(m);
    }
    else
      lbl = new Label(optString(obj, "text", "", path));

    if (auto tp = "target" in obj)
    {
      auto targetName = reqString(*tp, path ~ ".target");
      if (targetName.length)
        pendingTargets ~= PendingTarget(lbl, targetName, path ~ ".target");
    }
    return lbl;
  }

  Widget buildButton(JSONValue[string] obj, string path)
  {
    string lbl;
    if (auto lp = "label" in obj)
      lbl = reqString(*lp, path ~ ".label");
    else if (auto tp = "text" in obj)
      lbl = reqString(*tp, path ~ ".text");
    else
      fail(path, "button missing \"label\"");
    immutable bid = optId(obj, "id", Id.none, path);
    immutable closes = optBool(obj, "closes", false, path);
    auto b = new Button(lbl, bid, closes);
    b.isDefault = optBool(obj, "default",
        optBool(obj, "isDefault", false, path), path);
    if (auto ap = "action" in obj)
    {
      bool created;
      b.action = getOrCreate!ActionModel(reqString(*ap, path ~ ".action"),
          path ~ ".action", created);
    }
    return b;
  }

  Widget buildCheckbox(JSONValue[string] obj, string path)
  {
    string lbl;
    if (auto lp = "label" in obj)
      lbl = reqString(*lp, path ~ ".label");
    else if (auto tp = "text" in obj)
      lbl = reqString(*tp, path ~ ".text");
    else
      fail(path, "checkbox missing \"label\"");
    BoolModel m;
    bool initVal = true;
    if (auto mp = "model" in obj)
      m = getOrCreate!BoolModel(reqString(*mp, path ~ ".model"),
          path ~ ".model", initVal);
    else
      m = new BoolModel;
    if (initVal)
      if (auto vp = "value" in obj)
        m.value = reqBool(*vp, path ~ ".value");
    return new Checkbox(lbl, m);
  }

  Widget buildRadio(JSONValue[string] obj, string path)
  {
    auto items = reqStringArray(reqField(obj, "items", path), path ~ ".items");
    ChoiceModel m;
    bool initVal = true;
    if (auto mp = "model" in obj)
      m = getOrCreate!ChoiceModel(reqString(*mp, path ~ ".model"),
          path ~ ".model", initVal);
    else
      m = new ChoiceModel;
    if (initVal)
      if (auto sp = "selected" in obj)
        m.selected = reqInt(*sp, path ~ ".selected");
    return new RadioGroup(items, m);
  }

  Widget buildProgress(JSONValue[string] obj, string path)
  {
    ProgressModel m;
    bool initVal = true;
    if (auto mp = "model" in obj)
      m = getOrCreate!ProgressModel(reqString(*mp, path ~ ".model"),
          path ~ ".model", initVal);
    else
      m = new ProgressModel;
    if (initVal)
    {
      if (auto vp = "value" in obj)
        m.value = reqDouble(*vp, path ~ ".value");
      if (auto lp = "label" in obj)
        m.label = reqString(*lp, path ~ ".label");
    }
    auto pb = new ProgressBar(m);
    pb.showPercent = optBool(obj, "showPercent", true, path);
    pb.prefWidth = optInt(obj, "prefWidth", 30, path);
    return pb;
  }

  Widget buildTextInput(JSONValue[string] obj, string path)
  {
    TextModel m;
    bool initVal = true;
    if (auto mp = "model" in obj)
      m = getOrCreate!TextModel(reqString(*mp, path ~ ".model"),
          path ~ ".model", initVal);
    else
      m = new TextModel;
    if (initVal)
    {
      if (auto tp = "text" in obj)
        m.text = reqString(*tp, path ~ ".text");
      else if (auto vp = "value" in obj)
        m.text = reqString(*vp, path ~ ".value");
    }
    auto ti = new TextInput(m);
    ti.password = optBool(obj, "password", false, path);
    ti.prefWidth = optInt(obj, "prefWidth", 20, path);
    if (auto ml = "maxLength" in obj)
      ti.maxLength = reqInt(*ml, path ~ ".maxLength");
    return ti;
  }

  Widget buildListBox(JSONValue[string] obj, string path)
  {
    ListModel m;
    bool initVal = true;
    if (auto mp = "model" in obj)
      m = getOrCreate!ListModel(reqString(*mp, path ~ ".model"),
          path ~ ".model", initVal);
    else
      m = new ListModel;
    if (initVal)
    {
      if (auto ip = "items" in obj)
        m.items = reqStringArray(*ip, path ~ ".items");
      if (auto sp = "selected" in obj)
        m.selected = reqInt(*sp, path ~ ".selected");
    }
    auto lb = new ListBox(m);
    lb.prefWidth = optInt(obj, "prefWidth", 24, path);
    lb.prefHeight = optInt(obj, "prefHeight", 8, path);
    return lb;
  }

  Widget buildTextArea(JSONValue[string] obj, string path)
  {
    TextModel m;
    bool initVal = true;
    if (auto mp = "model" in obj)
      m = getOrCreate!TextModel(reqString(*mp, path ~ ".model"),
          path ~ ".model", initVal);
    else
      m = new TextModel;
    if (initVal)
    {
      if (auto tp = "text" in obj)
        m.text = reqString(*tp, path ~ ".text");
      else if (auto vp = "value" in obj)
        m.text = reqString(*vp, path ~ ".value");
    }
    auto ta = new TextArea(m);
    ta.readOnly = optBool(obj, "readOnly", false, path);
    return ta;
  }

  void applyCommon(Widget w, JSONValue[string] obj, string path, bool setId)
  {
    if (auto np = "name" in obj)
    {
      auto name = reqString(*np, path ~ ".name");
      if (name.length)
      {
        if (name in widgets)
          fail(path ~ ".name", format("duplicate widget name \"%s\"", name));
        widgets[name] = w;
      }
    }
    if (auto vp = "visible" in obj)
      w.visible = reqBool(*vp, path ~ ".visible");
    if (auto ep = "enabled" in obj)
      w.enabled = reqBool(*ep, path ~ ".enabled");
    if (auto wx = "weightX" in obj)
      w.weightX = reqInt(*wx, path ~ ".weightX");
    if (auto wy = "weightY" in obj)
      w.weightY = reqInt(*wy, path ~ ".weightY");
    if (auto st = "stretch" in obj)
      w.stretch = reqBool(*st, path ~ ".stretch");
    if (setId && "id" in obj)
      w.id = parseIdValue(obj["id"], path ~ ".id");
  }

  void resolveTargets()
  {
    foreach (pt; pendingTargets)
    {
      auto p = pt.targetName in widgets;
      if (p is null)
        fail(pt.path, format("unresolved Label target \"%s\"", pt.targetName));
      pt.label.target = *p;
    }
  }

  int parseIdValue(JSONValue v, string path)
  {
    if (v.type == JSONType.integer)
      return cast(int) v.integer;
    if (v.type == JSONType.uinteger)
      return cast(int) v.uinteger;
    if (v.type == JSONType.string)
      return allocId(v.str);
    fail(path, "id must be an integer or string");
    assert(false);
  }

  int optId(JSONValue[string] obj, string key, int def, string path)
  {
    if (auto p = key in obj)
      return parseIdValue(*p, path ~ "." ~ key);
    return def;
  }

  static void fail(string path, string msg)
  {
    throw new UiBuildException(path ~ ": " ~ msg);
  }

  static JSONValue[string] reqObject(JSONValue v, string path)
  {
    if (v.type != JSONType.object)
      fail(path, "expected JSON object");
    return v.objectNoRef;
  }

  static JSONValue[] reqArray(JSONValue v, string path)
  {
    if (v.type != JSONType.array)
      fail(path, "expected JSON array");
    return v.arrayNoRef;
  }

  static JSONValue reqField(JSONValue[string] obj, string key, string path)
  {
    if (auto p = key in obj)
      return *p;
    fail(path, format("missing required field \"%s\"", key));
    assert(false);
  }

  static string reqString(JSONValue v, string path)
  {
    if (v.type != JSONType.string)
      fail(path, "expected string");
    return v.str;
  }

  static string optString(JSONValue[string] obj, string key, string def,
      string path)
  {
    if (auto p = key in obj)
      return reqString(*p, path ~ "." ~ key);
    return def;
  }

  static int reqInt(JSONValue v, string path)
  {
    if (v.type == JSONType.integer)
      return cast(int) v.integer;
    if (v.type == JSONType.uinteger)
      return cast(int) v.uinteger;
    fail(path, "expected integer");
    assert(false);
  }

  static int optInt(JSONValue[string] obj, string key, int def, string path)
  {
    if (auto p = key in obj)
      return reqInt(*p, path ~ "." ~ key);
    return def;
  }

  static double reqDouble(JSONValue v, string path)
  {
    if (v.type == JSONType.float_)
      return v.floating;
    if (v.type == JSONType.integer)
      return cast(double) v.integer;
    if (v.type == JSONType.uinteger)
      return cast(double) v.uinteger;
    fail(path, "expected number");
    assert(false);
  }

  static double optDouble(JSONValue[string] obj, string key, double def,
      string path)
  {
    if (auto p = key in obj)
      return reqDouble(*p, path ~ "." ~ key);
    return def;
  }

  static bool reqBool(JSONValue v, string path)
  {
    if (v.type == JSONType.true_)
      return true;
    if (v.type == JSONType.false_)
      return false;
    fail(path, "expected boolean");
    assert(false);
  }

  static bool optBool(JSONValue[string] obj, string key, bool def, string path)
  {
    if (auto p = key in obj)
      return reqBool(*p, path ~ "." ~ key);
    return def;
  }

  static string[] reqStringArray(JSONValue v, string path)
  {
    auto arr = reqArray(v, path);
    string[] r;
    r.reserve(arr.length);
    foreach (i, item; arr)
      r ~= reqString(item, format("%s[%d]", path, i));
    return r;
  }

  static Align parseAlign(string s, string path)
  {
    switch (s.toLower())
    {
    case "start":
      return Align.start;
    case "center":
    case "centre":
      return Align.center;
    case "end":
      return Align.end;
    default:
      fail(path, format("unknown alignment \"%s\"", s));
      assert(false);
    }
  }

  static bool parseOrientation(string s, string path)
  {
    switch (s.toLower())
    {
    case "horizontal":
    case "h":
    case "sidebyside":
    case "side-by-side":
      return true;
    case "vertical":
    case "v":
    case "stacked":
      return false;
    default:
      fail(path, format("unknown split orientation \"%s\"", s));
      assert(false);
    }
  }

  static Key parseKey(string s, string path)
  {
    switch (s.toLower())
    {
    case "none":
      return Key.none;
    case "enter":
      return Key.enter;
    case "tab":
      return Key.tab;
    case "backtab":
      return Key.backtab;
    case "escape":
    case "esc":
      return Key.escape;
    case "backspace":
      return Key.backspace;
    case "del":
    case "delete":
      return Key.del;
    case "insert":
    case "ins":
      return Key.insert;
    case "up":
      return Key.up;
    case "down":
      return Key.down;
    case "left":
      return Key.left;
    case "right":
      return Key.right;
    case "home":
      return Key.home;
    case "end":
      return Key.end;
    case "pageup":
    case "pgup":
      return Key.pageUp;
    case "pagedown":
    case "pgdn":
      return Key.pageDown;
    case "f1":
      return Key.f1;
    case "f2":
      return Key.f2;
    case "f3":
      return Key.f3;
    case "f4":
      return Key.f4;
    case "f5":
      return Key.f5;
    case "f6":
      return Key.f6;
    case "f7":
      return Key.f7;
    case "f8":
      return Key.f8;
    case "f9":
      return Key.f9;
    case "f10":
      return Key.f10;
    case "f11":
      return Key.f11;
    case "f12":
      return Key.f12;
    default:
      fail(path, format("unknown key \"%s\"", s));
      assert(false);
    }
  }
}

unittest
{
  auto pre = new TextModel("Prebound");
  UiBindings bind;
  bind.bind("name", pre);
  bind.bindId("save", 250);

  auto doc = parseUi(`{
    "type": "dialog",
    "title": "Test",
    "theme": "midnight",
    "content": {
      "type": "grid",
      "cols": 2,
      "children": [
        { "type": "label", "text": "~N~ame:", "target": "nameIn" },
        { "type": "textinput", "name": "nameIn", "model": "name",
          "text": "IgnoredBecausePrebound" },
        { "type": "label", "text": "Echo:" },
        { "type": "label", "model": "name" }
      ]
    },
    "buttons": [
      { "label": "~S~ave", "id": "save", "default": true, "action": "saveAct" },
      { "label": "~C~ancel", "id": "cancel" }
    ]
  }`, bind);

  assert(doc.kind == UiDocument.Kind.dialog);
  assert(doc.dialog !is null);
  assert(doc.hasTheme && doc.theme.name == "Midnight");
  assert(doc.textModel("name") is pre);
  assert(pre.text == "Prebound");
  assert(doc.actionModel("saveAct") !is null);
  assert(doc.id("save") == 250);
  assert(doc.idName(250) == "save");
  assert(doc.id("cancel") == Id.cancel);
  auto inp = doc.widget!TextInput("nameIn");
  assert(inp.model is pre);
}

unittest
{
  import std.exception : assertThrown;

  // Invalid JSON
  assertThrown!UiBuildException(parseUi("{ bad"));
  // Unknown widget type
  assertThrown!UiBuildException(parseUi(`{"type":"bogus"}`));
  // Missing grid cols
  assertThrown!UiBuildException(parseUi(`{"type":"grid"}`));
  // Unresolved label target
  assertThrown!UiBuildException(parseUi(`{
    "type": "vbox",
    "children": [{"type":"label","text":"~A~","target":"missing"}]
  }`));
  // Model type conflict
  assertThrown!UiBuildException(parseUi(`{
    "type": "vbox",
    "children": [
      {"type":"textinput","model":"shared"},
      {"type":"checkbox","label":"X","model":"shared"}
    ]
  }`));
  // Duplicate widget name
  assertThrown!UiBuildException(parseUi(`{
    "type": "vbox",
    "children": [
      {"type":"label","name":"dup","text":"a"},
      {"type":"label","name":"dup","text":"b"}
    ]
  }`));
}
