namespace Moshine.MessagePipeline;

uses
  Microsoft.Extensions.Caching.Distributed,
  System.Text.Json,
  Microsoft.Extensions.Logging,
  Microsoft.Extensions.DependencyInjection,
  Moshine.MessagePipeline.Core,
  Moshine.MessagePipeline.Core.Models,
  System.Threading,
  System.Threading.Tasks;

type

  ParcelProcessor = public class(IParcelProcessor, IPipelineInitializer)

  private
    property Logger: ILogger;


    _actionSerializer:PipelineSerializer<SavedAction>;
    _cache:IDistributedCache;
    _actionInvokerHelpers:IActionInvokerHelpers;

    _serviceScopeFactory:IServiceScopeFactory;
    _manager:IManager;
    _initializationLock:SemaphoreSlim := new SemaphoreSlim(1, 1);
    _initialized:Boolean := false;

    method LoadAsync(someAction:SavedAction; cancellationToken:CancellationToken := default):Task<Object>;
    begin
      Logger.LogInformation('Invoking action');
      exit await _actionInvokerHelpers.InvokeActionAsync(someAction, cancellationToken);
    end;


  public

    property ResponseLifetime:TimeSpan := TimeSpan.FromSeconds(30);

    constructor(scopeFactoryImpl: IServiceScopeFactory; actionSerializer:PipelineSerializer<SavedAction>;actionInvokerHelpers:IActionInvokerHelpers;
      cache:IDistributedCache; manager:IManager; loggerImpl:ILogger);
    begin
      _serviceScopeFactory := scopeFactoryImpl;
      _actionSerializer := actionSerializer;
      _actionInvokerHelpers := actionInvokerHelpers;
      _cache := cache;
      Logger := loggerImpl;
      _manager := manager;
    end;

    method InitializeAsync(cancellationToken:CancellationToken := default):Task;
    begin
      if not (_manager is IPipelineInitializer) then
        exit;

      await _initializationLock.WaitAsync(cancellationToken);
      try
        if not _initialized then
        begin
          await (_manager as IPipelineInitializer).InitializeAsync(cancellationToken);
          _initialized := true;
        end;
      finally
        _initializationLock.Release;
      end;
    end;

    method ProcessMessageAsync(parcel:MessageParcel; cancellationToken:CancellationToken := default):Task;
    begin

      try

        var body := parcel.Message.GetBody;

        if(String.IsNullOrEmpty(body))then
        begin
          var message := 'Message body is empty';
          Logger.LogDebug(message);
          raise new ApplicationException(message);
        end
        else
        begin
          Logger.LogInformation('Got body');
        end;

        if (not await _manager.HasActionExecutedAsync(parcel.Message.Id, cancellationToken))then
        begin

          var savedAction:SavedAction := nil;
          try
            savedAction := _actionSerializer.Deserialize<SavedAction>(body);
          except
            on SE: System.Runtime.Serialization.SerializationException do
            begin
              var message := 'Failed to deserialize action';
              Logger.LogError(SE,$'{message} with body {body}');
              raise;
            end;
          end;

          var returnValue: nullable Object;


          var lScope := _serviceScopeFactory.CreateAsyncScope();

          try

            var lSession := lScope.ServiceProvider.GetRequiredService<IDatabaseSession>();

            await lSession.BeginAsync();

            try
              // Resolve and execute the message handler
              // using lScope.ServiceProvider.

              Logger.LogInformation('LoadAction');
              returnValue := await LoadAsync(savedAction);
              Logger.LogInformation('Loaded Action');


              await lSession.CommitAsync();
            except
              await lSession.RollbackAsync();
              raise;
            end;

          finally
            await lScope.DisposeAsync();
          end;

          if assigned(returnValue) then
          begin
            var options := new DistributedCacheEntryOptions;
            options.AbsoluteExpirationRelativeToNow := ResponseLifetime;
            var data := JsonSerializer.SerializeToUtf8Bytes(returnValue);
            await _cache.SetAsync(savedAction.Id.ToString, data, options, cancellationToken);
          end;

        end;

        parcel.State := MessageStateEnum.Processed;
        Logger.LogInformation('Processed message');
      except
        on E:Exception do
        begin
          var message := 'Failed to process message';
          Logger.LogError(E,message);
          raise;
        end;

      end;

    end;

    method FaultedInProcessingAsync(parcel:MessageParcel; cancellationToken:CancellationToken := default):Task;
    begin
      Logger.LogInformation('Faulting In Processing');

      var clone := parcel.Message.Clone;
      await clone.AsErrorAsync;

      Logger.LogInformation('Faulted In Processing');
    end;

    method FinishProcessingAsync(parcel:MessageParcel; cancellationToken:CancellationToken := default):Task;
    begin
      Logger.LogInformation('Finishing Processing');
      await _manager.CompleteActionExecutionAsync(parcel.Message.Id);
      await parcel.Message.CompleteAsync;
      Logger.LogInformation('Finished Processing');

    end;

  end;

end.
