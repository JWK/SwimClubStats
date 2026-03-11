# CI/CD Strategy

## Overview

SwimClubStats uses GitHub Actions for CI/CD with deployment to Azure.
Authentication uses OIDC federated credentials (no stored Azure secrets).

---

## Pipeline Architecture

```
PR opened / updated
  ├── ci.yml (required)
  │    ├── Restore (--locked-mode, SHA validation)
  │    ├── Build (analyzers + warnings-as-errors)
  │    ├── Test (unit + integration + architecture)
  │    ├── Docker build (verify image builds)
  │    └── CPM check (no inline Version= in .csproj)
  │
  ├── claude-review.yml (required)
  │    └── Claude AI code quality review
  │
  ├── claude-security.yml (required)
  │    └── Claude AI security vulnerability scan
  │
  └── All three must pass before merge is allowed

Merge to main
  └── cd-staging.yml
       ├── Calls ci.yml as reusable workflow
       ├── Docker build + push to Azure Container Registry
       └── Deploy to Azure App Service (staging)

Tag v* pushed (e.g., v1.0.0)
  └── cd-production.yml
       ├── Calls ci.yml as reusable workflow
       ├── Docker build + push to ACR (version-tagged)
       ├── Deploy to Azure App Service (production)
       └── Create GitHub Release with auto-generated notes
```

---

## Security

### Authentication
- **Azure**: OIDC federated credentials via Managed Identity (no client secrets)
- **Claude Reviews**: `ANTHROPIC_API_KEY` stored as GitHub repository secret
- **NuGet**: `--locked-mode` restore validates package SHA hashes against lock files

### Environment Protection
- **Staging**: Auto-deploy on merge to main (no approval required)
- **Production**: Manual approval required via GitHub Environment protection rules

### Supply Chain
- Central Package Management (single `Directory.Packages.props`)
- `packages.lock.json` committed per project
- CI restores with `--locked-mode` (fails on hash mismatch)
- Dependabot auto-PRs for outdated packages

---

## Caching

### NuGet Packages
Keyed on lock file hashes for exact reproducibility:
```yaml
- uses: actions/cache@v4
  with:
    path: ~/.nuget/packages
    key: nuget-${{ hashFiles('**/packages.lock.json') }}
    restore-keys: nuget-
```

### Docker Layers
GitHub Actions cache for Docker BuildKit:
```yaml
- uses: docker/build-push-action@v6
  with:
    cache-from: type=gha
    cache-to: type=gha,mode=max
```

---

## Claude AI Reviews

### Code Quality Review
- Runs on every PR (parallel with CI)
- Custom prompt targeting modular monolith rules and .NET 10 best practices
- Posts inline comments on code issues
- Uses `anthropics/claude-code-action@v1`

### Security Review
- Runs on every PR (parallel with CI)
- Scans for injection, auth issues, data exposure, hardcoded secrets
- Posts findings as PR comments
- Uses `anthropics/claude-code-security-review@main`

### Interactive
- Team members can mention `@claude` in PR comments for ad-hoc questions

---

## Release Process

1. Develop on feature branch (`feature/<name>` or `fix/<name>`)
2. Open PR to main → CI + Claude reviews run automatically
3. Get approval + all checks green → squash merge to main
4. Main merge auto-deploys to staging
5. Verify on staging
6. Create tag: `git tag v1.0.0 && git push --tags`
7. Tag triggers production deploy + GitHub Release creation
8. Release notes auto-generated from merged PR titles

### Versioning
- SemVer: `MAJOR.MINOR.PATCH`
- Breaking changes: bump MAJOR
- New features: bump MINOR
- Bug fixes: bump PATCH
