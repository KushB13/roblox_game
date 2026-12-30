"""Turns Art/Export into Unreal assets under /Game/Starwright.

From the editor's Python console:  import starwright_setup; starwright_setup.run()
Meshes and sounds come from Art/build_meshes.py and Art/build_sounds.py; materials are built here.
"""
import hashlib
import json
import pathlib

import unreal

ROOT = pathlib.Path(unreal.Paths.convert_relative_path_to_full(unreal.Paths.project_dir()))
MESHES = ROOT / "Art" / "Export" / "Meshes"
SOUNDS = ROOT / "Art" / "Export" / "Sounds"
STAMP = ROOT / "Saved" / "StarwrightArt.txt"
GAME = "/Game/Starwright"
STONY = {"Stone", "StoneDark", "StoneLight", "Rock", "Moss"}  # static scenery, so world-space grain will not swim

EAL = unreal.EditorAssetLibrary
MEL = unreal.MaterialEditingLibrary
MP = unreal.MaterialProperty


def tools():
    return unreal.AssetToolsHelpers.get_asset_tools()


# ---------------------------------------------------------------- is there anything to do?

def signature():
    h = hashlib.sha1(pathlib.Path(__file__).read_bytes())
    for f in sorted([*MESHES.glob("*"), *SOUNDS.glob("*.wav")]):
        h.update(f.name.encode())
        h.update(f.read_bytes())
    return h.hexdigest()


def is_stale():
    if not EAL.does_asset_exist(f"{GAME}/Meshes/SM_Hero_Chest"):
        return True
    return not STAMP.exists() or STAMP.read_text() != signature()


# ---------------------------------------------------------------- materials

def fresh_asset(name, folder, cls, factory):
    path = f"{folder}/{name}"
    if EAL.does_asset_exist(path):
        return EAL.load_asset(path), False
    return tools().create_asset(name, folder, cls, factory), True


def node(mat, cls, x, y, **props):
    e = MEL.create_material_expression(mat, cls, x, y)
    for k, v in props.items():
        e.set_editor_property(k, v)
    return e


def scalar(mat, name, value, x, y):
    return node(mat, unreal.MaterialExpressionScalarParameter, x, y, parameter_name=name, default_value=value)


def colour(mat, name, x, y):
    return node(mat, unreal.MaterialExpressionVectorParameter, x, y, parameter_name=name, default_value=unreal.LinearColor(1, 1, 1, 1))


def times(mat, a, a_out, b, b_out, x, y):
    m = node(mat, unreal.MaterialExpressionMultiply, x, y)
    MEL.connect_material_expressions(a, a_out, m, "A")
    MEL.connect_material_expressions(b, b_out, m, "B")
    return m


def base_material(name, build, **props):
    mat, _ = fresh_asset(name, f"{GAME}/Materials", unreal.Material, unreal.MaterialFactoryNew())
    MEL.delete_all_material_expressions(mat)
    for k, v in props.items():
        mat.set_editor_property(k, v)
    build(mat)
    MEL.recompile_material(mat)
    return mat


def build_glow(mat):
    MEL.connect_material_property(colour(mat, "Color", -400, 0), "", MP.MP_EMISSIVE_COLOR)


def build_veil(mat):
    """Colour times vertex colour; more solid toward the silhouette by the Rim amount."""
    vert = node(mat, unreal.MaterialExpressionVertexColor, -900, 200)
    MEL.connect_material_property(times(mat, colour(mat, "Color", -900, 0), "", vert, "", -400, 0), "", MP.MP_EMISSIVE_COLOR)
    edge = node(mat, unreal.MaterialExpressionFresnel, -900, 400, exponent=2.5, base_reflect_fraction=0.06)
    one = node(mat, unreal.MaterialExpressionConstant, -900, 520, r=1.0)
    mix = node(mat, unreal.MaterialExpressionLinearInterpolate, -650, 420)
    MEL.connect_material_expressions(one, "", mix, "A")
    MEL.connect_material_expressions(edge, "", mix, "B")
    MEL.connect_material_expressions(scalar(mat, "Rim", 0.9, -900, 600), "", mix, "Alpha")
    solid = times(mat, scalar(mat, "Opacity", 0.5, -900, 700), "", vert, "A", -650, 600)
    MEL.connect_material_property(times(mat, solid, "", mix, "", -400, 500), "", MP.MP_OPACITY)


def build_surface(mat):
    tint = colour(mat, "Color", -900, 0)
    noise = node(mat, unreal.MaterialExpressionNoise, -900, 250, scale=0.02, levels=4, output_min=0.55, output_max=1.35)
    one = node(mat, unreal.MaterialExpressionConstant, -900, 180, r=1.0)
    mix = node(mat, unreal.MaterialExpressionLinearInterpolate, -650, 200)
    MEL.connect_material_expressions(one, "", mix, "A")
    MEL.connect_material_expressions(noise, "", mix, "B")
    MEL.connect_material_expressions(scalar(mat, "Grain", 0.0, -900, 420), "", mix, "Alpha")
    MEL.connect_material_property(times(mat, tint, "", mix, "", -400, 0), "", MP.MP_BASE_COLOR)
    MEL.connect_material_property(scalar(mat, "Metallic", 0.0, -400, 200), "", MP.MP_METALLIC)
    MEL.connect_material_property(scalar(mat, "Roughness", 0.7, -400, 300), "", MP.MP_ROUGHNESS)
    MEL.connect_material_property(times(mat, tint, "", scalar(mat, "Glow", 0.0, -900, 550), "", -400, 450), "", MP.MP_EMISSIVE_COLOR)


def build_materials():
    unlit = unreal.MaterialShadingModel.MSM_UNLIT
    base_material("M_SwGlow", build_glow, shading_model=unlit, used_with_instanced_static_meshes=True)
    base_material("M_SwVeil", build_veil, shading_model=unlit, blend_mode=unreal.BlendMode.BLEND_TRANSLUCENT, two_sided=True)
    surface = base_material("M_SwSurface", build_surface, two_sided=True)
    out = {}
    for name, m in json.loads((MESHES / "materials.json").read_text()).items():
        inst, _ = fresh_asset(f"MI_{name}", f"{GAME}/Materials", unreal.MaterialInstanceConstant, unreal.MaterialInstanceConstantFactoryNew())
        MEL.set_material_instance_parent(inst, surface)
        MEL.set_material_instance_vector_parameter_value(inst, "Color", unreal.LinearColor(*m["color"], 1.0))
        for key, value in (("Metallic", m["metallic"]), ("Roughness", m["roughness"]), ("Glow", m["glow"]), ("Grain", 1.0 if name in STONY else 0.0)):
            MEL.set_material_instance_scalar_parameter_value(inst, key, float(value))
        MEL.update_material_instance(inst)
        out[name] = inst
    return out


# ---------------------------------------------------------------- meshes and sounds

def import_task(file, folder, name=""):
    t = unreal.AssetImportTask()
    for k, v in dict(filename=str(file), destination_path=folder, destination_name=name, automated=True, replace_existing=True, save=False).items():
        t.set_editor_property(k, v)
    return t


def slot_material(slot, materials):
    """Importers may decorate slot names, so take the longest material name found inside."""
    hits = [n for n in materials if n.lower() in str(slot).lower()]
    return materials[max(hits, key=len)] if hits else None


def import_meshes(materials):
    # The importer decides its own folder layout, so each file lands in a scratch folder and only its mesh is kept.
    scratch = f"{GAME}/_Import"
    files = sorted(MESHES.glob("SM_*.glb"))
    tools().import_asset_tasks([import_task(f, f"{scratch}/{f.stem}") for f in files])
    sizes = json.loads((MESHES / "manifest.json").read_text())
    good = 0
    for f in files:
        found = [EAL.load_asset(p) for p in EAL.list_assets(f"{scratch}/{f.stem}", recursive=True)]
        mesh = next((a for a in found if isinstance(a, unreal.StaticMesh)), None)
        if not mesh:
            unreal.log_error(f"Starwright: {f.name} did not import; the game will show a plain shape instead")
            continue
        for i, slot in enumerate(mesh.get_editor_property("static_materials")):
            mat = slot_material(slot.get_editor_property("imported_material_slot_name"), materials) or slot_material(slot.get_editor_property("material_slot_name"), materials)
            if mat:
                mesh.set_material(i, mat)
            else:
                unreal.log_warning(f"Starwright: {f.name} slot {i} has no matching material")
        want, box = sizes[f.stem[3:]], mesh.get_bounding_box()
        have = [box.min.x, box.min.y, box.min.z, box.max.x, box.max.y, box.max.z]
        off = max(abs(a - b) for a, b in zip(have, want["min"] + want["max"]))
        if off > 2.0:
            unreal.log_warning(f"Starwright: {f.name} imported {off:.0f} cm away from its expected size or facing")
        target = f"{GAME}/Meshes/{f.stem}"
        if EAL.does_asset_exist(target):
            EAL.delete_asset(target)
        if EAL.rename_asset(mesh.get_path_name().split(".")[0], target):
            good += 1
    EAL.delete_directory(scratch)
    return good, len(files)


def import_sounds():
    files = sorted(SOUNDS.glob("*.wav"))
    tools().import_asset_tasks([import_task(f, f"{GAME}/Sounds", f.stem) for f in files])
    ambience = EAL.load_asset(f"{GAME}/Sounds/Ambience")
    if ambience:
        ambience.set_editor_property("looping", True)
    return sum(EAL.does_asset_exist(f"{GAME}/Sounds/{f.stem}") for f in files), len(files)


def run():
    unreal.log("Starwright: importing art, this takes a minute or two the first time")
    with unreal.ScopedSlowTask(3, "Importing Starwright art") as bar:
        bar.make_dialog(False)
        bar.enter_progress_frame(1, "Materials")
        materials = build_materials()
        bar.enter_progress_frame(1, "Meshes")
        meshes = import_meshes(materials)
        bar.enter_progress_frame(1, "Sounds")
        sounds = import_sounds()
    EAL.save_directory(GAME, only_if_is_dirty=False, recursive=True)
    done = meshes[0] == meshes[1] and sounds[0] == sounds[1]
    if done:
        STAMP.parent.mkdir(exist_ok=True)
        STAMP.write_text(signature())
    unreal.log(f"Starwright: IMPORT {'PASS' if done else 'FAIL'}  meshes {meshes[0]}/{meshes[1]}, sounds {sounds[0]}/{sounds[1]}, materials {len(materials) + 3}")
    return done


if __name__ == "__main__":
    run()
