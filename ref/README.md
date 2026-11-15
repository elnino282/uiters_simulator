# ref/ — local reference captures (not shipped, not committed)

`ref/raw/` holds reference material whose redistribution rights are unknown or
restricted: 360-tour screenshots, user photographs, interactive map captures and
similar. Everything in `ref/` except this README (including `ref/raw/` and handoff drops) is ignored by Git
(see `.gitignore`) and lies outside `game/`, so it can never be imported by Godot or reach the Web export.

Permitted, redistributable references keep the existing convention and live under
`game/references/<topic>/` (`.gdignore`, rights recorded next to the files).

Register every file you drop here in `docs/campus/SOURCES.md` (source ID, origin,
observation date, rights) so the evidence trail survives even though the file is
not in Git.
