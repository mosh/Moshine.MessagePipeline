namespace Moshine.MessagePipeline.Cache.Redis;

uses
  Microsoft.Extensions.Caching.Distributed,
  System.Threading,
  System.Threading.Tasks,
  StackExchange.Redis;

type
  RedisCache = public class(IDistributedCache)
  private
    _connection:IConnectionMultiplexer;

    method Expiry(options:DistributedCacheEntryOptions):nullable TimeSpan;
    begin
      if assigned(options.SlidingExpiration) then
        raise new NotSupportedException('Redis string entries support absolute expiration only');
      var ttl:nullable TimeSpan := options.AbsoluteExpirationRelativeToNow;
      if assigned(options.AbsoluteExpiration) then
      begin
        var remaining := options.AbsoluteExpiration - DateTimeOffset.UtcNow;
        if remaining <= TimeSpan.Zero then
          raise new ArgumentOutOfRangeException('options');
        if not assigned(ttl) or (remaining < ttl) then
          ttl := remaining;
      end;
      exit ttl;
    end;

  public
    constructor(connectionMultiplexorImpl:IConnectionMultiplexer);
    begin
      _connection := connectionMultiplexorImpl;
    end;

    method Get(key:String):array of Byte;
    begin
      var resultValue := _connection.GetDatabase.StringGet(key);
      exit resultValue;
    end;

    method GetAsync(key:String; token:CancellationToken := default):Task<array of Byte>;
    begin
      token.ThrowIfCancellationRequested;
      var resultValue := await _connection.GetDatabase.StringGetAsync(key).WaitAsync(token);
      exit resultValue;
    end;

    method &Set(key:String; value:array of Byte; options:DistributedCacheEntryOptions);
    begin
      _connection.GetDatabase.StringSet(key, value, Expiry(options));
    end;

    method SetAsync(key:String; value:array of Byte; options:DistributedCacheEntryOptions; token:CancellationToken := default):Task;
    begin
      token.ThrowIfCancellationRequested;
      await _connection.GetDatabase.StringSetAsync(key, value, Expiry(options)).WaitAsync(token);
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
      _connection.GetDatabase.KeyDelete(key);
    end;

    method RemoveAsync(key:String; token:CancellationToken := default):Task;
    begin
      token.ThrowIfCancellationRequested;
      await _connection.GetDatabase.KeyDeleteAsync(key).WaitAsync(token);
    end;

  end;

end.
