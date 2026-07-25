from __future__ import annotations

import argparse
import math
import subprocess
from dataclasses import dataclass
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parent.parent
LUAU = ROOT / ".tools" / "luau" / "luau.exe"
EXPORTER = ROOT / "scripts" / "export_viewmodel_spec.luau"

COLORS = {
    "Invisible": (255, 255, 255),
    "Gunmetal": (72, 78, 85),
    "GunBlack": (25, 29, 34),
    "Polymer": (73, 80, 68),
    "Accent": (149, 105, 48),
    "Steel": (126, 138, 149),
    "Olive": (91, 100, 64),
    "Tan": (143, 121, 82),
    "Lens": (71, 159, 181),
    "Brass": (193, 141, 54),
    "SignalOrange": (255, 112, 28),
    "SignalLime": (158, 229, 58),
    "SignalCyan": (30, 210, 255),
    "Uniform": (74, 89, 68),
    "Glove": (38, 40, 36),
}

PROFILE_ACCENTS = {
    "ASSAULT": (235, 174, 67),
    "SUPPORT": (145, 169, 91),
    "MARKSMAN": (82, 174, 203),
}


@dataclass
class Part:
    name: str
    size: np.ndarray
    position: np.ndarray
    rotation: np.ndarray
    color: str
    material: str
    shape: str
    role: str
    transparency: float


@dataclass
class Profile:
    id: str
    weapon_name: str
    silhouette: str
    muzzle_flash_particles: int
    expected_parts: int
    parts: list[Part]


def load_font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = [
        Path("C:/Windows/Fonts/msyhbd.ttc" if bold else "C:/Windows/Fonts/msyh.ttc"),
        Path("C:/Windows/Fonts/seguisb.ttf" if bold else "C:/Windows/Fonts/segoeui.ttf"),
    ]
    for path in candidates:
        if path.exists():
            return ImageFont.truetype(str(path), size=size)
    return ImageFont.load_default()


def parse_spec() -> tuple[int, str, int, list[Profile]]:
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
        raise RuntimeError(f"Luau export failed: {completed.stderr.strip()}")

    version = 0
    default_profile = ""
    part_budget = 0
    profiles: dict[str, Profile] = {}
    order: list[str] = []
    for raw_line in completed.stdout.splitlines():
        fields = raw_line.split("\t")
        if not fields:
            continue
        if fields[0] == "SPEC":
            version = int(fields[1])
            default_profile = fields[2]
            part_budget = int(fields[3])
        elif fields[0] == "PROFILE":
            profile = Profile(
                id=fields[1],
                weapon_name=fields[2],
                silhouette=fields[3],
                muzzle_flash_particles=int(fields[4]),
                expected_parts=int(fields[5]),
                parts=[],
            )
            profiles[profile.id] = profile
            order.append(profile.id)
        elif fields[0] == "PART":
            profile = profiles[fields[1]]
            profile.parts.append(
                Part(
                    name=fields[2],
                    size=np.array([float(fields[3]), float(fields[4]), float(fields[5])]),
                    position=np.array([float(fields[6]), float(fields[7]), float(fields[8])]),
                    rotation=np.array([float(fields[9]), float(fields[10]), float(fields[11])]),
                    color=fields[12],
                    material=fields[13],
                    shape=fields[14],
                    role=fields[15],
                    transparency=float(fields[16]),
                )
            )
    result = [profiles[profile_id] for profile_id in order]
    if version <= 0 or len(result) != 3:
        raise RuntimeError("Exported viewmodel spec is incomplete")
    for profile in result:
        if len(profile.parts) != profile.expected_parts:
            raise RuntimeError(f"Part count mismatch for {profile.id}")
    return version, default_profile, part_budget, result


def rotation_matrix(rotation_degrees: np.ndarray) -> np.ndarray:
    rx, ry, rz = np.radians(rotation_degrees)
    cx, sx = math.cos(rx), math.sin(rx)
    cy, sy = math.cos(ry), math.sin(ry)
    cz, sz = math.cos(rz), math.sin(rz)
    matrix_x = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]], dtype=float)
    matrix_y = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]], dtype=float)
    matrix_z = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]], dtype=float)
    return matrix_x @ matrix_y @ matrix_z


def block_mesh(part: Part) -> tuple[np.ndarray, list[tuple[int, ...]]]:
    half = part.size * 0.5
    vertices = np.array(
        [
            [-half[0], -half[1], -half[2]],
            [half[0], -half[1], -half[2]],
            [half[0], half[1], -half[2]],
            [-half[0], half[1], -half[2]],
            [-half[0], -half[1], half[2]],
            [half[0], -half[1], half[2]],
            [half[0], half[1], half[2]],
            [-half[0], half[1], half[2]],
        ],
        dtype=float,
    )
    faces = [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (3, 2, 6, 7), (1, 5, 6, 2), (0, 3, 7, 4)]
    return vertices, faces


def cylinder_mesh(part: Part, segments: int = 16) -> tuple[np.ndarray, list[tuple[int, ...]]]:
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


def wedge_mesh(part: Part) -> tuple[np.ndarray, list[tuple[int, ...]]]:
    half = part.size * 0.5
    vertices = np.array(
        [
            [-half[0], -half[1], -half[2]],
            [half[0], -half[1], -half[2]],
            [-half[0], -half[1], half[2]],
            [half[0], -half[1], half[2]],
            [-half[0], half[1], half[2]],
            [half[0], half[1], half[2]],
        ],
        dtype=float,
    )
    faces = [
        (0, 2, 3, 1),
        (2, 4, 5, 3),
        (0, 1, 5, 4),
        (0, 4, 2),
        (1, 3, 5),
    ]
    return vertices, faces


def transformed_mesh(part: Part) -> tuple[np.ndarray, list[tuple[int, ...]]]:
    if part.shape == "Cylinder":
        vertices, faces = cylinder_mesh(part)
    elif part.shape == "Wedge":
        vertices, faces = wedge_mesh(part)
    else:
        vertices, faces = block_mesh(part)
    rotation = rotation_matrix(part.rotation)
    return vertices @ rotation.T + part.position, faces


def camera_basis(camera_direction: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    toward_camera = camera_direction / np.linalg.norm(camera_direction)
    world_up = np.array([0.0, 1.0, 0.0])
    right = np.cross(world_up, toward_camera)
    if np.linalg.norm(right) < 0.01:
        right = np.array([1.0, 0.0, 0.0])
    right /= np.linalg.norm(right)
    up = np.cross(toward_camera, right)
    up /= np.linalg.norm(up)
    return right, up, toward_camera


def shade(base: tuple[int, int, int], intensity: float, material: str) -> tuple[int, int, int]:
    if material == "Neon":
        return base
    material_boost = 1.08 if material == "Metal" else 1.0
    factor = max(0.38, min(1.18, intensity * material_boost))
    return tuple(max(0, min(255, int(channel * factor))) for channel in base)


def render_profile_view(profile: Profile, size: tuple[int, int], camera_direction: np.ndarray) -> Image.Image:
    width, height = size
    right, up, toward_camera = camera_basis(camera_direction)
    polygons = []
    projected_points = []
    light = np.array([0.4, 0.8, 0.35])
    light /= np.linalg.norm(light)

    for part in profile.parts:
        if part.transparency >= 0.99:
            continue
        vertices, faces = transformed_mesh(part)
        projected = np.column_stack((vertices @ right, vertices @ up))
        projected_points.extend(projected.tolist())
        for face in faces:
            face_vertices = vertices[list(face)]
            edge_a = face_vertices[1] - face_vertices[0]
            edge_b = face_vertices[2] - face_vertices[0]
            normal = np.cross(edge_a, edge_b)
            normal_length = np.linalg.norm(normal)
            if normal_length <= 1e-8:
                continue
            normal /= normal_length
            facing = float(np.dot(normal, toward_camera))
            if facing <= 0.015:
                continue
            intensity = 0.55 + 0.45 * max(0.0, float(np.dot(normal, light)))
            base = COLORS.get(part.color, COLORS["Gunmetal"])
            fill = shade(base, intensity, part.material)
            alpha = int(255 * max(0.22, 1.0 - part.transparency))
            polygons.append(
                (
                    float(np.mean(face_vertices @ toward_camera)),
                    projected[list(face)],
                    fill + (alpha,),
                    part.material,
                )
            )

    points = np.array(projected_points)
    minimum = points.min(axis=0)
    maximum = points.max(axis=0)
    span = np.maximum(maximum - minimum, 0.001)
    padding = 28
    scale = min((width - padding * 2) / span[0], (height - padding * 2) / span[1])
    center = (minimum + maximum) * 0.5

    canvas = Image.new("RGBA", size, (14, 18, 24, 255))
    draw = ImageDraw.Draw(canvas, "RGBA")
    draw.rounded_rectangle((3, 3, width - 4, height - 4), radius=14, outline=(71, 82, 98, 180), width=2)
    for _, polygon, fill, material in sorted(polygons, key=lambda item: item[0]):
        screen = []
        for x, y in polygon:
            screen.append((width * 0.5 + (x - center[0]) * scale, height * 0.5 - (y - center[1]) * scale))
        outline = (8, 10, 14, 210) if material != "Glass" else (92, 211, 232, 180)
        draw.polygon(screen, fill=fill, outline=outline)
    return canvas


def profile_bounds(profile: Profile) -> tuple[float, float, float]:
    all_vertices = []
    for part in profile.parts:
        if part.transparency >= 0.99:
            continue
        vertices, _ = transformed_mesh(part)
        all_vertices.append(vertices)
    merged = np.concatenate(all_vertices, axis=0)
    span = merged.max(axis=0) - merged.min(axis=0)
    return float(span[0]), float(span[1]), float(span[2])


def render(output: Path) -> tuple[int, int]:
    version, default_profile, part_budget, profiles = parse_spec()
    width, height = 2280, 1040
    image = Image.new("RGB", (width, height), (9, 12, 17))
    draw = ImageDraw.Draw(image)
    title_font = load_font(34, bold=True)
    subtitle_font = load_font(18)
    heading_font = load_font(26, bold=True)
    body_font = load_font(16)
    small_font = load_font(14)

    draw.text((48, 28), "TRI-FRONT  ·  INFANTRY WEAPON VIEWMODELS", font=title_font, fill=(239, 224, 185))
    draw.text(
        (50, 76),
        f"RifleViewmodelSpec v{version}  ·  真实源码离线预览  ·  单模型预算 {part_budget} parts  ·  默认 {default_profile}",
        font=subtitle_font,
        fill=(149, 162, 181),
    )

    panel_width = 710
    panel_top = 124
    panel_height = 858
    gap = 26
    total_parts = 0
    for index, profile in enumerate(profiles):
        total_parts += len(profile.parts)
        left = 48 + index * (panel_width + gap)
        accent = PROFILE_ACCENTS.get(profile.id, (220, 175, 70))
        draw.rounded_rectangle(
            (left, panel_top, left + panel_width, panel_top + panel_height),
            radius=20,
            fill=(18, 23, 31),
            outline=accent,
            width=3,
        )
        draw.text((left + 24, panel_top + 18), profile.weapon_name, font=heading_font, fill=accent)
        draw.text(
            (left + 26, panel_top + 58),
            f"{profile.id}  ·  {profile.silhouette}",
            font=body_font,
            fill=(191, 201, 216),
        )
        bounds = profile_bounds(profile)
        draw.text(
            (left + 26, panel_top + 86),
            f"{len(profile.parts)} PARTS   |   X {bounds[0]:.2f}  Y {bounds[1]:.2f}  Z {bounds[2]:.2f}   |   FLASH ×{profile.muzzle_flash_particles}",
            font=small_font,
            fill=(126, 141, 161),
        )

        side = render_profile_view(profile, (662, 320), np.array([1.0, 0.18, 0.05]))
        iso = render_profile_view(profile, (662, 320), np.array([1.0, 0.58, 1.15]))
        image.paste(side.convert("RGB"), (left + 24, panel_top + 126))
        image.paste(iso.convert("RGB"), (left + 24, panel_top + 478))
        draw.text((left + 34, panel_top + 420), "SIDE SILHOUETTE", font=small_font, fill=(120, 136, 158))
        draw.text((left + 34, panel_top + 772), "TACTICAL ISOMETRIC", font=small_font, fill=(120, 136, 158))

        signature_parts = {
            "ASSAULT": "HOLO · FOREGRIP · GAS BLOCK · SIDE RAIL",
            "SUPPORT": "BOX MAG · AMMO BELT · BIPOD · GAS REGULATOR",
            "MARKSMAN": "SCOPE · CHEEK REST · LONG BARREL",
        }
        draw.text(
            (left + 26, panel_top + 814),
            signature_parts.get(profile.id, profile.silhouette),
            font=small_font,
            fill=accent,
        )

    output.parent.mkdir(parents=True, exist_ok=True)
    image.save(output, format="PNG", optimize=True)
    return len(profiles), total_parts


def main() -> None:
    parser = argparse.ArgumentParser(description="Render TriFront weapon viewmodel previews from the authoritative Luau spec")
    parser.add_argument("--output", type=Path, default=ROOT / "artifacts" / "viewmodel-preview.png")
    args = parser.parse_args()
    output = args.output.resolve()
    profiles, parts = render(output)
    print(f"VIEWMODEL_PREVIEW_OK profiles={profiles} parts={parts} output={output}")


if __name__ == "__main__":
    main()
