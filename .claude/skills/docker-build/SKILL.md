---
description: Build and run the SwimClubStats application via Docker
triggers:
  - build
  - docker build
  - run the app
  - start the api
  - docker compose
---

# Docker Build & Run

Build and run the SwimClubStats application using Docker. No local .NET SDK required.

## Steps

1. Build the production Docker image:
```bash
MSYS_NO_PATHCONV=1 docker compose build
```

2. Start the API:
```bash
MSYS_NO_PATHCONV=1 docker compose up -d
```

3. Verify it's running:
```bash
curl http://localhost:5000/api/health
```

4. View logs:
```bash
docker compose logs -f api
```

## Dev Mode (Hot Reload)

For development with file watching:
```bash
MSYS_NO_PATHCONV=1 docker compose -f docker-compose.dev.yml up
```

## Troubleshooting

- If paths get mangled on Windows/Git Bash, ensure `MSYS_NO_PATHCONV=1` is set
- If port 5000 is busy, check `docker compose ps` for running containers
- To rebuild from scratch: `docker compose build --no-cache`
