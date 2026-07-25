from __future__ import annotations

import argparse
from dataclasses import replace
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from render_vehicle_preview import FACTIONS, FACTION_LABELS, ExportedSpec, parse_export, render_vehicle_view
from render_viewmodel_preview import load_font


ROOT = Path(__file__).resolve().parent.parent


def focused_spec(spec: ExportedSpec, predicate) -> ExportedSpec:
    focused_parts = [part for part in spec.parts["Jet"] if predicate(part) and part.transparency < 0.98]
    return replace(spec, parts={**spec.parts, "Jet": focused_parts})


def render(output: Path) -> tuple[int, int, int, int]:
    spec = parse_export()
    width, height = 2200, 1320
    image = Image.new("RGB", (width, height), (8, 11, 16))
    draw = ImageDraw.Draw(image)
    title_font = load_font(36, bold=True)
    subtitle_font = load_font(18)
    heading_font = load_font(22, bold=True)
    detail_font = load_font(16)

    draw.text((44, 24), "TRI-FRONT · JET DETAIL REVIEW", font=title_font, fill=(244, 229, 192))
    draw.text(
        (46, 74),
        (
            f"Faction v{spec.faction_version} · Jet rev{spec.jet_revision} · "
            f"{spec.jet_budget} audited parts · boarding v{spec.boarding.version} · offline geometry evidence"
        ),
        font=subtitle_font,
        fill=(147, 163, 183),
    )

    margin = 36
    gap = 18
    panel_width = (width - margin * 2 - gap * 2) // 3
    overview_top = 112
    overview_height = 360
    for index, faction in enumerate(FACTIONS):
        left = margin + index * (panel_width + gap)
        accent = spec.team_colors[faction]
        draw.rounded_rectangle(
            (left, overview_top, left + panel_width, overview_top + overview_height),
            radius=16,
            fill=(16, 21, 29),
            outline=accent,
            width=3,
        )
        draw.text((left + 18, overview_top + 12), FACTION_LABELS[faction], font=heading_font, fill=accent)
        overview = render_vehicle_view(
            spec,
            faction,
            "Jet",
            (panel_width - 36, overview_height - 62),
            np.array([1.0, 0.72, 1.05]),
        )
        image.paste(overview.convert("RGB"), (left + 18, overview_top + 48))

    detail_top = overview_top + overview_height + 34
    detail_height = height - detail_top - 42
    detail_specs = [
        (
            "COCKPIT + BOARDING SYSTEM",
            focused_spec(
                spec,
                lambda part: (
                    -10 <= part.position[2] <= 3
                    and abs(part.position[0]) <= 8
                    and part.role not in {"Root", "CollisionProxy"}
                )
                or part.name.startswith(("Boarding", "Canopy", "Cockpit", "HUD", "Ejection")),
            ),
            np.array([-1.0, 0.3, 0.22]),
        ),
        (
            "WINGS + CONTROL SURFACES + STORES",
            focused_spec(
                spec,
                lambda part: (
                    part.role
                    in {
                        "Wing",
                        "WingDetail",
                        "WingFence",
                        "ControlSurface",
                        "Hardpoint",
                        "ExternalStore",
                        "FactionPanel",
                        "LightDetail",
                    }
                    and part.position[2] <= 8
                )
                or (
                    -8 <= part.position[2] <= 8
                    and abs(part.position[0]) <= 6
                    and part.role not in {"Root", "CollisionProxy"}
                ),
            ),
            np.array([0.45, 1.0, 0.72]),
        ),
        (
            "TWIN ENGINE + NOZZLE + TAIL",
            focused_spec(
                spec,
                lambda part: part.position[2] >= 7
                and part.role not in {"Root", "CollisionProxy", "LandingGear"},
            ),
            np.array([-0.55, 0.48, -1.0]),
        ),
    ]
    detail_counts = []
    for index, (label, focus, camera) in enumerate(detail_specs):
        left = margin + index * (panel_width + gap)
        draw.rounded_rectangle(
            (left, detail_top, left + panel_width, detail_top + detail_height),
            radius=16,
            fill=(16, 21, 29),
            outline=(67, 81, 99),
            width=2,
        )
        draw.text((left + 18, detail_top + 15), label, font=heading_font, fill=(226, 232, 241))
        detail_count = len(focus.parts["Jet"])
        detail_counts.append(detail_count)
        draw.text(
            (left + 20, detail_top + 48),
            f"Vanguard close review · visible parts {detail_count}",
            font=detail_font,
            fill=(170, 185, 204),
        )
        detail = render_vehicle_view(
            focus,
            "Vanguard",
            "Jet",
            (panel_width - 36, detail_height - 88),
            camera,
        )
        image.paste(detail.convert("RGB"), (left + 18, detail_top + 76))

    output.parent.mkdir(parents=True, exist_ok=True)
    image.save(output, format="PNG", optimize=True)
    return spec.jet_budget, len(spec.parts["Jet"]), sum(detail_counts), spec.boarding.version


def main() -> None:
    parser = argparse.ArgumentParser(description="Render close jet detail reviews from authoritative Luau specs")
    parser.add_argument(
        "--output",
        type=Path,
        default=ROOT / "artifacts" / "jet-detail-review.png",
    )
    args = parser.parse_args()
    output = args.output.resolve()
    budget, exported_parts, focused_parts, boarding_version = render(output)
    print(
        "JET_DETAIL_PREVIEW_OK "
        f"budget={budget} exported_parts={exported_parts} focused_parts={focused_parts} "
        f"boarding=v{boarding_version} output={output}"
    )


if __name__ == "__main__":
    main()
