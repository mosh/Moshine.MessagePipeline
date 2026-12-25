namespace Moshine.MessagePipeline.Core;

uses
  Microsoft.Extensions.Caching.Distributed,
  System.Threading,
  System.Threading.Tasks;

type
  NullCache = public class(IDistributedCache)
  public
    method Get(key:String):array of Byte;
    begin
      exit nil;
    end;

    method GetAsync(key:String; token:CancellationToken := default):Task<array of Byte>;
    begin
      token.ThrowIfCancellationRequested;
      exit Task.FromResult<array of Byte>(nil);
    end;

    method &Set(key:String; value:array of Byte; options:DistributedCacheEntryOptions);
    begin
    end;

    method SetAsync(key:String; value:array of Byte; options:DistributedCacheEntryOptions; token:CancellationToken := default):Task;
    begin
      token.ThrowIfCancellationRequested;
      exit Task.CompletedTask;
    end;

    method Refresh(key:String);
    begin
    end;

    method RefreshAsync(key:String; token:CancellationToken := default):Task;
    begin
      token.ThrowIfCancellationRequested;
      exit Task.CompletedTask;
    end;

    method Remove(key:String);
    begin
    end;

    method RemoveAsync(key:String; token:CancellationToken := default):Task;
    begin
      token.ThrowIfCancellationRequested;
      exit Task.CompletedTask;
    end;

  end;

end.
