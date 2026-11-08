"""Tòa B shims: the building modules now live in the shared kit game/art_source/_building_kit/codeart/building_kit/.
Each file here re-exports the kit module of the same name, so the Tòa B scripts run unchanged."""
import sys
from pathlib import Path

_KIT = Path(__file__).resolve().parents[3] / "_building_kit" / "codeart"
if str(_KIT) not in sys.path:
    sys.path.insert(0, str(_KIT))
