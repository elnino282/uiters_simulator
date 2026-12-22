"""Puts the parts together: every layer of every cell, in the order the game draws them (Paperdoll.LAYER_ORDER)."""
from __future__ import annotations

from dataclasses import dataclass, field

from PIL import Image

from body import body_layer
from clothes import BOTTOMS, LANYARDS, TOPS, bottom_layer, lanyard_layer, top_layer
from forms import CH, CW, Colour, Layer, Pixel
from gear import BAGS, GLASSES, HATS, HELD, bag_layer, glasses_layer, hat_layer, held_layer
from hair import HAIR, hair_layer
from rig import COLUMNS, DIRECTIONS, Rig, rig

## Hats under which the game shows the hair's `_capped` sheet (AvatarOption.covers_hair).
COVERING_HATS = ("freshman_cap", "helmet_uit", "santa_hat", "grad_cap", "guard_cap")
## Tops that hide the bottom layer (AvatarOption.full_body).
FULL_BODY = ("grad_gown",)
## Draw order per facing (down, left, right, up), as in game/scripts/avatar/paperdoll.gd.
LAYER_ORDER = {
	"body": (0, 0, 0, 0), "bottom": (1, 1, 1, 1), "top": (2, 2, 2, 2), "lanyard": (3, 3, 3, 3), "bag": (4, 8, 8, 8),
	"held": (5, 5, 5, -1), "hair": (6, 6, 6, 6), "glasses": (7, 7, 7, 7), "accessory": (9, 9, 9, 9),
}


@dataclass
class Cell:
	"""One facing and column with every layer sheet's drawing of it."""
	rig: Rig
	layers: dict[str, Layer] = field(default_factory=dict)

	def stack(self, *names: str) -> dict[Pixel, Colour]:
		"""The pixels of these sheets drawn over each other in the game's order (the body is always there)."""
		row = DIRECTIONS.index(self.rig.facing)
		out: dict[Pixel, Colour] = {}
		for name in sorted(("body",) + names, key=lambda n: LAYER_ORDER[n.split("_")[0]][row]):
			out.update(self.layers[name].px)
		return out


def draw_cell(facing: str, column: str) -> Cell:
	r = rig(facing, column)
	cell = Cell(r)
	body = body_layer(r)
	out = cell.layers
	out["body"] = body
	for name in TOPS:
		out[f"top_{name}"] = top_layer(r, name, body)
	for name in BOTTOMS:
		out[f"bottom_{name}"] = bottom_layer(r, name, body)
	for name in LANYARDS:
		out[name] = lanyard_layer(r, name)
	for name in HAIR:
		out[f"hair_{name}"] = hair_layer(r, name, body)
		out[f"hair_{name}_capped"] = hair_layer(r, name, body, capped=True)
	for name in GLASSES:
		out[f"glasses_{name}"] = glasses_layer(r, name)
	for name in HATS:
		out[f"accessory_{name}"] = hat_layer(r, name, body)
	for name in BAGS:
		out[f"bag_{name}"] = bag_layer(r, name, body)
	for name in HELD:
		out[f"held_{name}"] = held_layer(r, name)
	return cell


def draw_all() -> list[Cell]:
	return [draw_cell(facing, column) for facing in DIRECTIONS for column in COLUMNS]


def sheets(drawn: list[Cell]) -> dict[str, Image.Image]:
	"""One 288x128 sheet per layer: the columns of rig.COLUMNS, a row per facing."""
	out: dict[str, Image.Image] = {}
	for name in sorted(drawn[0].layers):
		sheet = Image.new("RGBA", (CW * len(COLUMNS), CH * len(DIRECTIONS)), (0, 0, 0, 0))
		for i, cell in enumerate(drawn):
			sheet.paste(cell.layers[name].image(), (i % len(COLUMNS) * CW, i // len(COLUMNS) * CH))
		out[name] = sheet
	return out
