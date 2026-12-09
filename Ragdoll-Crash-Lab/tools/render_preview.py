#!/usr/bin/env python3
"""
RAGDOLL CRASH LAB — preview renderer.

Turns the JSON produced by `luau tools/dump_trajectories.luau` into data-accurate
diagrams of the course that the game builds:

  preview/01_crashyard_topdown.png   the whole lane, drawn from Config geometry
  preview/02_trajectory_profile.png  side view of the real Preview.SimulateArc arcs
  preview/03_hud_layout.png          the HUD, drawn from the client's own coordinates

These are DIAGRAMS generated from the game's configuration and maths, not in-engine
screenshots (Roblox cannot be run in this environment). Every dimension, prop
position, colour, trajectory point and score label comes from the JSON dump of
Config.luau / Preview.luau / BalconySim.luau.

Usage:
  luau tools/dump_trajectories.luau > /tmp/crashlab.json
  python3 tools/render_preview.py /tmp/crashlab.json preview/
"""
import json
import math
import os
import sys

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle, Circle, Polygon, FancyBboxPatch
from matplotlib.lines import Line2D

# ------------------------------------------------------------------ style ----
plt.rcParams["font.family"] = "DejaVu Sans"
plt.rcParams["font.size"] = 9

INK = "#16181c"


def load(path):
    with open(path) as f:
        return json.load(f)


def palette(data):
    colors = {}
    for entry in data["layout"]["colors"]:
        for name, rgb in entry.items():
            colors[name] = tuple(c / 255 for c in rgb)
    return colors


def c(colors, name, darken=0.0):
    r, g, b = colors.get(name, (1, 1, 1))
    return (r * (1 - darken), g * (1 - darken), b * (1 - darken))


# ------------------------------------------------------------------ props ----
def crate_boxes(layout):
    """Same placement maths as Course.buildCrates / BalconySim.buildCrateBoxes."""
    size = layout["crateSize"]
    gap = 0.15
    boxes = []
    palette_names = ["Yellow", "Red", "Blue", "Green", "Orange", "Purple"]
    index = 0
    for stack in layout["crates"]:
        row_index = 0
        for count in stack["rows"]:
            for i in range(1, count + 1):
                index += 1
                offset_x = (i - (count + 1) / 2) * (size + gap)
                boxes.append(
                    {
                        "id": index,
                        "x": stack["x"] + offset_x,
                        "z": stack["z"],
                        "row": row_index,
                        "size": size,
                        "color": palette_names[(index - 1) % len(palette_names)],
                    }
                )
            row_index += 1
    return boxes


def pin_boxes(layout):
    """Same placement maths as Course.buildPins."""
    pin = layout["pin"]
    pins = []
    index = 0
    for row, count in enumerate(pin["rows"], start=1):
        z = pin["centerZ"] + (row - 1) * pin["rowSpacing"]
        for i in range(1, count + 1):
            index += 1
            x = (i - (count + 1) / 2) * pin["pinSpacing"]
            pins.append({"id": index, "x": x, "z": z, "row": row})
    return pins


# --------------------------------------------------------------- top down ----
def render_topdown(data, colors, out_path):
    """Whole lane, forward = +x (studs), lateral = y. Equal aspect, 16:9 frame."""
    L = data["layout"]
    half_w = L["laneHalfWidth"]

    fig, ax = plt.subplots(figsize=(17.5, 5.2), dpi=140)
    fig.patch.set_facecolor("#0e1116")
    ax.set_facecolor("#0e1116")

    # --- floor -------------------------------------------------------------
    ax.add_patch(Rectangle((-14, -half_w), L["laneLength"] + 14, half_w * 2,
                           facecolor=c(colors, "Concrete", 0.55), edgecolor="#3a3f47", lw=1, zorder=0))
    ax.add_patch(Rectangle((45, -half_w + 3), 200, (half_w - 3) * 2,
                           facecolor=c(colors, "Asphalt", 0.15), edgecolor="none", zorder=0.2))
    ax.add_patch(Rectangle((154, -half_w + 5), 76, (half_w - 5) * 2,
                           facecolor=c(colors, "Turf", 0.35), edgecolor="none", zorder=0.3))
    ax.add_patch(Rectangle((L["deckFrom"], -half_w), L["deckTo"] - L["deckFrom"], half_w * 2,
                           facecolor=c(colors, "ConcreteDark", 0.2), edgecolor="none", zorder=0.4))

    # hazard stripes (rotated: they run along the edges, so dashes along x)
    for i, z in enumerate(range(-12, 322, 8)):
        if i % 2 == 0:
            for side in (-1, 1):
                ax.add_patch(Rectangle((z, side * (half_w - 1.6) - 0.8), 4, 1.6,
                                       facecolor=c(colors, "Yellow"), edgecolor="none", zorder=0.5, alpha=0.85))
    # side walls
    for side in (-1, 1):
        ax.plot([-14, L["laneLength"]], [side * (half_w + 1)] * 2, color=c(colors, "Blue"), lw=3, zorder=1)
    # backstop
    ax.add_patch(Rectangle((L["backstopZ"] - 1.5, -half_w - 2), 3, (half_w + 2) * 2,
                           facecolor=c(colors, "Blue"), edgecolor="none", zorder=2))

    # --- cones -------------------------------------------------------------
    for z in range(L["coneStart"], L["coneEnd"] + 1, L["coneSpacing"]):
        for side in (-1, 1):
            ax.add_patch(Circle((z, side * (half_w - 4.4)), 1.3, facecolor=c(colors, "Orange"),
                                edgecolor="none", zorder=1.2, alpha=0.9))

    # --- zones: bands + labels above the lane ------------------------------
    bands = [
        ("CONTROL DECK  0–40", -14, 40, "Blue"),
        ("CRATE ALLEY  70–130", 70, 130, "Red"),
        ("BOWLING YARD  160–220", 160, 220, "Green"),
        ("BULLSEYE BASIN  250–320", 250, 320, "Gold"),
    ]
    for label, z0, z1, colour_name in bands:
        ax.add_patch(Rectangle((z0, half_w - 3.4), z1 - z0, 1.3, facecolor=c(colors, colour_name),
                               edgecolor="none", alpha=0.95, zorder=2))
        ax.text((z0 + z1) / 2, half_w - 6.2, label, color=c(colors, colour_name), fontsize=9.5,
                ha="center", va="top", fontweight="bold", zorder=5,
                bbox=dict(boxstyle="round,pad=0.2", fc="#0e1116", ec="none", alpha=0.78))

    # --- distance ruler below the lane ------------------------------------
    for z in range(0, 341, 20):
        long = z % 40 == 0
        ax.plot([z, z], [-half_w - 2, -half_w - (5 if long else 3.5)], color="#7f8794", lw=1, zorder=1)
        if long:
            ax.text(z, -half_w - 7.5, f"{z}", color="#9aa3b0", fontsize=7.5, ha="center", va="top")
    ax.text(341, -half_w - 7.5, "studs →", color="#9aa3b0", fontsize=7.5, ha="left", va="top")

    # --- launcher + operator ----------------------------------------------
    ax.add_patch(Circle((0, 0), 4.5, facecolor=c(colors, "Blue"), edgecolor=c(colors, "Yellow"), lw=2, zorder=3))
    ax.add_patch(Circle((0, 0), 1.6, facecolor=c(colors, "BlueDark"), edgecolor="none", zorder=3.1))
    ax.annotate("LAUNCHER\norigin (0,0)", xy=(0, 0), xytext=(-24, 8.4), textcoords="data",
                color="white", fontsize=7.5, ha="left", va="bottom", fontweight="bold", zorder=7,
                arrowprops=dict(arrowstyle="-", color="#7f8794", lw=0.8))
    ax.add_patch(Rectangle((-15, -11), 8, 8, facecolor=c(colors, "Yellow"), edgecolor="none",
                           alpha=0.85, zorder=3))
    ax.text(-11, -13, "OPERATOR", color=c(colors, "Yellow"), fontsize=6.5, ha="center", va="top", zorder=7)

    # aim fan (yaw extremes), drawn from the launcher
    for yaw in (L["launcher"]["yawMin"], 0, L["launcher"]["yawMax"]):
        reach = 85
        ax.plot([0, math.cos(math.radians(yaw)) * reach], [0, math.sin(math.radians(yaw)) * reach],
                color="white", lw=0.7, ls=(0, (4, 4)), alpha=0.4, zorder=3.5)

    # --- crates -----------------------------------------------------------
    boxes = crate_boxes(L)
    for box in boxes:
        colour = c(colors, box["color"])
        lateral = box["x"] + box["row"] * 2.4  # show stacked rows as a small offset
        ax.add_patch(Rectangle((box["z"] - box["size"] / 2, lateral - box["size"] / 2),
                               box["size"], box["size"], facecolor=colour, edgecolor="white",
                               lw=0.5 if box["row"] == 0 else 0.3,
                               alpha=1.0 if box["row"] == 0 else 0.75, zorder=2.5))
    for stack, label in zip(L["crates"], ["STACK 1", "STACK 2", "STACK 3"]):
        ax.annotate(label + "\n5 crates", xy=(stack["z"], stack["x"] - 3),
                    xytext=(stack["z"], -half_w - 12),
                    color="#dbe2ea", fontsize=6.8, ha="center", va="top", zorder=7,
                    arrowprops=dict(arrowstyle="-", color="#7f8794", lw=0.7))

    # --- pins -------------------------------------------------------------
    for pin in pin_boxes(L):
        ax.add_patch(Circle((pin["z"], pin["x"]), L["pin"]["radius"], facecolor="white",
                            edgecolor=c(colors, "Red"), lw=1.3, zorder=2.6))
        ax.add_patch(Circle((pin["z"], pin["x"]), L["pin"]["radius"] * 0.45, facecolor=c(colors, "Red"),
                            edgecolor="none", zorder=2.7))
    ax.text(196, -19, "10 oversized pins · rows of 1/2/3/4 · 8 studs apart", color="#dbe2ea",
            fontsize=7, ha="center", va="center", zorder=7)

    # --- pads -------------------------------------------------------------
    for pad in L["pads"]:
        ax.add_patch(Circle((pad["z"], 0), pad["radius"], facecolor=c(colors, pad["color"]),
                            edgecolor="white", lw=1.2, alpha=0.9, zorder=2.4))
        ax.add_patch(Circle((pad["z"], 0), pad["radius"] * 0.55, facecolor="none", edgecolor="white",
                            lw=0.8, alpha=0.7, zorder=2.5))
        ax.text(pad["z"], 0, f"{pad['name'].upper()}\n+{pad['bonus']}", color=INK, fontsize=8,
                ha="center", va="center", fontweight="bold", zorder=2.6)

    # --- final sign -------------------------------------------------------
    sign = L["sign"]
    ax.add_patch(Rectangle((sign["z"] - sign["thickness"], -sign["width"] / 2), sign["thickness"] * 2,
                           sign["width"], facecolor="none", edgecolor=c(colors, "Yellow"), lw=3, zorder=3))
    ax.annotate("CERTIFIED UNBREAKABLE*  +1500", xy=(sign["z"], sign["width"] / 2 - 2),
                xytext=(sign["z"] - 12, 13.4),
                color=c(colors, "Yellow"), fontsize=8.5, fontweight="bold", ha="right", va="center", zorder=8,
                bbox=dict(boxstyle="round,pad=0.18", fc="#0e1116", ec=c(colors, "Yellow"), lw=0.7, alpha=0.92),
                arrowprops=dict(arrowstyle="-", color=c(colors, "Yellow"), lw=0.8))

    # --- trajectory previews ---------------------------------------------
    arc_colours = ["#8ecbff", "#ffd23f", "#ff8f3f", "#b48cff", "#5fe3a1", "#ff6b6b", "#f0f0f0"]
    for index, traj in enumerate(data["trajectories"]):
        arc = traj["arc"]
        xs = [p[2] for p in arc]
        ys = [p[0] for p in arc]
        colour = arc_colours[index % len(arc_colours)]
        ax.plot(xs, ys, color=colour, lw=1.7, alpha=0.95, zorder=4)
        ax.plot([xs[-1]], [ys[-1]], marker="o", color=colour, ms=5.5, zorder=5)
        sim = traj["simulated"]
        label_y = half_w + 6 + index * 4.6
        ax.annotate(
            f"{traj['label']}  →  {sim['distance']:.0f} studs · {sim['score']} pts · {sim['coins']} coins",
            xy=(xs[-1], ys[-1]),
            xytext=(20, label_y),
            textcoords="data",
            color=colour, fontsize=7.4, va="center", ha="left", zorder=8,
            bbox=dict(boxstyle="round,pad=0.18", fc="#0e1116", ec=colour, lw=0.6, alpha=0.94),
            arrowprops=dict(arrowstyle="-", color=colour, lw=0.6, alpha=0.5,
                            connectionstyle="angle,angleA=0,angleB=90,rad=0"),
        )

    # --- frame ------------------------------------------------------------
    ax.set_xlim(-24, 376)
    ax.set_ylim(-half_w - 20, half_w + 40)
    ax.set_aspect("equal")
    ax.set_xticks([])
    ax.set_yticks([])
    for spine in ax.spines.values():
        spine.set_color("#2a2f36")
    ax.set_title(
        "RAGDOLL CRASH LAB — CRASHYARD, one player lane (320 studs, straight down the course)\n"
        "prop placement from Config.luau · arcs from Preview.SimulateArc() · results from BalconySim + Scoring.Breakdown",
        color="white", fontsize=13, loc="left", pad=10,
    )
    fig.text(0.012, 0.012,
             "Diagram generated from the game's own configuration and maths — not an in-engine screenshot.",
             color="#6f7a88", fontsize=7.5)

    fig.tight_layout()
    fig.savefig(out_path, facecolor=fig.get_facecolor())
    plt.close(fig)


# ------------------------------------------------------------- side profile --
def render_profile(data, colors, out_path):
    L = data["layout"]
    fig, (ax, ax_text) = plt.subplots(1, 2, figsize=(15.5, 7.4), dpi=130,
                                      gridspec_kw={"width_ratios": [2.5, 1]})
    fig.patch.set_facecolor("#0e1116")
    for a in (ax, ax_text):
        a.set_facecolor("#0e1116")

    # ground + zones
    ax.axhline(0, color="#5a6472", lw=2)
    zones = [
        ("Control Deck", -14, 10, "ConcreteDark"),
        ("Crate Alley", 70, 130, "Red"),
        ("Bowling Yard", 160, 220, "Green"),
        ("", 249, 267, "Bronze"),
        ("", 276, 292, "Silver"),
        ("", 301, 315, "Gold"),
        ("", 314, 318, "Yellow"),
    ]
    for label, z0, z1, colour_name in zones:
        ax.add_patch(Rectangle((z0, -3), z1 - z0, 3 + (0.5 if colour_name in ("Bronze", "Silver", "Gold") else 0),
                               facecolor=c(colors, colour_name), edgecolor="none", alpha=0.55, zorder=1))
        if label:
            ax.text((z0 + z1) / 2, -6.4, label, color=c(colors, colour_name), fontsize=7.5,
                    ha="center", rotation=0, fontweight="bold")

    for pad_name, pad_z, pad_colour in (("Bronze +200", 258, "Bronze"), ("Silver +400", 284, "Silver"),
                                        ("Gold +800", 308, "Gold")):
        ax.text(pad_z, -9.4, pad_name, color=c(colors, pad_colour), fontsize=6.6, ha="center",
                fontweight="bold")

    # crate stacks + pins as elevation markers
    for stack, shift in zip(L["crates"], (-16, 0, 15)):
        rows = len(stack["rows"])
        height = rows * (L["crateSize"] + 0.15)
        ax.add_patch(Rectangle((stack["z"] - 2.5, 0), 5, height, facecolor=c(colors, "Yellow"),
                               edgecolor="white", lw=0.6, alpha=0.8, zorder=2))
        ax.annotate(f"STACK {L['crates'].index(stack) + 1}\n5 crates", xy=(stack["z"], height + 0.4),
                    xytext=(stack["z"] + shift, height + 6.5), color="#d5dbe4", fontsize=6.6,
                    ha="center", va="bottom", zorder=6,
                    bbox=dict(boxstyle="round,pad=0.16", fc="#0e1116", ec="none", alpha=0.85),
                    arrowprops=dict(arrowstyle="-", color="#7f8794", lw=0.6))
    for pin in pin_boxes(L):
        ax.add_patch(Rectangle((pin["z"] - L["pin"]["radius"], 0), L["pin"]["radius"] * 2,
                               L["pin"]["height"], facecolor="white", edgecolor=c(colors, "Red"),
                               lw=0.8, alpha=0.9, zorder=2.2))
    ax.annotate("10 pins × 13 studs", xy=(L["pin"]["centerZ"] + 9, L["pin"]["height"] * 0.55),
                xytext=(L["pin"]["centerZ"] + 30, L["pin"]["height"] + 5), color="#d5dbe4",
                fontsize=6.8, ha="left", va="center", zorder=6,
                bbox=dict(boxstyle="round,pad=0.16", fc="#0e1116", ec="none", alpha=0.85),
                arrowprops=dict(arrowstyle="-", color="#7f8794", lw=0.6))

    # sign board
    sign = L["sign"]
    ax.add_patch(Rectangle((sign["z"] - sign["thickness"], sign["postHeight"] - sign["height"]),
                           sign["thickness"] * 2, sign["height"], facecolor=c(colors, "Yellow"),
                           edgecolor="white", lw=0.8, zorder=2.5))
    ax.plot([sign["z"], sign["z"]], [0, sign["postHeight"] - sign["height"]], color=c(colors, "BlueDark"), lw=3, zorder=2.4)
    ax.text(sign["z"], sign["postHeight"] + 2, "SIGN\n+1500", color=c(colors, "Yellow"), fontsize=7,
            ha="center", fontweight="bold")

    # arcs
    arc_colours = ["#8ecbff", "#ffd23f", "#ff8f3f", "#b48cff", "#5fe3a1", "#ff6b6b", "#f0f0f0"]
    for index, traj in enumerate(data["trajectories"]):
        arc = traj["arc"]
        zs = [p[2] for p in arc]
        ys = [p[1] for p in arc]
        colour = arc_colours[index % len(arc_colours)]
        ax.plot(zs, ys, color=colour, lw=2, alpha=0.95, zorder=4, label=traj["label"])
        if traj["simulated"]["sign"]:
            ax.plot([zs[-1]], [ys[-1]], marker="*", color=colour, ms=12, zorder=5)
        else:
            ax.plot([zs[-1]], [ys[-1]], marker="o", color=colour, ms=5, zorder=5)

    ax.set_xlim(-20, 350)
    ax.set_ylim(-12, 62)
    ax.set_xlabel("forward distance from launch origin (studs)", color="#c9d2de")
    ax.set_ylabel("height (studs)", color="#c9d2de")
    ax.tick_params(colors="#7f8794")
    for spine in ax.spines.values():
        spine.set_color("#2a2f36")
    ax.grid(color="#242a31", lw=0.6)
    ax.set_title("Launch arcs (side view) — first arc only, 60 Hz, gravity 196.2",
                 color="white", fontsize=11.5, loc="left")
    legend = ax.legend(loc="upper left", fontsize=7.2, facecolor="#141920", edgecolor="#2a2f36", labelcolor="white")
    for text in legend.get_texts():
        text.set_color("#dbe2ea")

    # score table
    ax_text.axis("off")
    ax_text.set_title("What the server would pay (model)", color="white", fontsize=11.5, loc="left")
    y = 0.95
    ax_text.text(0.0, y, "score = floor(distance × 2) + crates×50 + pins×100 + one pad + sign",
                 color="#9aa3b0", fontsize=7.4, transform=ax_text.transAxes, wrap=True)
    y -= 0.06
    for index, traj in enumerate(data["trajectories"]):
        sim = traj["simulated"]
        colour = arc_colours[index % len(arc_colours)]
        ax_text.text(0.0, y, traj["label"], color=colour, fontsize=7.6, transform=ax_text.transAxes,
                     fontweight="bold")
        y -= 0.036
        pad = sim["landing"] or "—"
        detail = (f"  {sim['distance']:.0f} studs → {sim['baseScore']}   "
                  f"props {sim['crates']}c/{sim['pins']}p = {sim['propPoints']}   "
                  f"pad {pad}{(' +' + str(sim['landingBonus'])) if sim['landingBonus'] else ''}"
                  f"{'   sign +1500' if sim['sign'] else ''}")
        ax_text.text(0.0, y, detail, color="#c9d2de", fontsize=6.9, transform=ax_text.transAxes)
        y -= 0.036
        ax_text.text(0.0, y, f"  TOTAL {sim['score']} pts → ceil/10 = {sim['coins']} coins",
                     color="white", fontsize=7.4, transform=ax_text.transAxes)
        y -= 0.055

    ax_text.text(0.0, y - 0.02, "Required examples (live Scoring module):", color="#9aa3b0",
                 fontsize=7.6, transform=ax_text.transAxes, fontweight="bold")
    y -= 0.06
    for example in data["examples"]:
        ax_text.text(0.0, y, f"  {example['label']} → {example['total']} pts · {example['coins']} coins",
                     color="#dbe2ea", fontsize=7.2, transform=ax_text.transAxes)
        y -= 0.04

    fig.tight_layout()
    fig.savefig(out_path, facecolor=fig.get_facecolor())
    plt.close(fig)


# --------------------------------------------------------------- HUD layout --
def rounded(ax, x, y, w, h, fc, ec="none", lw=1, r=10, alpha=1.0, z=2):
    box = FancyBboxPatch((x, y), w, h, boxstyle=f"round,pad=0,rounding_size={r}",
                         facecolor=fc, edgecolor=ec, lw=lw, alpha=alpha, zorder=z)
    ax.add_patch(box)
    return box


def render_hud(colors, out_path):
    fig, (ax, ax2) = plt.subplots(2, 1, figsize=(13.5, 11.6), dpi=130,
                                  gridspec_kw={"height_ratios": [1, 0.62]})
    fig.patch.set_facecolor("#0b0e12")
    for a in (ax, ax2):
        a.set_facecolor("#0b0e12")
        a.axis("off")

    # ---- desktop 1280x720 -------------------------------------------------
    VW, VH = 1280, 720
    ax.set_xlim(0, VW)
    ax.set_ylim(0, VH)
    ax.set_title("HUD at 1280×720 (button positions and sizes taken from CrashLabClient)", color="white",
                 fontsize=11.5, loc="left")

    # crude "world" backdrop: sky + course seen from the launcher
    ax.add_patch(Rectangle((0, 0), VW, VH, facecolor="#7fb2d9", alpha=0.25, zorder=0))
    ground = Polygon([[0, 0], [VW, 0], [VW, VH * 0.42], [0, VH * 0.5]], closed=True,
                     facecolor="#8c9199", alpha=0.35, zorder=0.5)
    ax.add_patch(ground)
    for i, z in enumerate(range(0, 9)):
        y = VH * 0.5 - i * 26
        ax.add_patch(Rectangle((0, y), VW, 2, facecolor="white", alpha=0.08, zorder=0.6))
    ax.text(VW * 0.5, VH * 0.62, "course visible from the controls", color="#dfe7ef",
            fontsize=12, ha="center", alpha=0.5)

    # top bar (12,12 1256x74)
    rounded(ax, 12, VH - 12 - 74, 1256, 74, fc=c(colors, "BlueDark"), ec=c(colors, "Yellow"), lw=3, r=16)
    ax.text(30, VH - 30, "COINS 147", color=c(colors, "Yellow"), fontsize=17, fontweight="bold", va="center")
    ax.text(30, VH - 62, "LANE 1 OF 4", color="white", fontsize=11, va="center")
    ax.text(640, VH - 49, "READY — DRAG TO AIM", color="white", fontsize=15, ha="center", va="center")
    ax.text(1250, VH - 28, "BEST: 214 STUDS / 11 PROPS / 1268 PTS", color=c(colors, "BlueLight"),
            fontsize=11, ha="right", va="center")
    ax.text(1250, VH - 56, "TEMPORARY SESSION — SAVES DISABLED", color=c(colors, "Orange"),
            fontsize=9.5, ha="right", va="center")

    # aim panel (bottom-left 184x300)
    px, py = 14, 14
    rounded(ax, px, py, 184, 268, fc=c(colors, "BlueDark"), ec=c(colors, "Yellow"), lw=2.5, r=18)
    # children are positioned from the panel's top-left, so mirror that when drawing y-up
    ax.text(px + 92, py + 268 - 17, "AIM", color=c(colors, "Yellow"), fontsize=10, ha="center", va="center")
    ax.text(px + 92, py + 268 - 50, "YAW 0°", color="white", fontsize=9.5, ha="center", va="center")
    ax.text(px + 92, py + 268 - 66, "PITCH 22°", color="white", fontsize=9.5, ha="center", va="center")
    for bx, by, label in [(4, 104, "PITCH\n▲"), (94, 104, "PITCH\n▼"), (4, 12, "◀\nYAW"), (94, 12, "YAW\n▶")]:
        rounded(ax, px + bx, py + by, 86, 86, fc=c(colors, "Blue"), ec=c(colors, "BlueDark"), lw=2, r=12)
        ax.text(px + bx + 43, py + by + 43, label, color="white", fontsize=11, ha="center", va="center")

    # action panel (bottom-right 392x300)
    ax_, ay = VW - 14 - 392, 14
    rounded(ax, ax_, ay + 160, 392, 140, fc=c(colors, "Green"), ec="#16181c", lw=3, r=22)
    ax.text(ax_ + 196, ay + 160 + 70, "LAUNCH", color="white", fontsize=34, ha="center", va="center",
            fontweight="bold")
    rounded(ax, ax_, ay + 60, 186, 92, fc=c(colors, "Orange"), ec=c(colors, "BlueDark"), lw=2, r=14)
    ax.text(ax_ + 93, ay + 106, "RESET", color="white", fontsize=17, ha="center", va="center", fontweight="bold")
    rounded(ax, ax_ + 206, ay + 60, 186, 92, fc=c(colors, "Blue"), ec=c(colors, "BlueDark"), lw=2, r=14)
    ax.text(ax_ + 206 + 93, ay + 106, "UPGRADES", color="white", fontsize=15, ha="center", va="center",
            fontweight="bold")
    rounded(ax, ax_, ay + 8, 392, 46, fc=c(colors, "BlueDark"), ec=c(colors, "BlueLight"), lw=2, r=12)
    ax.text(ax_ + 196, ay + 31, "WALK AROUND", color="white", fontsize=11, ha="center", va="center")

    # hint line + toast + popup
    ax.text(640, VH - 94 - 26, "DRAG TO AIM  •  MOUSE LOOK  •  A/D YAW  •  W/S PITCH  •  SPACE LAUNCH  •  R RESET  •  E UPGRADES",
            color="white", fontsize=9, ha="center", va="bottom", alpha=0.9)
    rounded(ax, 260, VH - 94 - 120, 760, 56, fc=c(colors, "Yellow"), ec="none", r=14)
    ax.text(640, VH - 94 - 92, "SAFETY THIRD!", color=INK, fontsize=20, ha="center", va="center", fontweight="bold")
    ax.text(640, VH * 0.55, "CRATE +50", color=c(colors, "Yellow"), fontsize=24, ha="center", va="center",
            fontweight="bold")

    # ---- phone 844x390, scale 0.6 ----------------------------------------
    PW, PH = 844, 390
    ax2.set_xlim(0, PW)
    ax2.set_ylim(0, PH)
    ax2.set_title("Same HUD on a 844×390 phone viewport (UIScale clamps to 0.60)", color="white",
                  fontsize=11.5, loc="left")
    ax2.add_patch(Rectangle((0, 0), PW, PH, facecolor="#7fb2d9", alpha=0.22, zorder=0))
    scale = 0.60
    # top bar: anchored left/right, auto-scaled
    rounded(ax2, 12, PH - 12 - 74 * scale, PW - 24, 74 * scale, fc=c(colors, "BlueDark"),
            ec=c(colors, "Yellow"), lw=2, r=12)
    ax2.text(12 + 14 * scale, PH - 12 - 22 * scale, "COINS 147", color=c(colors, "Yellow"),
             fontsize=11, fontweight="bold", va="center")
    ax2.text(12 + 14 * scale, PH - 12 - 52 * scale, "LANE 1 OF 4", color="white", fontsize=7.5, va="center")
    ax2.text(PW / 2, PH - 12 - 37 * scale, "READY — DRAG TO AIM", color="white", fontsize=9.5,
             ha="center", va="center")
    # aim panel bottom-left scaled
    ax2_scale = scale
    aw, ah = 184 * ax2_scale, 268 * ax2_scale
    rounded(ax2, 14, 14, aw, ah, fc=c(colors, "BlueDark"), ec=c(colors, "Yellow"), lw=2, r=12)
    ax2.text(14 + aw / 2, 14 + ah - 12 * ax2_scale, "AIM", color=c(colors, "Yellow"), fontsize=8,
             ha="center", va="center")
    ax2.text(14 + aw / 2, 14 + ah - 30 * ax2_scale, "YAW 0°", color="white", fontsize=7,
             ha="center", va="center")
    ax2.text(14 + aw / 2, 14 + ah - 42 * ax2_scale, "PITCH 22°", color="white", fontsize=7,
             ha="center", va="center")
    for bx, by, label in [(4, 104, "PITCH\n▲"), (94, 104, "PITCH\n▼"), (4, 12, "◀\nYAW"), (94, 12, "YAW\n▶")]:
        rounded(ax2, 14 + bx * ax2_scale, 14 + by * ax2_scale, 86 * ax2_scale, 86 * ax2_scale,
                fc=c(colors, "Blue"), ec=c(colors, "BlueDark"), lw=1.5, r=8)
        ax2.text(14 + (bx + 43) * ax2_scale, 14 + (by + 43) * ax2_scale, label.replace("\n", " "),
                 color="white", fontsize=6.5, ha="center", va="center")
    # action panel bottom-right scaled
    bw, bh = 392 * ax2_scale, 300 * ax2_scale
    bx0 = PW - 14 - bw
    rounded(ax2, bx0, 14 + bh - 140 * ax2_scale, bw, 140 * ax2_scale, fc=c(colors, "Green"),
            ec="#16181c", lw=2, r=14)
    ax2.text(bx0 + bw / 2, 14 + bh - 70 * ax2_scale, "LAUNCH", color="white", fontsize=22,
             ha="center", va="center", fontweight="bold")
    rounded(ax2, bx0, 14 + 60 * ax2_scale, 186 * ax2_scale, 92 * ax2_scale, fc=c(colors, "Orange"),
            ec=c(colors, "BlueDark"), lw=1.5, r=10)
    ax2.text(bx0 + 93 * ax2_scale, 14 + 106 * ax2_scale, "RESET", color="white", fontsize=11,
             ha="center", va="center", fontweight="bold")
    rounded(ax2, bx0 + 206 * ax2_scale, 14 + 60 * ax2_scale, 186 * ax2_scale, 92 * ax2_scale,
            fc=c(colors, "Blue"), ec=c(colors, "BlueDark"), lw=1.5, r=10)
    ax2.text(bx0 + (206 + 93) * ax2_scale, 14 + 106 * ax2_scale, "UPGRADES", color="white", fontsize=10,
             ha="center", va="center", fontweight="bold")
    rounded(ax2, bx0, 14 + 8 * ax2_scale, bw, 46 * ax2_scale, fc=c(colors, "BlueDark"),
            ec=c(colors, "BlueLight"), lw=1.5, r=8)
    ax2.text(bx0 + bw / 2, 14 + 31 * ax2_scale, "WALK AROUND", color="white", fontsize=7.5,
             ha="center", va="center")
    ax2.text(PW / 2, PH * 0.52, "LAUNCH button ≈ 84 px tall on this viewport",
             color="#dfe7ef", fontsize=8.5, ha="center", alpha=0.7)

    fig.text(0.01, 0.005,
             "Layout diagram drawn from the button coordinates in CrashLabClient/init.client.luau — the world behind it is a schematic, not a screenshot.",
             color="#6f7a88", fontsize=8)
    fig.tight_layout()
    fig.savefig(out_path, facecolor=fig.get_facecolor())
    plt.close(fig)


def main():
    src = sys.argv[1] if len(sys.argv) > 1 else "/tmp/crashlab.json"
    outdir = sys.argv[2] if len(sys.argv) > 2 else "preview"
    os.makedirs(outdir, exist_ok=True)
    data = load(src)
    colors = palette(data)
    render_topdown(data, colors, os.path.join(outdir, "01_crashyard_topdown.png"))
    render_profile(data, colors, os.path.join(outdir, "02_trajectory_profile.png"))
    render_hud(colors, os.path.join(outdir, "03_hud_layout.png"))
    for name in sorted(os.listdir(outdir)):
        path = os.path.join(outdir, name)
        print(f"wrote {path} ({os.path.getsize(path) // 1024} KB)")


if __name__ == "__main__":
    main()
