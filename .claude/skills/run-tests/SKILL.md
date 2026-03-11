---
description: Run the SwimClubStats test suite via Docker
triggers:
  - run tests
  - test
  - run the tests
  - check tests
---

# Run Tests

Execute the full test suite (unit + integration + architecture) in Docker.

## Run All Tests

```bash
MSYS_NO_PATHCONV=1 docker compose run --rm dev dotnet test --verbosity normal
```

## Run Specific Test Projects

### Architecture tests only
```bash
MSYS_NO_PATHCONV=1 docker compose run --rm dev dotnet test tests/SwimClubStats.Architecture.Tests/
```

### Sync module tests only
```bash
MSYS_NO_PATHCONV=1 docker compose run --rm dev dotnet test tests/SwimClubStats.Modules.Sync.Tests/
```

### Rankings module tests only
```bash
MSYS_NO_PATHCONV=1 docker compose run --rm dev dotnet test tests/SwimClubStats.Modules.Rankings.Tests/
```

### Integration tests only
```bash
MSYS_NO_PATHCONV=1 docker compose run --rm dev dotnet test tests/SwimClubStats.Integration.Tests/
```

## Run with Filter
```bash
MSYS_NO_PATHCONV=1 docker compose run --rm dev dotnet test --filter "FullyQualifiedName~ParserTests"
```

## Run with Coverage
```bash
MSYS_NO_PATHCONV=1 docker compose run --rm dev dotnet test --collect:"XPlat Code Coverage"
```
