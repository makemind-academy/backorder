#!/usr/bin/env python3
"""backorder: an order that ships in parts is charged only for what has shipped; lines on backorder are charged when they ship and can be cancelled free until then."""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "tools"))
from appplayer import AppPlayer  # noqa: E402
from mcpclient import Server  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
SERVER = os.path.join(HERE, "backorder_server")
CAP = os.path.join(HERE, "captures")
SERVER_ID = "com.makemind.sample.backorder"

# The rule, over MCP, before any screen.
with Server(["dart", "run", "bin/server.dart"], cwd=SERVER) as s:
    assert s.call("bo.state")["charged"] == "charged $0.00 of $139.00 ordered"
    st = s.call("bo.dispatch")
    assert st["notice"] == "shipped chain, brake pads · on backorder: rear hub (not charged)", st
    assert st["charged"] == "charged $50.00 of $139.00 ordered", st
    st = s.call("bo.restock", {"item": "rear hub"})
    assert st["notice"] == "rear hub arrived and shipped · charged $89.00" and st["charged"] == "charged $139.00 of $139.00 ordered", st

with Server(["dart", "run", "bin/server.dart"], cwd=SERVER) as s:
    s.call("bo.dispatch")
    st = s.call("bo.cancel", {"item": "rear hub"})
    assert st["notice"] == "rear hub cancelled · nothing was charged for it" and st["charged"] == "charged $50.00 of $50.00 ordered", st
    assert s.call("bo.cancel", {"item": "chain"})["notice"] == "refused: chain has shipped · send it back as a return"
    assert s.call("bo.restock", {"item": "rear hub"})["notice"] == "refused: rear hub is not on backorder"
    assert s.call("bo.dispatch")["notice"] == "nothing left to dispatch"

# The cancel case on the screen.
ap = AppPlayer()
ap.register_server(SERVER_ID, "Backorder", server_dir=SERVER)
ap.restart()
ap.open_server(SERVER_ID)
ap.wait_text("SPOKE & CHAIN · ORDER 7731 · TOMÁS")
ap.tap("Dispatch what is in stock")
ap.wait_text("on backorder: rear hub (not charged)")
ap.expect_text("charged $50.00 of $139.00 ordered")
ap.shot(f"{CAP}/01_charged_only_for_what_shipped.png")
ap.tap("Cancel rear hub")
ap.wait_text("rear hub cancelled · nothing was charged for it")
ap.tap("Cancel chain")
ap.wait_text("refused: chain has shipped · send it back as a return")
ap.expect_text("charged $50.00 of $50.00 ordered")
ap.shot(f"{CAP}/02_backorder_cancelled_free_shipped_not.png")
print("backorder: dispatch charged $50 for the chain and pads, not the $89 hub on backorder; the hub was cancelled free; the shipped chain could only be returned")
