#!/usr/bin/env python3
"""
RAGDOLL CRASH LAB — place file generator.

Builds a real Roblox XML place file (.rbxlx) from the Luau sources in ./src.
The output is a standard <roblox ...> document that Roblox Studio opens directly:
ReplicatedStorage.CrashLabShared, ServerScriptService.CrashLabServer and
StarterPlayer.StarterPlayerScripts.CrashLabClient, with every module embedded as
its own Script/LocalScript/ModuleScript and <ProtectedString Source> body.

Mapping rules (mirroring default.project.json):
  * src/ReplicatedStorage/CrashLabShared/<Name>.luau    -> ModuleScript <Name>
  * src/ServerScriptService/CrashLabServer/<Name>.luau  -> ModuleScript <Name>
  * src/ServerScriptService/CrashLabServer/init.server.luau -> the CrashLabServer Script
  * src/StarterPlayer/.../CrashLabClient/<Name>.luau    -> ModuleScript <Name>
  * src/StarterPlayer/.../CrashLabClient/init.client.luau  -> the CrashLabClient LocalScript

Run:  python3 tools/make_place.py            (writes RagdollCrashLab.rbxlx)
Exit code is non-zero if a source is missing or the file cannot be validated.
"""
import os
import sys
import hashlib
import xml.etree.ElementTree as ET

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "src")
OUT = os.path.join(ROOT, "RagdollCrashLab.rbxlx")

SHARED = os.path.join(SRC, "ReplicatedStorage", "CrashLabShared")
SERVER = os.path.join(SRC, "ServerScriptService", "CrashLabServer")
CLIENT = os.path.join(SRC, "StarterPlayer", "StarterPlayerScripts", "CrashLabClient")


def read(path):
    with open(path, "r", encoding="utf-8") as f:
        return f.read()


def module_order(directory, framework_first=()):
    """Stable order: explicit dependencies first, then alphabetical."""
    names = [n for n in sorted(os.listdir(directory)) if n.endswith(".luau")]
    ordered = []
    for first in framework_first:
        f = first + ".luau"
        if f in names:
            ordered.append(f)
            names.remove(f)
    ordered.extend(names)
    return ordered


def ref_for(name):
    return "RBX%08X" % (int(hashlib.sha1(name.encode()).hexdigest()[:8], 16) & 0x7FFFFFFF)


def _prop(parent_props, tag, name, text):
    """Roblox XML property element, e.g. <string name="Name">Workspace</string>."""
    node = ET.SubElement(parent_props, tag, {"name": name})
    node.text = text
    return node


def add_instance(parent, class_name, name, referent, properties=None):
    """A property-less Instance (Folder/RemoteEvent/folder-like) with just a Name."""
    item = ET.SubElement(parent, "Item", {"class": class_name, "referent": referent})
    props = ET.SubElement(item, "Properties")
    _prop(props, "string", "Name", name)
    return item


def add_script(parent, class_name, name, referent, source):
    """A Script/LocalScript/ModuleScript with embedded source."""
    item = ET.SubElement(parent, "Item", {"class": class_name, "referent": referent})
    props = ET.SubElement(item, "Properties")
    _prop(props, "string", "Name", name)
    _prop(props, "ProtectedString", "Source", source)
    if class_name in ("Script", "LocalScript"):
        _prop(props, "bool", "Disabled", "false")
    if class_name == "Script":
        _prop(props, "token", "RunContext", "0")
    return item


def build():
    root = ET.Element("roblox", {"xmlns:xmime": "http://www.w3.org/2005/05/xmlmime",
                                 "xmlns:xsi": "http://www.w3.org/2001/XMLSchema-instance",
                                 "xsi:noNamespaceSchemaLocation": "http://www.roblox.com/roblox.xsd",
                                 "version": "4"})
    ET.SubElement(root, "External").text = "null"
    ET.SubElement(root, "Meta", {"name": "ExplicitAutoJoints"}).text = "true"

    data_model = ET.SubElement(root, "Item", {"class": "DataModel", "referent": "RBX00000000"})

    # --- Workspace ---------------------------------------------------------
    workspace = ET.SubElement(data_model, "Item", {"class": "Workspace", "referent": ref_for("Workspace")})
    ws_props = ET.SubElement(workspace, "Properties")
    _prop(ws_props, "string", "Name", "Workspace")
    _prop(ws_props, "bool", "FilteringEnabled", "true")
    _prop(ws_props, "float", "Gravity", "196.2")

    # --- Lighting ----------------------------------------------------------
    lighting = ET.SubElement(data_model, "Item", {"class": "Lighting", "referent": ref_for("Lighting")})
    light_props = ET.SubElement(lighting, "Properties")
    _prop(light_props, "string", "Name", "Lighting")
    _prop(light_props, "float", "Brightness", "2.2")
    _prop(light_props, "float", "ClockTime", "14.5")
    _prop(light_props, "Color3", "OutdoorAmbient", "150 158 170")

    # --- ReplicatedStorage -------------------------------------------------
    rs = ET.SubElement(data_model, "Item", {"class": "ReplicatedStorage", "referent": ref_for("ReplicatedStorage")})
    rs_props = ET.SubElement(rs, "Properties")
    _prop(rs_props, "string", "Name", "ReplicatedStorage")

    shared_folder = ET.SubElement(rs, "Item", {"class": "Folder", "referent": ref_for("CrashLabShared")})
    shared_props = ET.SubElement(shared_folder, "Properties")
    _prop(shared_props, "string", "Name", "CrashLabShared")
    for fname in module_order(SHARED, framework_first=("Config", "Scoring", "Tuning", "DataState",
                                                       "BusterRig", "BalconySim", "Preview")):
        module = os.path.splitext(fname)[0]
        add_script(shared_folder, "ModuleScript", module, ref_for("Shared." + module), read(os.path.join(SHARED, fname)))

    remotes = ET.SubElement(rs, "Item", {"class": "Folder", "referent": ref_for("CrashLabRemotes")})
    remotes_props = ET.SubElement(remotes, "Properties")
    _prop(remotes_props, "string", "Name", "CrashLabRemotes")
    for name in ("SetAim", "RequestLaunch", "RequestReset", "RequestBuy", "RequestState",
                 "RunEvent", "StateEvent", "Notice"):
        add_instance(remotes, "RemoteEvent", name, ref_for("Remote." + name))

    # --- ServerScriptService ----------------------------------------------
    sss = ET.SubElement(data_model, "Item", {"class": "ServerScriptService", "referent": ref_for("ServerScriptService")})
    sss_props = ET.SubElement(sss, "Properties")
    _prop(sss_props, "string", "Name", "ServerScriptService")

    server_root = ET.SubElement(sss, "Item", {"class": "Script", "referent": ref_for("CrashLabServer")})
    server_props = ET.SubElement(server_root, "Properties")
    _prop(server_props, "string", "Name", "CrashLabServer")
    _prop(server_props, "ProtectedString", "Source", read(os.path.join(SERVER, "init.server.luau")))
    _prop(server_props, "bool", "Disabled", "false")
    _prop(server_props, "token", "RunContext", "0")
    for fname in module_order(SERVER):
        if fname.startswith("init."):
            continue
        module = os.path.splitext(fname)[0]
        add_script(server_root, "ModuleScript", module, ref_for("Server." + module), read(os.path.join(SERVER, fname)))

    # --- StarterPlayer -----------------------------------------------------
    sp = ET.SubElement(data_model, "Item", {"class": "StarterPlayer", "referent": ref_for("StarterPlayer")})
    sp_props = ET.SubElement(sp, "Properties")
    _prop(sp_props, "string", "Name", "StarterPlayer")
    _prop(sp_props, "float", "CameraMaxZoomDistance", "60")
    _prop(sp_props, "float", "CameraMinZoomDistance", "4")

    sps = ET.SubElement(sp, "Item", {"class": "StarterPlayerScripts", "referent": ref_for("StarterPlayerScripts")})
    sps_props = ET.SubElement(sps, "Properties")
    _prop(sps_props, "string", "Name", "StarterPlayerScripts")

    client_root = ET.SubElement(sps, "Item", {"class": "LocalScript", "referent": ref_for("CrashLabClient")})
    client_props = ET.SubElement(client_root, "Properties")
    _prop(client_props, "string", "Name", "CrashLabClient")
    _prop(client_props, "ProtectedString", "Source", read(os.path.join(CLIENT, "init.client.luau")))
    _prop(client_props, "bool", "Disabled", "false")
    for fname in module_order(CLIENT):
        if fname.startswith("init."):
            continue
        module = os.path.splitext(fname)[0]
        add_script(client_root, "ModuleScript", module, ref_for("Client." + module), read(os.path.join(CLIENT, fname)))

    ET.indent(root, space="\t")
    tree = ET.ElementTree(root)
    tree.write(OUT, encoding="utf-8", xml_declaration=True)
    return OUT


def validate_sources(root):
    """Every embedded script must be byte-identical to its file in src/."""
    import os as _os
    mapping = {}
    for base in (SHARED, SERVER, CLIENT):
        for fname in sorted(_os.listdir(base)):
            if not fname.endswith(".luau"):
                continue
            module = fname.split(".")[0]
            if fname.startswith("init.server."):
                module = "CrashLabServer"
            elif fname.startswith("init.client."):
                module = "CrashLabClient"
            mapping[module] = _os.path.join(base, fname)
    checked = 0
    for item in root.iter("Item"):
        if item.get("class") not in ("Script", "LocalScript", "ModuleScript"):
            continue
        name = item.find("./Properties/string[@name='Name']").text
        source = item.find("./Properties/ProtectedString[@name='Source']")
        path = mapping.get(name)
        if path is None:
            raise SystemExit("embedded script without a source file: " + name)
        with open(path, "r", encoding="utf-8") as f:
            disk = f.read()
        if source is None or disk != source.text:
            raise SystemExit("embedded source differs from " + path)
        checked += 1
    if checked != len(mapping):
        raise SystemExit("script count mismatch: %d embedded vs %d sources" % (checked, len(mapping)))
    return checked


def validate(path):
    tree = ET.parse(path)
    root = tree.getroot()
    assert root.tag == "roblox", "root element must be <roblox>"
    classes = {}
    for item in root.iter("Item"):
        classes[item.get("class")] = classes.get(item.get("class"), 0) + 1
    scripts = [i for i in root.iter("Item") if i.get("class") in ("Script", "LocalScript", "ModuleScript")]
    empty = [i for i in scripts if i.find("./Properties/ProtectedString[@name='Source']") is None]
    if empty:
        raise SystemExit("script without Source: " + str(len(empty)))
    unnamed = [i for i in root.iter("Item") if i.find("./Properties/string[@name='Name']") is None and i is not root]
    # DataModel has no Name property; every other Instance must have one.
    unnamed = [i for i in unnamed if i.get("class") != "DataModel"]
    if unnamed:
        raise SystemExit("item without Name: " + str([i.get("class") for i in unnamed]))
    return classes


if __name__ == "__main__":
    for directory in (SHARED, SERVER, CLIENT):
        if not os.path.isdir(directory):
            raise SystemExit("missing source directory: " + directory)
    out = build()
    classes = validate(out)
    import xml.etree.ElementTree as _ET
    embedded = validate_sources(_ET.parse(out).getroot())
    print("embedded sources verified identical to src/:", embedded)
    size = os.path.getsize(out)
    print("wrote", out, "(%d bytes)" % size)
    for name, count in sorted(classes.items()):
        print("  %-20s %d" % (name, count))
