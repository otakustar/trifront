from __future__ import annotations

import argparse
import math
import subprocess
from dataclasses import dataclass, replace
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from render_vehicle_preview import VehiclePart, transformed_mesh
from render_viewmodel_preview import camera_basis, load_font, rotation_matrix


ROOT = Path(__file__).resolve().parent.parent
LUAU = ROOT / ".tools" / "luau" / "luau.exe"
EXPORTER = ROOT / "scripts" / "export_environment_visual_spec.luau"
FACTIONS = ("Vanguard", "Aegis", "Nomad")
FACTION_LABELS = {
    "Vanguard": "赤焰 · RED STEEL",
    "Aegis": "苍穹 · COBALT",
    "Nomad": "荒原 · VERDANT",
}
SECTOR_YAWS = {
    "Vanguard": 0.0,
    "Aegis": 120.0,
    "Nomad": -120.0,
}
CLEARANCE_COLORS = {
    "OwnedSpawn": (126, 255, 167, 255),
    "CaptureCore": (255, 226, 93, 255),
    "TankForwardLane": (255, 142, 74, 255),
    "JetRunway": (76, 202, 255, 255),
    "InfantryFrontGate": (219, 117, 255, 255),
}
ANCHOR_COLORS = {
    "Capture": (255, 226, 93, 255),
    "OwnedSpawn": (126, 255, 167, 255),
    "ReinforcementSpawn": (182, 255, 206, 255),
    "TankSpawn": (255, 142, 74, 255),
    "JetSpawn": (76, 202, 255, 255),
}


@dataclass
class ClearanceZone:
    name: str
    x: float
    z: float
    half_x: float
    half_z: float


@dataclass
class SceneEntry:
    part: VehiclePart
    faction: str
    yaw: float = 0.0


@dataclass
class EnvironmentSpec:
    faction_version: int
    base_version: int
    battlefield_version: int
    base_budget: int
    battlefield_budget: int
    shared_count: int
    variant_count: int
    core_count: int
    sector_count: int
    sector_copies: int
    teams: dict[str, tuple[int, int, int]]
    colors: dict[tuple[str, str], tuple[int, int, int]]
    base_parts: list[VehiclePart]
    battlefield_parts: list[VehiclePart]
    clearances: list[ClearanceZone]
    anchors: dict[str, np.ndarray]
    map_half_size: float
    ground_thickness: float
    ground_color: tuple[int, int, int]
    ground_material: str
    road_width: float
    road_thickness: float
    road_center_y: float
    jet_access_policy: int
    jet_access_radius: float
    jet_access_half_height: float
    jet_access_sample_spacing: float
    jet_access_door_width: float
    jet_access_door_clear_height: float
    jet_access_route: list[np.ndarray]


def parse_export() -> EnvironmentSpec:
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
        raise RuntimeError(f"Environment Luau export failed: {completed.stderr.strip()}")

    versions = (0, 0, 0)
    base_budget = battlefield_budget = 0
    shared_count = variant_count = core_count = sector_count = sector_copies = 0
    teams: dict[str, tuple[int, int, int]] = {}
    colors: dict[tuple[str, str], tuple[int, int, int]] = {}
    base_parts: list[VehiclePart] = []
    battlefield_parts: list[VehiclePart] = []
    clearances: list[ClearanceZone] = []
    anchors: dict[str, np.ndarray] = {}
    map_half_size = ground_thickness = road_width = road_thickness = road_center_y = 0.0
    ground_color = (0, 0, 0)
    ground_material = ""
    jet_access_policy = 0
    jet_access_radius = jet_access_half_height = jet_access_sample_spacing = 0.0
    jet_access_door_width = jet_access_door_clear_height = 0.0
    jet_access_route: list[np.ndarray] = []

    for raw_line in completed.stdout.splitlines():
        fields = raw_line.split("\t")
        if not fields:
            continue
        if fields[0] == "SPEC":
            versions = (int(fields[1]), int(fields[2]), int(fields[3]))
            base_budget = int(fields[4])
            battlefield_budget = int(fields[5])
            shared_count = int(fields[6])
            variant_count = int(fields[7])
            core_count = int(fields[8])
            sector_count = int(fields[9])
            sector_copies = int(fields[10])
        elif fields[0] == "WORLD":
            map_half_size = float(fields[1])
            ground_thickness = float(fields[2])
            ground_color = (int(fields[3]), int(fields[4]), int(fields[5]))
            ground_material = fields[6]
            road_width = float(fields[7])
            road_thickness = float(fields[8])
            road_center_y = float(fields[9])
        elif fields[0] == "TEAM":
            teams[fields[1]] = (int(fields[2]), int(fields[3]), int(fields[4]))
        elif fields[0] == "COLOR":
            colors[(fields[1], fields[2])] = (int(fields[3]), int(fields[4]), int(fields[5]))
        elif fields[0] == "CLEARANCE":
            clearances.append(
                ClearanceZone(
                    name=fields[1],
                    x=float(fields[2]),
                    z=float(fields[3]),
                    half_x=float(fields[4]),
                    half_z=float(fields[5]),
                )
            )
        elif fields[0] == "ANCHOR":
            anchors[fields[1]] = np.array([float(fields[2]), float(fields[3]), float(fields[4])])
        elif fields[0] == "JET_ACCESS":
            jet_access_policy = int(fields[1])
            jet_access_radius = float(fields[2])
            jet_access_half_height = float(fields[3])
            jet_access_sample_spacing = float(fields[4])
            jet_access_door_width = float(fields[5])
            jet_access_door_clear_height = float(fields[6])
        elif fields[0] == "JET_ACCESS_POINT":
            expected_index = len(jet_access_route) + 1
            if int(fields[1]) != expected_index:
                raise RuntimeError("Jet access points are out of order")
            jet_access_route.append(np.array([float(fields[2]), float(fields[3]), float(fields[4])]))
        elif fields[0] == "PART":
            part = VehiclePart(
                vehicle=fields[1],
                group=fields[2],
                name=fields[3],
                size=np.array([float(fields[4]), float(fields[5]), float(fields[6])]),
                position=np.array([float(fields[7]), float(fields[8]), float(fields[9])]),
                rotation=np.array([float(fields[10]), float(fields[11]), float(fields[12])]),
                color=fields[13],
                material=fields[14],
                shape=fields[15],
                role=fields[16],
                transparency=float(fields[17]),
                can_collide=fields[18] == "1",
                can_query=fields[19] == "1",
                faction_tint=fields[13] == "Team",
            )
            (base_parts if part.vehicle == "Base" else battlefield_parts).append(part)

    base_shared = sum(part.group == "Shared" for part in base_parts)
    base_extras = sum(part.group == "Extra" for part in base_parts)
    base_variants = {
        faction: sum(part.group == faction for part in base_parts)
        for faction in FACTIONS
    }
    actual_core = sum(part.group == "Core" for part in battlefield_parts)
    actual_sector = sum(part.group == "Sector" for part in battlefield_parts)
    actual_world = sum(part.group == "World" for part in battlefield_parts)
    if (
        versions != (5, 18, 17)
        or set(teams) != set(FACTIONS)
        or any(sum(1 for key in colors if key[0] == faction) != 14 for faction in ("Neutral",) + FACTIONS)
        or base_shared != shared_count
        or base_extras != 2
        or any(count != variant_count for count in base_variants.values())
        or base_budget != shared_count + variant_count
        or actual_core != core_count
        or actual_sector != sector_count
        or actual_world != 3
        or battlefield_budget != core_count + sector_count * sector_copies
        or sector_copies != 3
        or len(clearances) != 5
        or len(anchors) != 5
        or map_half_size != 850
        or ground_thickness != 12
        or ground_color != (78, 111, 63)
        or ground_material != "Grass"
        or road_width != 34
        or road_thickness != 0.6
        or road_center_y != 0.3
        or jet_access_policy != 1
        or jet_access_radius != 2
        or jet_access_half_height < 2.4
        or jet_access_sample_spacing > 1
        or jet_access_door_width < jet_access_radius * 2 + 3
        or jet_access_door_clear_height < jet_access_half_height * 2 + 3
        or len(jet_access_route) != 6
    ):
        raise RuntimeError("Exported environment specification is incomplete or stale")

    return EnvironmentSpec(
        faction_version=versions[0],
        base_version=versions[1],
        battlefield_version=versions[2],
        base_budget=base_budget,
        battlefield_budget=battlefield_budget,
        shared_count=shared_count,
        variant_count=variant_count,
        core_count=core_count,
        sector_count=sector_count,
        sector_copies=sector_copies,
        teams=teams,
        colors=colors,
        base_parts=base_parts,
        battlefield_parts=battlefield_parts,
        clearances=clearances,
        anchors=anchors,
        map_half_size=map_half_size,
        ground_thickness=ground_thickness,
        ground_color=ground_color,
        ground_material=ground_material,
        road_width=road_width,
        road_thickness=road_thickness,
        road_center_y=road_center_y,
        jet_access_policy=jet_access_policy,
        jet_access_radius=jet_access_radius,
        jet_access_half_height=jet_access_half_height,
        jet_access_sample_spacing=jet_access_sample_spacing,
        jet_access_door_width=jet_access_door_width,
        jet_access_door_clear_height=jet_access_door_clear_height,
        jet_access_route=jet_access_route,
    )


def scene_mesh(entry: SceneEntry) -> tuple[np.ndarray, list[tuple[int, ...]]]:
    vertices, faces = transformed_mesh(entry.part)
    if abs(entry.yaw) > 1e-6:
        yaw_rotation = rotation_matrix(np.array([0.0, entry.yaw, 0.0]))
        vertices = vertices @ yaw_rotation.T
    return vertices, faces


def resolve_color(spec: EnvironmentSpec, entry: SceneEntry) -> tuple[int, int, int]:
    if entry.part.color == "Team":
        return spec.teams[entry.faction]
    if entry.part.color == "TeamDark":
        return tuple(int(channel * 0.78) for channel in spec.teams[entry.faction])
    palette = entry.faction if entry.part.vehicle == "Base" else "Neutral"
    return spec.colors.get((palette, entry.part.color), (104, 106, 106))


def shaded_color(base: tuple[int, int, int], intensity: float, material: str) -> tuple[int, int, int, int]:
    boost = 1.14 if material == "Neon" else 1.06 if material in {"Metal", "DiamondPlate"} else 1.0
    factor = max(0.36, min(1.2, intensity * boost))
    alpha = 190 if material == "Glass" else 255
    return tuple(max(0, min(255, int(channel * factor))) for channel in base) + (alpha,)


def render_scene(
    spec: EnvironmentSpec,
    entries: list[SceneEntry],
    size: tuple[int, int],
    camera_direction: np.ndarray,
    *,
    clearances: list[ClearanceZone] | None = None,
    anchors: dict[str, np.ndarray] | None = None,
    jet_access_route: list[np.ndarray] | None = None,
    background: tuple[int, int, int] | None = None,
) -> Image.Image:
    width, height = size
    right, up, toward_camera = camera_basis(camera_direction)
    light = np.array([0.35, 0.88, 0.34])
    light /= np.linalg.norm(light)
    polygons: list[tuple[float, np.ndarray, tuple[int, int, int, int], str, str]] = []
    all_projected: list[list[float]] = []

    for entry in entries:
        part = entry.part
        if part.transparency >= 0.98:
            continue
        vertices, faces = scene_mesh(entry)
        projected = np.column_stack((vertices @ right, vertices @ up))
        all_projected.extend(projected.tolist())
        for face in faces:
            face_vertices = vertices[list(face)]
            edge_a = face_vertices[1] - face_vertices[0]
            edge_b = face_vertices[2] - face_vertices[0]
            normal = np.cross(edge_a, edge_b)
            magnitude = np.linalg.norm(normal)
            if magnitude <= 1e-8:
                continue
            normal /= magnitude
            if float(np.dot(normal, toward_camera)) <= 0.012:
                continue
            intensity = 0.54 + 0.46 * max(0.0, float(np.dot(normal, light)))
            fill = shaded_color(resolve_color(spec, entry), intensity, part.material)
            fill = fill[:3] + (int(fill[3] * max(0.04, 1.0 - part.transparency)),)
            polygons.append(
                (float(np.mean(face_vertices @ toward_camera)), projected[list(face)], fill, part.material, part.shape)
            )
    if jet_access_route:
        all_projected.extend(
            np.column_stack((np.array(jet_access_route) @ right, np.array(jet_access_route) @ up)).tolist()
        )

    points = np.array(all_projected)
    minimum = points.min(axis=0)
    maximum = points.max(axis=0)
    span = np.maximum(maximum - minimum, 0.001)
    padding = 24
    scale = min((width - padding * 2) / span[0], (height - padding * 2) / span[1])
    center = (minimum + maximum) * 0.5

    def screen_point(point_3d: np.ndarray) -> tuple[float, float]:
        projected = np.array([float(point_3d @ right), float(point_3d @ up)])
        return (
            width * 0.5 + (projected[0] - center[0]) * scale,
            height * 0.5 - (projected[1] - center[1]) * scale,
        )

    canvas = Image.new("RGBA", size, (background or (12, 17, 23)) + (255,))
    draw = ImageDraw.Draw(canvas, "RGBA")
    draw.rounded_rectangle((2, 2, width - 3, height - 3), radius=12, outline=(67, 81, 99, 255), width=2)

    for _, polygon, fill, material, shape in sorted(polygons, key=lambda item: item[0]):
        screen = [
            (
                width * 0.5 + (point[0] - center[0]) * scale,
                height * 0.5 - (point[1] - center[1]) * scale,
            )
            for point in polygon
        ]
        if material == "Glass":
            outline = (108, 222, 242, 255)
        elif shape == "Cylinder":
            outline = None
        else:
            outline = tuple(max(9, int(channel * 0.42)) for channel in fill[:3]) + (255,)
        if fill[3] < 255:
            overlay = Image.new("RGBA", size, (0, 0, 0, 0))
            ImageDraw.Draw(overlay, "RGBA").polygon(screen, fill=fill, outline=outline)
            canvas = Image.alpha_composite(canvas, overlay)
            draw = ImageDraw.Draw(canvas, "RGBA")
        else:
            draw.polygon(screen, fill=fill, outline=outline)

    if clearances:
        for zone in clearances:
            corners = [
                np.array([zone.x - zone.half_x, 2.85, zone.z - zone.half_z]),
                np.array([zone.x + zone.half_x, 2.85, zone.z - zone.half_z]),
                np.array([zone.x + zone.half_x, 2.85, zone.z + zone.half_z]),
                np.array([zone.x - zone.half_x, 2.85, zone.z + zone.half_z]),
            ]
            screen = [screen_point(point) for point in corners]
            screen.append(screen[0])
            draw.line(screen, fill=CLEARANCE_COLORS[zone.name], width=3, joint="curve")
    if anchors:
        for name, point in anchors.items():
            location = screen_point(point + np.array([0.0, 2.9, 0.0]))
            radius = 5
            draw.ellipse(
                (location[0] - radius, location[1] - radius, location[0] + radius, location[1] + radius),
                fill=ANCHOR_COLORS[name],
                outline=(8, 12, 16, 255),
                width=1,
            )
    if jet_access_route:
        route_screen = [screen_point(point + np.array([0.0, 0.2, 0.0])) for point in jet_access_route]
        draw.line(route_screen, fill=(255, 244, 112, 255), width=5, joint="curve")
        for index, location in enumerate(route_screen):
            radius = 6 if index in {0, len(route_screen) - 1} else 3
            draw.ellipse(
                (location[0] - radius, location[1] - radius, location[0] + radius, location[1] + radius),
                fill=(255, 244, 112, 255),
                outline=(8, 12, 16, 255),
                width=1,
            )
    return canvas


def base_entries(spec: EnvironmentSpec, faction: str) -> list[SceneEntry]:
    return [
        SceneEntry(part=part, faction=faction)
        for part in spec.base_parts
        if part.group in {"Extra", "Shared", faction}
    ]


def battlefield_entries(spec: EnvironmentSpec) -> list[SceneEntry]:
    entries = [
        SceneEntry(part=part, faction="Vanguard")
        for part in spec.battlefield_parts
        if part.group in {"World", "Core"}
    ]
    sector_parts = [part for part in spec.battlefield_parts if part.group == "Sector"]
    for faction in FACTIONS:
        entries.extend(SceneEntry(part=part, faction=faction, yaw=SECTOR_YAWS[faction]) for part in sector_parts)
    return entries


def render(output: Path) -> tuple[int, int, int, int, int, int]:
    spec = parse_export()
    width, height = 2500, 1550
    image = Image.new("RGB", (width, height), (8, 11, 16))
    draw = ImageDraw.Draw(image)
    title_font = load_font(36, bold=True)
    subtitle_font = load_font(18)
    faction_font = load_font(26, bold=True)
    heading_font = load_font(18, bold=True)
    small_font = load_font(15)

    draw.text((46, 24), "TRI-FRONT  ·  ENVIRONMENT VISUAL REVIEW", font=title_font, fill=(244, 229, 192))
    draw.text(
        (48, 72),
        (
            f"权威 Luau 规格离线预览  ·  Faction v{spec.faction_version}  ·  "
            f"Base v{spec.base_version}/{spec.base_budget} parts  ·  "
            f"Battlefield v{spec.battlefield_version}/{spec.battlefield_budget} parts  ·  非 Studio 实机证据"
        ),
        font=subtitle_font,
        fill=(147, 163, 183),
    )

    panel_gap = 18
    margin = 38
    panel_width = (width - margin * 2 - panel_gap * 2) // 3
    panel_top = 108
    panel_height = 590
    for index, faction in enumerate(FACTIONS):
        left = margin + index * (panel_width + panel_gap)
        accent = spec.teams[faction]
        draw.rounded_rectangle(
            (left, panel_top, left + panel_width, panel_top + panel_height),
            radius=18,
            fill=(16, 21, 29),
            outline=accent,
            width=3,
        )
        draw.text((left + 20, panel_top + 14), FACTION_LABELS[faction], font=faction_font, fill=accent)
        default_color = spec.colors[(faction, "Concrete")]
        draw.text(
            (left + 22, panel_top + 54),
            f"BASE RGB {default_color}  ·  shared {spec.shared_count} + skyline {spec.variant_count}",
            font=small_font,
            fill=(176, 190, 208),
        )
        draw.text((left + 22, panel_top + 82), "ARCHITECTURE · TACTICAL ISO", font=heading_font, fill=(226, 232, 241))
        iso = render_scene(
            spec,
            base_entries(spec, faction),
            (panel_width - 42, 310),
            np.array([1.0, 0.72, 1.12]),
        )
        image.paste(iso.convert("RGB"), (left + 21, panel_top + 112))
        draw.text(
            (left + 22, panel_top + 438),
            "AIRFIELD SERVICE STRIP · FACTION-SPECIFIC CLOSE DETAIL",
            font=small_font,
            fill=(199, 211, 226),
        )
        airfield_entries = [
            entry
            for entry in base_entries(spec, faction)
            if entry.part.name.startswith(
                (
                    "Aircrew",
                    "JetPad",
                    "JetBoarding",
                    "TowTractor",
                    "FuelCart",
                    "MaintenanceStand",
                )
            )
        ]
        airfield_close = render_scene(
            spec,
            airfield_entries,
            (panel_width - 42, 125),
            np.array([1.0, 0.42, 1.12]),
        )
        image.paste(airfield_close.convert("RGB"), (left + 21, panel_top + 462))

    battlefield_top = 730
    draw.text((42, battlefield_top), "CENTRAL BATTLEFIELD · THREE-WAY TOP", font=heading_font, fill=(226, 232, 241))
    complete_battlefield = battlefield_entries(spec)
    overview = render_scene(
        spec,
        complete_battlefield,
        (1500, 745),
        np.array([0.08, 1.0, 0.06]),
        background=spec.ground_color,
    )
    image.paste(overview.convert("RGB"), (40, battlefield_top + 30))

    right_left = 1570
    draw.text((right_left, battlefield_top), "JET ACCESS · 56.6-STUD DIRECT ROUTE", font=heading_font, fill=(226, 232, 241))
    base_detail_entries = [
        entry
        for entry in base_entries(spec, "Vanguard")
        if entry.part.name.startswith(("Supply", "JetAccess"))
    ]
    base_detail = render_scene(
        spec,
        base_detail_entries,
        (485, 335),
        np.array([0.02, 1.0, 0.02]),
        anchors={name: spec.anchors[name] for name in ("OwnedSpawn", "JetSpawn")},
        jet_access_route=spec.jet_access_route,
    )
    image.paste(base_detail.convert("RGB"), (right_left, battlefield_top + 30))

    relay_left = right_left + 505
    draw.text((relay_left, battlefield_top), "RELAY · ISO", font=heading_font, fill=(226, 232, 241))
    relay_entries = [
        entry
        for entry in complete_battlefield
        if entry.part.group == "Core" and entry.part.name.startswith("Relay1")
    ]
    relay = render_scene(spec, relay_entries, (385, 335), np.array([0.8, 0.7, -1.0]))
    image.paste(relay.convert("RGB"), (relay_left, battlefield_top + 30))

    lane_top = battlefield_top + 392
    draw.text((right_left, lane_top), "FORWARD LANE · TRENCH / BUNKER / WRECK", font=heading_font, fill=(226, 232, 241))
    lane_entries = [
        SceneEntry(part=part, faction="Vanguard")
        for part in spec.battlefield_parts
        if part.group == "Sector"
        and -420 <= part.position[2] <= -130
    ]
    lane_entries.insert(
        0,
        SceneEntry(
            part=VehiclePart(
                vehicle="Battlefield",
                group="World",
                name="LaneRoadContext",
                size=np.array([spec.road_width, spec.road_thickness, 290.0]),
                position=np.array([0.0, spec.road_center_y, -275.0]),
                rotation=np.array([0.0, 0.0, 0.0]),
                color="Asphalt",
                material="Asphalt",
                shape="Block",
                role="WorldRoad",
                transparency=0.0,
                can_collide=True,
                can_query=True,
                faction_tint=False,
            ),
            faction="Vanguard",
        ),
    )
    lane = render_scene(
        spec,
        lane_entries,
        (890, 335),
        np.array([1.0, 0.62, 1.2]),
        background=spec.ground_color,
    )
    image.paste(lane.convert("RGB"), (right_left, lane_top + 30))

    draw.text(
        (42, height - 30),
        "离线视觉证据：检查轮廓、比例、色彩、净空与重复感；Roblox 材质、Terrain、Streaming、碰撞和真实性能仍需 Studio。",
        font=small_font,
        fill=(138, 154, 176),
    )

    output.parent.mkdir(parents=True, exist_ok=True)
    image.save(output, format="PNG", optimize=True)
    return (
        len(FACTIONS),
        spec.base_budget,
        spec.battlefield_budget,
        len(spec.clearances),
        len(spec.anchors),
        len(spec.jet_access_route),
    )


def main() -> None:
    parser = argparse.ArgumentParser(description="Render TriFront environment visuals from authoritative Luau specs")
    parser.add_argument(
        "--output",
        type=Path,
        default=ROOT / "artifacts" / "environment-visual-review.png",
    )
    args = parser.parse_args()
    output = args.output.resolve()
    factions, base_parts, battlefield_parts, clearances, anchors, access_points = render(output)
    print(
        "ENVIRONMENT_PREVIEW_OK "
        f"factions={factions} base_parts={base_parts} battlefield_parts={battlefield_parts} "
        f"clearances={clearances} anchors={anchors} jet_access=1/{access_points} output={output}"
    )


if __name__ == "__main__":
    main()
