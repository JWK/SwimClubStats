# SwimClubStats — Comprehensive Implementation Plan

## Context

We're building **SwimClubStats**, an open-source .NET 10 modular monolith that fetches swimming data from SwimRankings.net for any club (starting with Dedemsvaart-AC, `club=NED.04-003`, Netherlands). SwimRankings has no official API — data must be scraped from HTML pages, requiring a cache-first local database approach.

**Build/Run**: Docker-only (no local .NET SDK)
**Deploy**: GitHub → Azure (staging + production)
**Architecture**: Modular monolith with vertical slices
**Target audience**: Other swimming clubs who want to self-host

---

## High-Level Overview

```
┌─────────────────────────────────────────────────────────┐
│                    SwimClubStats                        │
│                                                         │
│  ┌─────────────┐  ┌──────────────┐  ┌───────────────┐  │
│  │   Swimmers   │  │    Sync      │  │   Rankings    │  │
│  │   Module     │  │    Module    │  │   Module      │  │
│  │             │  │              │  │               │  │
│  │ - List      │  │ - Scraping   │  │ - Best times  │  │
│  │ - Details   │  │ - Scheduling │  │ - Season PBs  │  │
│  │ - Search    │  │ - Rate limit │  │ - Club records│  │
│  └──────┬──────┘  └──────┬───────┘  └───────┬───────┘  │
│         │                │                   │          │
│  ┌──────┴────────────────┴───────────────────┴───────┐  │
│  │              Shared Kernel                        │  │
│  │  - Domain models  - EF Core  - Common services    │  │
│  └───────────────────────┬───────────────────────────┘  │
│                          │                              │
│                    ┌─────┴─────┐                        │
│                    │  SQLite   │                        │
│                    └───────────┘                        │
└─────────────────────────────────────────────────────────┘
```

**Phases**:
1. 🏗️ Repo scaffold & infrastructure
2. 🧱 Shared kernel (models, data, common)
3. 🔄 Sync module (scraping layer)
4. 🏊 Swimmers module (CRUD + API)
5. 🏆 Rankings module (best times + API)
6. 🐳 Docker local development
7. 🚀 CI/CD & Azure deployment
8. 📄 Documentation & polish

---

## Project Structure (Modular Monolith)

```
SwimClubStats/
├── .claude/
│   ├── CLAUDE.md                          ← AI assistant instructions
│   ├── settings.json                      ← Claude Code settings
│   └── skills/                            ← Custom skills for this repo
│       ├── docker-build/SKILL.md
│       ├── run-tests/SKILL.md
│       └── sync-swimmer/SKILL.md
│
├── .github/
│   ├── workflows/
│   │   ├── ci.yml                         ← PR validation (build + test + arch tests)
│   │   ├── claude-review.yml              ← Claude AI code quality review on PRs
│   │   ├── claude-security.yml            ← Claude AI security review on PRs
│   │   ├── cd-staging.yml                 ← Deploy to staging on merge to main
│   │   └── cd-production.yml              ← Deploy to production on tag/release
│   ├── dependabot.yml                     ← Auto-PRs for dependency updates
│   ├── ISSUE_TEMPLATE/
│   │   ├── bug_report.yml
│   │   └── feature_request.yml
│   ├── pull_request_template.md
│   └── CODEOWNERS
│
├── docs/
│   ├── architecture.md                    ← Architecture decisions & diagrams
│   ├── testing-strategy.md                ← Testing approach documented
│   ├── ci-cd-strategy.md                  ← Pipeline strategy document
│   └── deployment.md                      ← Azure setup guide
│
├── src/
│   ├── SwimClubStats.Api/                 ← Host / entry point (Minimal API)
│   │   ├── SwimClubStats.Api.csproj
│   │   ├── Program.cs
│   │   ├── appsettings.json
│   │   ├── appsettings.Development.json
│   │   └── appsettings.Production.json
│   │
│   ├── Modules/
│   │   ├── SwimClubStats.Modules.Swimmers/
│   │   │   ├── SwimClubStats.Modules.Swimmers.csproj
│   │   │   ├── SwimmersModule.cs          ← Module registration (IModule)
│   │   │   ├── Features/
│   │   │   │   ├── ListSwimmers/          ← Vertical slice
│   │   │   │   │   ├── ListSwimmersEndpoint.cs
│   │   │   │   │   ├── ListSwimmersQuery.cs
│   │   │   │   │   └── ListSwimmersResponse.cs
│   │   │   │   ├── GetSwimmerDetails/
│   │   │   │   └── SearchSwimmers/
│   │   │   └── Contracts/                 ← Public API for other modules
│   │   │       └── ISwimmersModule.cs
│   │   │
│   │   ├── SwimClubStats.Modules.Sync/
│   │   │   ├── SwimClubStats.Modules.Sync.csproj
│   │   │   ├── SyncModule.cs
│   │   │   ├── Features/
│   │   │   │   ├── SyncClubRoster/
│   │   │   │   ├── SyncSwimmerTimes/
│   │   │   │   └── GetSyncStatus/
│   │   │   ├── Scraping/                  ← SwimRankings-specific
│   │   │   │   ├── SwimRankingsUrls.cs
│   │   │   │   ├── SwimRankingsClient.cs
│   │   │   │   ├── ISwimRankingsClient.cs
│   │   │   │   ├── RateLimitingHandler.cs
│   │   │   │   └── Parsers/
│   │   │   │       ├── ClubPageParser.cs
│   │   │   │       └── AthletePageParser.cs
│   │   │   ├── BackgroundSync/
│   │   │   │   └── SyncBackgroundService.cs
│   │   │   └── Contracts/
│   │   │       └── ISyncModule.cs
│   │   │
│   │   └── SwimClubStats.Modules.Rankings/
│   │       ├── SwimClubStats.Modules.Rankings.csproj
│   │       ├── RankingsModule.cs
│   │       ├── Features/
│   │       │   ├── GetBestTimes/
│   │       │   ├── GetSeasonBests/
│   │       │   └── GetClubRecords/
│   │       └── Contracts/
│   │           └── IRankingsModule.cs
│   │
│   └── SwimClubStats.SharedKernel/
│       ├── SwimClubStats.SharedKernel.csproj
│       ├── Domain/
│       │   ├── Swimmer.cs
│       │   ├── PersonalBest.cs
│       │   ├── SyncLog.cs
│       │   └── Enums/
│       │       ├── Gender.cs
│       │       ├── Course.cs
│       │       └── Stroke.cs
│       ├── Data/
│       │   ├── SwimClubStatsDbContext.cs
│       │   ├── Configurations/
│       │   │   ├── SwimmerConfiguration.cs
│       │   │   └── PersonalBestConfiguration.cs
│       │   └── Migrations/
│       ├── Abstractions/
│       │   └── IModule.cs                 ← Module registration interface
│       └── Extensions/
│           └── ServiceCollectionExtensions.cs
│
├── tests/
│   ├── SwimClubStats.Modules.Sync.Tests/
│   │   ├── Fixtures/                      ← Saved HTML for parser tests
│   │   │   ├── club-page-sample.html
│   │   │   └── athlete-page-sample.html
│   │   ├── Parsers/
│   │   │   ├── ClubPageParserTests.cs
│   │   │   └── AthletePageParserTests.cs
│   │   └── RateLimitingHandlerTests.cs
│   │
│   ├── SwimClubStats.Modules.Rankings.Tests/
│   │   └── BestTimesCalculationTests.cs
│   │
│   ├── SwimClubStats.Integration.Tests/
│   │   ├── SwimmersEndpointTests.cs
│   │   └── SyncEndpointTests.cs
│   │
│   └── SwimClubStats.Architecture.Tests/
│       ├── ModuleDependencyTests.cs       ← Modules can't cross-reference
│       ├── NamingConventionTests.cs
│       └── LayerDependencyTests.cs
│
├── Directory.Build.props                  ← Shared build settings + analyzers
├── Directory.Packages.props               ← Central Package Management (CPM)
├── .editorconfig                          ← Code style enforcement
├── .gitignore
├── .dockerignore
├── nuget.config
├── global.json                            ← Pin .NET SDK version
│
├── Dockerfile                             ← Multi-stage production build
├── Dockerfile.dev                         ← Dev container with SDK + tools
├── docker-compose.yml                     ← Production-like local run
├── docker-compose.dev.yml                 ← Dev: watch mode, bind mounts
│
├── LICENSE                                ← MIT
└── README.md
```

---

## 2026 .NET Best Practices Applied

### Directory.Build.props
```xml
<Project>
  <PropertyGroup>
    <TargetFramework>net10.0</TargetFramework>
    <Nullable>enable</Nullable>
    <ImplicitUsings>enable</ImplicitUsings>
    <AnalysisLevel>latest</AnalysisLevel>
    <AnalysisMode>All</AnalysisMode>
    <TreatWarningsAsErrors>true</TreatWarningsAsErrors>
    <CodeAnalysisTreatWarningsAsErrors>true</CodeAnalysisTreatWarningsAsErrors>
    <EnforceCodeStyleInBuild>true</EnforceCodeStyleInBuild>
    <RestorePackagesWithLockFile>true</RestorePackagesWithLockFile>
  </PropertyGroup>

  <!-- Static analyzers -->
  <ItemGroup>
    <PackageReference Include="Meziantou.Analyzer" PrivateAssets="all" />
    <PackageReference Include="SonarAnalyzer.CSharp" PrivateAssets="all" />
    <PackageReference Include="Roslynator.Analyzers" PrivateAssets="all" />
  </ItemGroup>
</Project>
```

### Central Package Management (Directory.Packages.props)
All NuGet versions managed centrally. Each `<PackageVersion>` includes a comment with the SHA hash for supply chain security:
```xml
<Project>
  <PropertyGroup>
    <ManagePackageVersionsCentrally>true</ManagePackageVersionsCentrally>
  </PropertyGroup>
  <ItemGroup>
    <!-- sha512-abc123... -->
    <PackageVersion Include="AngleSharp" Version="1.3.0" />
    <!-- sha512-def456... -->
    <PackageVersion Include="Microsoft.EntityFrameworkCore.Sqlite" Version="10.0.0" />
    <!-- etc. -->
  </ItemGroup>
</Project>
```

Plus `RestorePackagesWithLockFile=true` generates `packages.lock.json` per project, which NuGet validates SHA hashes against during restore. CI uses `--locked-mode` to fail on any hash mismatch.

### global.json
```json
{
  "sdk": {
    "version": "10.0.100",
    "rollForward": "latestPatch"
  }
}
```

### .editorconfig
- UTF-8, 4-space indentation
- Nullable diagnostics as errors
- Interface prefix "I" enforced
- Async suffix enforced
- `this.` qualification suppressed

---

## Enforced Best Practices (Build-time + Architecture Tests)

Every recommendation below is **enforced automatically** — not just documented. Violations fail the build or the test suite. No "best effort", no "please remember to".

### Layer 1: Build-Time Enforcement (Directory.Build.props + .editorconfig)

These are enforced by the compiler and analyzers. **A PR cannot merge if any of these fail.**

| Rule | Enforced By | How |
|------|------------|-----|
| Nullable reference types | `<Nullable>enable</Nullable>` | Compiler errors on null misuse |
| All warnings = errors | `<TreatWarningsAsErrors>true</TreatWarningsAsErrors>` | Any warning fails build |
| Code style in build | `<EnforceCodeStyleInBuild>true</EnforceCodeStyleInBuild>` | .editorconfig violations fail build |
| CancellationToken passing | Meziantou MA0032, MA0040 | Error if CancellationToken not passed to methods that support it |
| No sync-over-async | Meziantou MA0045 | Error on `.Result`, `.Wait()`, `.GetAwaiter().GetResult()` |
| No blocking async enumerable | Meziantou MA0079, MA0080 | Error if `WithCancellation()` missing on IAsyncEnumerable |
| Use StringBuilder for concat | Meziantou MA0029 | Error on string concat in loops |
| Dispose patterns | SonarAnalyzer S2930, S2931 | Error if IDisposable not disposed |
| Sealed classes by default | Roslynator RCS1225 | Warning→error: make non-inherited classes sealed |
| Unused usings | IDE0005 (built-in) | Error on unused using directives |
| `var` preference | .editorconfig `csharp_style_var_for_built_in_types` | Enforced in build |
| Primary constructor usage | .editorconfig `csharp_style_prefer_primary_constructors` | Suggestion (not error) |
| File-scoped namespaces | .editorconfig `csharp_style_namespace_declarations` | Error if block-scoped |

### Layer 2: NuGet Supply Chain Security (Lock Files + SHA)

| Rule | Enforced By | How |
|------|------------|-----|
| Lock files required | `<RestorePackagesWithLockFile>true</RestorePackagesWithLockFile>` | `packages.lock.json` per project, committed to git |
| SHA hash validation | `dotnet restore --locked-mode` in CI | Fails build if any package hash differs from lock file |
| Central Package Management | `<ManagePackageVersionsCentrally>true</ManagePackageVersionsCentrally>` | Single `Directory.Packages.props` for all versions |
| No inline versions | CPM + CI check | Build fails if any `.csproj` specifies `Version=` attribute |
| SDK version pinned | `global.json` with `rollForward: latestPatch` | Only patch updates auto-applied |
| Dependabot enabled | `.github/dependabot.yml` | Auto-PRs for outdated packages |

### Layer 3: Architecture Tests (NetArchTest.Rules)

These run as unit tests. **CI blocks merge if any fail.**

```csharp
// =====================================================
// MODULE BOUNDARY ENFORCEMENT
// =====================================================

[Fact]
public void SyncModule_Should_Not_Reference_SwimmersModule()
{
    Types.InAssembly(typeof(SyncModule).Assembly)
        .ShouldNot()
        .HaveDependencyOn("SwimClubStats.Modules.Swimmers")
        .GetResult()
        .IsSuccessful.Should().BeTrue();
}

[Fact]
public void SyncModule_Should_Not_Reference_RankingsModule()
{
    Types.InAssembly(typeof(SyncModule).Assembly)
        .ShouldNot()
        .HaveDependencyOn("SwimClubStats.Modules.Rankings")
        .GetResult()
        .IsSuccessful.Should().BeTrue();
}

[Fact]
public void RankingsModule_Should_Not_Reference_SyncModule()
{
    Types.InAssembly(typeof(RankingsModule).Assembly)
        .ShouldNot()
        .HaveDependencyOn("SwimClubStats.Modules.Sync")
        .GetResult()
        .IsSuccessful.Should().BeTrue();
}

[Fact]
public void SharedKernel_Should_Not_Reference_Any_Module()
{
    Types.InAssembly(typeof(SwimClubStatsDbContext).Assembly)
        .ShouldNot()
        .HaveDependencyOnAny(
            "SwimClubStats.Modules.Swimmers",
            "SwimClubStats.Modules.Sync",
            "SwimClubStats.Modules.Rankings")
        .GetResult()
        .IsSuccessful.Should().BeTrue();
}

[Fact]
public void SharedKernel_Should_Not_Reference_Api()
{
    Types.InAssembly(typeof(SwimClubStatsDbContext).Assembly)
        .ShouldNot()
        .HaveDependencyOn("SwimClubStats.Api")
        .GetResult()
        .IsSuccessful.Should().BeTrue();
}

[Fact]
public void No_Module_Should_Reference_Api_Project()
{
    var moduleAssemblies = new[]
    {
        typeof(SyncModule).Assembly,
        typeof(SwimmersModule).Assembly,
        typeof(RankingsModule).Assembly
    };

    foreach (var assembly in moduleAssemblies)
    {
        Types.InAssembly(assembly)
            .ShouldNot()
            .HaveDependencyOn("SwimClubStats.Api")
            .GetResult()
            .IsSuccessful.Should().BeTrue(
                $"{assembly.GetName().Name} should not reference Api");
    }
}

// =====================================================
// CONTRACTS / INTERFACE ENFORCEMENT
// =====================================================

[Fact]
public void Contracts_Namespace_Should_Only_Contain_Interfaces()
{
    var moduleAssemblies = new[]
    {
        typeof(SyncModule).Assembly,
        typeof(SwimmersModule).Assembly,
        typeof(RankingsModule).Assembly
    };

    foreach (var assembly in moduleAssemblies)
    {
        Types.InAssembly(assembly)
            .That()
            .ResideInNamespaceContaining("Contracts")
            .Should()
            .BeInterfaces()
            .GetResult()
            .IsSuccessful.Should().BeTrue(
                $"{assembly.GetName().Name} Contracts should only be interfaces");
    }
}

// =====================================================
// NAMING CONVENTIONS
// =====================================================

[Fact]
public void Endpoints_Should_Have_Endpoint_Suffix()
{
    var moduleAssemblies = new[]
    {
        typeof(SyncModule).Assembly,
        typeof(SwimmersModule).Assembly,
        typeof(RankingsModule).Assembly
    };

    foreach (var assembly in moduleAssemblies)
    {
        Types.InAssembly(assembly)
            .That()
            .ResideInNamespaceContaining("Features")
            .And()
            .HaveNameEndingWith("Endpoint")
            .Should()
            .Exist()
            .GetResult()
            .IsSuccessful.Should().BeTrue();
    }
}

[Fact]
public void Response_Types_Should_Be_Records()
{
    // Custom check: all types ending with "Response" should be records
    // Records in C# compile to classes with EqualityContract
    var moduleAssemblies = new[]
    {
        typeof(SyncModule).Assembly,
        typeof(SwimmersModule).Assembly,
        typeof(RankingsModule).Assembly
    };

    foreach (var assembly in moduleAssemblies)
    {
        var responseTypes = Types.InAssembly(assembly)
            .That()
            .HaveNameEndingWith("Response")
            .GetTypes();

        foreach (var type in responseTypes)
        {
            type.GetMethod("<Clone>$").Should().NotBeNull(
                $"{type.Name} should be a record (has <Clone>$ method)");
        }
    }
}

[Fact]
public void Query_Types_Should_Have_Query_Suffix()
{
    // All read operations should use Query naming
    var moduleAssemblies = new[]
    {
        typeof(SyncModule).Assembly,
        typeof(SwimmersModule).Assembly,
        typeof(RankingsModule).Assembly
    };

    foreach (var assembly in moduleAssemblies)
    {
        Types.InAssembly(assembly)
            .That()
            .ResideInNamespaceContaining("Features")
            .And()
            .HaveNameEndingWith("Query")
            .Should()
            .Exist();
    }
}

// =====================================================
// SEALED BY DEFAULT
// =====================================================

[Fact]
public void All_NonAbstract_Classes_In_Modules_Should_Be_Sealed()
{
    var moduleAssemblies = new[]
    {
        typeof(SyncModule).Assembly,
        typeof(SwimmersModule).Assembly,
        typeof(RankingsModule).Assembly
    };

    foreach (var assembly in moduleAssemblies)
    {
        Types.InAssembly(assembly)
            .That()
            .AreClasses()
            .And()
            .AreNotAbstract()
            .Should()
            .BeSealed()
            .GetResult()
            .IsSuccessful.Should().BeTrue(
                $"All non-abstract classes in {assembly.GetName().Name} should be sealed");
    }
}

// =====================================================
// DOMAIN MODEL PROTECTION
// =====================================================

[Fact]
public void Domain_Models_Should_Not_Have_Public_Setters_On_Collections()
{
    // Custom reflection test
    var domainTypes = Types.InAssembly(typeof(Swimmer).Assembly)
        .That()
        .ResideInNamespace("SwimClubStats.SharedKernel.Domain")
        .GetTypes();

    foreach (var type in domainTypes)
    {
        var collectionProps = type.GetProperties()
            .Where(p => p.PropertyType.IsGenericType
                && p.PropertyType.GetGenericTypeDefinition() == typeof(List<>));

        foreach (var prop in collectionProps)
        {
            prop.GetSetMethod()?.IsPublic.Should().BeFalse(
                $"{type.Name}.{prop.Name} collection should not have public setter");
        }
    }
}

// =====================================================
// SCRAPING ISOLATION
// =====================================================

[Fact]
public void Only_SyncModule_Should_Reference_AngleSharp()
{
    // AngleSharp (HTML parsing) should only be in the Sync module
    Types.InAssembly(typeof(SwimmersModule).Assembly)
        .ShouldNot()
        .HaveDependencyOn("AngleSharp")
        .GetResult()
        .IsSuccessful.Should().BeTrue();

    Types.InAssembly(typeof(RankingsModule).Assembly)
        .ShouldNot()
        .HaveDependencyOn("AngleSharp")
        .GetResult()
        .IsSuccessful.Should().BeTrue();
}

[Fact]
public void Only_SyncModule_Should_Reference_HttpClient_Directly()
{
    // Only Sync module should make HTTP calls
    Types.InAssembly(typeof(SwimmersModule).Assembly)
        .ShouldNot()
        .HaveDependencyOn("System.Net.Http")
        .GetResult()
        .IsSuccessful.Should().BeTrue();

    Types.InAssembly(typeof(RankingsModule).Assembly)
        .ShouldNot()
        .HaveDependencyOn("System.Net.Http")
        .GetResult()
        .IsSuccessful.Should().BeTrue();
}
```

### Layer 4: CI Pipeline Checks

Additional automated checks that run in CI beyond build + tests:

| Check | How | Fails on |
|-------|-----|----------|
| No `Version=` in .csproj | `grep -r "Version=" src/ --include="*.csproj"` | Any `.csproj` with inline version (CPM violation) |
| Lock files committed | `git diff --name-only -- '**/packages.lock.json'` | Missing or modified lock files |
| Docker image builds | `docker build .` | Dockerfile issues |
| Swagger spec generation | Export OpenAPI spec as CI artifact | API contract changes tracked |

### Summary: What Enforces What

```
┌───────────────────────────────────────────────────────────┐
│              ENFORCEMENT PYRAMID                          │
│                                                           │
│  ┌─────────────────────────────────────────────────────┐  │
│  │  Claude Code Review (AI)                            │  │
│  │  → Security vulns, logic issues, best practices     │  │
│  └─────────────────────────────────────────────────────┘  │
│  ┌─────────────────────────────────────────────────────┐  │
│  │  Architecture Tests (NetArchTest)                   │  │
│  │  → Module boundaries, naming, sealed, contracts     │  │
│  └─────────────────────────────────────────────────────┘  │
│  ┌─────────────────────────────────────────────────────┐  │
│  │  Roslyn Analyzers (Meziantou, Sonar, Roslynator)    │  │
│  │  → CancellationToken, async, dispose, code smells   │  │
│  └─────────────────────────────────────────────────────┘  │
│  ┌─────────────────────────────────────────────────────┐  │
│  │  Compiler + .editorconfig                           │  │
│  │  → Nullable, warnings-as-errors, code style         │  │
│  └─────────────────────────────────────────────────────┘  │
│  ┌─────────────────────────────────────────────────────┐  │
│  │  NuGet Lock Files + SHA                             │  │
│  │  → Supply chain integrity, reproducible builds      │  │
│  └─────────────────────────────────────────────────────┘  │
└───────────────────────────────────────────────────────────┘
```

---

## Anti-Blocking Strategy (SwimRankings)

### Why it won't get blocked:
SwimRankings blocks naive HTTP requests (403). Our approach makes us invisible:

| Concern | Our Solution |
|---------|-------------|
| API reads hit SwimRankings | ❌ API reads from local SQLite only |
| Too many requests | Max 10/min, random 3-8s delay between each |
| Bot-like headers | Browser-like User-Agent, Accept, Accept-Language |
| Failure handling | Exponential backoff (60s→30min) + circuit breaker |
| All swimmers at once | Staggered: 1 swimmer per ~48 minutes across 24h |
| Users crank up speed | Hardcoded 2s minimum floor, can't be lowered |

### Rate Limiting Implementation:
- `RateLimitingHandler` (DelegatingHandler) wraps all HttpClient calls
- `System.Threading.RateLimiting` SlidingWindowRateLimiter
- Polly resilience pipeline for retry + circuit breaker
- All scraping goes through `ISwimRankingsClient` interface (testable, mockable)

---

## HTML Parsing with AngleSharp

**AngleSharp** over regex because:
- CSS selector based: `document.QuerySelectorAll("table.athleteBest tr")`
- Handles malformed HTML
- Well-maintained (MIT), widely used in .NET ecosystem

### Key SwimRankings URLs:
```csharp
public static class SwimRankingsUrls
{
    private const string Base = "https://www.swimrankings.net/index.php";

    // Club uses federation code: "NED.04-003"
    public static string ClubAthletes(string clubCode) =>
        $"{Base}?page=rankingDetail&club={clubCode}";

    public static string AthleteDetails(string athleteId) =>
        $"{Base}?page=athleteDetail&athleteId={athleteId}";

    public static string AthletePBs(string athleteId, string season = "-1") =>
        $"{Base}?page=athleteDetail&athleteId={athleteId}&pbest={season}";

    public static string AthleteMeets(string athleteId) =>
        $"{Base}?page=athleteDetail&athleteId={athleteId}&athletePage=MEET";
}
```

---

## API Endpoints

```
GET  /api/swimmers                         → All active swimmers
GET  /api/swimmers/{id}                    → Swimmer details + PBs
GET  /api/swimmers/{id}/bests              → Best times (?season=2024/2025&course=short)
GET  /api/swimmers/{id}/times              → All recorded times
GET  /api/rankings/club-records            → Club records per event
GET  /api/sync/status                      → Last sync info + next scheduled
POST /api/sync/club                        → Trigger manual club roster sync
POST /api/sync/swimmer/{id}                → Trigger manual swimmer sync
GET  /api/health                           → Health check
```

---

## Git Workflow & Branching Strategy

**GitHub Flow** (simplified trunk-based):

```
main ← always deployable, protected branch
  ├── feature/add-season-filtering     ← short-lived feature branches
  ├── fix/parser-null-reference        ← bug fixes
  └── chore/update-dependencies        ← maintenance
```

### Rules:
- `main` is protected: requires PR + passing CI + 1 approval
- Feature branches: `feature/<description>` from main
- Fix branches: `fix/<description>` from main
- No long-lived branches — merge within days, not weeks
- Squash merge to main for clean history

### Release Strategy:
- **Tags** on main: `v1.0.0`, `v1.1.0` (SemVer)
- **GitHub Releases** auto-created from tags with auto-generated release notes
- Tag `v*` triggers production deployment
- Merge to main triggers staging deployment

---

## CI/CD Pipeline Strategy

### Pipeline Architecture:
```
PR opened/updated
  ├── ci.yml
  │    ├── restore (--locked-mode, validates SHA hashes)
  │    ├── build (analyzers run here → fail on violations)
  │    ├── test (unit + integration + architecture tests)
  │    ├── docker build (verify image builds)
  │    ├── CPM check (no inline Version= in .csproj)
  │    └── report results
  │
  ├── claude-review.yml (parallel with ci.yml)
  │    ├── Code quality review (anthropics/claude-code-action@v1)
  │    └── Security review (anthropics/claude-code-security-review@main)
  │
  └── Both must pass to merge

Merge to main
  └── cd-staging.yml
       ├── ci.yml (reusable workflow call)
       ├── docker build + push to Azure Container Registry
       └── deploy to Azure App Service (staging slot)

Tag v* pushed
  └── cd-production.yml
       ├── ci.yml (reusable workflow call)
       ├── docker build + push to ACR (tagged)
       ├── deploy to Azure App Service (production)
       └── create GitHub Release with notes
```

### Claude AI Peer Reviews in CI

Two separate Claude-powered reviews run on every PR:

#### 1. Code Quality Review (`claude-review.yml`)
```yaml
name: Claude Code Review
on:
  pull_request:
    types: [opened, synchronize]

permissions:
  pull-requests: write
  contents: read

jobs:
  code-review:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0

      - uses: anthropics/claude-code-action@v1
        with:
          api_key: ${{ secrets.ANTHROPIC_API_KEY }}
          prompt: |
            Review this PR for a .NET 10 modular monolith (SwimClubStats).
            Focus on:
            - Modular monolith boundaries (modules must not cross-reference)
            - Vertical slice completeness (endpoint + query/command + response)
            - Async/await best practices (CancellationToken propagation)
            - EF Core query patterns (no N+1, proper Include usage)
            - Rate limiting compliance (scraping must go through ISwimRankingsClient)
            - Record usage for DTOs/responses
            - Sealed classes by default
            - General .NET 10 / C# 14 best practices
```

#### 2. Security Review (`claude-security.yml`)
```yaml
name: Claude Security Review
on:
  pull_request:

permissions:
  pull-requests: write
  contents: read

jobs:
  security:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          ref: ${{ github.event.pull_request.head.sha }}
          fetch-depth: 2

      - uses: anthropics/claude-code-security-review@main
        with:
          comment-pr: true
          claude-api-key: ${{ secrets.ANTHROPIC_API_KEY }}
          exclude-directories: tests,docs
```

#### 3. Interactive Claude on PRs (bonus)
Team members can mention `@claude` in PR comments to ask questions about the code, request explanations, or ask for implementation suggestions. This uses the same `claude-code-action` with `issue_comment` trigger.

### Security Practices:
- **OIDC/Federated Credentials** for Azure auth (no stored secrets except ANTHROPIC_API_KEY)
- **GitHub Environments** (staging, production) with protection rules
- Production: requires manual approval via GitHub Environment
- `--locked-mode` restore: fails if packages.lock.json hash doesn't match
- No secrets in Docker images (runtime env vars only)
- Dependabot for automated dependency updates
- Claude security review catches vulnerabilities before merge

### Caching Strategy:
```yaml
# NuGet packages — keyed on lock file hashes for exact reproducibility
- uses: actions/cache@v4
  with:
    path: ~/.nuget/packages
    key: nuget-${{ hashFiles('**/packages.lock.json') }}
    restore-keys: nuget-

# Docker layer caching
- uses: docker/build-push-action@v6
  with:
    cache-from: type=gha
    cache-to: type=gha,mode=max
```

### Issue/Ops Workflow:
- **Issue templates**: Bug report + Feature request (YAML forms)
- **PR template**: Checklist (tests, docs, breaking changes)
- **Labels**: `bug`, `feature`, `chore`, `breaking-change`
- **CODEOWNERS**: Auto-assign reviewers
- **Auto-release notes**: GitHub's built-in categorized release notes from PR labels
- **Claude triage**: Optional — auto-label + categorize new issues

---

## Testing Strategy

### Three Layers:

#### 1. Unit Tests (`SwimClubStats.Modules.*.Tests`)
- **What**: Parser logic, business calculations, service logic
- **How**: xUnit + FluentAssertions + NSubstitute
- **Key**: HTML parsers tested against saved fixture files (not live requests)
- **Coverage**: All parsers, all calculation logic, rate limiter behavior

#### 2. Integration Tests (`SwimClubStats.Integration.Tests`)
- **What**: API endpoints with real SQLite database
- **How**: `WebApplicationFactory<Program>` + in-memory SQLite
- **Key**: Test full request → response cycle, seed test data, verify JSON
- **Note**: SwimRankings client is MOCKED (never hit real site in tests)

#### 3. Architecture Tests (`SwimClubStats.Architecture.Tests`)
- **What**: Module boundary enforcement
- **How**: NetArchTest.Rules
- **Key rules**:
  - Modules cannot reference other modules directly (only via Contracts/interfaces)
  - SharedKernel cannot reference any module
  - No module can reference `SwimClubStats.Api` (it references them)
  - Vertical slices contain all their dependencies
  - Naming conventions enforced (Endpoints suffix, Tests suffix)

### Testing Documentation (`docs/testing-strategy.md`):
- Explains the 3-layer approach
- How to add HTML fixtures for parser tests
- How to run tests via Docker
- Coverage expectations per module

---

## Claude Code Configuration (`.claude/`)

### CLAUDE.md
```markdown
# SwimClubStats

## Project
.NET 10 modular monolith for syncing and displaying swimming club data from SwimRankings.net.
Docker-only builds — no local .NET SDK. All dotnet commands via Docker.

## Architecture
- Modular monolith with vertical slices in src/Modules/
- Shared kernel in src/SwimClubStats.SharedKernel/
- Modules communicate only via Contracts/ interfaces
- Never cross-reference module internals

## Build & Run
- Build: MSYS_NO_PATHCONV=1 docker compose build
- Run: MSYS_NO_PATHCONV=1 docker compose up
- Test: MSYS_NO_PATHCONV=1 docker compose run --rm dev dotnet test
- EF Migration: MSYS_NO_PATHCONV=1 docker compose run --rm dev dotnet ef migrations add <Name> -p src/SwimClubStats.SharedKernel -s src/SwimClubStats.Api

## Coding Standards
- C# 14 with nullable reference types enabled
- All warnings are errors
- Async methods must end with Async suffix
- Use primary constructors where possible
- Prefer records for DTOs and responses
- Use TimeSpan for swim times, string for display

## Testing
- Unit tests: tests/SwimClubStats.Modules.*.Tests/
- Integration tests: tests/SwimClubStats.Integration.Tests/
- Architecture tests: tests/SwimClubStats.Architecture.Tests/
- Parser tests use HTML fixtures in tests/**/Fixtures/

## Language
- Code: English
- UI/API responses: Can be Dutch
- Documentation: English
```

### Useful Claude Skills for this repo:
- `docker-build` — Build and run via Docker compose
- `run-tests` — Execute test suite in Docker
- Skills from [dotnet-skills](https://github.com/Aaronontheweb/dotnet-skills): `efcore-patterns`, `project-structure`, `package-management`, `coding-standards`

---

## Configuration (`appsettings.json`)

```json
{
  "SwimClubStats": {
    "ClubCode": "NED.04-003",
    "ClubName": "Dedemsvaart-AC",
    "Database": {
      "ConnectionString": "Data Source=./data/swimclubstats.db"
    },
    "Sync": {
      "ClubRosterIntervalHours": 168,
      "SwimmerDetailsIntervalHours": 24,
      "EnableBackgroundSync": true
    },
    "Scraping": {
      "MinRequestDelaySeconds": 3,
      "MaxRequestDelaySeconds": 8,
      "MaxRequestsPerMinute": 10,
      "CircuitBreakerFailureThreshold": 3,
      "CircuitBreakerPauseMinutes": 15
    }
  }
}
```

---

## NuGet Packages (Central Package Management)

### SharedKernel
- `Microsoft.EntityFrameworkCore.Sqlite`
- `Microsoft.EntityFrameworkCore.Design` (dev tool)

### Sync Module
- `AngleSharp` — HTML parsing
- `Microsoft.Extensions.Http.Polly` — Resilience
- `System.Threading.RateLimiting` — Rate limiter

### API Host
- `Microsoft.AspNetCore.OpenApi` + `Swashbuckle.AspNetCore` — Swagger

### Analyzers (via Directory.Build.props)
- `Meziantou.Analyzer`
- `SonarAnalyzer.CSharp`
- `Roslynator.Analyzers`

### Tests
- `xunit` + `xunit.runner.visualstudio` + `Microsoft.NET.Test.Sdk`
- `FluentAssertions`
- `NSubstitute`
- `Microsoft.AspNetCore.Mvc.Testing` (integration)
- `NetArchTest.Rules` (architecture)
- `xunit.analyzers`

---

## Implementation Phases (Detailed)

---

### Phase 1: Repo Scaffold & Infrastructure
**Goal**: Empty but buildable solution with all infrastructure files.

#### Tasks:
1. Create repo folder `C:\Users\JKk9\Code\Personal\Repositories\SwimClubStats\`
2. `git init` + `.gitignore` (dotnet template + Docker additions)
3. `.dockerignore` (critical: exclude node_modules, bin, obj, .git)
4. `global.json` (pin SDK 10.0.100)
5. `Directory.Build.props` (analyzers, nullable, warnings-as-errors)
6. `Directory.Packages.props` (CPM with all package versions + SHA comments)
7. `.editorconfig` (coding standards)
8. `nuget.config` (nuget.org source)
9. `Dockerfile` (multi-stage: sdk:10.0 build → aspnet:10.0 runtime)
10. `Dockerfile.dev` (sdk:10.0 with EF tools, watch support)
11. `docker-compose.yml` (api service + volume for SQLite)
12. `docker-compose.dev.yml` (dev overrides: watch mode, bind mount)
13. Create solution + all projects via Docker SDK container
14. Set up project references (Api → Modules → SharedKernel)
15. Verify: `docker compose build` succeeds

#### Definition of Done:
- [ ] `docker compose build` completes without errors
- [ ] `docker compose up` starts API on port 5000
- [ ] `/api/health` returns 200 OK
- [ ] All analyzers active (warnings-as-errors verified)
- [ ] `packages.lock.json` files generated for all projects
- [ ] Git initial commit with all scaffold files

#### Who:
Backend developer with Docker + .NET project setup experience.

---

### Phase 2: Shared Kernel
**Goal**: Domain models, EF Core DbContext, initial migration.

#### Tasks:
1. Create domain models: `Swimmer`, `PersonalBest`, `SyncLog`
2. Create enums: `Gender`, `Course`, `Stroke`
3. Create `SwimClubStatsDbContext` with `DbSet<>` properties
4. Create EF Core entity configurations (constraints, indexes)
5. Create `IModule` interface for module registration pattern
6. Create `ServiceCollectionExtensions` for shared DI
7. Generate initial EF Core migration via Docker
8. Verify: SQLite DB created on first run with correct schema

#### Definition of Done:
- [ ] All domain models compile with nullable enabled
- [ ] DbContext creates SQLite database on startup
- [ ] Migration applies cleanly
- [ ] Unique constraints verified: `SwimRankingsId` on Swimmer, composite on PersonalBest
- [ ] Models have proper relationships (Swimmer 1→N PersonalBest)

#### Who:
Backend developer with EF Core + domain modeling experience.

---

### Phase 3: Sync Module (Scraping Layer)
**Goal**: Fetch data from SwimRankings.net with rate limiting.

#### Tasks:
1. `SwimRankingsUrls` static class (all URL patterns)
2. `RateLimitingHandler` (DelegatingHandler):
   - Random 3-8s delay
   - SlidingWindow rate limiter (10 req/min)
   - Exponential backoff on 403/429
   - Circuit breaker (3 failures → 15min pause)
   - Browser-like headers injection
3. `ClubPageParser` (AngleSharp): parse athlete list from club page
4. `AthletePageParser` (AngleSharp): parse swimmer details + PBs
5. `ISwimRankingsClient` + `SwimRankingsClient` implementation
6. `SyncClubRoster` feature (vertical slice):
   - Endpoint: `POST /api/sync/club`
   - Fetches club page → parses athletes → upserts to DB
7. `SyncSwimmerTimes` feature (vertical slice):
   - Endpoint: `POST /api/sync/swimmer/{id}`
   - Fetches athlete page → parses PBs → upserts to DB
8. `GetSyncStatus` feature:
   - Endpoint: `GET /api/sync/status`
   - Returns last sync timestamps, next scheduled
9. `SyncBackgroundService` (BackgroundService):
   - Weekly club roster sync
   - Daily staggered swimmer sync (1 per ~48min)
10. `SyncModule.cs` DI registration
11. Unit tests: parsers with HTML fixtures, rate limiter timing
12. Save real HTML pages from SwimRankings as test fixtures

#### Definition of Done:
- [ ] Parser unit tests pass against HTML fixtures
- [ ] Rate limiter enforces delays (verified with timing tests)
- [ ] Manual sync via API triggers fetch + stores in SQLite
- [ ] Background service starts and schedules syncs
- [ ] Circuit breaker stops requests after 3 failures
- [ ] All scraping goes through ISwimRankingsClient (mockable)

#### Who:
Backend developer with HttpClient, HTML parsing, and resilience patterns experience. This is the most complex phase.

---

### Phase 4: Swimmers Module
**Goal**: API endpoints to query swimmer data from local SQLite.

#### Tasks:
1. `ListSwimmers` feature (vertical slice):
   - Endpoint: `GET /api/swimmers`
   - Query: optional search, gender filter, active-only
   - Response: paginated list with basic info
2. `GetSwimmerDetails` feature:
   - Endpoint: `GET /api/swimmers/{id}`
   - Response: full swimmer + all PBs
3. `SearchSwimmers` feature:
   - Endpoint: `GET /api/swimmers/search?q=...`
4. `SwimmersModule.cs` DI registration
5. Response DTOs as records
6. Integration tests with seeded test data

#### Definition of Done:
- [ ] All endpoints return correct JSON
- [ ] Pagination works (offset/limit)
- [ ] Search by name works (case-insensitive)
- [ ] Integration tests pass with WebApplicationFactory
- [ ] Swagger shows all endpoints with proper schemas

#### Who:
Backend developer with ASP.NET Core Minimal API experience.

---

### Phase 5: Rankings Module
**Goal**: Best time calculations and club records.

#### Tasks:
1. `GetBestTimes` feature:
   - Endpoint: `GET /api/swimmers/{id}/bests`
   - Query: `?course=short|long`, `?season=2024/2025`
   - Groups by (Stroke, Distance, Course), returns fastest
2. `GetSeasonBests` feature:
   - Endpoint: `GET /api/swimmers/{id}/bests?season=current`
   - Current season calculated from dates
3. `GetClubRecords` feature:
   - Endpoint: `GET /api/rankings/club-records`
   - Best time per event across all swimmers
4. `RankingsModule.cs` DI registration
5. Unit tests for all calculation logic

#### Definition of Done:
- [ ] Best times correctly group by stroke/distance/course
- [ ] Season filtering works
- [ ] Club records show correct swimmer per event
- [ ] All calculations read from SQLite (no scraping)
- [ ] Unit tests cover edge cases (ties, missing data)

#### Who:
Backend developer with LINQ/EF Core query experience. Swimming domain knowledge helpful.

---

### Phase 6: Docker Local Development
**Goal**: Smooth Docker-based dev experience.

#### Tasks:
1. Finalize `Dockerfile` (multi-stage, optimized layers, ~100MB image)
2. Finalize `Dockerfile.dev` (SDK + EF tools + watch)
3. `docker-compose.yml`: API with health check, volume for SQLite data
4. `docker-compose.dev.yml`: watch mode, bind mounts, dev config
5. Document all Docker commands in README
6. Add `MSYS_NO_PATHCONV=1` notes for Git Bash users

#### Definition of Done:
- [ ] `docker compose up` runs production-like locally
- [ ] `docker compose -f docker-compose.dev.yml up` enables hot reload
- [ ] SQLite data persists across container restarts (volume)
- [ ] EF migrations runnable via Docker
- [ ] Image size < 150MB

#### Who:
DevOps / backend developer with Docker experience.

---

### Phase 7: CI/CD & Azure Deployment
**Goal**: Automated pipelines with Claude AI reviews, staging + production on Azure.

#### Tasks:
1. **CI pipeline** (`ci.yml`):
   - Trigger: PR to main
   - Steps: checkout → setup .NET → restore (--locked-mode) → build → test → docker build
   - CPM inline-version check (grep for `Version=` in .csproj files)
   - NuGet cache by packages.lock.json hash
   - Docker layer caching via `docker/build-push-action` GHA cache
   - Test results published as artifacts
2. **Claude Code Review pipeline** (`claude-review.yml`):
   - Trigger: PR to main (parallel with ci.yml)
   - `anthropics/claude-code-action@v1` for code quality review
   - Custom prompt focusing on modular monolith rules, .NET best practices
   - Posts inline comments on PR
3. **Claude Security Review pipeline** (`claude-security.yml`):
   - Trigger: PR to main (parallel with ci.yml)
   - `anthropics/claude-code-security-review@main`
   - Catches injection, auth issues, data exposure, hardcoded secrets
   - Posts findings as PR comments
4. **CD Staging** (`cd-staging.yml`):
   - Trigger: merge to main
   - Calls ci.yml as reusable workflow
   - Docker build + push to Azure Container Registry
   - Deploy to Azure App Service staging slot
   - OIDC authentication (federated credentials, no secrets)
5. **CD Production** (`cd-production.yml`):
   - Trigger: tag `v*`
   - Requires GitHub Environment approval
   - Deploy to Azure App Service production
   - Create GitHub Release with auto-generated notes
6. **Azure setup** (documented in `docs/deployment.md`):
   - Azure Container Registry
   - Azure App Service (Linux, container)
   - Managed Identity + OIDC federation with GitHub
   - Staging + Production slots
   - SQLite volume via Azure Files mount
7. **GitHub config**:
   - Branch protection on main
   - Required status checks (ci.yml + claude-review.yml)
   - Environment protection rules (staging: auto, production: manual approval)
   - Issue templates + PR template
   - CODEOWNERS
   - Dependabot config
   - `ANTHROPIC_API_KEY` as repository secret (for Claude reviews)

#### Definition of Done:
- [ ] PR triggers CI + Claude reviews, blocks merge on failure
- [ ] Claude posts inline code review comments on every PR
- [ ] Claude security review runs and reports findings
- [ ] Merge to main auto-deploys to staging
- [ ] Tag v* deploys to production (after manual approval)
- [ ] No stored secrets for Azure (OIDC only)
- [ ] ANTHROPIC_API_KEY stored as GitHub secret for Claude reviews
- [ ] NuGet cache reduces restore time by >50%
- [ ] Docker layer cache reduces build time
- [ ] Release notes auto-generated from PR titles/labels

#### Who:
DevOps engineer with GitHub Actions + Azure experience. This phase can run in parallel with Phases 4-5.

---

### Phase 8: Documentation & Polish
**Goal**: Ready for other clubs to use.

#### Tasks:
1. `README.md`: Project overview, quick start, configuration
2. `docs/architecture.md`: Module diagram, data flow, decisions
3. `docs/testing-strategy.md`: Three-layer approach, how to add tests
4. `docs/ci-cd-strategy.md`: Pipeline strategy, security, caching
5. `docs/deployment.md`: Azure setup step-by-step
6. `.claude/CLAUDE.md`: AI assistant configuration
7. `.claude/skills/`: Custom skills for common tasks
8. `LICENSE` (MIT)
9. Scraping ethics notice in README
10. Contributing guide basics

#### Definition of Done:
- [ ] New user can fork, configure clubCode, and deploy in <1 hour
- [ ] All docs reviewed and accurate
- [ ] README has badges (CI status, license)
- [ ] .claude config enables productive AI-assisted development

#### Who:
Any developer. Technical writing skills helpful.

---

## Verification Plan

### Local Smoke Test:
```bash
# Build
MSYS_NO_PATHCONV=1 docker compose build

# Start
MSYS_NO_PATHCONV=1 docker compose up -d

# Verify health
curl http://localhost:5000/api/health

# Trigger sync
curl -X POST http://localhost:5000/api/sync/club

# Check sync status
curl http://localhost:5000/api/sync/status

# List swimmers (after sync)
curl http://localhost:5000/api/swimmers

# Get swimmer details
curl http://localhost:5000/api/swimmers/1

# Get best times
curl http://localhost:5000/api/swimmers/1/bests

# Swagger UI
open http://localhost:5000/swagger
```

### Test Suite:
```bash
MSYS_NO_PATHCONV=1 docker compose run --rm dev dotnet test --verbosity normal
```

### Architecture Test Example:
```csharp
[Fact]
public void Modules_Should_Not_Reference_Other_Modules()
{
    var result = Types.InAssembly(typeof(SyncModule).Assembly)
        .Should()
        .NotHaveDependencyOn("SwimClubStats.Modules.Swimmers")
        .And()
        .NotHaveDependencyOn("SwimClubStats.Modules.Rankings")
        .GetResult();

    result.IsSuccessful.Should().BeTrue();
}
```
