"""The files of the guide inside the game: their names in mod/ and in the packed profile."""
import json
from pathlib import Path

import controls

FOLDER = "data/tutorial/"
SOURCE = Path(__file__).resolve().parents[2] / "mod" / FOLDER
PAGE_NAMES = (
    "00-cover.png",
    *(f"{number:02}-{page['file']}.png" for number, page in enumerate(controls.load()["pages"], 1)),
)
BUTTONS = ("btn_A", "btn_B", "btn_LB", "btn_LT", "btn_RB", "btn_RT", "btn_X", "btn_Y", "status_failure", "status_success")


def guide_files():
    """Source names are descriptive; the game's image loader expects numbered pages. The rest keeps its name."""
    listing = "animations.json"
    animated = json.loads((SOURCE / listing).read_text(encoding="utf-8"))["pages"]
    kept = {listing, *(f"buttons/{name}.png" for name in BUTTONS),
            *(f"motion/{file}" for cards in animated.values() for card in cards for file in card["files"])}
    pages = {name: "intro.png" if page == 0 else f"{page}.png" for page, name in enumerate(PAGE_NAMES)}
    return {FOLDER + name: FOLDER + packed for name, packed in ({name: name for name in kept} | pages).items()}
