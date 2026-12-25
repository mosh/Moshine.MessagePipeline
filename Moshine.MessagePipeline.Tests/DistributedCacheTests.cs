using Microsoft.Extensions.Caching.Distributed;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;
using Moshine.MessagePipeline.Core;
using Moshine.MessagePipeline.Core.Models;
using Moshine.MessagePipeline.Scope;
using NUnit.Framework;

namespace Moshine.MessagePipeline.Tests;

public class DistributedCacheTests
{
    [Test]
    public async Task WorkerPublishesFalseAsJsonAndResponseReadsIt()
    {
        IDistributedCache cache = new MemoryDistributedCache(Options.Create(new MemoryDistributedCacheOptions()));
        var serializer = new PipelineSerializer<SavedAction>(new List<Type>());
        var log = NullLogger.Instance;
        var processor = new ParcelProcessor(serializer, new Invoker(), cache,
            new NonTransactionalScopeProvider(log), new SimpleManager(), log);
        var action = new SavedAction();
        var message = new Message(action.Id, serializer.Serialize(action));
        var pending = new Response(cache, log).WaitForResultAsync<bool>(action.Id);
        await processor.ProcessMessageAsync(new MessageParcel { Message = message }, default);
        Assert.That(await cache.GetStringAsync(action.Id.ToString()), Is.EqualTo("false"));
        Assert.That(await pending.WaitAsync(TimeSpan.FromSeconds(2)), Is.False);
    }

    [Test]
    public void MissingResponseTimesOut()
    {
        var response = new Response(new NullCache(), NullLogger.Instance) { MaximumWaitTimeInSeconds = 1 };
        Assert.ThrowsAsync<TimeoutException>(() => response.WaitForResultAsync<int>(Guid.NewGuid()));
    }

    private class Invoker : IActionInvokerHelpers
    {
        public Task<object> InvokeActionAsync(SavedAction action, CancellationToken token) => Task.FromResult<object>(false);
    }

    private record Message(Guid Id, string Body) : IMessage
    {
        public string GetBody() => Body;
        IMessage IMessage.Clone() => throw new NotSupportedException();
        public Task CompleteAsync(CancellationToken token) => throw new NotSupportedException();
        public Task AsErrorAsync(CancellationToken token) => throw new NotSupportedException();
    }
}
