<p align="center"><img src="assets/logo-256.png" width="128" alt="ONIDEV Shield logo"></p>

# ONIDEV Shield

ONIDEV Shield is a security scanner for Windows 10 and 11. It looks for things that start on their own, protection that
has been switched off, and commands hidden in downloaded projects. It explains each finding in plain language and can
move it to a quarantine from which it can be restored.

It is an addition to Microsoft Defender, not a replacement. The user interface is in German.

The app is written in C# (WPF, .NET 10). The scan engine, called "Waechter", is a set of Windows PowerShell 5.1 scripts
in `engine/` and also works without the app.

## Screenshots

The pictures show made-up demo data.

![Overview page with protection status and last scan](docs/screenshots/01-uebersicht-hell.png)

![Scan page with a list of findings and details](docs/screenshots/02-scan-hell.png)

## Features

- **Autostart scan:** Run keys, Winlogon, logon scripts, startup folders, scheduled tasks, services, WMI subscriptions,
  COM and shell hijacking, PowerShell profiles, and code stored in the registry.
- **System scan:** Defender settings and exclusions, running processes, programs disguised as images, DLL sideloading,
  hosts file, proxy, firewall, browser policies and event logs.
- **Project scan:** commands that run when a project is opened, built or installed: Visual Studio build events, VS Code
  tasks, npm scripts, Python code, Git hooks and Git config. It also finds code pushed out of view with spaces and
  invisible Unicode characters.
- **Complete Scan:** checks project folders, libraries, NuGet packages and extensions of Visual Studio and VS Code. If you
  want, Microsoft Defender scans the same folders as well.
- **Quarantine:** every change has a preview and needs a confirmation. A backup is written first. Entries can be restored,
  and restoring never overwrites an existing file.
- **Reports:** each scan writes an HTML report for reading and a JSON file for the app.
- **"Claude fragen" (ask Claude):** optional. You can ask Claude about a finding with your own Anthropic API key. Your
  question and scan data are sent to Anthropic, and only after you agree. The app itself makes no other connections. If
  you let Defender scan as well, Defender follows its own cloud settings.

Scans only read. Files that are found are never started or loaded.

## Requirements

To run it:

- Windows 10 or 11, x64, with Windows PowerShell 5.1 (part of Windows)
- .NET Desktop Runtime 10 (x64)

To build it:

- .NET SDK 10 or newer
- optional: Visual Studio 2026 with the .NET desktop development workload

## Build

```powershell
git clone https://github.com/iamtherealcat/onidev-shield.git
cd onidev-shield
dotnet build OnidevShield.slnx -c Debug
dotnet run --project src\Onidev.Shield.App
```

Debug builds can show the demo data from the screenshots:

```powershell
dotnet run --project src\Onidev.Shield.App -- --mock
```

This builds the release package, runs the core and engine tests and checks the result:

```powershell
dotnet restore OnidevShield.slnx
powershell -NoProfile -ExecutionPolicy Bypass -File build\Build.ps1
```

The package is written to `dist\ONIDEV-SHIELD\`. Copy it to `C:\Program Files\ONIDEV\Shield\` and start
`OnidevShield.exe`. This folder matters if you want to run the app as administrator, see [SECURITY.md](SECURITY.md).

## Test

The test projects are console programs with a small test runner of their own, so `dotnet test` prints nothing. Run them
like this:

```powershell
dotnet run --project tests\Onidev.Shield.Core.Tests
dotnet run --project tests\Onidev.Shield.Assistent.Tests
powershell -NoProfile -ExecutionPolicy Bypass -File engine\tests\Invoke-WaechterTests.ps1
```

`.github/workflows/ci.yml` contains the same tests for GitHub Actions. The workflow is started by hand.

## Project layout

```
src/Onidev.Shield.App          WPF user interface
src/Onidev.Shield.Core         engine connection, reports, settings (no WPF)
src/Onidev.Shield.Assistent    the "Claude fragen" page
engine/                        scan engine: Waechter.ps1, lib, modules, tests
tests/                         C# tests
build/                         Build.ps1 and Build.cmd
tools/                         demo engine and logo generator
docs/                          documentation (German)
```

The app starts the engine as a separate process and reads one line of JSON per event. The build stores the SHA256 hashes
of all engine files in the program, and the app refuses to start an engine that was changed.

## Limits

- It has no virus signatures and no real-time protection. Keep Defender or another antivirus switched on.
- Findings are hints based on rules. False alarms happen, and a scan without findings does not prove that a PC is clean.
- It runs inside Windows, so it cannot see malware that hides in the kernel.
- Without administrator rights, some places cannot be read. The scan log says so.
- Files that exist only in the cloud, for example OneDrive placeholders, are not checked and cannot be moved to
  quarantine.
- Version 1.0 has some known security limits. They are listed in [SECURITY.md](SECURITY.md).

## Documentation

The documents in `docs/` are in German.

- [User manual](docs/BENUTZERHANDBUCH.md)
- [Architecture](docs/ARCHITEKTUR.md)
- [Development guide](docs/ENTWICKLUNG.md)
- [Protocol between app and engine](docs/ENGINE-PROTOKOLL.md)
- [Changelog](CHANGELOG.md)

## Author

Oni, GitHub [iamtherealcat](https://github.com/iamtherealcat), iamtherealcat@web.de
