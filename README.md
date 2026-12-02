<p align="center">
  <img src="./image.png" alt="UITers Simulator emblem" width="240">
</p>

<h1 align="center">UITers Simulator</h1>

<p align="center">
  An online pixel-art university-life game set on the campus of UIT (VNU-HCM).<br>
  Godot 4.7.2 · GDScript · Web (desktop and mobile) + dedicated server
</p>

<p align="center">
  <a href="https://uiters.vinci-048.tech"><b>Play</b></a> ·
  <a href="#demo">Demo</a> ·
  <a href="#minigames">Minigames</a> ·
  <a href="#quick-start">Quick start</a> ·
  <a href="docs/README.md">Docs</a> ·
  <a href="docs/PROJECT_STATUS.md">Status</a>
</p>

## Demo

<!--
  To add the demo video:
  - GitHub-hosted: edit this file on github.com, drag the .mp4 (max 100 MB) into the editor and keep the
    https://github.com/user-attachments/assets/... line it inserts here, on its own line. GitHub shows a player.
  - YouTube: [![UITers Simulator demo](docs/media/campus.png)](https://www.youtube.com/watch?v=VIDEO_ID)
-->

<table>
  <tr>
    <td width="50%"><img src="docs/media/campus.png" alt="Players and chat at gate A"><br><sub>Meet other students on the campus and chat</sub></td>
    <td width="50%"><img src="docs/media/character.png" alt="Character creator"><br><sub>Character creator and student card</sub></td>
  </tr>
</table>

## Minigames

Walk up to a court, the piano or a classroom seat and press **E**. Every minigame runs inside the shared campus, so the
other players in the room can see you play.

<!--
  To add a minigame: save a 1280x720 screenshot as docs/media/<id>.png, then add a cell below (two per row):
    <td width="50%"><img src="docs/media/<id>.png" alt="<Name>"><br><b><Name></b><br><sub><one line: where, mode, goal></sub></td>
-->

<table>
  <tr>
    <td width="50%"><img src="docs/media/shootout.png" alt="Basketball shootout"><br><b>Basketball · Ném bóng</b><br><sub>First-person shootout at the courts behind Tòa C: drag to throw, 60-second Arcade or Practice, weekly and all-time records.</sub></td>
    <td width="50%"><img src="docs/media/basketball_versus.png" alt="Basketball versus"><br><b>Basketball · Đối kháng</b><br><sub>1v1 side-view match against the computer (three levels) or a friend online, ranked with Elo.</sub></td>
  </tr>
  <tr>
    <td><img src="docs/media/football.png" alt="Head football"><br><b>UIT Head Football</b><br><sub>1v1 against the computer on the pitch between Tòa C and Tòa D: 60 seconds, headers, volleys and a super kick.</sub></td>
    <td><img src="docs/media/badminton.png" alt="Badminton"><br><b>UIT Badminton</b><br><sub>1v1 against the computer with one swing button, stamina and a sliding save; first to 7, win by 2.</sub></td>
  </tr>
  <tr>
    <td><img src="docs/media/piano.png" alt="Piano"><br><b>Piano</b><br><sub>A 7-lane rhythm game at the piano in Tòa A: three pieces, three difficulties, a leaderboard per song.</sub></td>
    <td><img src="docs/media/classroom.png" alt="Classroom quiz"><br><b>Classroom</b><br><sub>A server-run quiz in the Tòa C room: two rounds, raised hands, the lecturer's events and a grade book.</sub></td>
  </tr>
</table>

## Features

- **Sign in with a UIT Google account** (`@gm.uit.edu.vn`); progress lives on the server.
- **Rooms of up to 20 players**: the shared UIT room or a private one by code, with chat, chat bubbles and friends.
- **A pixel-art campus** built from a 3D layout of UIT, with shared interiors (Tòa A, the Tòa C classroom).
- **[Minigames](#minigames)**: basketball (shootout and 1v1 versus), head football, badminton, piano and a classroom
  quiz; scores, records and leaderboards are kept on the server.
- **Your own character**: a paperdoll creator, a wardrobe and a student card; the look follows you into every minigame.
- **Progression**: ĐRL points, school years and seasonal events.
- **Touch controls** for phones and tablets in the browser.

## Requirements

| To | You need |
| --- | --- |
| Play | A modern browser and a `@gm.uit.edu.vn` account. While the Google OAuth app is in testing, only listed test users can sign in. |
| Develop | Godot **4.7.2** Standard (not .NET), Python 3.11+ (`pip install -r tools/requirements-dev.txt`) |

## Quick start

Run a local server with dev login (anyone can sign in with a bare name):

```sh
godot --headless --path game res://scenes/net/server_main.tscn -- --port 9080 --dev-login
```

Then open one or more game windows, press **Bắt đầu** and log in with a name:

```sh
godot --path game
```

Use the full path to the Godot binary if `godot` is not on `PATH`. A Web build against a local server, and deployment
to the VPS, are in [docs/NETWORK_DEV.md](docs/NETWORK_DEV.md) and [docs/DEPLOYMENT.md](docs/DEPLOYMENT.md).

## Controls

| Key | Action |
| --- | --- |
| WASD / arrow keys | Move |
| E | Interact: talk, enter a door, start a minigame |
| T / Enter | Chat |
| M | Campus map |
| I | Student card and wardrobe |
| Tab | Quest card |
| Esc | Menu |

Each minigame lists its own keys on its **Cách chơi** page. On a touch screen the game shows on-screen controls.

## Development

```sh
python tools/validate_repo.py
python -m unittest discover -s tests -v
python tools/run_godot_suites.py --godot <path to Godot 4.7.2>
```

The Python checks CI runs, including every generator `--check`, are listed in `.github/workflows/assets.yml`. The last
command runs every Godot check in `game/tests/suites.txt` (import, smoke run, Web export check, all GDScript suites,
builder checks), as CI does; `--only <text> --list` picks a few. Read [AGENTS.md](AGENTS.md) before changing anything: it holds the workflow,
the architecture rules, the generated files you must not edit and the testing requirements.

```text
game/      Godot project: scenes, scripts, data, assets, GDScript tests
deploy/    Build and VPS deployment scripts
docs/      Design, architecture, decisions and references (index: docs/README.md)
tools/     Campus, art, validation and test-runner tools
tests/     Python repository checks
data/      Researched campus layout data
```

| Doc | What it covers |
| --- | --- |
| [PROJECT_STATUS.md](docs/PROJECT_STATUS.md) | Current state, roadmap and open items |
| [GDD.md](docs/GDD.md) | Game design |
| [ARCHITECTURE.md](docs/ARCHITECTURE.md) | How the code is organised, by system |
| [PATTERN_DECISIONS.md](docs/PATTERN_DECISIONS.md) | Decision log; only `Accepted` decisions are built |
| [TESTING_STRATEGY.md](docs/TESTING_STRATEGY.md) | Test layers and CI |
| [DEPLOYMENT.md](docs/DEPLOYMENT.md) | Server, Web build and VPS |

## Contributing

Work on a branch and open a pull request into `main`; never push to `main`. CI runs the Python checks on every pull
request and the Godot suites on every change outside the docs.

## Credits and license

UITers Simulator is a student project. It is not an official product of the University of Information Technology
(UIT), VNU-HCM, and is not endorsed by it. Building names and the relative layout come from documented references;
scale, footprints, entrances and boundaries are provisional, so do not use the game as a campus guide.

© 2026 the UITers Simulator authors. All rights reserved.

Third-party components:

- godot-sqlite (Piet Bronders and Jeroen De Geeter), MIT License (`game/addons/godot-sqlite/LICENSE.md`)
- [Be Vietnam Pro](https://github.com/bettergui/BeVietnamPro), SIL Open Font License 1.1
  (`game/assets/ui/font/BE_VIETNAM_PRO_OFL.txt`)
- Piano pieces from the [Mutopia Project](https://www.mutopiaproject.org/): *Ode an die Freude* and *Für Elise*
  (public domain), *Canon in D* (CC BY 3.0, Jim Paterson). Details in [docs/PIANO.md](docs/PIANO.md).
- The Uiters Pixel font and the game art were made for this project; each image's provenance is recorded in
  `docs/art/manifests/`.
