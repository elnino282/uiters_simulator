"""The avatar catalog: every option of the character creator and the wardrobe, written to
game/data/avatar/avatar_catalog.tres with the v04 sheets. IDs are saved in the players' avatar_json: never rename one."""
from __future__ import annotations

from doll import COVERING_HATS, FULL_BODY
from forms import HAIR_COLOURS, RAMPS, SKIN_TONES, Colour

## (id, name, locked, unlock hint or "NPC", icon) per kind.
CATALOG_SPEC = {
	"skin": [("skin_light", "Sáng"), ("skin_medium", "Trung bình"), ("skin_tan", "Ngăm")],
	"hair_style": [
		("short", "Ngắn gọn", False, "", "icon_hair_short_v04"),
		("side_part", "Rẽ ngôi", False, "", "icon_hair_side_part_v04"),
		("curly", "Uốn nhẹ", False, "", "icon_hair_curly_v04"),
		("ponytail", "Buộc đuôi ngựa", False, "", "icon_hair_ponytail_v04"),
		("long", "Dài thẳng", False, "", "icon_hair_long_v04"),
		("bun", "Búi tóc", False, "", "icon_hair_bun_v04"),
		("lecturer_silver", "Rẽ ngôi điểm bạc", True, "NPC", ""),
		("lecturer_short", "Ngắn chân tóc cao", True, "NPC", ""),
	],
	"hair_colour": [
		("hair_black", "Đen"), ("hair_dark_brown", "Nâu đậm"), ("hair_brown", "Nâu"),
		("hair_blonde", "Vàng"), ("hair_grey", "Bạc"), ("hair_red", "Đỏ"),
	],
	"glasses": [
		("glasses_square", "Kính vuông IT", False, "", "icon_glasses_square_v02"),
		("glasses_round", "Kính gọng tròn", False, "", "icon_glasses_round_v02"),
	],
	"top": [
		("tee", "Áo thun", False, "", "icon_top_tee_v03"),
		("shirt", "Sơ mi", False, "", "icon_top_shirt_v03"),
		("hoodie", "Hoodie", False, "", "icon_top_hoodie_v03"),
		("uit_polo", "Polo UIT", True, "Nhận ở tòa A", "icon_top_uit_polo_v02"),
		("faculty_shirt", "Áo khoa", True, "Năm 1", "icon_top_faculty_shirt_v02"),
		("club_shirt", "Áo CLB", True, "Năm 2", "icon_top_club_shirt_v02"),
		("youth_union", "Áo thanh niên Đoàn", True, "Năm 2", "icon_top_youth_union_v02"),
		("raincoat", "Áo mưa", True, "Mốc 300 ĐRL", "icon_top_raincoat_v03"),
		("mhx", "Áo Mùa hè xanh", True, "Năm 3", "icon_top_mhx_v02"),
		("xyt", "Áo Xuân yêu thương", True, "Năm 3", "icon_top_xyt_v02"),
		("grad_gown", "Áo cử nhân", True, "Tốt nghiệp", "icon_top_grad_gown_v03"),
		("guard_uniform", "Đồng phục bảo vệ", True, "NPC", ""),
		("lecturer_vest", "Áo giảng viên", True, "NPC", ""),
		("lecturer_shirt", "Sơ mi xanh nhạt", True, "NPC", ""),
	],
	"bottom": [
		("jeans", "Jeans", False, "", "icon_bottom_jeans_v02"),
		("kaki", "Kaki", False, "", "icon_bottom_kaki_v02"),
		("slacks_navy", "Quần tây xanh đen", True, "NPC", ""),
		("skirt_navy", "Chân váy xanh", True, "NPC", ""),
	],
	"accessory": [
		("headphones", "Tai nghe", True, "Khóa · Piano hạng A", "icon_hat_headphones_v02"),
		("headband", "Băng đô", True, "Khóa · 20 quả bóng rổ", "icon_hat_headband_v02"),
		("freshman_cap", "Mũ tân SV", True, "Khóa · Nhận ở tòa A", "icon_hat_freshman_cap_v02"),
		("helmet_uit", "Mũ bảo hiểm UIT", True, "Khóa · Năm 1", "icon_hat_helmet_uit_v02"),
		("grad_cap", "Mũ cử nhân", True, "Khóa · Tốt nghiệp", "icon_hat_grad_cap_v02"),
		("santa_hat", "Mũ Noel", True, "Khóa · Sự kiện", "icon_hat_santa_hat_v02"),
		("guard_cap", "Mũ bảo vệ", True, "NPC", ""),
	],
	"bag": [
		("uit_red", "Balo UIT viền đỏ", True, "Khóa · Năm 1", "icon_bag_uit_red_v02"),
		("uit_yellow", "Balo UIT viền vàng", True, "Khóa · Năm 1", "icon_bag_uit_yellow_v02"),
	],
	"held": [
		("power_strip", "Ổ cắm điện", True, "Khóa · Mốc 300 ĐRL", "icon_held_power_strip_v02"),
		("thesis", "Quyển khóa luận", True, "Khóa · Mốc 700 ĐRL", "icon_held_thesis_v02"),
		("diploma", "Bằng tốt nghiệp", True, "Khóa · Tốt nghiệp", "icon_held_diploma_v02"),
		("uit_folder", "Bìa hồ sơ UIT", True, "NPC", ""),
		("lecture_notes", "Giáo trình", True, "NPC", ""),
	],
	"card": [
		("student", "Thẻ SV", False, "", "icon_card_student_v02"),
		("intern", "Thẻ thực tập", True, "Khóa · Năm 4", "icon_card_intern_v02"),
	],
}


def catalog_text() -> str:
	sh_dir = "res://assets/characters/char_paperdoll_v04/char_paperdoll_v04_%s.png"
	ic_dir = "res://assets/ui/wardrobe/icons_%s/%s.png"  # the version is the icon id's suffix
	ext = [
		'[ext_resource type="Script" path="res://scripts/avatar/avatar_catalog.gd" id="1_catalog"]',
		'[ext_resource type="Script" path="res://scripts/avatar/avatar_option.gd" id="2_option"]',
	]
	tex_ids: dict[str, str] = {}

	def ext_tex(res_path: str, key: str) -> str:
		if key not in tex_ids:
			tex_ids[key] = key
			ext.append(f'[ext_resource type="Texture2D" path="{res_path}" id="{key}"]')
		return f'ExtResource("{tex_ids[key]}")'

	def colours(ramp: list[Colour]) -> str:
		parts = []
		for r, g, b, _ in ramp:
			parts += [f"{r / 255:.6g}", f"{g / 255:.6g}", f"{b / 255:.6g}", "1"]
		return "PackedColorArray(" + ", ".join(parts) + ")"

	subs: list[str] = []
	lists: dict[str, list[str]] = {}
	for kind, entries in CATALOG_SPEC.items():
		refs: list[str] = []
		for entry in entries:
			oid, dname = entry[0], entry[1]
			locked = bool(entry[2]) if len(entry) > 2 else False
			hint = str(entry[3]) if len(entry) > 3 else ""
			icon_id = str(entry[4]) if len(entry) > 4 else ""
			npc_only = (hint == "NPC")

			sid = f"{kind}_{oid}"
			lines = [
				f'[sub_resource type="Resource" id="{sid}"]',
				'script = ExtResource("2_option")',
				f'id = &"{oid}"',
				f'display_name = "{dname}"',
			]
			if kind == "skin":
				lines.append(f"ramp = {colours(SKIN_TONES[oid])}")
			elif kind == "hair_colour":
				lines.append(f"ramp = {colours(HAIR_COLOURS[oid])}")
			else:
				sh_name = {
					"hair_style": f"hair_{oid}",
					"glasses": oid,
					"top": f"top_{oid}",
					"bottom": f"bottom_{oid}",
					"accessory": f"accessory_{oid}",
					"bag": f"bag_{oid}",
					"held": f"held_{oid}",
					"card": "lanyard" if oid == "student" else f"lanyard_{oid}",
				}[kind]
				lines.append(f'texture = {ext_tex(sh_dir % sh_name, "sh_" + sh_name)}')
				if kind == "hair_style":
					lines.append(f'capped = {ext_tex(sh_dir % (sh_name + "_capped"), "sh_" + sh_name + "_capped")}')
				if kind == "accessory" and oid in COVERING_HATS:
					lines.append("covers_hair = true")
			if icon_id:
				lines.append(f'icon = {ext_tex(ic_dir % (icon_id[-3:], icon_id), "ic_" + icon_id)}')
			if kind == "top" and oid in FULL_BODY:
				lines.append("full_body = true")
			if locked:
				lines.append("locked = true")
			if hint and not npc_only:
				lines.append(f'unlock_hint = "{hint}"')
			if npc_only:
				lines.append("npc_only = true")
			subs.append("\n".join(lines))
			refs.append(f'SubResource("{sid}")')
		lists[kind] = refs

	body_ref = ext_tex(sh_dir % "body", "sh_body")
	lan_ref = ext_tex(sh_dir % "lanyard", "sh_lanyard")
	typed = lambda refs: 'Array[ExtResource("2_option")]([' + ", ".join(refs) + "])"

	out = ['[gd_resource type="Resource" script_class="AvatarCatalog" format=3]', ""] + ext + [""]
	out += [s + "\n" for s in subs]
	out += [
		"[resource]",
		'script = ExtResource("1_catalog")',
		f"body = {body_ref}",
		f"lanyard = {lan_ref}",
		f"skin_key = {colours(RAMPS['skin'])}",
		f"hair_key = {colours(RAMPS['hair'])}",
		f"skin_tones = {typed(lists['skin'])}",
		f"hair_styles = {typed(lists['hair_style'])}",
		f"hair_colours = {typed(lists['hair_colour'])}",
		f"glasses = {typed(lists['glasses'])}",
		f"tops = {typed(lists['top'])}",
		f"bottoms = {typed(lists['bottom'])}",
		f"accessories = {typed(lists['accessory'])}",
		f"bags = {typed(lists['bag'])}",
		f"helds = {typed(lists['held'])}",
		f"cards = {typed(lists['card'])}",
		"",
	]
	return "\n".join(out)
