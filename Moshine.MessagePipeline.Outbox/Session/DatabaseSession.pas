namespace Moshine.MessagePipeline.Outbox;

uses
  Moshine.Foundation.Contracts,
  System.Data.Common,
  Moshine.MessagePipeline.Core;

type

  DatabaseSession = public class(IDatabaseSession)
  private
    builder:IConnectionBuilder;

  public
    property Connection: DbConnection;
    property Transaction: DbTransaction;

    public

      constructor (builderImpl:IConnectionBuilder);
      begin
       self.builder := builderImpl;
      end;

      method BeginAsync: Task<IDatabaseSesson>;
      begin
        var session := new DatabaseSession(self.builder);

        var connection := await builder.BuildAsync(&default(System.Threading.CancellationToken));

        session.Transaction := await connection.BeginTransactionAsync;

        session.Connection := connection;

        exit session;
      end;

      method CommitAsync: Task;
      begin
        await self.Transaction.CommitAsync
      end;

      method RollbackAsync: Task;
      begin
        await self.Transaction.RollbackAsync
      end;

  end;

end.
