using Microsoft.Extensions.Logging.Abstractions;
using Moshine.MessagePipeline.Core;
using Moshine.MessagePipeline.Core.Models;
using NUnit.Framework;

namespace Moshine.MessagePipeline.Tests;

public class PipelineDispatchProxyTests
{
    public interface IBoats
    {
        Task<int> AddAsync(string name, int length);
        Task RefreshAsync();
        string Unsupported();
    }

    private readonly PipelineSerializer<SavedAction> serializer = new(new List<Type>());
    private Bus bus;
    private Replies replies;
    private IBoats boats;

    [SetUp]
    public void SetUp()
    {
        bus = new Bus();
        replies = new Replies();
        boats = PipelineDispatchProxy.Create<IBoats>(
            new PipelineClient(bus, serializer, NullLogger.Instance), replies);
    }

    [Test]
    public async Task SendsExistingActionAndAwaitsCorrelatedResult()
    {
        var result = boats.AddAsync("Nepenthe", 36);
        Assert.That(result.IsCompleted, Is.False);
        Assert.That(replies.Id, Is.Null);
        var action = serializer.Deserialize<SavedAction>(bus.Body);
        Assert.That(action.Type, Is.EqualTo(typeof(IBoats).ToString()));
        Assert.That(action.Method, Is.EqualTo(nameof(IBoats.AddAsync)));
        Assert.That(action.Function, Is.True);
        Assert.That(action.Parameters, Is.EqualTo(new object[] { "Nepenthe", 36 }));
        Assert.That(action.Id, Is.Not.EqualTo(Guid.Empty));
        Assert.That(action.Id, Is.EqualTo(bus.Id));
        bus.Sent.SetResult();
        Assert.That(await result, Is.EqualTo(42));
        Assert.That(replies.Id, Is.EqualTo(action.Id));
    }

    [Test]
    public async Task PlainTaskCompletesOnSend()
    {
        var pending = boats.RefreshAsync();
        Assert.That(pending.IsCompleted, Is.False);
        bus.Sent.SetResult();
        await pending;
        Assert.That(replies.Id, Is.Null);
        Assert.That(serializer.Deserialize<SavedAction>(bus.Body).Parameters, Is.Empty);
    }

    [Test]
    public void FailedSendSkipsResponse()
    {
        var result = boats.AddAsync("Nepenthe", 36);
        bus.Sent.SetException(new IOException());
        Assert.ThrowsAsync<IOException>(async () => await result);
        Assert.That(replies.Id, Is.Null);
    }

    [Test]
    public void RejectsSynchronousCallsBeforeSending()
    {
        Assert.Throws<NotSupportedException>(() => boats.Unsupported());
        Assert.That(bus.Body, Is.Null);
    }

    private class Replies : IResponse
    {
        public Guid? Id;
        public Task<T> WaitForResultAsync<T>(Guid id)
        {
            Id = id;
            return Task.FromResult((T)(object)42);
        }
        public T WaitForResult<T>(Guid id) => throw new NotSupportedException();
    }

    private class Bus : IBus
    {
        public readonly TaskCompletionSource Sent = new(TaskCreationOptions.RunContinuationsAsynchronously);
        public string Body;
        public Guid Id;
        public Task SendAsync(string content, Guid id, CancellationToken token)
        {
            Body = content;
            Id = id;
            return Sent.Task;
        }
        public Task InitializeAsync(CancellationToken token) => throw new NotSupportedException();
        public Task SendAsync(IMessage message, CancellationToken token) => throw new NotSupportedException();
        public Task<IMessage> ReceiveAsync(TimeSpan wait, CancellationToken token) => throw new NotSupportedException();
    }
}
