<p align="center">
  <img src="docs/media/uit_emblem.png" alt="UIT emblem in pixel art" width="160">
</p>

<h1 align="center">UITers Simulator</h1>

<p align="center">
  An online pixel-art game about student life at UIT (VNU-HCM).<br>
  Free to play in the browser.
</p>

<p align="center">
  <a href="https://uiters.vinci-048.tech"><b>Play now</b></a> ·
  <a href="https://www.youtube.com/watch?v=KQ3IUXkEhpw">Watch the trailer</a> ·
  <a href="docs/README.md">Documentation</a> ·
  <a href="docs/PROJECT_STATUS.md">Project status</a>
</p>

<p align="center">
  <img src="docs/media/campus.png" alt="Players chatting in front of the UIT sign" width="800">
</p>

## Trailer

<p align="center">
  <a href="https://www.youtube.com/watch?v=KQ3IUXkEhpw">
    <img src="docs/media/trailer.png" alt="Watch the UITers Simulator trailer on YouTube" width="640">
  </a><br>
  <sub><a href="https://www.youtube.com/watch?v=KQ3IUXkEhpw">Watch the trailer on YouTube</a> (43 seconds). Every shot is
  the game playing; how it was filmed: <a href="docs/TRAILER.md">docs/TRAILER.md</a>.</sub>
</p>

## Features

- **Shared campus:** meet up to 20 players per room, chat, add friends and open private rooms.
- **Minigames:** sports, 8-ball pool, music and a classroom quiz, with scores kept on the server.
- **Online matches:** play friends 1v1 in basketball, badminton and pool.
- **Your own character:** create a student, collect outfits and progress through the school years.
- **Desktop and mobile:** keyboard or touch controls, with a Google account to sign in.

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
    <td align="center" width="25%"><img src="docs/media/classroom.png" alt="Classroom quiz"><br><sub>Classroom quiz</sub></td>
  </tr>
</table>

## Controls

| Key | Action |
| --- | --- |
| WASD / arrows | Move |
| E | Interact |
| T / Enter | Chat |
| M | Map |
| I | Wardrobe |
| Esc | Menu |

## Getting started

Requires [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/) Standard.

Start a local server:

```sh
godot --headless --path game res://scenes/net/server_main.tscn -- --port 9080 --dev-login
```

In another terminal, start the game and log in with any name:

```sh
godot --path game
```

## Development

Python 3.11+ is needed for the tools and tests.

```sh
pip install -r tools/requirements-dev.txt
python -m unittest discover -s tests
python tools/run_godot_suites.py --godot <path to Godot>
```

Read [AGENTS.md](AGENTS.md) before contributing, then open a pull request into `main`.

| Guide | Contents |
| --- | --- |
| [Architecture](docs/ARCHITECTURE.md) | How the code is organised |
| [Network](docs/NETWORK_DEV.md) | Local server, clients and Web builds |
| [Testing](docs/TESTING_STRATEGY.md) | Test layers and CI |
| [Deployment](docs/DEPLOYMENT.md) | Server and Web releases |

## License

© 2026 the UITers Simulator authors. All rights reserved.

A student project, not an official product of UIT. The campus is simplified; do not use it as a real map.

Third-party: [godot-sqlite](game/addons/godot-sqlite/LICENSE.md) (MIT),
[Be Vietnam Pro](game/assets/ui/font/BE_VIETNAM_PRO_OFL.txt) (OFL 1.1),
[Twemoji](game/assets/ui/font/TWEMOJI_LICENSE.txt) (CC BY 4.0) and
[piano music](game/art_source/piano_midi/MUSIC_CREDITS.md).
