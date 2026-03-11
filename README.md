# SwimClubStats

A .NET 10 application that syncs and displays swimming club data from [SwimRankings.net](https://www.swimrankings.net). Built as a modular monolith with a cache-first architecture.

## Features

- **Club Roster Sync** — Automatically list all active swimmers of your club
- **Personal Best Times** — Fetch and store all swim times per swimmer
- **Best Time Rankings** — Calculate all-time, season, and year-best times
- **Club Records** — Track the best time per event across all swimmers
- **REST API** — Access all data via a clean JSON API with Swagger docs
- **Background Sync** — Periodically refreshes data from SwimRankings (respectful rate limiting)

## Quick Start

### Prerequisites
- [Docker](https://www.docker.com/get-started) (no .NET SDK required)

### Run
```bash
# Build
docker compose build

# Start the API
docker compose up -d

# Open Swagger UI
open http://localhost:5000/swagger

# Trigger initial sync
curl -X POST http://localhost:5000/api/sync/club
```

> **Windows Git Bash users**: prefix commands with `MSYS_NO_PATHCONV=1` to prevent path translation issues.

### Configuration
Edit `docker-compose.yml` environment variables to configure for your club:
```yaml
environment:
  - SwimClubStats__ClubCode=NED.04-003     # Your SwimRankings club code
  - SwimClubStats__ClubName=Dedemsvaart-AC  # Your club name
```

Find your club code on [swimrankings.net](https://www.swimrankings.net) — search for your club and check the URL parameter `club=XXX`.

## Architecture

Modular monolith with vertical slices:

```
SwimClubStats
  Swimmers Module  — List swimmers, search, details
  Sync Module      — Scrape SwimRankings, rate limiting, background sync
  Rankings Module   — Best times, season bests, club records
  Shared Kernel     — Domain models, EF Core, SQLite
```

See [docs/architecture.md](docs/architecture.md) for the full architecture document.

## API Endpoints

| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | `/api/swimmers` | All active swimmers |
| GET | `/api/swimmers/{id}` | Swimmer details + PBs |
| GET | `/api/swimmers/{id}/bests` | Best times (filter by season/course) |
| GET | `/api/rankings/club-records` | Club records per event |
| POST | `/api/sync/club` | Trigger club roster sync |
| POST | `/api/sync/swimmer/{id}` | Trigger individual swimmer sync |
| GET | `/api/sync/status` | Sync status and schedule |
| GET | `/api/health` | Health check |

## Development

```bash
# Dev mode with hot reload
docker compose -f docker-compose.dev.yml up

# Run tests
docker compose run --rm dev dotnet test

# Add EF Core migration
docker compose run --rm dev dotnet ef migrations add <Name> \
  -p src/SwimClubStats.SharedKernel \
  -s src/SwimClubStats.Api
```

## SwimRankings Data & Ethics

This project scrapes data from [SwimRankings.net](https://www.swimrankings.net). We take a respectful approach:

- **Cache-first**: API reads from local SQLite, never from SwimRankings directly
- **Rate limited**: Max 10 requests/minute with 3-8s random delays
- **Circuit breaker**: Backs off on errors (exponential backoff up to 30 minutes)
- **Minimal traffic**: A club with 30 swimmers generates ~31 requests/day, spread across 24 hours
- **Hardcoded floors**: Minimum delays cannot be configured lower, even by forks

For high-volume needs, consider contacting SwimRankings directly at sales@swimrankings.net.

## Documentation

- [Architecture](docs/architecture.md) — Full system design and implementation plan
- [Testing Strategy](docs/testing-strategy.md) — Three-layer testing approach
- [CI/CD Strategy](docs/ci-cd-strategy.md) — Pipeline design and security
- [Deployment](docs/deployment.md) — Azure setup guide

## Tech Stack

- **.NET 10** (C# 14)
- **ASP.NET Core Minimal API**
- **Entity Framework Core + SQLite**
- **AngleSharp** (HTML parsing)
- **Polly** (resilience: retry, circuit breaker)
- **Docker** (build and runtime)
- **GitHub Actions** (CI/CD)
- **Claude Code** (AI-powered PR reviews)

## License

[MIT](LICENSE)
