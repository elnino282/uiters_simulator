"""Potted plants and hanging baskets for the z-buffer. First used by Café Vối (flower pots and baskets under the
awning in the photo).

Kinds: kind + "_pot" (and kind + "_pot_top", the soil rim), kind + "_leaf" / kind + "_leaf_top" (the plant).
"""
from .solids import cylinder


def potted_plant(zb, c, pot_r: float, pot_h: float, plant_r: float, plant_h: float, data: dict,
                 kind: str = "plant") -> None:
    cylinder(zb, c, pot_r, 0.0, pot_h, kind + "_pot", dict(data), sides=10, top_kind=kind + "_pot_top")
    cylinder(zb, c, plant_r, pot_h, pot_h + plant_h, kind + "_leaf", dict(data), sides=10, top_kind=kind + "_leaf_top")


def hanging_basket(zb, c, z: float, r: float, h: float, data: dict, kind: str = "plant") -> None:
    """A basket of leaves hanging at height z (its bottom), radius r, h px tall."""
    cylinder(zb, c, r, z, z + h, kind + "_leaf", dict(data), sides=10, top_kind=kind + "_leaf_top")
