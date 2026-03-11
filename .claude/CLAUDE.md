# SwimClubStats

## Project
.NET 10 modular monolith for syncing and displaying swimming club data from SwimRankings.net.
Docker-only builds — no local .NET SDK. All dotnet commands run via Docker.

## Architecture
- **Modular monolith** with vertical slices in `src/Modules/`
- **Shared kernel** in `src/SwimClubStats.SharedKernel/`
- **Modules**: Swimmers, Sync, Rankings — each is a separate project
- Modules communicate only via `Contracts/` interfaces (no direct cross-references)
- Never access another module's internals
- Host/API project in `src/SwimClubStats.Api/` references all modules

## Build & Run
All commands require `MSYS_NO_PATHCONV=1` prefix on Windows Git Bash:
```bash
# Build production image
MSYS_NO_PATHCONV=1 docker compose build

# Run the API
MSYS_NO_PATHCONV=1 docker compose up

# Run in dev mode (hot reload)
MSYS_NO_PATHCONV=1 docker compose -f docker-compose.dev.yml up

# Run tests
MSYS_NO_PATHCONV=1 docker compose run --rm dev dotnet test

# Run specific test project
MSYS_NO_PATHCONV=1 docker compose run --rm dev dotnet test tests/SwimClubStats.Architecture.Tests/

# Add EF Core migration
MSYS_NO_PATHCONV=1 docker compose run --rm dev dotnet ef migrations add <Name> -p src/SwimClubStats.SharedKernel -s src/SwimClubStats.Api

# Restore packages (generate/update lock files)
MSYS_NO_PATHCONV=1 docker compose run --rm dev dotnet restore

# Add a NuGet package (always add to Directory.Packages.props first!)
# 1. Add <PackageVersion> to Directory.Packages.props
# 2. Add <PackageReference> (without Version) to the target .csproj
# 3. Run: MSYS_NO_PATHCONV=1 docker compose run --rm dev dotnet restore
```

## Coding Standards
- **C# 14** with nullable reference types enabled
- **All warnings are errors** (TreatWarningsAsErrors=true)
- Analyzers: Meziantou, SonarAnalyzer, Roslynator — all enabled
- **Sealed** classes by default (unless explicitly designed for inheritance)
- **Records** for DTOs and API response types
- **Primary constructors** preferred where applicable
- **File-scoped namespaces** only
- **CancellationToken** must be passed through all async call chains
- No `.Result`, `.Wait()`, or `.GetAwaiter().GetResult()` (sync-over-async)
- Use `TimeSpan` for swim times internally, `string` for display

## NuGet Package Management
- Central Package Management via `Directory.Packages.props`
- Never add `Version=` attribute in `.csproj` files
- Lock files (`packages.lock.json`) are committed to git
- CI uses `--locked-mode` to validate SHA hashes

## Vertical Slice Pattern
Each feature follows this structure inside a module:
```
Features/
  FeatureName/
    FeatureNameEndpoint.cs      ← Minimal API endpoint
    FeatureNameQuery.cs         ← Query/Command object
    FeatureNameResponse.cs      ← Response record
```

## Testing
- **Unit tests**: `tests/SwimClubStats.Modules.*.Tests/`
- **Integration tests**: `tests/SwimClubStats.Integration.Tests/`
- **Architecture tests**: `tests/SwimClubStats.Architecture.Tests/`
- Parser tests use HTML fixture files in `tests/**/Fixtures/`
- Never hit SwimRankings.net in tests — always mock `ISwimRankingsClient`

## SwimRankings Scraping
- All HTTP requests to SwimRankings go through `ISwimRankingsClient`
- Rate limited: max 10 requests/minute, 3-8 second random delay between requests
- Circuit breaker: 3 failures → 15 minute pause
- HTML parsing via AngleSharp (not regex)
- Only the Sync module has scraping code — other modules read from SQLite

## Language
- Code: English
- UI/API responses: Can be Dutch
- Documentation: English

## Key Files
- `Directory.Build.props` — Shared build settings, analyzers
- `Directory.Packages.props` — Central NuGet version management
- `global.json` — SDK version pin
- `.editorconfig` — Code style rules
- `docker-compose.yml` — Production-like local run
- `docker-compose.dev.yml` — Dev mode with hot reload
