<p align="center">
  <img src="docs/media/uit_emblem.png" alt="UIT emblem in pixel art" width="160">
</p>

<h1 align="center">UITers Simulator</h1>

<p align="center">
  An online pixel-art game about student life at UIT (VNU-HCM).<br>
  Free to play in the browser.
</p>

<p align="center">
  <a href="https://uiters.vinci-048.tech"><img src="https://img.shields.io/badge/Play_now-in_your_browser-0954D3?style=for-the-badge" alt="Play now in your browser"></a>
  <a href="https://github.com/elnino282/uiters_simulator/releases/latest"><img src="https://img.shields.io/badge/Android-Download_APK-3DDC84?style=for-the-badge&logo=android&logoColor=white" alt="Download the Android app (APK)"></a>
  <a href="https://discord.gg/MAzgd4v8MP"><img src="https://img.shields.io/badge/Discord-Join_us-5865F2?style=for-the-badge&logo=discord&logoColor=white" alt="Join the Discord server"></a>
  <a href="https://youtu.be/p2MLtlFORmw"><img src="https://img.shields.io/badge/Trailer-YouTube-FF0000?style=for-the-badge&logo=youtube&logoColor=white" alt="Watch the trailer on YouTube"></a>
  <a href="docs/README.md"><img src="https://img.shields.io/badge/Docs-Read-3F3F55?style=for-the-badge&logo=readthedocs&logoColor=white" alt="Read the documentation"></a>
</p>

<p align="center">
  <a href="https://github.com/elnino282/uiters_simulator/actions/workflows/ci.yml"><img src="https://github.com/elnino282/uiters_simulator/actions/workflows/ci.yml/badge.svg" alt="CI status"></a>
  <a href="https://godotengine.org/download/archive/4.7.2-stable/"><img src="https://img.shields.io/badge/Godot-4.7.2-478CBF?logo=godotengine&logoColor=white" alt="Made with Godot 4.7.2"></a>
  <img src="https://img.shields.io/badge/browser-desktop_%C2%B7_mobile-555555" alt="Plays in desktop and mobile browsers">
</p>

<p align="center">
  <img src="docs/media/campus.png" alt="Players chatting in front of the UIT sign" width="800">
</p>

## Trailer

<p align="center">
  <a href="https://youtu.be/p2MLtlFORmw">
    <img src="docs/media/trailer.png" alt="Watch the UITers Simulator trailer on YouTube" width="640">
  </a><br>
  <sub><a href="https://youtu.be/p2MLtlFORmw">Watch the trailer on YouTube</a></sub>
</p>

## Features

- **Shared campus:** rooms of up to 20 players; when a shared room is full, the next one opens.
- **Chat and friends:** room chat, private messages, meet-up invites and private rooms.
- **Minigames:** basketball, head football, badminton, table tennis, 8-ball pool, piano and the UITERS BILLIONAIRE quiz.
- **Online 1v1:** challenge friends in basketball, head football, badminton, table tennis and pool.
- **Progression:** create a student, collect outfits and earn ĐRL points through the school years. Scores and daily
  challenges are kept on the server.
- **Cross-platform:** desktop and mobile browsers and an Android app (APK), keyboard or touch controls, Google sign-in.
- **Community and safety:** join the [Discord server](https://discord.gg/MAzgd4v8MP) from the title screen and link your Discord account so friends can
  find you; hide, block or report a player from their card.

## Minigames

<table>
  <tr>
    <td align="center" width="25%"><img src="docs/media/shootout.png" alt="Basketball shootout"><br><sub>Basketball shootout</sub></td>
    <td align="center" width="25%"><img src="docs/media/basketball_versus.png" alt="Basketball 1v1"><br><sub>Basketball 1v1</sub></td>
    <td align="center" width="25%"><img src="docs/media/football.png" alt="Head football"><br><sub>Head football</sub></td>
    <td align="center" width="25%"><img src="docs/media/badminton.png" alt="Badminton"><br><sub>Badminton</sub></td>
  </tr>
  <tr>
    <td align="center" width="25%"><img src="docs/media/pool.png" alt="8-ball pool"><br><sub>8-ball pool</sub></td>
    <td align="center" width="25%"><img src="docs/media/piano.png" alt="Piano"><br><sub>Piano</sub></td>
    <td align="center" width="25%"><img src="docs/media/classroom.png" alt="UITERS BILLIONAIRE quiz"><br><sub>UITERS BILLIONAIRE</sub></td>
    <td align="center" width="25%"><img src="docs/media/table_tennis.png" alt="Table tennis"><br><sub>Table tennis</sub></td>
  </tr>
</table>

## Controls

| Key | Action |
| --- | --- |
| WASD / arrows | Move |
| Space | Jump |
| Shift (hold) | Sprint |
| E | Interact |
| T / Enter | Chat |
| M | Map |
| Tab | Show or hide the quest |
| I | Wardrobe |
| Esc | Menu (1–6 switch its tabs) |

## Community

Join **UITERS SIMULATOR Community** on Discord: read the patch notes, find players for a match, share screenshots and
post bug reports or ideas in the forums. Link your Discord account in the game (Esc → Cài đặt › Liên kết) so friends can
find you.

<p align="center">
  <a href="https://discord.gg/MAzgd4v8MP"><img src="https://img.shields.io/badge/Join_the_Discord_server-5865F2?style=for-the-badge&logo=discord&logoColor=white" alt="Join the Discord server"></a>
</p>

## Getting started

Requires [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/) Standard.

Import the project once per clone or worktree. Without this step the game and the server do not start correctly:

```sh
godot --headless --path game --editor --quit
```

Start a local server:

```sh
godot --headless --path game res://scenes/net/server_main.tscn -- --port 9080 --dev-login
```

In another terminal, start the game and log in with any name:

```sh
godot --path game
```

## Development

In VS Code, install Godot Tools and set `godotTools.editorPath.godot4` in your **User** settings to the local
Godot 4.7.2 editor executable. The workspace starts the GDScript language server in the background when the
extension activates. On Windows, use the standard `.exe` here and the `_console.exe` variant for the test runner.

Python 3.11+ is needed for the tools and tests. Install the packages in a virtual environment (on Windows, activate it
with `.venv\Scripts\activate`):

```sh
python3 -m venv .venv
. .venv/bin/activate
pip install -r tools/requirements-dev.txt
tools/run_python_checks.sh
python tools/run_godot_suites.py --godot <path to Godot>
```

Read [CONTRIBUTING.md](CONTRIBUTING.md) before you open a pull request.

| Guide | Contents |
| --- | --- |
| [Architecture](docs/ARCHITECTURE.md) | How the code is organised |
| [Network](docs/NETWORK_DEV.md) | Local server, clients and Web builds |
| [Testing](docs/TESTING_STRATEGY.md) | Test layers and CI |
| [Deployment](docs/DEPLOYMENT.md) | Server and Web releases |

## License

© 2026 the UITers Simulator authors. All rights reserved ([LICENSE](LICENSE)).

A student project, not an official product of UIT. The campus is simplified; do not use it as a real map.

Third-party: [godot-sqlite](game/addons/godot-sqlite/LICENSE.md) (MIT),
[Be Vietnam Pro](game/assets/ui/font/BE_VIETNAM_PRO_OFL.txt) (OFL 1.1),
[Twemoji](game/assets/ui/font/TWEMOJI_LICENSE.txt) (CC BY 4.0) and
[piano music](game/art_source/piano_midi/MUSIC_CREDITS.md).
