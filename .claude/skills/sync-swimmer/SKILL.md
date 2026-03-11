---
description: Trigger a manual sync of swimmer data from SwimRankings
triggers:
  - sync swimmers
  - sync club
  - update swimmers
  - fetch from swimrankings
---

# Sync Swimmer Data

Trigger a manual sync from SwimRankings.net to update local SQLite data.

## Sync Club Roster
Fetches the current list of active swimmers from SwimRankings:
```bash
curl -X POST http://localhost:5000/api/sync/club
```

## Sync Individual Swimmer
Fetches latest times for a specific swimmer:
```bash
curl -X POST http://localhost:5000/api/sync/swimmer/{id}
```

## Check Sync Status
View when the last sync occurred and when the next is scheduled:
```bash
curl http://localhost:5000/api/sync/status
```

## Notes
- Sync is rate-limited (max 10 requests/minute to SwimRankings)
- A full club sync for ~30 swimmers takes approximately 25 minutes due to rate limiting
- Background sync runs automatically if enabled in configuration
- Check `appsettings.json` for sync interval configuration
