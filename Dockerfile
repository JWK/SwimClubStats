# Stage 1: Build
FROM mcr.microsoft.com/dotnet/sdk:11.0-preview AS build
WORKDIR /src

# Copy solution and project files first (layer caching)
COPY *.sln .
COPY global.json .
COPY nuget.config .
COPY Directory.Build.props .
COPY Directory.Packages.props .

# Copy project files for restore
COPY src/SwimClubStats.Api/SwimClubStats.Api.csproj src/SwimClubStats.Api/
COPY src/SwimClubStats.SharedKernel/SwimClubStats.SharedKernel.csproj src/SwimClubStats.SharedKernel/
COPY src/Modules/SwimClubStats.Modules.Swimmers/SwimClubStats.Modules.Swimmers.csproj src/Modules/SwimClubStats.Modules.Swimmers/
COPY src/Modules/SwimClubStats.Modules.Sync/SwimClubStats.Modules.Sync.csproj src/Modules/SwimClubStats.Modules.Sync/
COPY src/Modules/SwimClubStats.Modules.Rankings/SwimClubStats.Modules.Rankings.csproj src/Modules/SwimClubStats.Modules.Rankings/

# Copy lock files for deterministic restore
COPY src/SwimClubStats.Api/packages.lock.json src/SwimClubStats.Api/
COPY src/SwimClubStats.SharedKernel/packages.lock.json src/SwimClubStats.SharedKernel/
COPY src/Modules/SwimClubStats.Modules.Swimmers/packages.lock.json src/Modules/SwimClubStats.Modules.Swimmers/
COPY src/Modules/SwimClubStats.Modules.Sync/packages.lock.json src/Modules/SwimClubStats.Modules.Sync/
COPY src/Modules/SwimClubStats.Modules.Rankings/packages.lock.json src/Modules/SwimClubStats.Modules.Rankings/

# Restore with locked-mode for SHA validation
RUN dotnet restore --locked-mode

# Copy everything else and build
COPY src/ src/
RUN dotnet publish src/SwimClubStats.Api/SwimClubStats.Api.csproj -c Release -o /app/publish --no-restore

# Stage 2: Runtime
FROM mcr.microsoft.com/dotnet/aspnet:10.0-preview AS runtime
WORKDIR /app

# Create data directory for SQLite
RUN mkdir -p /app/data

# Copy published output
COPY --from=build /app/publish .

# Health check
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8080/api/health || exit 1

EXPOSE 8080
ENTRYPOINT ["dotnet", "SwimClubStats.Api.dll"]
