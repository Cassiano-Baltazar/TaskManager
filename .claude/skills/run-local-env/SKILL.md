---
name: run-local-env
description: How to run TaskManager locally for tests: SQL Server in Docker, create the database and seed users, run the API, the Angular client, the FMX client and the VCL client. Use before integration tests, UI tests, end-to-end checks and when writing the README.
---

# Running TaskManager locally

1. **Database:** `cd Sqlserver; docker compose up -d`. The SA password comes from `Sqlserver/.env` (not committed;
   create it from `.env.example`). Wait until the container is healthy.
2. **Schema and seed:** run the database script (its own database, not `master`) with `sqlcmd` inside the container,
   e.g. `docker exec -i <container> /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P $env:MSSQL_SA_PASSWORD -C -i /scripts/create.sql`
   (or the script the API provides). Seed users have secure hashes; the test password is documented in the README,
   never a real one.
3. **API:** build (`delphi-build`), configure the connection and JWT secret in the ini / config next to the exe (not
   committed), run in debug mode (the debug form) or as a service. Swagger at the URL the README documents.
4. **Angular:** `cd Frontend/Web; npm install; npm start` (API URL in the environment file).
5. **FMX:** Windows: run the Win64 build. Android: deploy from the IDE to a device / emulator; set the API URL to the
   PC's LAN IP.
   VCL: build `Frontend\VCL\TaskManager.dproj` and run `Frontend\VCL\Bin\Win64\Debug\TaskManager.exe`. It shares
   `%APPDATA%\TaskManager\settings.ini` with the FMX Windows client.

Stop what you started when done (`docker compose stop`, API process, `npm start`). Use a test database only.
