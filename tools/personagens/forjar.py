"""python3 tools/personagens/forjar.py [receita ...] : gera os modelos em game/src/characters/models/."""
import os
import sys
from forja import forge
from receitas import RECIPES

SIZES = {"ren": 2048}
if __name__ == "__main__":
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "src", "characters", "models")
    for name in sys.argv[1:] or RECIPES:
        forge(name, out, SIZES.get(name, 1024))
