namespace Moshine.MessagePipeline.Core;

uses
  System.Data.Common;

type

  IDatabaseSession = public interface
    property Connection:DbConnection;
    property Transaction:DbTransaction;

    method BeginAsync: Task<IDatabaseSession>;
    method CommitAsync: Task;
    method RollbackAsync: Task;

  end;

end.
