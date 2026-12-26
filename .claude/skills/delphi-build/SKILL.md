---
name: delphi-build
description: How to build the TaskManager Delphi 13 projects (API and FMX client for Win64 and Android64) from the command line and count warnings and hints. Use before and after any Delphi change.
---

# Building with Delphi 13

RAD Studio 13 lives in `C:\Program Files (x86)\Embarcadero\Studio\37.0`. Build from PowerShell with the environment
of `rsvars.bat`:

```powershell
$rs = "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cmd /c "`"$rs`" && msbuild API\TaskManagerAPI.dproj /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal"
cmd /c "`"$rs`" && msbuild FrontendFMX\TaskManagerFMX.dproj /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal"
cmd /c "`"$rs`" && msbuild FrontendFMX\TaskManagerFMX.dproj /t:Build /p:Config=Debug /p:Platform=Android64 /v:minimal"
```

- If the install path differs, find `rsvars.bat` under `Studio\37.0\bin` and say which path you used.
- Android64 needs the Android SDK / NDK configured in the IDE (SDK Manager). If the build says the SDK is missing,
  report "Android64 NOT VERIFIED" and the message; don't try to install SDKs.
- Horse, GBSwagger, Jhonson and other libraries come from the IDE library path or from `boss` (`boss install` in the
  project folder if a `boss.json` exists). If a unit is not found, report its name and how the project expects it.

## Warnings and hints
Count them from the output (`warning W`, `hint H`), **per unit**, counting each file+line once (msbuild may print a
line twice). Report a table "unit: before / after" for the units you changed. The goal is no new ones; zero in new
units.

## Memory leaks
Debug builds set `ReportMemoryLeaksOnShutdown := True` (in the `.dpr`, under `{$IFDEF DEBUG}`); after a run, a leak
dialog / log means NOT done.
