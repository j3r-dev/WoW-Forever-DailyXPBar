"""Runs the DailyXPBar tests with Lua 5.1 (like WoW), through lupa.

Setup: pip install lupa
Usage: python tests/run.py [path/to/DailyXPBar]
"""
import os
import sys

import lupa.lua51 as lua51

test_dir = os.path.dirname(os.path.abspath(__file__))
default_addon = os.path.join(test_dir, "..", "DailyXPBar")
addon_dir = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else default_addon)

runtime = lua51.LuaRuntime(unpack_returned_tuples=True)
runtime.globals().ADDON_DIR = addon_dir
runtime.globals().TEST_DIR = test_dir
with open(os.path.join(test_dir, "test_dailyxpbar.lua"), encoding="utf-8") as f:
    source = f.read()
try:
    runtime.execute(source)
except lua51.LuaError as exc:
    print("LUA ERROR:", exc)
    sys.exit(1)
