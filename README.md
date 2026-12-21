# backorder

Charging the whole order when the first box leaves takes money for parts that may not arrive for weeks, or ever. So each line is charged when it ships; a line on backorder is not charged; and a backordered line can be cancelled free until it ships. A shipped line cannot be cancelled here — that is a return. The order's charged total is always the sum of its shipped lines.

Order 7731: chain $32, brake pads $18 (in stock), rear hub $89 (not in stock).

| Step | Charged |
|---|---|
| dispatch | $50.00 of $139.00 · rear hub on backorder, not charged |
| rear hub arrives and ships | $139.00 of $139.00 |
| — or — cancel the rear hub while on backorder | $50.00 of $50.00 · nothing charged for it |
| cancel the chain (shipped) | refused: send it back as a return |

## What is here

- `backorder_server/` — Dart MCP server (`mcp_server` from pub.dev) that ships what is in stock, puts the rest on backorder uncharged, charges each line as it ships, lets backordered lines be cancelled free and refuses to cancel shipped ones, and serves the app's page as a `ui://` resource.
- `backorder.mbd/` — the app as a folder of JSON. No build step.
- `captures/` — screenshots taken from AppPlayer by `verify.py`.
- `verify.py`, `verify.sh` — the check.

## Open it in AppPlayer

Add a server app with command `dart`, arguments `run <absolute path>/backorder_server/bin/server.dart`. The server finds its own files from where it is, so no working folder is needed.

## Verify

```bash
bash verify.sh
```

Over MCP first, both the restock and the cancel case, then the cancel case on the screen.
