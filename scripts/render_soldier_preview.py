from __future__ import annotations

import argparse
import subprocess
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

import render_viewmodel_preview as vm


ROOT = Path(__file__).resolve().parent.parent
LUAU = ROOT / ".tools" / "luau" / "luau.exe"
EXPORTER = ROOT / "scripts" / "export_soldier_visual_spec.luau"

ANCHORS = {
    "Head": np.array([0.0, 2.85, 0.0]),
    "UpperTorso": np.array([0.0, 1.55, 0.0]),
    "LowerTorso": np.array([0.0, 0.72, 0.0]),
    "LeftUpperArm": np.array([-1.23, 1.70, 0.0]),
    "RightUpperArm": np.array([1.23, 1.70, 0.0]),
    "LeftLowerArm": np.array([-1.23, 0.95, 0.0]),
    "RightLowerArm": np.array([1.23, 0.95, 0.0]),
    "LeftUpperLeg": np.array([-0.48, -0.18, 0.0]),
    "RightUpperLeg": np.array([0.48, -0.18, 0.0]),
    "LeftLowerLeg": np.array([-0.48, -0.82, 0.0]),
    "RightLowerLeg": np.array([0.48, -0.82, 0.0]),
}

BODY = [
    ("Head", [1.82, 1.0, 1.0], [0, 2.85, 0]),
    ("UpperTorso", [2.0, 1.6, 1.0], [0, 1.55, 0]),
    ("LowerTorso", [1.75, 0.8, 0.9], [0, 0.72, 0]),
    ("LeftUpperArm", [0.7, 1.55, 0.7], [-1.23, 1.58, 0]),
    ("RightUpperArm", [0.7, 1.55, 0.7], [1.23, 1.58, 0]),
    ("LeftUpperLeg", [0.82, 1.8, 0.82], [-0.48, -0.35, 0]),
    ("RightUpperLeg", [0.82, 1.8, 0.82], [0.48, -0.35, 0]),
]


def parse():
    completed = subprocess.run(
        [str(LUAU), str(EXPORTER)],
        cwd=ROOT,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        check=False,
    )
    if completed.returncode != 0:
        raise RuntimeError(completed.stderr.strip())
    version = standard = reinforced = 0
    palettes: dict[str, dict[str, tuple[int, int, int]]] = {}
    parts = []
    for raw in completed.stdout.splitlines():
        fields = raw.split("\t")
        if fields[0] == "SPEC":
            version, standard, reinforced = map(int, fields[1:4])
        elif fields[0] == "PALETTE":
            palettes.setdefault(fields[1], {})[fields[2]] = tuple(map(int, fields[3:6]))
        elif fields[0] == "PART":
            parts.append({
                "name": fields[1],
                "anchor": fields[2],
                "size": np.array(list(map(float, fields[4:7]))),
                "position": np.array(list(map(float, fields[7:10]))),
                "rotation": np.array(list(map(float, fields[10:13]))),
                "color": fields[13],
                "material": fields[14],
                "shape": fields[15],
                "minimum": fields[16],
            })
    return version, standard, reinforced, palettes, parts


def profile(faction: str, palette, parts, reinforced: bool):
    prefix = faction + "_"
    for key, color in palette.items():
        vm.COLORS[prefix + key] = color
    vm.COLORS[prefix + "Skin"] = (173, 130, 98)
    assembled = [
        vm.Part(name, np.array(size), np.array(position), np.zeros(3), prefix + ("Skin" if name == "Head" else "Fabric"), "Fabric", "Block", "Static", 0)
        for name, size, position in BODY
    ]
    for part in parts:
        if part["minimum"] == "ARMOR_REINFORCED" and not reinforced:
            continue
        assembled.append(vm.Part(
            part["name"],
            part["size"],
            ANCHORS[part["anchor"]] + part["position"],
            part["rotation"],
            prefix + part["color"],
            part["material"],
            part["shape"],
            "Static",
            0,
        ))
    return vm.Profile(
        id=faction,
        weapon_name=faction,
        silhouette="REINFORCED" if reinforced else "STANDARD",
        muzzle_flash_particles=0,
        expected_parts=len(assembled),
        parts=assembled,
    )


def render(output: Path):
    version, standard, reinforced, palettes, parts = parse()
    factions = ["Vanguard", "Aegis", "Nomad"]
    image = Image.new("RGB", (1900, 1080), (8, 12, 17))
    draw = ImageDraw.Draw(image)
    title = vm.load_font(34, bold=True)
    heading = vm.load_font(24, bold=True)
    body = vm.load_font(16)
    draw.text((50, 28), "TRI-FRONT • THREE-FACTION SOLDIER ARMOR", font=title, fill=(239, 224, 185))
    draw.text((52, 76), f"SoldierVisualSpec v{version} • STANDARD {standard} parts • REINFORCED {reinforced} parts", font=body, fill=(150, 166, 188))
    accents = {"Vanguard": (255, 112, 28), "Aegis": (42, 188, 255), "Nomad": (174, 255, 48)}
    for index, faction in enumerate(factions):
        left = 50 + index * 615
        accent = accents[faction]
        draw.rounded_rectangle((left, 120, left + 575, 1015), radius=20, fill=(18, 23, 31), outline=accent, width=3)
        draw.text((left + 24, 140), faction.upper(), font=heading, fill=accent)
        standard_profile = profile(faction, palettes[faction], parts, False)
        reinforced_profile = profile(faction, palettes[faction], parts, True)
        standard_image = vm.render_profile_view(standard_profile, (525, 365), np.array([1.1, 0.35, 1.15]))
        reinforced_image = vm.render_profile_view(reinforced_profile, (525, 365), np.array([1.1, 0.35, 1.15]))
        image.paste(standard_image.convert("RGB"), (left + 25, 195))
        image.paste(reinforced_image.convert("RGB"), (left + 25, 610))
        draw.text((left + 34, 555), f"STANDARD • {standard} EQUIPMENT PARTS", font=body, fill=(175, 188, 205))
        draw.text((left + 34, 970), f"REINFORCED • {reinforced} EQUIPMENT PARTS", font=body, fill=accent)
    output.parent.mkdir(parents=True, exist_ok=True)
    image.save(output, "PNG", optimize=True)
    return version, standard, reinforced


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, default=ROOT / "artifacts" / "soldier-visual-review.png")
    args = parser.parse_args()
    version, standard, reinforced = render(args.output.resolve())
    print(f"SOLDIER_PREVIEW_OK version={version} parts={standard}/{reinforced} output={args.output.resolve()}")


if __name__ == "__main__":
    main()
