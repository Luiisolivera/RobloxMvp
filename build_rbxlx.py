"""Empaqueta recursivamente todos los scripts Luau de src/ en un archivo SalvandoDimensiones_Offline.rbxlx para pruebas locales rÃ¡pidas sin Rojo.

IMPORTANTE: El Place maestro colaborativo con los modelos 3D (como ReplicatedStorage.Assets.CommonEnemy)
vive en Roblox Cloud (placeId: 71010396569731). Para trabajar sin borrar modelos 3D usa Rojo (default.project.json)
o el MCP de Roblox_Studio en Antigravity, NO sobrescribas el Place en la nube con este .rbxlx offline.
"""

from itertools import count
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parent
SHARED_STRINGS: dict[str, str] = {}
INSTANCE_IDS = count(1)


def cdata(text: str) -> str:
    return "<![CDATA[" + text.replace("]]>", "]]]]><![CDATA[>") + "]]>"


def script_class_and_name(file_path: Path) -> tuple[str, str]:
    name = file_path.name
    for ext in (".luau", ".lua"):
        if name.endswith(".server" + ext):
            return "Script", name[: -len(".server" + ext)]
        if name.endswith(".client" + ext):
            return "LocalScript", name[: -len(".client" + ext)]
        if name.endswith(ext):
            return "ModuleScript", name[: -len(ext)]
    raise ValueError(f"ExtensiÃ³n no soportada: {file_path}")


INIT_SCRIPT_CANDIDATES = (
    ("init.server.luau", "Script"),
    ("init.server.lua", "Script"),
    ("init.client.luau", "LocalScript"),
    ("init.client.lua", "LocalScript"),
    ("init.luau", "ModuleScript"),
    ("init.lua", "ModuleScript"),
)


def render_script(file_path: Path, indent: int, instance_name: str | None = None) -> str:
    pad = " " * indent
    cls, name = script_class_and_name(file_path)
    disabled = f'\n{pad}    <bool name="Disabled">false</bool>' if cls in ("Script", "LocalScript") else ""
    return (
        f'{pad}<Item class="{cls}">\n'
        f"{pad}  <Properties>\n"
        f'{pad}    <string name="Name">{instance_name or name}</string>{disabled}\n'
        f'{pad}    <ProtectedString name="Source">{cdata(file_path.read_text(encoding="utf-8"))}</ProtectedString>\n'
        f"{pad}  </Properties>\n"
        f"{pad}</Item>"
    )


def find_init_script(dir_path: Path) -> tuple[Path, str] | None:
    for filename, cls in INIT_SCRIPT_CANDIDATES:
        candidate = dir_path / filename
        if candidate.is_file():
            return candidate, cls
    return None


def render_init_dir(dir_path: Path, init_path: Path, cls: str, indent: int) -> str:
    pad = " " * indent
    source = init_path.read_text(encoding="utf-8")
    disabled = f'\n{pad}    <bool name="Disabled">false</bool>' if cls in ("Script", "LocalScript") else ""
    children_xml = render_directory(dir_path, indent + 2, {init_path.name})
    children_block = f"{children_xml}\n" if children_xml else ""
    return (
        f'{pad}<Item class="{cls}">\n'
        f"{pad}  <Properties>\n"
        f'{pad}    <string name="Name">{dir_path.name}</string>{disabled}\n'
        f'{pad}    <ProtectedString name="Source">{cdata(source)}</ProtectedString>\n'
        f"{pad}  </Properties>\n"
        f"{children_block}{pad}</Item>"
    )


def render_module_dir(dir_path: Path, indent: int = 6) -> str:
    init_info = find_init_script(dir_path)
    if init_info is None:
        raise ValueError(f"No se encontrÃ³ script init en {dir_path}")
    init_path, cls = init_info
    return render_init_dir(dir_path, init_path, cls, indent)


def render_rbxmx_item(rbxmx_path: Path, target_name: str, indent: int = 4) -> str:
    root = ET.parse(rbxmx_path).getroot()
    # Las referencias SharedString dependen de la tabla situada al final del
    # archivo de origen. Los valores vacÃ­os corresponden a propiedades
    # predeterminadas y se omiten para que Studio no busque un hash sin datos.
    local_strings = {
        entry.get("md5"): "".join((entry.text or "").split())
        for entry in root.findall("./SharedStrings/SharedString")
    }
    item = root.find("Item")
    if item is None:
        raise ValueError(f"No se encontrÃ³ elemento <Item> raÃ­z en {rbxmx_path}")
    # Studio resuelve los referents en todo el lugar, mientras cada .rbxmx
    # exportado puede volver a usar RBX1, RBX2, etc.
    referents: dict[str, str] = {}
    for descendant in item.iter("Item"):
        original = descendant.get("referent")
        if original is None:
            continue
        if original in referents:
            raise ValueError(f"Referent duplicado en {rbxmx_path}: {original}")
        unique = f"RBX{next(INSTANCE_IDS):032X}"
        referents[original] = unique
        descendant.set("referent", unique)
    for reference in item.iter("Ref"):
        original = (reference.text or "").strip()
        if original and original not in {"null", "nil"}:
            reference.text = referents.get(original, "null")
    for properties in item.iter("Properties"):
        for prop in list(properties):
            if prop.tag != "SharedString":
                continue
            digest = (prop.text or "").strip()
            if digest not in local_strings:
                raise ValueError(f"SharedString sin definiciÃ³n en {rbxmx_path}: {digest}")
            value = local_strings[digest]
            if not value:
                properties.remove(prop)
            else:
                if digest in SHARED_STRINGS and SHARED_STRINGS[digest] != value:
                    raise ValueError(f"SharedString incompatible: {digest}")
                SHARED_STRINGS[digest] = value
    props = item.find("Properties")
    if props is None:
        props = ET.SubElement(item, "Properties")
    name_prop = props.find("./string[@name='Name']")
    if name_prop is None:
        name_prop = ET.SubElement(props, "string", {"name": "Name"})
    name_prop.text = target_name
    pad = " " * indent
    return pad + ET.tostring(item, encoding="unicode")


def render_asset_directory(
    dir_path: Path,
    indent: int = 8,
    exclude_names: set[str] | None = None,
) -> str:
    """Incrusta recursivamente carpetas y modelos .rbxmx dentro de ReplicatedStorage.Assets."""
    if not dir_path.is_dir():
        return ""

    pad = " " * indent
    items: list[str] = []
    excluded = exclude_names or set()

    for entry in sorted(dir_path.iterdir(), key=lambda p: (p.is_file(), p.name.lower())):
        if entry.name.startswith(".") or entry.name in excluded:
            continue

        if entry.is_dir():
            children_xml = render_asset_directory(entry, indent + 2)
            children_block = f"{children_xml}\n" if children_xml else ""
            items.append(
                f'{pad}<Item class="Folder">\n'
                f"{pad}  <Properties>\n"
                f'{pad}    <string name="Name">{entry.name}</string>\n'
                f"{pad}  </Properties>\n"
                f"{children_block}{pad}</Item>"
            )
        elif entry.is_file():
            suffix = entry.suffix.lower()
            if suffix == ".rbxmx":
                items.append(render_rbxmx_item(entry, entry.stem, indent))
            elif suffix == ".rbxm":
                print(
                    f"AVISO: {entry.relative_to(ROOT)} es binario (.rbxm); "
                    "Rojo lo sincroniza pero build_rbxlx.py solo incrusta .rbxmx."
                )

    return "\n".join(items)


def render_directory(dir_path: Path, indent: int = 6, exclude_names: set[str] | None = None) -> str:
    pad = " " * indent
    items: list[str] = []
    excluded = exclude_names or set()

    for entry in sorted(dir_path.iterdir(), key=lambda p: (p.is_file(), p.name.lower())):
        if entry.name in excluded:
            continue

        if entry.is_dir():
            init_info = find_init_script(entry)
            if init_info is not None:
                init_path, cls = init_info
                items.append(render_init_dir(entry, init_path, cls, indent))
            else:
                children_xml = render_directory(entry, indent + 2)
                items.append(
                    f'{pad}<Item class="Folder">\n'
                    f"{pad}  <Properties>\n"
                    f'{pad}    <string name="Name">{entry.name}</string>\n'
                    f"{pad}  </Properties>\n"
                    f"{children_xml}\n"
                    f"{pad}</Item>"
                )
        elif entry.is_file() and entry.name.endswith((".luau", ".lua")):
            items.append(render_script(entry, indent))

    return "\n".join(items)


def build() -> None:
    global INSTANCE_IDS
    INSTANCE_IDS = count(1)
    SHARED_STRINGS.clear()
    shared_xml = render_directory(ROOT / "src" / "shared", 6)
    server_xml = render_directory(ROOT / "src" / "server", 6)
    client_xml = render_directory(ROOT / "src" / "client", 8)
    third_party_xml = "\n".join(
        [
            render_script(ROOT / "vendor" / "roblox" / "spr.lua", 6, "spr"),
            render_module_dir(ROOT / "vendor" / "roblox" / "CameraShaker", 6),
        ]
    )
    assets_characters_xml = render_asset_directory(ROOT / "art" / "Characters", 8)
    assets_skins_xml = render_asset_directory(ROOT / "art" / "Skins", 8)
    assets_enemies_xml = render_asset_directory(ROOT / "art" / "Enemies", 8)
    assets_bosses_xml = render_asset_directory(
        ROOT / "art" / "Bosses",
        8,
        {"BossReloj", "Vetto", "Pain", "Jogo", "DemonioBlanco", "Sukuna", "Madara", "Fana", "Vanica", "Licht", "Zenon", "Obito", "Zabuza", "Kimimaro", "Deidara", "Kakuzu", "Hidan", "Kabuto", "Eso", "Kechizu", "HornedFighter", "Choso", "Uraume"},
    )
    reposo_xml = render_rbxmx_item(ROOT / "art" / "Bosses" / "BossReloj" / "ReposoBossReloj.rbxmx", "ReposoBossReloj", 4)
    ataques_xml = render_rbxmx_item(ROOT / "art" / "Bosses" / "BossReloj" / "AtaquesBossReloj.rbxmx", "AtaquesBossReloj", 4)
    boss_reloj_asset_xml = render_rbxmx_item(ROOT / "art" / "Bosses" / "BossReloj" / "BossReloj.rbxmx", "BossRelojAsset", 4)

    def wrap_asset_folder(name: str, body: str) -> str:
        body_block = f"{body}\n" if body else ""
        return (
            f'      <Item class="Folder">\n'
            f"        <Properties>\n"
            f'          <string name="Name">{name}</string>\n'
            f"        </Properties>\n"
            f"{body_block}      </Item>"
        )

    assets_children_xml = "\n".join(
        [
            wrap_asset_folder("Characters", assets_characters_xml),
            wrap_asset_folder("Skins", assets_skins_xml),
            wrap_asset_folder("Enemies", assets_enemies_xml),
            wrap_asset_folder("Bosses", assets_bosses_xml),
        ]
    )

    gallery_items_xml = "\n".join(
        [
            render_rbxmx_item(ROOT / "art" / "Bosses" / "DemonioBlanco" / "DemonioBlancoMeshData.rbxmx", "DemonioBlanco", 6),
            render_rbxmx_item(ROOT / "art" / "Bosses" / "Sukuna" / "SukunaMeshData.rbxmx", "Sukuna", 6),
            render_rbxmx_item(ROOT / "art" / "Bosses" / "Madara" / "MadaraMeshData.rbxmx", "Madara", 6),
            render_rbxmx_item(ROOT / "art" / "Bosses" / "Fana" / "FanaMeshData.rbxmx", "Fana", 6),
            render_rbxmx_item(ROOT / "art" / "Bosses" / "Vanica" / "VanicaMeshData.rbxmx", "Vanica", 6),
            render_rbxmx_item(ROOT / "art" / "Bosses" / "Pain" / "PainMeshData.rbxmx", "Pain", 6),
            render_rbxmx_item(ROOT / "art" / "Bosses" / "Licht" / "LichtMeshData.rbxmx", "Licht", 6),
            render_rbxmx_item(ROOT / "art" / "Bosses" / "Zenon" / "ZenonMeshData.rbxmx", "Zenon", 6),
            render_rbxmx_item(ROOT / "art" / "Bosses" / "Obito" / "ObitoMeshData.rbxmx", "Obito", 6),
            render_rbxmx_item(ROOT / "art" / "Bosses" / "Zabuza" / "ZabuzaMeshData.rbxmx", "Zabuza", 6),
            render_rbxmx_item(ROOT / "art" / "Bosses" / "Zabuza" / "VFX" / "ZabuzaWaterDragonAsset.rbxmx", "ZabuzaWaterDragon", 6),
            render_rbxmx_item(ROOT / "art" / "Bosses" / "Kimimaro" / "KimimaroMeshData.rbxmx", "Kimimaro", 6),
            render_rbxmx_item(ROOT / "art" / "Bosses" / "Kakuzu" / "KakuzuMeshData.rbxmx", "Kakuzu", 6),
            render_rbxmx_item(ROOT / "art" / "Bosses" / "Hidan" / "HidanMeshData.rbxmx", "Hidan", 6),
            render_rbxmx_item(ROOT / "art" / "Bosses" / "Eso" / "EsoMeshData.rbxmx", "Eso", 6),
            render_rbxmx_item(ROOT / "art/Bosses/HornedFighter/HornedFighterMeshData.rbxmx", "HornedFighter", 6),
            render_rbxmx_item(ROOT / "art" / "Bosses" / "Kechizu" / "KechizuMeshData.rbxmx", "Kechizu", 6),
            render_rbxmx_item(ROOT / "art/Bosses/Choso/ChosoMeshData.rbxmx", "Choso", 6),
            render_rbxmx_item(ROOT / "art" / "Bosses" / "Uraume" / "UraumeMeshData.rbxmx", "Uraume", 6),
            render_rbxmx_item(ROOT / "art" / "Bosses" / "Kabuto" / "KabutoMeshData.rbxmx", "Kabuto", 6),
            render_rbxmx_item(ROOT / "art" / "Bosses" / "Deidara" / "DeidaraMeshData.rbxmx", "Deidara", 6),
        ]
    )
    r15_names = ("DemonioBlanco", "Sukuna", "Pain", "Madara", "Fana", "Vanica",
                 "Licht", "Zenon", "Zabuza", "Kimimaro", "Kakuzu", "Hidan", "Deidara")
    gallery_items_xml += "\n" + "\n".join(
        render_rbxmx_item(ROOT / "art/Bosses" / name / "R15" / (name + "R15MeshData.rbxmx"), name + "R15", 6)
        for name in r15_names
    )
    gallery_xml = (
        '    <Item class="Folder">\n'
        "      <Properties>\n"
        '        <string name="Name">GalleryModels</string>\n'
        "      </Properties>\n"
        f"{gallery_items_xml}\n"
        "    </Item>"
    )
    sukuna_preview_xml = render_rbxmx_item(ROOT / "art/Bosses/Sukuna/V2/SukunaPreview.rbxmx", "SukunaPreview", 4)
    vetto_xml = render_rbxmx_item(ROOT / "art" / "Bosses" / "Vetto" / "VettoRig.rbxmx", "VettoRig", 4)
    jogo_xml = render_rbxmx_item(ROOT / "art" / "Bosses" / "Jogo" / "JogoAsset.rbxmx", "JogoAsset", 4)
    naruto_landmarks_path = ROOT / "art" / "Naruto" / "NarutoLandmarks.rbxmx"
    naruto_landmarks_xml = render_rbxmx_item(naruto_landmarks_path, "NarutoLandmarks", 6) if naruto_landmarks_path.is_file() else ""
    naruto_props_path = ROOT / "art" / "Naruto" / "NarutoPropMeshes.rbxmx"
    naruto_props_xml = render_rbxmx_item(naruto_props_path, "NarutoPropMeshes", 6) if naruto_props_path.is_file() else ""

    rbxlx = f"""<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">
  <External>null</External>
  <External>nil</External>
  <Item class="Workspace">
    <Properties>
      <string name="Name">Workspace</string>
    </Properties>
  </Item>
  <Item class="Lighting">
    <Properties>
      <string name="Name">Lighting</string>
      <float name="ClockTime">17.2</float>
      <float name="GeographicLatitude">30</float>
      <float name="Brightness">2.6</float>
      <float name="ExposureCompensation">0.1</float>
      <float name="EnvironmentDiffuseScale">0.6</float>
      <float name="EnvironmentSpecularScale">0.3</float>
      <float name="ShadowSoftness">0.2</float>
      <bool name="GlobalShadows">true</bool>
      <Color3 name="Ambient"><R>0.462745</R><G>0.392157</G><B>0.321569</B></Color3>
      <Color3 name="OutdoorAmbient"><R>0.619608</R><G>0.533333</G><B>0.423529</B></Color3>
    </Properties>
    <Item class="Sky">
      <Properties>
        <string name="Name">Sky</string>
        <float name="SunAngularSize">11</float>
        <Content name="SkyboxBk"><url>rbxassetid://6444884337</url></Content>
        <Content name="SkyboxDn"><url>rbxassetid://6444884785</url></Content>
        <Content name="SkyboxFt"><url>rbxassetid://6444884337</url></Content>
        <Content name="SkyboxLf"><url>rbxassetid://6444884337</url></Content>
        <Content name="SkyboxRt"><url>rbxassetid://6444884337</url></Content>
        <Content name="SkyboxUp"><url>rbxassetid://6412503613</url></Content>
      </Properties>
    </Item>
    <Item class="Atmosphere">
      <Properties>
        <string name="Name">Atmosphere</string>
        <float name="Density">0.32</float>
        <float name="Offset">0.2</float>
        <float name="Glare">0.4</float>
        <float name="Haze">1.6</float>
        <Color3 name="Color"><R>0.941176</R><G>0.803922</G><B>0.588235</B></Color3>
        <Color3 name="Decay"><R>0.803922</R><G>0.588235</G><B>0.411765</B></Color3>
      </Properties>
    </Item>
  </Item>
  <Item class="ReplicatedStorage">
    <Properties>
      <string name="Name">ReplicatedStorage</string>
    </Properties>
    <Item class="Folder">
      <Properties>
        <string name="Name">Assets</string>
      </Properties>
{assets_children_xml}
{naruto_landmarks_xml}
{naruto_props_xml}
    </Item>
    <Item class="Folder">
      <Properties>
        <string name="Name">Shared</string>
      </Properties>
{shared_xml}
    </Item>
    <Item class="Folder">
      <Properties>
        <string name="Name">ThirdParty</string>
      </Properties>
{third_party_xml}
    </Item>
{reposo_xml}
{ataques_xml}
{gallery_xml}
  </Item>
  <Item class="ServerStorage">
    <Properties>
      <string name="Name">ServerStorage</string>
    </Properties>
{boss_reloj_asset_xml}
{vetto_xml}
{jogo_xml}
{sukuna_preview_xml}
  </Item>
  <Item class="ServerScriptService">
    <Properties>
      <string name="Name">ServerScriptService</string>
    </Properties>
    <Item class="Folder">
      <Properties>
        <string name="Name">Server</string>
      </Properties>
{server_xml}
    </Item>
  </Item>
  <Item class="StarterPlayer">
    <Properties>
      <string name="Name">StarterPlayer</string>
    </Properties>
    <Item class="StarterPlayerScripts">
      <Properties>
        <string name="Name">StarterPlayerScripts</string>
      </Properties>
      <Item class="Folder">
        <Properties>
          <string name="Name">Client</string>
        </Properties>
{client_xml}
      </Item>
    </Item>
  </Item>
</roblox>
"""

    if SHARED_STRINGS:
        table = ET.Element("SharedStrings")
        for digest, value in SHARED_STRINGS.items():
            ET.SubElement(table, "SharedString", {"md5": digest}).text = value
        rbxlx = rbxlx.replace("</roblox>", ET.tostring(table, encoding="unicode") + "\n</roblox>")

    out_path = ROOT / "SalvandoDimensiones_Offline.rbxlx"
    out_path.write_text(rbxlx, encoding="utf-8")
    ET.fromstring(rbxlx)
    print(f"OK: Generado y validado {out_path.name} ({out_path.stat().st_size} bytes)")


if __name__ == "__main__":
    build()
