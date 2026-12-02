"""Run every tests/*_test.lua under Lua 5.1 without a system Lua.

    py -m pip install lupa
    python tests/run_tests.py            # all tests
    python tests/run_tests.py core ui    # only files whose name contains a word
"""
import glob, os, sys

try:  # the game runs Lua 5.1: test with it where lupa has it
    from lupa.lua51 import LuaRuntime
except ImportError:
    from lupa import LuaRuntime

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")
os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

files = sorted(glob.glob("tests/*_test.lua"))
if len(sys.argv) > 1:
    files = [f for f in files if any(w in os.path.basename(f) for w in sys.argv[1:])]

bad = 0
for path in files:
    name = os.path.basename(path)
    print(f"== {name}", flush=True)
    lua = LuaRuntime(unpack_returned_tuples=True)
    try:
        lua.execute(open(path, encoding="utf-8").read())
        failures = lua.globals().H.failures
    except Exception as e:  # a Lua error fails the whole file
        print(f"ERROR in {name}: {e}", flush=True)
        failures = 1
    sys.stdout.flush()
    if failures:
        bad += 1

print(f"{len(files) - bad}/{len(files)} test files passed")
sys.exit(1 if bad or not files else 0)
