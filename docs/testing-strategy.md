# Testing Strategy

## Overview

SwimClubStats uses a three-layer testing approach to ensure correctness at every level: unit, integration, and architecture.

All tests run via Docker (no local .NET SDK required):
```bash
MSYS_NO_PATHCONV=1 docker compose run --rm dev dotnet test --verbosity normal
```

---

## Layer 1: Unit Tests

**Projects**: `tests/SwimClubStats.Modules.*.Tests/`
**Framework**: xUnit + FluentAssertions + NSubstitute

### What We Test
- **HTML Parsers**: ClubPageParser and AthletePageParser tested against saved HTML fixture files
- **Business Logic**: Best time calculations, season detection, time comparison
- **Rate Limiter**: Timing assertions to verify delays are enforced
- **URL Builder**: Correct URL generation for all SwimRankings pages

### HTML Fixtures
Parser tests use saved HTML files in `tests/**/Fixtures/` instead of hitting SwimRankings live.

To add a new fixture:
1. Save the HTML page from SwimRankings (browser → View Source → Save)
2. Place in `tests/SwimClubStats.Modules.Sync.Tests/Fixtures/`
3. Mark as `EmbeddedResource` or `Content` in `.csproj`
4. Reference in test via `File.ReadAllTextAsync("Fixtures/filename.html")`

### Mocking
- `ISwimRankingsClient` is mocked in all tests that don't test the scraping layer
- Use `NSubstitute` for creating mocks
- Never mock `DbContext` — use in-memory SQLite instead

---

## Layer 2: Integration Tests

**Project**: `tests/SwimClubStats.Integration.Tests/`
**Framework**: xUnit + WebApplicationFactory + in-memory SQLite

### What We Test
- Full HTTP request → response cycle through Minimal API endpoints
- Database operations (seed data → query → verify response)
- JSON serialization/deserialization
- Error handling and status codes
- Query parameter parsing

### Setup
```csharp
public class SwimClubStatsWebApplicationFactory : WebApplicationFactory<Program>
{
    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.ConfigureServices(services =>
        {
            // Replace SQLite with in-memory for tests
            // Mock ISwimRankingsClient (never hit real SwimRankings)
        });
    }
}
```

### Important Rules
- **Never** hit SwimRankings.net in integration tests
- Always seed test data via the DbContext directly
- Use `ISwimRankingsClient` mock that returns fixture HTML

---

## Layer 3: Architecture Tests

**Project**: `tests/SwimClubStats.Architecture.Tests/`
**Framework**: xUnit + NetArchTest.Rules + FluentAssertions

### What We Enforce
| Rule | Test |
|------|------|
| Modules can't cross-reference | `ModuleDependencyTests` |
| SharedKernel can't reference modules | `LayerDependencyTests` |
| No module references Api project | `LayerDependencyTests` |
| Contracts only contain interfaces | `ModuleDependencyTests` |
| Response types must be records | `NamingConventionTests` |
| Endpoint classes end with "Endpoint" | `NamingConventionTests` |
| Non-abstract classes must be sealed | `NamingConventionTests` |
| Only Sync module uses AngleSharp | `ModuleDependencyTests` |
| Only Sync module uses HttpClient | `ModuleDependencyTests` |

### Adding New Architecture Rules
1. Identify the constraint to enforce
2. Add a `[Fact]` to the appropriate test class
3. Use NetArchTest fluent API: `Types.InAssembly(...).Should()...`
4. Run tests to verify it catches violations

---

## Running Tests

### All tests
```bash
MSYS_NO_PATHCONV=1 docker compose run --rm dev dotnet test
```

### Specific test project
```bash
MSYS_NO_PATHCONV=1 docker compose run --rm dev dotnet test tests/SwimClubStats.Architecture.Tests/
```

### With coverage
```bash
MSYS_NO_PATHCONV=1 docker compose run --rm dev dotnet test --collect:"XPlat Code Coverage"
```

---

## CI Integration

All three test layers run in the CI pipeline (`ci.yml`):
- Tests must pass before a PR can be merged
- Test results are published as CI artifacts
- Architecture test failures indicate structural violations that must be fixed
