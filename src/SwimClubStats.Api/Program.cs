var builder = WebApplication.CreateBuilder(args);

// TODO: Register modules
// builder.Services.AddSwimmersModule();
// builder.Services.AddSyncModule();
// builder.Services.AddRankingsModule();

builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();

var app = builder.Build();

if (app.Environment.IsDevelopment())
{
    app.UseSwagger();
    app.UseSwaggerUI();
}

app.MapGet("/api/health", () => Results.Ok(new { Status = "Healthy", Timestamp = DateTime.UtcNow }))
    .WithName("HealthCheck")
    .WithTags("System");

// TODO: Map module endpoints
// app.MapSwimmersEndpoints();
// app.MapSyncEndpoints();
// app.MapRankingsEndpoints();

app.Run();

// Make Program accessible for integration tests
public partial class Program;
