"""Renders the trailer of tools/trailer/edl.json with Pillow and ffmpeg (docs/TRAILER.md).

    .venv/bin/python tools/trailer/render_local.py [--song <mp3>] [--out trailer_out/uiters_trailer_16x9.mp4]

Pixel art is only ever scaled by whole numbers with nearest neighbour. Pillow draws what is not a game capture (the
photo with its zoom, the key art, the words and the end card); ffmpeg cuts the captures, joins the picture and mixes
the sound (music, voice, effects).
"""
import argparse
import json
import shutil
import subprocess
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "trailer_out"
BUILD = OUT / "build"
SIZE = (1920, 1080)
PORTRAIT = False
PIXEL_BOLD = ROOT / "game/art_source/ui_font_uiters_pixel/UitersPixel-Bold.ttf"
BODY_BOLD = ROOT / "game/assets/ui/font/be_vietnam_pro_bold.ttf"
BODY_MEDIUM = ROOT / "game/assets/ui/font/be_vietnam_pro_medium.ttf"
BLUE = (9, 84, 211)
DEEP_BLUE = (15, 44, 150)
INK = (34, 32, 52)
WHITE = (255, 255, 255)
GREY = (63, 63, 85)
DEFAULT_SONG = Path.home() / "Documents/GitHub/tool_piano/workspace/songs/11/source.mp3"
FALLBACK_SONG = ROOT / "game/assets/audio/boot/music_khat_vong_20.ogg"
# Every piece is BT.709, limited range and tagged so: the captures are full-range MJPEG, and a mix shows white as grey.
X264 = ["-c:v", "libx264", "-preset", "medium", "-crf", "14", "-pix_fmt", "yuv420p", "-r", "60", "-color_range", "tv",
        "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709"]
TO_709 = "out_color_matrix=bt709:out_range=tv"


def run(args: list) -> None:
    subprocess.run(["ffmpeg", "-v", "error", "-y", *[str(a) for a in args]], check=True)


def pixel_text(text: str, scale: int, fill: tuple, outline: tuple | None, size: int = 16) -> Image.Image:
    """`text` in the game's pixel font at its native size, then enlarged `scale` times with whole pixels."""
    font = ImageFont.truetype(str(PIXEL_BOLD), size)
    probe = ImageDraw.Draw(Image.new("L", (1, 1)))
    probe.fontmode = "1"
    box = probe.textbbox((0, 0), text, font=font)
    small = Image.new("RGBA", (box[2] - box[0] + 4, box[3] - box[1] + 4), (0, 0, 0, 0))
    draw = ImageDraw.Draw(small)
    draw.fontmode = "1"
    at = (2 - box[0], 2 - box[1])
    if outline is not None:
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                if dx or dy:
                    draw.text((at[0] + dx, at[1] + dy), text, font=font, fill=outline + (255,))
    draw.text(at, text, font=font, fill=fill + (255,))
    return small.resize((small.width * scale, small.height * scale), Image.NEAREST)


def body_text(text: str, size: int, fill: tuple, outline: tuple) -> Image.Image:
    """`text` in the game's body font (Be Vietnam Pro), outlined so that it reads over any picture."""
    font = ImageFont.truetype(str(BODY_BOLD), size)
    stroke = max(2, size // 10)
    box = ImageDraw.Draw(Image.new("L", (1, 1))).textbbox((0, 0), text, font=font, stroke_width=stroke)
    image = Image.new("RGBA", (box[2] - box[0] + 8, box[3] - box[1] + 8), (0, 0, 0, 0))
    ImageDraw.Draw(image).text((4 - box[0], 4 - box[1]), text, font=font, fill=fill + (255,), stroke_width=stroke,
                               stroke_fill=outline + (255,))
    return image


def blocks(image: Image.Image, block: int) -> Image.Image:
    """The picture in squares of `block` pixels (the boot splash's reveal)."""
    if block <= 1:
        return image
    small = image.resize((max(1, image.width // block), max(1, image.height // block)), Image.BOX)
    return small.resize(image.size, Image.NEAREST)


def frames_to_video(folder: Path, target: Path) -> None:
    run(["-framerate", 60, "-i", folder / "%05d.png", "-vf", f"scale={TO_709},format=yuv420p", *X264, target])


def photo_segment(spec: dict, count: int, folder: Path) -> None:
    """The real photo, slowly closer to the letters; its last frames break into the squares the pixel world comes from."""
    source = Image.open(ROOT / spec["file"]).convert("RGB")
    if PORTRAIT:
        width = source.height * 9 // 16
        left = int((source.width - width) * spec.get("left", 0.5))
        source = source.crop((left, 0, left + width, source.height))
    else:
        height = source.width * 9 // 16
        top = int((source.height - height) * spec.get("top", 0.5))
        source = source.crop((0, top, source.width, top + height))
    for i in range(count):
        t = i / max(count - 1, 1)
        # Pulls back to the whole yard, where the game's picture of it takes over.
        zoom = 1.12 - 0.12 * t
        w, h = source.width / zoom, source.height / zoom
        left, up = (source.width - w) / 2, (source.height - h) * 0.8
        frame = source.resize(SIZE, Image.LANCZOS, box=(left, up, left + w, up + h))
        left_frames = count - 1 - i
        if left_frames < 16:
            frame = blocks(frame, (48, 24, 12, 6)[left_frames // 4])
        frame.save(folder / f"{i:05d}.png")


def keyart_segment(spec: dict, count: int, folder: Path) -> None:
    """The game's own picture of the same place, out of squares, three screen pixels to one."""
    art = Image.open(ROOT / spec["file"]).convert("RGB")
    for i in range(count):
        small = blocks(art, (16, 8, 4, 2)[i // 4]) if i < 16 else art
        if PORTRAIT:
            # Six screen pixels to one: the letters and the flags fill the tall frame.
            x, y = spec.get("portrait_at", [230, 40])
            small = small.crop((x, y, x + 180, y + 320))
        small.resize(SIZE, Image.NEAREST).save(folder / f"{i:05d}.png")


def endcard_segment(card: dict, count: int, folder: Path) -> None:
    if PORTRAIT:
        portrait_endcard(card, count, folder)
        return
    # The lockup: UITERS out of the boot splash's blocks, SIMULATOR typed under it letter by letter across the same
    # width, then one light sweeping over both.
    title = pixel_text(card["title"], 9, BLUE, None, 32)
    letters = [pixel_text(letter, 4, DEEP_BLUE, None, 32) for letter in card["subtitle"]]
    left = (SIZE[0] - title.width) // 2
    top = 105
    under = top + title.height + 6
    gap = (title.width - sum(letter.width for letter in letters)) / (len(letters) - 1)
    lockup = Image.new("RGBA", (title.width, under - top + letters[0].height), (0, 0, 0, 0))
    lockup.paste(title, (0, 0), title)
    places = []
    x = 0.0
    for letter in letters:
        places.append(round(x))
        lockup.paste(letter, (round(x), under - top), letter)
        x += letter.width + gap
    typed_from, sweep_from, sweep_frames = 18, 50, 26
    tagline_font = ImageFont.truetype(str(BODY_BOLD), 44)
    cta_font = ImageFont.truetype(str(BODY_MEDIUM), 38)
    url_font = ImageFont.truetype(str(BODY_BOLD), 50)
    label_font = ImageFont.truetype(str(BODY_MEDIUM), 28)
    names_font = ImageFont.truetype(str(BODY_BOLD), 32)
    small_font = ImageFont.truetype(str(BODY_MEDIUM), 26)
    middle = SIZE[0] // 2
    tagline_top = under + letters[0].height + 34
    for i in range(count):
        frame = Image.new("RGB", SIZE, WHITE)
        draw = ImageDraw.Draw(frame)
        step = i // 6
        shown = blocks(title, (36, 18, 9)[step]) if step < 3 else title
        frame.paste(shown, (left, top), shown)
        for k, letter in enumerate(letters):
            if i >= typed_from + k * 3:
                frame.paste(letter, (left + places[k], under), letter)
        if sweep_from <= i < sweep_from + sweep_frames:
            # A slanted band of light, only where the letters are.
            at = (i - sweep_from) / (sweep_frames - 1) * (lockup.width + 500) - 250
            band = Image.new("L", lockup.size, 0)
            ImageDraw.Draw(band).polygon([(at, 0), (at + 150, 0), (at + 150 - 120, lockup.height), (at - 120, lockup.height)], fill=255)
            mask = ImageChops.multiply(band, lockup.getchannel("A"))
            frame.paste((200, 226, 255), (left, top), mask)
        if i >= 60:
            draw.text((middle, tagline_top + 24), card["tagline"], font=tagline_font, fill=DEEP_BLUE, anchor="mm")
        if i >= 96:
            draw.text((middle, tagline_top + 120), card["cta"], font=cta_font, fill=GREY, anchor="mm")
            box = draw.textbbox((middle, tagline_top + 205), card["url"], font=url_font, anchor="mm")
            draw.rectangle((box[0] - 34, box[1] - 20, box[2] + 34, box[3] + 20), fill=BLUE)
            draw.text((middle, tagline_top + 205), card["url"], font=url_font, fill=WHITE, anchor="mm")
        if i >= 150:
            draw.rectangle((middle - 260, 838, middle + 260, 840), fill=(200, 205, 220))
            draw.text((middle, 880), card["thanks_label"], font=label_font, fill=GREY, anchor="mm")
            draw.text((middle, 932), "  ·  ".join(card["thanks"]), font=names_font, fill=DEEP_BLUE, anchor="mm")
        draw.text((middle, 1030), card["disclaimer"], font=small_font, fill=GREY, anchor="mm")
        frame.save(folder / f"{i:05d}.png")


def portrait_endcard(card: dict, count: int, folder: Path) -> None:
    """The end card for 1080x1920, everything inside the part the apps' own buttons leave free."""
    title = pixel_text(card["title"], 7, BLUE, None, 32)
    lines = [pixel_text(part.strip() + ".", 3, DEEP_BLUE, None) for part in card["tagline"].split(".") if part.strip()]
    cta_font = ImageFont.truetype(str(BODY_BOLD), 44)
    url_font = ImageFont.truetype(str(BODY_BOLD), 50)
    small_font = ImageFont.truetype(str(BODY_MEDIUM), 27)
    middle = SIZE[0] // 2
    for i in range(count):
        frame = Image.new("RGB", SIZE, WHITE)
        draw = ImageDraw.Draw(frame)
        step = i // 6
        shown = blocks(title, (28, 14, 7)[step]) if step < 3 else title
        frame.paste(shown, ((SIZE[0] - title.width) // 2, 520), shown)
        if i >= 42:
            for k, line in enumerate(lines):
                frame.paste(line, ((SIZE[0] - line.width) // 2, 790 + k * 70), line)
        if i >= 78:
            draw.text((middle, 1010), card["cta"], font=cta_font, fill=GREY, anchor="mm")
            box = draw.textbbox((middle, 1105), card["url"], font=url_font, anchor="mm")
            draw.rectangle((box[0] - 32, box[1] - 20, box[2] + 32, box[3] + 20), fill=BLUE)
            draw.text((middle, 1105), card["url"], font=url_font, fill=WHITE, anchor="mm")
        for k, part in enumerate(card["disclaimer"].split(" · ")):
            draw.text((middle, 1215 + k * 38), part, font=small_font, fill=GREY, anchor="mm")
        frame.save(folder / f"{i:05d}.png")


def stills(edl: dict) -> None:
    """The thumbnail (1280x720) and the end cards as PNG, from the captures and the finished trailers."""
    spec = edl["thumbnail"]
    frame = BUILD / "thumbnail_frame.png"
    # 1920 to 1280 turns the three screen pixels of a game pixel into two: still whole.
    run(["-ss", f"{spec['at']:.3f}", "-i", OUT / "raw" / f"{spec['shot']}.avi", "-frames:v", 1,
         "-vf", "scale=1280:720:flags=neighbor", frame])
    picture = Image.open(frame).convert("RGB")
    title = pixel_text(edl["endcard"]["title"], 6, BLUE, WHITE, 32)
    picture.paste(title, ((1280 - title.width) // 2, spec["title_y"]), title)
    line = body_text(spec["text"], 52, WHITE, INK)
    picture.paste(line, ((1280 - line.width) // 2, spec["title_y"] + title.height + 12), line)
    picture.save(OUT / "uiters_thumbnail.png")
    for name in ("16x9", "9x16"):
        trailer = OUT / f"uiters_trailer_{name}.mp4"
        if trailer.exists():
            run(["-sseof", "-0.5", "-i", trailer, "-frames:v", 1, "-update", 1, OUT / f"uiters_endcard_{name}.png"])
    print(f"{OUT / 'uiters_thumbnail.png'} and the end cards")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--song", default=str(DEFAULT_SONG if DEFAULT_SONG.exists() else FALLBACK_SONG))
    parser.add_argument("--out", default=str(OUT / "uiters_trailer_16x9.mp4"))
    parser.add_argument("--edl", default=str(Path(__file__).with_name("edl.json")))
    parser.add_argument("--portrait", action="store_true", help="1080x1920 for Reels, Shorts and TikTok")
    parser.add_argument("--stills", action="store_true", help="only the thumbnail and the end card PNGs")
    args = parser.parse_args()
    global SIZE, PORTRAIT
    if args.portrait:
        SIZE, PORTRAIT = (1080, 1920), True
        if args.out.endswith("16x9.mp4"):
            args.out = str(OUT / "uiters_trailer_9x16.mp4")
    edl = json.loads(Path(args.edl).read_text(encoding="utf-8"))
    if args.stills:
        BUILD.mkdir(parents=True, exist_ok=True)
        stills(edl)
        return
    shutil.rmtree(BUILD, ignore_errors=True)
    BUILD.mkdir(parents=True)

    # Picture: one file per segment, each a whole number of frames, then joined.
    start, listing = 0.0, []
    for index, seg in enumerate(edl["video"]):
        first, last = round(start * 60), round(seg["until"] * 60)
        count = last - first
        target = BUILD / f"seg_{index:02d}.mp4"
        if seg["kind"] == "clip":
            # "crop" [x, y, w, h] shows a part of the capture enlarged a whole number of times.
            crop = "crop={2}:{3}:{0}:{1},".format(*seg["crop"]) if "crop" in seg else ""
            colour = f"in_color_matrix=bt601:in_range=pc:{TO_709},format=yuv420p"
            graph = f"{crop}scale=1920:1080:flags=neighbor:{colour}"
            shot = seg["shot"]
            start = seg["in"]
            if PORTRAIT:
                tall = seg.get("portrait", {})
                start = tall.get("in", start)
                if "shot" in tall:
                    # Filmed again in a portrait window.
                    shot = tall["shot"]
                    graph = f"scale=1080:1920:flags=neighbor:{colour}"
                elif "crop" in tall:
                    graph = "crop={2}:{3}:{0}:{1},".format(*tall["crop"]) + f"scale=1080:1920:flags=neighbor:{colour}"
                else:
                    # A landscape game screen: a square of it, pixels whole, over the same picture blurred and dark.
                    x = tall.get("x", 420)
                    graph = (f"split[a][b];[a]scale=-2:1920,crop=1080:1920,gblur=sigma=24,eq=brightness=-0.22:saturation=0.8[bg];"
                             f"[b]crop=1080:1080:{x}:0[fg];[bg][fg]overlay=0:420,scale={colour.split(',')[0]},format=yuv420p")
            run(["-ss", f"{start:.4f}", "-i", OUT / "raw" / f"{shot}.avi", "-frames:v", count, "-an",
                 "-vf", graph, *X264, target])
        else:
            folder = BUILD / f"frames_{index:02d}"
            folder.mkdir()
            if seg["kind"] == "photo":
                photo_segment(seg, count, folder)
            elif seg["kind"] == "keyart":
                keyart_segment(seg, count, folder)
            else:
                endcard_segment(edl["endcard"], count, folder)
            frames_to_video(folder, target)
        listing.append(f"file '{target}'")
        start = seg["until"]
    total = start
    (BUILD / "list.txt").write_text("\n".join(listing), encoding="utf-8")
    run(["-f", "concat", "-safe", 0, "-i", BUILD / "list.txt", "-c", "copy", BUILD / "picture.mp4"])

    # Words over the picture.
    inputs, chain, last = ["-i", BUILD / "picture.mp4"], [], "0:v"
    for k, line in enumerate(edl["text"]):
        image = body_text(line["text"], 68 if PORTRAIT else 84, WHITE, INK)
        path = BUILD / f"text_{k}.png"
        image.save(path)
        inputs += ["-i", path]
        chain.append(f"[{last}][{k + 1}:v]overlay=x=(W-w)/2:y={('330' if PORTRAIT else '110') if line.get('at') == 'top' else ('1200' if PORTRAIT else 'H-h-150')}:enable='between(t,{line['t']},{line['until']})'[v{k}]")
        last = f"v{k}"

    # Sound: the song's quiet opening and its chorus, the slogan's voice over it, then the effects.
    music = edl["music"]
    base = len(edl["text"]) + 1
    audio, mix = [], []
    for part in music["parts"]:
        inputs += ["-ss", part[0], "-t", part[1] - part[0], "-i", args.song]
    parts = len(music["parts"])
    joined = "".join(f"[{base + p}:a]" for p in range(parts))
    voice = edl["voice"]
    duck = f"volume='if(between(t,{voice['t'] - 0.2},{voice['duck_until']}),{10 ** (voice['duck_db'] / 20):.3f},1)':eval=frame"
    audio.append(f"{joined}concat=n={parts}:v=0:a=1,aresample=48000,volume={music['db']}dB,{duck},"
                 f"afade=t=out:st={total - music['fade_out']}:d={music['fade_out']}[music]")
    mix.append("[music]")
    inputs += ["-i", ROOT / voice["file"]]
    audio.append(f"[{base + parts}:a]aresample=48000,volume={voice['db']}dB,adelay={int(voice['t'] * 1000)}:all=1[voice]")
    mix.append("[voice]")
    for k, cue in enumerate(edl["sfx"]):
        inputs += ["-i", ROOT / cue["file"]]
        audio.append(f"[{base + parts + 1 + k}:a]aresample=48000,volume={cue['db']}dB,adelay={int(cue['t'] * 1000)}:all=1[s{k}]")
        mix.append(f"[s{k}]")
    audio.append(f"{''.join(mix)}amix=inputs={len(mix)}:normalize=0:duration=longest,"
                 f"alimiter=limit=0.89,loudnorm=I=-14:TP=-1.5:LRA=11,atrim=0:{total}[a]")
    run([*inputs, "-filter_complex", ";".join(chain + audio), "-map", f"[{last}]", "-map", "[a]", *X264,
         "-c:a", "aac", "-b:a", "256k", "-ar", 48000, "-t", total, "-movflags", "+faststart", args.out])
    # The four tracks apart (music, voice, the game's effects, the trailer's own), for an editor such as CapCut.
    stems = OUT / "stems"
    stems.mkdir(exist_ok=True)
    first = len(edl["text"]) + 1
    audio_inputs = inputs[inputs.index(BUILD / f"text_{len(edl['text']) - 1}.png") + 1:]
    groups = {"music": ["[music]"], "voice": ["[voice]"], "gameplay_sfx": [], "cinematic_sfx": []}
    for k, cue in enumerate(edl["sfx"]):
        groups["cinematic_sfx" if cue["file"].startswith("trailer_out/") else "gameplay_sfx"].append(f"[s{k}]")
    renumbered = []
    for line in audio[:-1]:
        for n in range(parts + 1 + len(edl["sfx"])):
            line = line.replace(f"[{first + n}:a]", f"[#{n}:a]")
        renumbered.append(line.replace("[#", "["))
    outs, maps = [], []
    for name, labels in groups.items():
        outs.append(f"{''.join(labels)}amix=inputs={len(labels)}:normalize=0:duration=longest,apad,atrim=0:{total}[{name}]")
        maps += ["-map", f"[{name}]", "-ar", 48000, stems / f"{name}.wav"]
    run([*audio_inputs, "-filter_complex", ";".join(renumbered + outs), *maps])
    print(f"{args.out}: {total:.2f} s; stems in {stems}")


if __name__ == "__main__":
    main()
