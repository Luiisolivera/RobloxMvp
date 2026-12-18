"""Empaqueta recursivamente todos los scripts Luau de src/ en un archivo SalvandoDimensiones_Offline.rbxlx para pruebas locales rápidas sin Rojo.

IMPORTANTE: El Place maestro colaborativo con los modelos 3D (como ReplicatedStorage.Assets.CommonEnemy)
vive en Roblox Cloud (placeId: 71010396569731). Para trabajar sin borrar modelos 3D usa Rojo (default.project.json)
o el MCP de Roblox_Studio en Antigravity, NO sobrescribas el Place en la nube con este .rbxlx offline.
"""

from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parent


def cdata(text: str) -> str:
    return "<![CDATA[" + text.replace("]]>", "]]]]><![CDATA[>") + "]]>"


def script_class_and_name(file_path: Path) -> tuple[str, str]:
    name = file_path.name
    if name.endswith(".server.luau"):
        return "Script", name[: -len(".server.luau")]
    if name.endswith(".client.luau"):
        return "LocalScript", name[: -len(".client.luau")]
    if name.endswith(".luau"):
        return "ModuleScript", name[: -len(".luau")]
    raise ValueError(f"Extensión no soportada: {file_path}")


INIT_SCRIPT_CANDIDATES = (
    ("init.server.luau", "Script"),
    ("init.client.luau", "LocalScript"),
    ("init.luau", "ModuleScript"),
)


def find_init_script(dir_path: Path) -> tuple[Path, str] | None:
    for filename, cls in INIT_SCRIPT_CANDIDATES:
        candidate = dir_path / filename
        if candidate.is_file():
            return candidate, cls
    return None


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
                source = init_path.read_text(encoding="utf-8")
                disabled = f'\n{pad}    <bool name="Disabled">false</bool>' if cls in ("Script", "LocalScript") else ""
                children_xml = render_directory(entry, indent + 2, {init_path.name})
                children_block = f"{children_xml}\n" if children_xml else ""
                items.append(
                    f'{pad}<Item class="{cls}">\n'
                    f"{pad}  <Properties>\n"
                    f'{pad}    <string name="Name">{entry.name}</string>{disabled}\n'
                    f'{pad}    <ProtectedString name="Source">{cdata(source)}</ProtectedString>\n'
                    f"{pad}  </Properties>\n"
                    f"{children_block}{pad}</Item>"
                )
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
        elif entry.is_file() and entry.name.endswith(".luau"):
            cls, item_name = script_class_and_name(entry)
            source = entry.read_text(encoding="utf-8")
            disabled = f'\n{pad}    <bool name="Disabled">false</bool>' if cls in ("Script", "LocalScript") else ""
            items.append(
                f'{pad}<Item class="{cls}">\n'
                f"{pad}  <Properties>\n"
                f'{pad}    <string name="Name">{item_name}</string>{disabled}\n'
                f'{pad}    <ProtectedString name="Source">{cdata(source)}</ProtectedString>\n'
                f"{pad}  </Properties>\n"
                f"{pad}</Item>"
            )

    return "\n".join(items)


def build() -> None:
    shared_xml = render_directory(ROOT / "src" / "shared", 6)
    server_xml = render_directory(ROOT / "src" / "server", 6)
    client_xml = render_directory(ROOT / "src" / "client", 8)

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
    </Properties>
  </Item>
  <Item class="ReplicatedStorage">
    <Properties>
      <string name="Name">ReplicatedStorage</string>
    </Properties>
    <Item class="Folder">
      <Properties>
        <string name="Name">Assets</string>
      </Properties>
    </Item>
    <Item class="Folder">
      <Properties>
        <string name="Name">Shared</string>
      </Properties>
{shared_xml}
    </Item>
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

    out_path = ROOT / "SalvandoDimensiones_Offline.rbxlx"
    out_path.write_text(rbxlx, encoding="utf-8")
    ET.fromstring(rbxlx)
    print(f"OK: Generado y validado {out_path.name} ({out_path.stat().st_size} bytes)")


if __name__ == "__main__":
    build()
