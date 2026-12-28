# 0011 - The clients in one folder

- **Status:** Accepted
- **Date:** 2026-12-28
- **Decided by:** user

## Context
The clients were in four folders at the root (`Frontend/`, `FrontendFMX/`, `FrontendShared/`, `FrontendWeb/`). The names did
not say that `Frontend/` was the VCL client, nor that the shared code is for the Delphi clients only.

## Decision
```
Frontend/
  DelphiShared/   logic, theme and texts of the two Delphi clients
  FMX/            Delphi FMX client (Windows and Android)
  VCL/            Delphi VCL client (Windows)
  Web/            Angular client
```
Only the folders changed: project, unit and executable names stay the same.

## Rejected alternatives
- **Rename the projects too** (`TaskManager.dproj` to `TaskManagerVCL.dproj`): changes the name of the program for no need.

## Consequences
- Older decisions and pull requests mention the old folders.
- Shortcuts, recent projects of the IDE and open terminals that point to the old folders must be opened again.
