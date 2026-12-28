namespace Moshine.MessagePipeline.Data.Postgres;

uses
  Dapper,
  Microsoft.Extensions.Logging,
  Moshine.Foundation.Contracts,
  Moshine.MessagePipeline.Core,
  Moshine.MessagePipeline.Core.Models, System.Threading;

type

  OutboxRepository = public class(IOutboxRepository)
  private
    property Logger:ILogger;
    property DatabaseSession:IDatabaseSession;

  public

    constructor(databaseSessionImpl:IDatabaseSession; loggerImpl:ILogger<OutboxRepository>);
    begin
      DatabaseSession := databaseSessionImpl;
      Logger := loggerImpl;
      if(not assigned(DatabaseSession))then
      begin
        raise new ArgumentNullException(nameOf(DatabaseSession));
      end;
    end;

    method EnsureExistsAsync(cancellationToken:CancellationToken := default):Task;
    begin
      var command := new CommandDefinition("SELECT EXISTS (SELECT 1 FROM pg_catalog.pg_class WHERE oid = pg_catalog.to_regclass('outbox') AND relkind IN ('r', 'p'))",
        nil, nil, nil, nil, CommandFlags.Buffered, cancellationToken);

      if not (await self.DatabaseSession.Connection.ExecuteScalarAsync<Boolean>(command)) then
        raise new OutboxTableNotFoundException('No outbox table is visible on the current search_path. Check the schema or run database/postgres/schema/outbox.sql in the intended schema.');
    end;

    method SetDispatchedAsync(id:System.Guid; cancellationToken:CancellationToken := default):Task;
    begin
      Logger.LogInformation('SetDispatchedAsync');
      await self.DatabaseSession.Connection.ExecuteAsync('update outbox set dispatched=true,dispatched_at=CURRENT_TIMESTAMP where id=@id',
                                    new class(id));
    end;

    method StoreAsync(id:System.Guid; cancellationToken:CancellationToken := default):Task;
    begin
      Logger.LogInformation('StoreAsync');
      await self.DatabaseSession.Connection.ExecuteAsync("insert into outbox(id) values(@id)",new class(id));

    end;

    method GetAsync(id:System.Guid; cancellationToken:CancellationToken := default):Task<Outbox>;
    begin
      Logger.LogInformation('GetAsync');
      exit (await self.DatabaseSession.Connection.QueryAsync<Outbox>('select id, dispatched,dispatched_at as dispatchedat from outbox where id=@id', new class(id))).FirstOrDefault;

    end;
  end;

end.
