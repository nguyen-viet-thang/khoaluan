using PopPop.Services.Interfaces;

namespace PopPop.Services.Implementations;

/// <summary>Once a day: deletes guest carts (pp_cart cookie) untouched for <see cref="ICartService.GuestCartLifetime"/>.</summary>
public sealed class GuestCartCleanupService(
    IServiceScopeFactory scopeFactory,
    ILogger<GuestCartCleanupService> logger) : BackgroundService
{
    private static readonly TimeSpan Interval = TimeSpan.FromDays(1);

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(Interval);
        do
        {
            try
            {
                await using var scope = scopeFactory.CreateAsyncScope();
                var cartService = scope.ServiceProvider.GetRequiredService<ICartService>();
                var deleted = await cartService.DeleteStaleGuestCartsAsync(stoppingToken);
                if (deleted > 0)
                {
                    logger.LogInformation("Deleted {Count} stale guest cart(s).", deleted);
                }
            }
            catch (Exception exception) when (exception is not OperationCanceledException)
            {
                logger.LogError(exception, "Guest cart cleanup failed.");
            }
        }
        while (await timer.WaitForNextTickAsync(stoppingToken));
    }
}
