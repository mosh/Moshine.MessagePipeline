namespace Moshine.MessagePipeline;

uses
  Microsoft.Extensions.Caching.Distributed,
  System.Text.Json,
  Microsoft.Extensions.Logging,
  Moshine.MessagePipeline.Core,
  System.Collections.Generic,
  System.Linq,
  System.Text,
  System.Threading,
  System.Threading.Tasks;

type

  Response = public class(IResponse)
  private
    property Logger: ILogger;
    property Cache:IDistributedCache;

  public
    property MaximumWaitTimeInSeconds:Integer := 30;

    constructor(cacheImpl:IDistributedCache; loggerImpl:ILogger);
    begin
      Cache := cacheImpl;
      Logger := loggerImpl;
    end;

    method WaitForResultAsync<T>(id:Guid):Task<T>;
    begin
      Logger.LogInformation('Started WaitForResultAsync');
      var key := id.ToString;
      using source := new CancellationTokenSource do
      begin
        source.CancelAfter(TimeSpan.FromSeconds(MaximumWaitTimeInSeconds));
        var token := source.Token;
        try
          loop begin
            token.ThrowIfCancellationRequested;
            var data := await Cache.GetAsync(key, token).WaitAsync(token);
            if assigned(data) then
              exit JsonSerializer.Deserialize<T>(System.Text.Encoding.UTF8.GetString(data));

            await Task.Delay(50, token);
          end;
        except
          on e:OperationCanceledException do
          begin
            if not token.IsCancellationRequested then
              raise;
            raise new TimeoutException($'Timed out waiting for response {id}', e);
          end;
        end;
      end;
    end;


    method WaitForResult<T>(id:Guid):T;
    begin
      exit WaitForResultAsync<T>(id).Result;
    end;


  end;

end.
