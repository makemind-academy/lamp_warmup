#!/usr/bin/env python3
"""lamp-warmup: the UV steriliser's controller itself lets water through only once the lamp has warmed up: it refuses to open the valve before that, naming the time left, and closes it the moment the lamp fails or is switched off."""
import os
import re
import sys
import time

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "tools"))
from appplayer import AppPlayer  # noqa: E402
from mcpclient import Server  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
SERVER = os.path.join(HERE, "uv_server")
CAP = os.path.join(HERE, "captures")
SERVER_ID = "com.makemind.sample.lamp_warmup"
MAIN = os.path.join(SERVER, "bin", "server.dart")
OFF = "controller: refused: the lamp is off · untreated water does not pass"
WARMING = re.compile(r"controller: refused: the lamp is warming up · (\d\.\d) s to go")
OPENED = "controller: valve opened · the lamp is ready"
FAILED = "controller: lamp failed · valve closed at once · untreated water does not pass"
NEVER = "reports with the valve open and the lamp not ready: 0"


def until(s, test, tries=100):
    for _ in range(tries):
        st = s.call("uv.state")
        if test(st):
            return st
        time.sleep(0.1)
    raise AssertionError(st)


def lines(st):
    return [l["line"] for l in st["log"]]


# The rule, over MCP. The server is started by its absolute path from a folder of no meaning.
with Server(["dart", "run", MAIN], cwd="/") as s:
    until(s, lambda st: st["lamp"] == "lamp off" and st["valve"] == "valve closed")
    s.call("uv.open")
    until(s, lambda st: OFF in lines(st))
    s.call("uv.lamp_on")
    until(s, lambda st: st["lamp"].startswith("LAMP WARMING UP"))
    s.call("uv.open")                                                      # too early
    st = until(s, lambda st: any(WARMING.fullmatch(l) for l in lines(st)))
    left = float(next(m.group(1) for l in lines(st) for m in [WARMING.fullmatch(l)] if m))
    assert 0.3 <= left <= 4.5 and st["valve"] == "valve closed", st
    until(s, lambda st: st["lamp"] == "lamp ready" and "controller: lamp ready" in lines(st))
    s.call("uv.open")
    until(s, lambda st: OPENED in lines(st) and st["valve"] == "valve OPEN · treated water flowing")
    s.call("uv.fail")
    st = until(s, lambda st: FAILED in lines(st) and st["lamp"] == "LAMP FAILED")
    assert st["valve"] == "valve closed", st
    s.call("uv.open")
    until(s, lambda st: "controller: refused: the lamp has failed · untreated water does not pass" in lines(st))
    s.call("uv.lamp_on")
    until(s, lambda st: "controller: refused: the lamp has failed · replace it first" in lines(st))
    s.call("uv.replace")
    until(s, lambda st: "controller: lamp replaced · off until switched on" in lines(st) and st["lamp"] == "lamp off")
    s.call("uv.lamp_on")
    until(s, lambda st: st["lamp"] == "lamp ready")
    s.call("uv.open")
    until(s, lambda st: st["valve"].startswith("valve OPEN"))
    s.call("uv.lamp_off")                                                  # the valve closes first
    st = until(s, lambda st: "controller: valve closed first · then the lamp went off" in lines(st))
    st = until(s, lambda st: st["lamp"] == "lamp off" and st["valve"] == "valve closed")
    assert st["untreated"] == NEVER, st

# The same on the screen.
ap = AppPlayer()
ap.register_server(SERVER_ID, "Lamp Warmup", server_dir=SERVER)
ap.restart()
ap.open_server(SERVER_ID)
ap.wait_text("HIGH MEADOW FARM · BOREHOLE WATER · UV STERILISER")
ap.wait_exact("lamp off", timeout=20)
ap.tap("Lamp on")
ap.wait_text("LAMP WARMING UP", timeout=10)
ap.tap("Open valve")
ap.wait_text("refused: the lamp is warming up", timeout=10)
ap.wait_exact("lamp ready", timeout=10)
ap.expect_text("valve closed")
ap.shot(f"{CAP}/01_valve_refused_while_the_lamp_warms_up.png")
ap.tap("Open valve")
ap.wait_text("valve OPEN · treated water flowing", timeout=10)
ap.tap("Stand-in: lamp burns out")
ap.wait_text("lamp failed · valve closed at once", timeout=10)
ap.wait_exact("LAMP FAILED", timeout=10)
ap.expect_text(NEVER)
ap.shot(f"{CAP}/02_lamp_failed_valve_closed_at_once.png")
print("lamp-warmup: the valve was refused while the lamp warmed up and opened once it was ready; when the lamp burnt out "
      "the controller closed the valve at once — no report with water flowing past a lamp that was not ready")
