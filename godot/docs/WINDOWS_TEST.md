# Windows test: brief for an agent on a Windows PC

Goal: find out whether the Windows build of Dead Silly (Godot 4.7, unsigned, 0.1.0) works on a real PC. It has never been started on Windows. Report what you saw; do not fix anything, there is no source code here.

## Rules
- Work only in one new folder: `%USERPROFILE%\DeadSillyTest`. Install nothing, change no Windows, firewall, Defender or driver settings. If a prompt needs the owner (admin, firewall), leave it, note it and go on.
- Close only copies of the game that you started, by their process ID. Leave everything else on the PC alone.
- The game takes the mouse while it has the focus. Always use `-- --res=1280x720`, keep each run short and close it by yourself. If the PC gets unlocked or used during a run, close the game at once.
- Pictures: only of the game's window, never the whole desktop. Look at each one. Do not copy private files, names or addresses into the report.
- If `%APPDATA%\Godot\app_userdata\Dead Silly` exists already, somebody played here: do not delete or change it, only read the new files in `runs\`.

## 1. Get it
Download the zip from the address in your task and compare its SHA-256 with the one given there. Unpack all of it (exe and pck must stay side by side). Note whether SmartScreen or Defender says something. Do not turn them off; if Defender removes the file, stop and report its exact words.

## 2. Runs
All options for the game come after `--`. The size of the window is the game's own option: `-- --res=1280x720` (always a window). The engine's `--windowed` and `--resolution` are overruled by the saved settings. Exit code, time to the menu or game, and the newest file in `%APPDATA%\Godot\app_userdata\Dead Silly\runs\` for every run.
`.log` = ended properly, `.crash.log` = no goodbye (killing the process looks the same), `.open.log` = still running. Close the window with a normal close message (`CloseMainWindow()` in PowerShell), not with a kill, unless it hangs.
1. Menu: `DeadSilly.exe -- --res=1280x720`. Picture. Close. Exit code 0? Started a second time: faster, no crash note?
2. Each map, 60 s each: `... -- --quick --map=classic --seed=5 --uncapped --bots=3`, then `--map=big`, then `--map=resort`. Two pictures each, one just after loading and one later. Read the `=` lines of the log: fps, worst frame, memory. Look for `ERROR`, `SCRIPT ERROR`, `ERR`, `HANG`.
3. The resort once more with `--look=dark`, and once with `--quality=low`, 30 s each.
4. Two copies: one `-- --host --port=8391 --map=resort`, one `--headless -- --join=ws://127.0.0.1:8391`. Does the host's log show the join?
5. Real play, only if you can send keys and mouse to the game's window and nobody is using the PC: walk, look, shoot, reload, jump, knife, open the pause menu, change a setting, quit through the menu. Say plainly if you could not do it.
6. Fullscreen for 20 s: does it fill the screen properly, and does Alt+Tab work? Also only when nobody is using the PC.

## 3. Report
Your final answer, short: PC (Windows version, processor, graphics card and driver, memory, screen); a table with one row per run (started? seconds to the game, fps, worst frame, memory, errors, exit code); every problem with the exact log lines and the picture's path; what you could not test and why. Say what you saw, not what you suppose. Keep the folder, so that a new build can be checked there.
