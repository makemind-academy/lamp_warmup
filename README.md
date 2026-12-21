# lamp-warmup

A UV lamp kills nothing until it has warmed up, and nothing at all once it has failed; water that passes it then goes on to the taps untreated, and it looks the same. A screen that opens the valve and then finds out about the lamp is already late. So the steriliser's controller itself lets water through only once the lamp is ready. It refuses to open the valve while the lamp is off or warming up, saying how long is left. It closes the valve the moment the lamp fails, and before the lamp is switched off. A failed lamp is not switched on again until it has been replaced. The screen subscribes to `farm://borehole/steriliser` and shows the controller's own answers, with a count of reports where the valve was open and the lamp not ready, which stays at 0.

| What happens | The controller |
|---|---|
| Open valve, lamp off | refused: the lamp is off · untreated water does not pass |
| Lamp on | lamp on · warming up for 4.5 s |
| Open valve during the warm-up | refused: the lamp is warming up · N s to go |
| Open valve once the lamp is ready | valve opened · the lamp is ready |
| The lamp burns out with water flowing | lamp failed · valve closed at once |
| Lamp on after it failed | refused: the lamp has failed · replace it first |
| Lamp off with water flowing | valve closed first · then the lamp went off |

## What is here

- `uv/uv.c` — a C stand-in for the steriliser's controller, its UV lamp and its valve. There is no hardware; the burn-out button stands in for the lamp failing and is labelled so.
- `uv_server/` — Dart MCP server (`mcp_server` from pub.dev) that runs the controller, keeps its reports and log as the resource `farm://borehole/steriliser`, and serves the app's page as a `ui://` resource.
- `lamp_warmup.mbd/` — the app as a folder of JSON. No build step.
- `captures/` — screenshots taken from AppPlayer by `verify.py`.
- `verify.py`, `verify.sh` — the check.

## Open it in AppPlayer

Build the stand-in once with `cc -O2 -o uv uv.c` in `uv/`. Add a server app with command `dart`, arguments `run <absolute path>/uv_server/bin/server.dart`. The server finds its own files from where it is, so no working folder is needed.

## Verify

```bash
bash verify.sh
```

Over MCP first, every row of the table, then on the screen for the warm-up refusal and the lamp failure.
