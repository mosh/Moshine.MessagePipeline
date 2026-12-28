namespace Moshine.MessagePipeline.Data.SqlServer;

uses
  Dapper,
  Moshine.Foundation.Contracts,
  Moshine.MessagePipeline.Core,
  Moshine.MessagePipeline.Core.Models,
  Microsoft.Data.SqlClient,
  System.Threading;

type

  OutboxRepository = public class(IOutboxRepository)
  private
    property DatabaseSession:IDatabaseSession;

  public

    constructor(databaseSessionImpl:IDatabaseSession);
    begin
      DatabaseSession := databaseSessionImpl;
    end;

    method EnsureExistsAsync(cancellationToken:CancellationToken := default):Task;
    begin
      var command := new CommandDefinition("SELECT CASE WHEN OBJECT_ID(N'Outbox', N'U') IS NULL THEN 0 ELSE 1 END",
        nil, nil, nil, nil, CommandFlags.Buffered, cancellationToken);

      if not (await self.DatabaseSession.Connection.ExecuteScalarAsync<Boolean>(command)) then
        raise new OutboxTableNotFoundException('Outbox table not found or not visible. Check the database, schema and permissions, or create the Outbox table.');
    end;

    method SetDispatchedAsync(id:System.Guid; cancellationToken:CancellationToken := default):Task;
    begin
      await self.DatabaseSession.Connection.ExecuteAsync('Update Outbox set Dispatched=1,DispatchedAt=CURRENT_TIMESTAMP where Id=@id', new class(id));

    end;

    method StoreAsync(id:System.Guid; cancellationToken:CancellationToken := default):Task;
    begin
      await self.DatabaseSession.Connection.ExecuteAsync("Insert into Outbox(Id) values(@id)",new class(id));

    end;

    method GetAsync(id:System.Guid; cancellationToken:CancellationToken := default):Task<Outbox>;
    begin
      exit (await self.DatabaseSession.Connection.QueryAsync<Outbox>(
      'Select Id,Dispatched,DispatchedAt from Outbox where Id=@id',
      new class(id))).FirstOrDefault;

    end;

  end;

end.
