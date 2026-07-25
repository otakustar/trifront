from __future__ import annotations

import argparse
import math
import subprocess
from dataclasses import dataclass
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from render_viewmodel_preview import camera_basis, load_font, rotation_matrix


ROOT = Path(__file__).resolve().parent.parent
LUAU = ROOT / ".tools" / "luau" / "luau.exe"
EXPORTER = ROOT / "scripts" / "export_vehicle_visual_spec.luau"
FACTIONS = ("Vanguard", "Aegis", "Nomad")
BOARDING_ROUTES = ("RunwayExterior", "Nose", "Tail", "LeftWing", "RightWing")
ROUTE_COLORS = {
    "RunwayExterior": (94, 255, 143, 230),
    "Nose": (78, 222, 255, 230),
    "Tail": (255, 213, 88, 230),
    "LeftWing": (220, 117, 255, 230),
    "RightWing": (255, 128, 92, 230),
}
FACTION_LABELS = {
    "Vanguard": "赤焰 · RED STEEL",
    "Aegis": "苍穹 · COBALT",
    "Nomad": "荒原 · VERDANT",
}


@dataclass
class VehiclePart:
    vehicle: str
    group: str
    name: str
    size: np.ndarray
    position: np.ndarray
    rotation: np.ndarray
    color: str
    material: str
    shape: str
    role: str
    transparency: float
    can_collide: bool
    can_query: bool
    faction_tint: bool


@dataclass
class BoardingSpec:
    version: int
    anchor_name: str
    prompt_distance: float
    approach: np.ndarray
    character_radius: float
    parked_size: np.ndarray
    parked_offset: np.ndarray
    flight_size: np.ndarray
    flight_offset: np.ndarray
    routes: dict[str, list[np.ndarray]]


@dataclass
class ExportedSpec:
    faction_version: int
    tank_revision: int
    jet_revision: int
    tank_budget: int
    jet_budget: int
    team_colors: dict[str, tuple[int, int, int]]
    colors: dict[tuple[str, str, str], tuple[int, int, int]]
    parts: dict[str, list[VehiclePart]]
    boarding: BoardingSpec


def parse_export() -> ExportedSpec:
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
        raise RuntimeError(f"Vehicle Luau export failed: {completed.stderr.strip()}")

    faction_version = 0
    tank_revision = 0
    tank_budget = 0
    jet_budget = 0
    expected_tank_parts = 0
    expected_jet_parts = 0
    jet_revision = 0
    teams: dict[str, tuple[int, int, int]] = {}
    colors: dict[tuple[str, str, str], tuple[int, int, int]] = {}
    parts: dict[str, list[VehiclePart]] = {"Tank": [], "Jet": []}
    boarding: BoardingSpec | None = None

    for raw_line in completed.stdout.splitlines():
        fields = raw_line.split("\t")
        if not fields:
            continue
        if fields[0] == "SPEC":
            faction_version = int(fields[1])
            tank_revision = int(fields[2])
            tank_budget = int(fields[3])
            jet_budget = int(fields[4])
            expected_tank_parts = int(fields[5])
            expected_jet_parts = int(fields[6])
            jet_revision = int(fields[7])
        elif fields[0] == "TEAM":
            teams[fields[1]] = (int(fields[2]), int(fields[3]), int(fields[4]))
        elif fields[0] == "COLOR":
            colors[(fields[1], fields[2], fields[3])] = (
                int(fields[4]),
                int(fields[5]),
                int(fields[6]),
            )
        elif fields[0] == "BOARDING":
            boarding = BoardingSpec(
                version=int(fields[1]),
                anchor_name=fields[2],
                prompt_distance=float(fields[3]),
                approach=np.array([float(fields[4]), float(fields[5]), float(fields[6])]),
                character_radius=float(fields[7]),
                parked_size=np.array([float(fields[8]), float(fields[9]), float(fields[10])]),
                parked_offset=np.array([float(fields[11]), float(fields[12]), float(fields[13])]),
                flight_size=np.array([float(fields[14]), float(fields[15]), float(fields[16])]),
                flight_offset=np.array([float(fields[17]), float(fields[18]), float(fields[19])]),
                routes={},
            )
        elif fields[0] == "ROUTE":
            if boarding is None or (len(fields) - 2) % 3 != 0:
                raise RuntimeError("Jet boarding route appeared before a valid boarding specification")
            boarding.routes[fields[1]] = [
                np.array([float(fields[index]), float(fields[index + 1]), float(fields[index + 2])])
                for index in range(2, len(fields), 3)
            ]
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
                faction_tint=fields[20] == "1",
            )
            parts[part.vehicle].append(part)

    if (
        faction_version != 5
        or tank_revision != 6
        or jet_revision != 7
        or boarding is None
        or set(teams) != set(FACTIONS)
        or len(parts["Tank"]) != expected_tank_parts
        or len(parts["Jet"]) != expected_jet_parts
        or tank_budget != expected_tank_parts + 2
        or jet_budget != expected_jet_parts + 2
    ):
        raise RuntimeError("Exported vehicle specification is incomplete or stale")
    if any(sum(1 for key in colors if key[0] == faction) != 36 for faction in FACTIONS):
        raise RuntimeError("Faction palette export is incomplete")
    if sum(part.shape in {"Wedge", "CornerWedge"} for part in parts["Tank"]) != 13:
        raise RuntimeError("Tank wedge export does not match the audited source")
    if sum(part.shape in {"Wedge", "CornerWedge"} for part in parts["Jet"]) != 30:
        raise RuntimeError("Jet wedge export does not match the audited source")
    if not any(part.name == boarding.anchor_name for part in parts["Jet"]):
        raise RuntimeError("Jet boarding prompt anchor is missing from the export")
    if tuple(boarding.routes) != BOARDING_ROUTES:
        raise RuntimeError("Jet boarding route export does not match the audited source")
    if any(len(points) < 2 or not np.allclose(points[-1], boarding.approach) for points in boarding.routes.values()):
        raise RuntimeError("Jet boarding route does not terminate at the audited approach point")

    return ExportedSpec(
        faction_version=faction_version,
        tank_revision=tank_revision,
        jet_revision=jet_revision,
        tank_budget=tank_budget,
        jet_budget=jet_budget,
        team_colors=teams,
        colors=colors,
        parts=parts,
        boarding=boarding,
    )


def block_mesh(part: VehiclePart) -> tuple[np.ndarray, list[tuple[int, ...]]]:
    hx, hy, hz = part.size * 0.5
    vertices = np.array(
        [
            [-hx, -hy, -hz],
            [hx, -hy, -hz],
            [hx, hy, -hz],
            [-hx, hy, -hz],
            [-hx, -hy, hz],
            [hx, -hy, hz],
            [hx, hy, hz],
            [-hx, hy, hz],
        ],
        dtype=float,
    )
    faces = [
        (0, 1, 2, 3),
        (4, 7, 6, 5),
        (0, 4, 5, 1),
        (3, 2, 6, 7),
        (1, 5, 6, 2),
        (0, 3, 7, 4),
    ]
    return vertices, faces


def wedge_mesh(part: VehiclePart) -> tuple[np.ndarray, list[tuple[int, ...]]]:
    hx, hy, hz = part.size * 0.5
    vertices = np.array(
        [
            [-hx, -hy, -hz],
            [hx, -hy, -hz],
            [-hx, -hy, hz],
            [hx, -hy, hz],
            [-hx, hy, hz],
            [hx, hy, hz],
        ],
        dtype=float,
    )
    faces = [(0, 1, 3, 2), (2, 3, 5, 4), (0, 2, 4), (1, 5, 3), (0, 4, 5, 1)]
    return vertices, faces


def corner_wedge_mesh(part: VehiclePart) -> tuple[np.ndarray, list[tuple[int, ...]]]:
    hx, hy, hz = part.size * 0.5
    vertices = np.array(
        [
            [-hx, -hy, -hz],
            [hx, -hy, -hz],
            [-hx, -hy, hz],
            [hx, -hy, hz],
            [-hx, hy, hz],
        ],
        dtype=float,
    )
    faces = [(0, 1, 3, 2), (0, 2, 4), (2, 3, 4), (0, 4, 1), (1, 4, 3)]
    return vertices, faces


def cylinder_mesh(part: VehiclePart, segments: int = 18) -> tuple[np.ndarray, list[tuple[int, ...]]]:
    half_length = part.size[0] * 0.5
    radius_y = part.size[1] * 0.5
    radius_z = part.size[2] * 0.5
    vertices: list[list[float]] = []
    for x in (-half_length, half_length):
        for index in range(segments):
            angle = math.tau * index / segments
            vertices.append([x, math.cos(angle) * radius_y, math.sin(angle) * radius_z])
    faces: list[tuple[int, ...]] = []
    for index in range(segments):
        nxt = (index + 1) % segments
        faces.append((index, nxt, segments + nxt, segments + index))
    faces.append(tuple(range(segments - 1, -1, -1)))
    faces.append(tuple(range(segments, segments * 2)))
    return np.array(vertices, dtype=float), faces


def local_mesh(part: VehiclePart) -> tuple[np.ndarray, list[tuple[int, ...]]]:
    if part.shape == "Cylinder":
        return cylinder_mesh(part)
    if part.shape == "Wedge":
        return wedge_mesh(part)
    if part.shape == "CornerWedge":
        return corner_wedge_mesh(part)
    return block_mesh(part)


def transformed_mesh(part: VehiclePart) -> tuple[np.ndarray, list[tuple[int, ...]]]:
    vertices, faces = local_mesh(part)
    rotation = rotation_matrix(part.rotation)
    return vertices @ rotation.T + part.position, faces


def box_vertices(size: np.ndarray, offset: np.ndarray) -> np.ndarray:
    hx, hy, hz = size * 0.5
    return (
        np.array(
            [
                [-hx, -hy, -hz],
                [hx, -hy, -hz],
                [hx, hy, -hz],
                [-hx, hy, -hz],
                [-hx, -hy, hz],
                [hx, -hy, hz],
                [hx, hy, hz],
                [-hx, hy, hz],
            ],
            dtype=float,
        )
        + offset
    )


BOX_EDGES = (
    (0, 1),
    (1, 2),
    (2, 3),
    (3, 0),
    (4, 5),
    (5, 6),
    (6, 7),
    (7, 4),
    (0, 4),
    (1, 5),
    (2, 6),
    (3, 7),
)


def resolve_color(spec: ExportedSpec, faction: str, vehicle: str, part: VehiclePart) -> tuple[int, int, int]:
    if part.color == "Team":
        return spec.team_colors[faction]
    if part.color == "TeamDark":
        return tuple(int(channel * 0.78) for channel in spec.team_colors[faction])
    return spec.colors.get((faction, vehicle, part.color), (112, 118, 124))


def shaded_color(base: tuple[int, int, int], intensity: float, material: str) -> tuple[int, int, int, int]:
    boost = 1.13 if material == "Neon" else 1.07 if material in {"Metal", "DiamondPlate"} else 1.0
    factor = max(0.34, min(1.2, intensity * boost))
    alpha = 205 if material == "Glass" else 255
    return tuple(max(0, min(255, int(channel * factor))) for channel in base) + (alpha,)


def render_vehicle_view(
    spec: ExportedSpec,
    faction: str,
    vehicle: str,
    size: tuple[int, int],
    camera_direction: np.ndarray,
    show_collision_audit: bool = False,
) -> Image.Image:
    width, height = size
    right, up, toward_camera = camera_basis(camera_direction)
    light = np.array([0.32, 0.86, 0.38])
    light /= np.linalg.norm(light)
    polygons: list[tuple[float, np.ndarray, tuple[int, int, int, int], str, str]] = []
    all_projected: list[list[float]] = []

    for part in spec.parts[vehicle]:
        if part.transparency >= 0.99 or part.role == "CollisionProxy":
            continue
        vertices, faces = transformed_mesh(part)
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
            facing = float(np.dot(normal, toward_camera))
            if facing <= 0.012:
                continue
            intensity = 0.52 + 0.48 * max(0.0, float(np.dot(normal, light)))
            fill = shaded_color(resolve_color(spec, faction, vehicle, part), intensity, part.material)
            fill = fill[:3] + (int(fill[3] * max(0.26, 1.0 - part.transparency)),)
            polygons.append(
                (float(np.mean(face_vertices @ toward_camera)), projected[list(face)], fill, part.material, part.shape)
            )

    audit_boxes: list[tuple[np.ndarray, tuple[int, int, int, int], int]] = []
    if show_collision_audit:
        if vehicle == "Jet":
            audit_boxes = [
                (box_vertices(spec.boarding.flight_size, spec.boarding.flight_offset), (65, 198, 255, 220), 2),
                (box_vertices(spec.boarding.parked_size, spec.boarding.parked_offset), (255, 163, 52, 245), 3),
            ]
        else:
            proxy = next(part for part in spec.parts["Tank"] if part.role == "CollisionProxy")
            audit_boxes = [(box_vertices(proxy.size, proxy.position), (255, 163, 52, 245), 3)]
        for vertices, _, _ in audit_boxes:
            all_projected.extend(np.column_stack((vertices @ right, vertices @ up)).tolist())
        if vehicle == "Jet":
            for route in spec.boarding.routes.values():
                all_projected.extend(np.column_stack((np.array(route) @ right, np.array(route) @ up)).tolist())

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

    canvas = Image.new("RGBA", size, (12, 17, 23, 255))
    draw = ImageDraw.Draw(canvas, "RGBA")
    draw.rounded_rectangle((2, 2, width - 3, height - 3), radius=12, outline=(67, 81, 99, 200), width=2)
    baseline_y = int(height * 0.82)
    draw.line((18, baseline_y, width - 18, baseline_y), fill=(61, 74, 87, 105), width=1)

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
        draw.polygon(screen, fill=fill, outline=outline)

    if show_collision_audit:
        for vertices, color, line_width in audit_boxes:
            for start, end in BOX_EDGES:
                draw.line((screen_point(vertices[start]), screen_point(vertices[end])), fill=color, width=line_width)
        if vehicle == "Jet":
            for route_name, route in spec.boarding.routes.items():
                route_screen = [screen_point(point) for point in route]
                draw.line(route_screen, fill=ROUTE_COLORS[route_name], width=3, joint="curve")
                start = route_screen[0]
                draw.ellipse(
                    (start[0] - 4, start[1] - 4, start[0] + 4, start[1] + 4),
                    fill=ROUTE_COLORS[route_name],
                    outline=(8, 12, 16, 255),
                    width=1,
                )
            approach = screen_point(spec.boarding.approach)
            anchor_part = next(part for part in spec.parts["Jet"] if part.name == spec.boarding.anchor_name)
            anchor = screen_point(anchor_part.position)
            draw.line((approach, anchor), fill=(98, 255, 146, 245), width=3)
            radius = 7
            draw.ellipse(
                (approach[0] - radius, approach[1] - radius, approach[0] + radius, approach[1] + radius),
                fill=(98, 255, 146, 255),
                outline=(9, 24, 15, 255),
                width=2,
            )
            draw.ellipse(
                (anchor[0] - radius, anchor[1] - radius, anchor[0] + radius, anchor[1] + radius),
                fill=(255, 226, 76, 255),
                outline=(28, 24, 8, 255),
                width=2,
            )
    return canvas


def render(output: Path) -> tuple[int, int, int, int]:
    spec = parse_export()
    width, height = 2500, 1450
    image = Image.new("RGB", (width, height), (8, 11, 16))
    draw = ImageDraw.Draw(image)
    title_font = load_font(36, bold=True)
    subtitle_font = load_font(18)
    faction_font = load_font(27, bold=True)
    heading_font = load_font(18, bold=True)
    small_font = load_font(14)

    draw.text((46, 26), "TRI-FRONT  ·  VEHICLE VISUAL REVIEW", font=title_font, fill=(244, 229, 192))
    draw.text(
        (48, 75),
        (
            f"权威 Luau 规格离线预览  ·  Faction v{spec.faction_version}  ·  "
            f"Tank {spec.tank_budget} parts / Jet rev{spec.jet_revision} · {spec.jet_budget} parts  ·  非 Studio 实机证据"
        ),
        font=subtitle_font,
        fill=(147, 163, 183),
    )

    margin = 38
    gap = 18
    panel_top = 116
    panel_height = 1288
    panel_width = (width - margin * 2 - gap * 2) // 3
    view_width = (panel_width - 58) // 2
    view_height = 292

    for index, faction in enumerate(FACTIONS):
        left = margin + index * (panel_width + gap)
        accent = spec.team_colors[faction]
        draw.rounded_rectangle(
            (left, panel_top, left + panel_width, panel_top + panel_height),
            radius=18,
            fill=(16, 21, 29),
            outline=accent,
            width=3,
        )
        draw.text((left + 22, panel_top + 16), FACTION_LABELS[faction], font=faction_font, fill=accent)
        default_jet = spec.colors[(faction, "Jet", "Airframe")]
        default_tank = spec.colors[(faction, "Tank", "ArmorBase")]
        draw.text(
            (left + 24, panel_top + 58),
            f"JET RGB {default_jet}   ·   TANK RGB {default_tank}",
            font=small_font,
            fill=(173, 184, 199),
        )

        jet_y = panel_top + 104
        draw.text((left + 24, jet_y), "JET · SIDE / TACTICAL ISO", font=heading_font, fill=(226, 232, 241))
        jet_side = render_vehicle_view(
            spec, faction, "Jet", (view_width, view_height), np.array([1.0, 0.24, 0.08])
        )
        jet_iso = render_vehicle_view(
            spec, faction, "Jet", (view_width, view_height), np.array([1.0, 0.72, 1.05])
        )
        image.paste(jet_side.convert("RGB"), (left + 22, jet_y + 32))
        image.paste(jet_iso.convert("RGB"), (left + 36 + view_width, jet_y + 32))

        tank_y = jet_y + 350
        draw.text((left + 24, tank_y), "TANK · SIDE / TACTICAL ISO", font=heading_font, fill=(226, 232, 241))
        tank_side = render_vehicle_view(
            spec, faction, "Tank", (view_width, view_height), np.array([1.0, 0.28, 0.08])
        )
        tank_iso = render_vehicle_view(
            spec, faction, "Tank", (view_width, view_height), np.array([1.0, 0.68, 1.05])
        )
        image.paste(tank_side.convert("RGB"), (left + 22, tank_y + 32))
        image.paste(tank_iso.convert("RGB"), (left + 36 + view_width, tank_y + 32))

        audit_y = tank_y + 350
        draw.text(
            (left + 24, audit_y),
            "JET ACCESS AUDIT · CYAN FLIGHT / ORANGE PARKED / 5 COLORED ROUTES",
            font=small_font,
            fill=(199, 211, 226),
        )
        audit = render_vehicle_view(
            spec,
            faction,
            "Jet",
            (panel_width - 44, 330),
            np.array([0.18, 1.35, 0.15]),
            show_collision_audit=True,
        )
        image.paste(audit.convert("RGB"), (left + 22, audit_y + 28))

        draw.text(
            (left + 24, panel_top + 1240),
            (
                f"Boarding v{spec.boarding.version}: {len(spec.boarding.routes)} routes  ·  prompt {spec.boarding.prompt_distance:.0f} studs  ·  "
                f"parked {spec.boarding.parked_size[0]:.1f} wide  ·  flight {spec.boarding.flight_size[0]:.0f} wide"
            ),
            font=small_font,
            fill=(138, 154, 176),
        )

    output.parent.mkdir(parents=True, exist_ok=True)
    image.save(output, format="PNG", optimize=True)
    tank_wedges = sum(part.shape in {"Wedge", "CornerWedge"} for part in spec.parts["Tank"])
    jet_wedges = sum(part.shape in {"Wedge", "CornerWedge"} for part in spec.parts["Jet"])
    return len(FACTIONS), len(spec.parts["Tank"]), len(spec.parts["Jet"]), tank_wedges + jet_wedges


def main() -> None:
    parser = argparse.ArgumentParser(description="Render current TriFront Tank/Jet visuals from authoritative Luau specs")
    parser.add_argument(
        "--output",
        type=Path,
        default=ROOT / "artifacts" / "vehicle-visual-review.png",
    )
    args = parser.parse_args()
    output = args.output.resolve()
    factions, tank_parts, jet_parts, wedges = render(output)
    print(
        "VEHICLE_PREVIEW_OK "
        f"factions={factions} tank_parts={tank_parts} jet_parts={jet_parts} wedges={wedges} routes=5 output={output}"
    )


if __name__ == "__main__":
    main()
