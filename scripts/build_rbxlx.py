#!/usr/bin/env python3
"""
Genera AquaGranja.rbxlx (archivo XML nativo de Roblox Studio) a partir de src/
siguiendo exactamente las convenciones de Rojo (init.server.luau, init.client.luau, etc.).
"""

import pathlib
import sys
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / "src"
OUT = ROOT / "AquaGranja.rbxlx"

ref_counter = 0


def next_ref() -> str:
    global ref_counter
    ref_counter += 1
    return f"RBX{ref_counter:06X}"


def cdata_escape(text: str) -> str:
    # Evitar cierre accidental de CDATA si existiera ]]> en el código
    return text.replace("]]>", "]]]]><![CDATA[>")


def xml_escape(text: str) -> str:
    return (
        text.replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
        .replace('"', "&quot;")
    )


def script_class_and_name(path: pathlib.Path) -> tuple[str, str]:
    name = path.name
    if name.endswith(".server.luau"):
        return "Script", name[: -len(".server.luau")]
    if name.endswith(".client.luau"):
        return "LocalScript", name[: -len(".client.luau")]
    if name.endswith(".luau"):
        return "ModuleScript", name[: -len(".luau")]
    raise ValueError(f"Extensión no soportada: {path}")


def build_script_xml(class_name: str, name: str, source: str, children_xml: list[str], indent: str) -> str:
    ref = next_ref()
    lines = [
        f'{indent}<Item class="{class_name}" referent="{ref}">',
        f"{indent}\t<Properties>",
        f'{indent}\t\t<string name="Name">{xml_escape(name)}</string>',
        f'{indent}\t\t<ProtectedString name="Source"><![CDATA[{cdata_escape(source)}]]></ProtectedString>',
        f"{indent}\t</Properties>",
    ]
    lines.extend(children_xml)
    lines.append(f"{indent}</Item>")
    return "\n".join(lines)


def build_dir_xml(directory: pathlib.Path, indent: str) -> str:
    init_server = directory / "init.server.luau"
    init_client = directory / "init.client.luau"
    init_module = directory / "init.luau"

    entries = sorted(directory.iterdir(), key=lambda p: (p.is_file(), p.name.lower()))
    children_xml: list[str] = []

    for entry in entries:
        if entry.name in ("init.server.luau", "init.client.luau", "init.luau"):
            continue
        if entry.is_dir():
            children_xml.append(build_dir_xml(entry, indent + "\t"))
        elif entry.is_file() and entry.suffix == ".luau":
            cls, item_name = script_class_and_name(entry)
            children_xml.append(
                build_script_xml(cls, item_name, entry.read_text(encoding="utf-8"), [], indent + "\t")
            )

    if init_server.exists():
        return build_script_xml("Script", directory.name, init_server.read_text(encoding="utf-8"), children_xml, indent)
    if init_client.exists():
        return build_script_xml("LocalScript", directory.name, init_client.read_text(encoding="utf-8"), children_xml, indent)
    if init_module.exists():
        return build_script_xml("ModuleScript", directory.name, init_module.read_text(encoding="utf-8"), children_xml, indent)

    ref = next_ref()
    lines = [
        f'{indent}<Item class="Folder" referent="{ref}">',
        f"{indent}\t<Properties>",
        f'{indent}\t\t<string name="Name">{xml_escape(directory.name)}</string>',
        f"{indent}\t</Properties>",
    ]
    lines.extend(children_xml)
    lines.append(f"{indent}</Item>")
    return "\n".join(lines)


def build_service_children(service_dir: pathlib.Path, indent: str) -> list[str]:
    result: list[str] = []
    for entry in sorted(service_dir.iterdir(), key=lambda p: (p.is_file(), p.name.lower())):
        if entry.is_dir():
            result.append(build_dir_xml(entry, indent))
        elif entry.is_file() and entry.suffix == ".luau":
            cls, item_name = script_class_and_name(entry)
            result.append(build_script_xml(cls, item_name, entry.read_text(encoding="utf-8"), [], indent))
    return result


def build_place() -> str:
    rep_children = build_service_children(SRC / "ReplicatedStorage", "\t\t")
    sss_children = build_service_children(SRC / "ServerScriptService", "\t\t")
    sps_children = build_service_children(SRC / "StarterPlayer" / "StarterPlayerScripts", "\t\t\t")

    lines = [
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">',
        "\t<External>null</External>",
        "\t<External>nil</External>",
        f'\t<Item class="Workspace" referent="{next_ref()}">',
        "\t\t<Properties>",
        '\t\t\t<string name="Name">Workspace</string>',
        '\t\t\t<bool name="FilteringEnabled">true</bool>',
        "\t\t</Properties>",
        "\t</Item>",
        f'\t<Item class="Lighting" referent="{next_ref()}">',
        "\t\t<Properties>",
        '\t\t\t<string name="Name">Lighting</string>',
        "\t\t</Properties>",
        "\t</Item>",
        f'\t<Item class="ReplicatedStorage" referent="{next_ref()}">',
        "\t\t<Properties>",
        '\t\t\t<string name="Name">ReplicatedStorage</string>',
        "\t\t</Properties>",
        *rep_children,
        "\t</Item>",
        f'\t<Item class="ServerScriptService" referent="{next_ref()}">',
        "\t\t<Properties>",
        '\t\t\t<string name="Name">ServerScriptService</string>',
        "\t\t</Properties>",
        *sss_children,
        "\t</Item>",
        f'\t<Item class="StarterGui" referent="{next_ref()}">',
        "\t\t<Properties>",
        '\t\t\t<string name="Name">StarterGui</string>',
        "\t\t</Properties>",
        "\t</Item>",
        f'\t<Item class="StarterPack" referent="{next_ref()}">',
        "\t\t<Properties>",
        '\t\t\t<string name="Name">StarterPack</string>',
        "\t\t</Properties>",
        "\t</Item>",
        f'\t<Item class="StarterPlayer" referent="{next_ref()}">',
        "\t\t<Properties>",
        '\t\t\t<string name="Name">StarterPlayer</string>',
        "\t\t</Properties>",
        f'\t\t<Item class="StarterPlayerScripts" referent="{next_ref()}">',
        "\t\t\t<Properties>",
        '\t\t\t\t<string name="Name">StarterPlayerScripts</string>',
        "\t\t\t</Properties>",
        *sps_children,
        "\t\t</Item>",
        f'\t\t<Item class="StarterCharacterScripts" referent="{next_ref()}">',
        "\t\t\t<Properties>",
        '\t\t\t\t<string name="Name">StarterCharacterScripts</string>',
        "\t\t\t</Properties>",
        "\t\t</Item>",
        "\t</Item>",
        "</roblox>",
        "",
    ]
    return "\n".join(lines)


def main() -> int:
    xml_text = build_place()
    # Validar que el XML esté bien formado
    root = ET.fromstring(xml_text)
    OUT.write_text(xml_text, encoding="utf-8")

    # Mostrar árbol generado
    def dump(elem: ET.Element, depth: int = 0):
        cls = elem.attrib.get("class")
        if cls:
            name_node = elem.find("./Properties/string[@name='Name']")
            name = name_node.text if name_node is not None else "?"
            print("  " * depth + f"- [{cls}] {name}")
        for child in elem:
            if child.tag == "Item":
                dump(child, depth + 1)

    print(f"Generado correctamente: {OUT} ({len(xml_text)} bytes)")
    dump(root)
    return 0


if __name__ == "__main__":
    sys.exit(main())
