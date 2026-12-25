namespace Moshine.MessagePipeline.Cache.InMemory;

uses
  Microsoft.Extensions.Caching.Distributed,
  Microsoft.Extensions.Caching.Memory,
  Microsoft.Extensions.Options;

type
  InMemoryCache = public class(MemoryDistributedCache)
  public
    constructor;
    begin
      inherited constructor(Options.Create(new MemoryDistributedCacheOptions));
    end;
  end;

end.
