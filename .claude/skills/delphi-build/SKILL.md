---
name: delphi-build
description: How to build the TaskManager Delphi 13 projects (API, FMX client for Win64 and Android64, VCL client for Win64 and Win32) from the command line and count warnings and hints. Use before and after any Delphi change.
---

# Building with Delphi 13

RAD Studio 13 lives in `C:\Program Files (x86)\Embarcadero\Studio\37.0`. Build from PowerShell with the environment
of `rsvars.bat`:

```powershell
$rs = "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
cmd /c "`"$rs`" && msbuild API\TaskManagerAPI.dproj /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal"
cmd /c "`"$rs`" && msbuild Frontend\FMX\TaskManagerFMX.dproj /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal"
cmd /c "`"$rs`" && msbuild Frontend\FMX\TaskManagerFMX.dproj /t:Build /p:Config=Debug /p:Platform=Android64 /v:minimal"
cmd /c "`"$rs`" && msbuild Frontend\VCL\TaskManager.dproj /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal"
cmd /c "`"$rs`" && msbuild Frontend\VCL\TaskManager.dproj /t:Build /p:Config=Debug /p:Platform=Win32 /v:minimal"
```

- A change in `Frontend/DelphiShared/` affects both Delphi clients: build both and run both test projects.

- An installable Android package needs `/t:Build;Deploy` (the FMX client has its own `.deployproj`); the Debug
  APK is in `Frontend\FMX\Bin\Android64\Debug\TaskManagerFMX\bin`. A Release build gives an unsigned AAB,
  which cannot be installed directly.
- After the IDE saves a project, read the diff of its `.dproj`: it switches permissions on by itself (camera,
  location, phone, storage). The FMX client keeps every `AUP_*` it does not need set to `false`; check that the
  generated `Bin\Android64\Debug\AndroidManifest.xml` asks only for `android.permission.INTERNET`.
- `Frontend\FMX\TaskManagerFMX.deployproj` is edited by hand: it creates `res\xml` and copies
  `Frontend\FMX\provider_paths.xml` (the narrow list of what the FileProvider shares) over the one Delphi
  generates, which exposes much more. **Saving the project in the IDE may rewrite the `.deployproj` and drop
  that copy**, with no error. Read its diff after an IDE save, and check the built package with the `aapt2` of the
  IDE (`Studio\37.0\bin\Android\aapt2-<version>.exe`; the SDK here has no `build-tools`):
  `aapt2 dump xmltree --file res/xml/provider_paths.xml <apk>` must list only the `cache-path` `TaskManager/`, and
  `Bin\Android64\<Config>\AndroidManifest.xml` must keep the provider `android:exported="false"`.
- If the install path differs, find `rsvars.bat` under `Studio\37.0\bin` and say which path you used.
- Android64 needs the Android SDK / NDK configured in the IDE (SDK Manager). If the build says the SDK is missing,
  report "Android64 NOT VERIFIED" and the message; don't try to install SDKs.
- Horse, GBSwagger, Jhonson and other libraries come from the IDE library path or from `boss` (`boss install` in the
  project folder if a `boss.json` exists). If a unit is not found, report its name and how the project expects it.

- The API also needs `mORMot2` (commit 8b73f95; library path `src`, `src\core`, `src\lib`, `src\ui`) for the PDF report. All
  four API projects define `NO_USE_PDFSECURITY` and `ZLIBRTL` (zlib of the Delphi RTL, also on Win32), so no static binaries
  are needed. Keep both defines in new API projects.
- Building `API\TaskManagerAPI.dproj` rewrites `API\TaskManagerAPI.res`: restore it with git if only that changed.

## Warnings and hints
Count them from the output (`warning W`, `hint H`), **per unit**, counting each file+line once (msbuild may print a
line twice). Report a table "unit: before / after" for the units you changed. The goal is no new ones; zero in new
units.

## Memory leaks
Debug builds set `ReportMemoryLeaksOnShutdown := True` (in the `.dpr`, under `{$IFDEF DEBUG}`); after a run, a leak
dialog / log means NOT done.
