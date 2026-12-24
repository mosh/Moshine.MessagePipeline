namespace Moshine.MessagePipeline.Core;

uses
   System.Threading;

type
  IPipelineInitializer = public interface
    method InitializeAsync(cancellationToken:CancellationToken := default):Task;
  end;

  IManager = public interface
    method HasActionExecutedAsync(id:Guid; cancellationToken:CancellationToken := default):Task<Boolean>;
    method CompleteActionExecutionAsync(id:Guid; cancellationToken:CancellationToken := default):Task;
  end;

end.