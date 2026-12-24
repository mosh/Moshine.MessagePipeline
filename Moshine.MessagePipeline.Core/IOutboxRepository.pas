namespace Moshine.MessagePipeline.Core;

uses
  Moshine.MessagePipeline.Core.Models, System.Threading;

type
  OutboxTableNotFoundException = public class(InvalidOperationException)
  public
    constructor(message:String);
    begin
      inherited constructor(message);
    end;
  end;

  IOutboxRepository = public interface
    method EnsureExistsAsync(cancellationToken:CancellationToken := default):Task;
    method GetAsync(id:Guid; cancellationToken:CancellationToken := default):Task<Outbox>;
    method StoreAsync(id:Guid; cancellationToken:CancellationToken := default):Task;
    method SetDispatchedAsync(id:Guid; cancellationToken:CancellationToken := default):Task;
  end;

end.