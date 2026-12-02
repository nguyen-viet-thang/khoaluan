using System.Threading.Channels;
using PopPop.Services.Interfaces;

namespace PopPop.Services.Implementations;

public sealed record QueuedEmail(string ToAddress, string? ToName, string Subject, string HtmlBody);

/// <summary>In-memory outbox: requests add emails, <see cref="EmailQueueService"/> sends them one by one.</summary>
public sealed class EmailQueue
{
    // Bounded so a mail outage cannot grow memory forever; the oldest pending email is dropped first.
    private readonly Channel<QueuedEmail> _channel = Channel.CreateBounded<QueuedEmail>(
        new BoundedChannelOptions(500) { FullMode = BoundedChannelFullMode.DropOldest, SingleReader = true });

    public bool TryEnqueue(QueuedEmail email) => _channel.Writer.TryWrite(email);

    public IAsyncEnumerable<QueuedEmail> ReadAllAsync(CancellationToken cancellationToken) => _channel.Reader.ReadAllAsync(cancellationToken);
}

/// <summary>Sends queued emails in the background so a slow or failing mail server never delays a page.</summary>
public sealed class EmailQueueService(
    EmailQueue queue,
    IEmailSender emailSender,
    ILogger<EmailQueueService> logger) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        await foreach (var email in queue.ReadAllAsync(stoppingToken))
        {
            try
            {
                await emailSender.SendAsync(email.ToAddress, email.ToName, email.Subject, email.HtmlBody, stoppingToken);
            }
            catch (Exception exception) when (exception is not OperationCanceledException)
            {
                logger.LogError(exception, "Could not send \"{Subject}\" to {To}.", email.Subject, email.ToAddress);
            }
        }
    }
}
