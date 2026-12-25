Moshine.MessagePipeline
=======================

## Response caching in 10.0.7

Replace registrations of `Moshine.MessagePipeline.Core.ICache` with
`Microsoft.Extensions.Caching.Distributed.IDistributedCache` and rebuild both
client and worker. Pass the provider to `Response` and `ParcelProcessor`.
For a single process with Microsoft.Extensions.Caching.Memory, register

```csharp
services.AddDistributedMemoryCache();
```

Separate processes need a shared store. With an existing StackExchange.Redis
connection registered as IConnectionMultiplexer, use

```csharp
services.AddSingleton<IDistributedCache, Moshine.MessagePipeline.Cache.Redis.RedisCache>();
```

The bundled Redis provider keeps the previous GUID keys and UTF-8 JSON string
values. It supports absolute expiration only. Use the same provider on both
ends because providers may use different Redis storage formats.

`ParcelProcessor.ResponseLifetime` defaults to 30 seconds for all providers.
Set it to `TimeSpan.FromHours(1)` to keep the old in-memory retention period.
This setting is independent of `Response.MaximumWaitTimeInSeconds`.
Use `NullCache` only when no caller waits for results.

Developed in Oxygene for .Net using Azure ServiceBus or Amazon SQS. Support for hosting in AWS Lambdas.

## Creating the PostgreSQL outbox

With `psql` on your PATH, run either command from the repository root.
Use a PostgreSQL URI or a libpq connection string. For passwords, prefer
`~/.pgpass` or the interactive prompt to putting credentials on the command line.

```sh
./database/postgres/create-outbox.sh 'postgresql://postgres@localhost:5432/sailinglog'
./database/postgres/create-outbox.sh 'host=localhost port=5432 dbname=sailinglog user=postgres'
```

For SailingLog, run this from the **SailingLog repository root** after
creating the test schema and before starting the worker. The database is
`sailinglog`. Restrict the creation search path to `test_isailed` so the
table cannot fall back to `common` if the test schema is missing.

```sh
PGOPTIONS='-c search_path=test_isailed' \
  ../Moshine.MessagePipeline/database/postgres/create-outbox.sh \
  'host=10.88.111.7 port=5432 dbname=sailinglog user=postgres'
```

The script runs [outbox.sql](database/postgres/schema/outbox.sql) in the
current schema and exits with a nonzero status on error. Running it again
leaves an existing table unchanged.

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
