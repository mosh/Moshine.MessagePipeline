Moshine.MessagePipeline
=======================

Perform asynchronous actions

Declare a service

<pre><code>

SomeService = public class
public
	method SomeMethod;
	begin
	  Console.WriteLine('Somemethod')
	end;
end;


end.

</code></pre>

Queue up the method invocation for later processing in a controlled manner using a Queue.

<pre><code>

      var bus := new AmazonSQSBus (..);
      or
      var bus := new ServiceBus(...);
      
      var cache:ICache := new InMemoryCache;
      var pipe := new Pipeline(cache, bus);

      pipe.TraceCallback := method(message:String) begin
        Console.WriteLine('trace '+message);
      end;

      pipe.ErrorCallback := method(e:Exception) begin
        Console.writeLine('Exception '+e.Message);
      end;

      pipe.Start;

      var pipelineResponse:=pipe.Send<SomeService>(s -> s.SomeMethodWithObject);
      var obj:Object:=pipelineResponse.WaitForResult(cache);

</code></pre>

Developed in Oxygene for .Net using Azure ServiceBus or Amazon SQS. Support for hosting in AWS Lambdas.

## Checking the outbox at startup

With `ParcelProcessor` and `DeduplicatingManager`, `Pipeline.StartAsync()`
checks the outbox before initializing the queue client. Lambda workers using
`ParcelReceiver` check before processing their first message. Concurrent calls
share one successful check per processor instance. A failed check can be retried.
`SimpleManager` requires no outbox.

To check explicitly in a custom host, call

```csharp
await outboxRepository.EnsureExistsAsync();
```

The check throws `OutboxTableNotFoundException` if the configured connection
cannot find the table. It does not create or modify the table or validate its columns.

For PostgreSQL, run [outbox.sql](database/postgres/schema/outbox.sql) with
the intended schema first on the worker's `search_path`. For SQL Server,
make sure the worker can resolve `Outbox` in its default schema or `dbo`.
