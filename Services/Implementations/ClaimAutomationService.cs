using PopPop.Services.Interfaces;

namespace PopPop.Services.Implementations;

/// <summary>
/// Every hour: reminds customers who owe the shop evidence or the item, cancels claims they abandoned, and completes
/// shipped replacements they never confirmed (rules in <see cref="Models.ClaimAutomation"/>).
/// </summary>
public sealed class ClaimAutomationService(
    IServiceScopeFactory scopeFactory,
    ILogger<ClaimAutomationService> logger) : BackgroundService
{
    private static readonly TimeSpan Interval = TimeSpan.FromHours(1);

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(Interval);
        do
        {
            try
            {
                await using var scope = scopeFactory.CreateAsyncScope();
                var claimService = scope.ServiceProvider.GetRequiredService<IWarrantyClaimService>();
                var changed = await claimService.RunAutomationAsync(stoppingToken);
                if (changed > 0)
                {
                    logger.LogInformation("Warranty claim automation updated {Count} claim(s).", changed);
                }
            }
            catch (Exception exception) when (exception is not OperationCanceledException)
            {
                logger.LogError(exception, "Warranty claim automation failed.");
            }
        }
        while (await timer.WaitForNextTickAsync(stoppingToken));
    }
}
