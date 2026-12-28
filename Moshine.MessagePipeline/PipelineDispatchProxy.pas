namespace Moshine.MessagePipeline;

uses
  Moshine.MessagePipeline.Core,
  System.Linq.Expressions,
  System.Reflection,
  System.Threading,
  System.Threading.Tasks;

type
  PipelineDispatchProxy = public static class
  public
    class method Create<TService>(client: IPipelineClient; response: IResponse): TService;
    begin
      ArgumentNullException.ThrowIfNull(client, 'client');
      ArgumentNullException.ThrowIfNull(response, 'response');
      var service := DispatchProxy.Create<TService, PipelineDispatchProxy<TService>>();
      var proxy := PipelineDispatchProxy<TService>(Object(service));
      proxy.Initialize(client, response);
      exit service;
    end;
  end;

  PipelineDispatchProxy<TService> = public class(DispatchProxy)
  private
    _client: IPipelineClient;
    _response: IResponse;

    method ResultAsync<TResult>(sent: Task<Guid>): Task<TResult>;
    begin
      var id := await sent;
      exit await _response.WaitForResultAsync<TResult>(id);
    end;

  assembly
    method Initialize(client: IPipelineClient; response: IResponse);
    begin
      _client := client;
      _response := response;
    end;

  protected

    method Invoke(targetMethod: MethodInfo; args: array of Object): Object; override;
    begin
      var returnType := targetMethod.ReturnType;
      if targetMethod.IsGenericMethod or
         ((returnType <> typeOf(Task)) and
          (not returnType.IsGenericType or (returnType.GetGenericTypeDefinition <> typeOf(Task<Object>).GetGenericTypeDefinition))) then
        raise new NotSupportedException($'Expected a non-generic Task or Task<T> method: {targetMethod.Name}');

      var service := Expression.Parameter(typeOf(TService), 'service');
      var parameters := targetMethod.GetParameters;
      var arguments := new Expression[parameters.Length];
      var token := CancellationToken.None;
      for i: Integer := 0 to parameters.Length - 1 do
      begin
        var parameterType := parameters[i].ParameterType;
        if parameterType.IsByRef
        then
          raise new NotSupportedException('Pipeline calls cannot use ref or out parameters');
        if parameterType = typeOf(CancellationToken)
        then
          token := CancellationToken(args[i]);
        arguments[i] := Expression.Constant(args[i], parameterType);
      end;

      // The function overload assigns the correlation ID even for plain Task calls.
      var call := Expression.Call(service, targetMethod, arguments);
      var lambda := Expression.Lambda<Func<TService, Object>>(call, service);
      var sent := _client.SendAsync<TService>(lambda, token);
      if returnType = typeOf(Task) then
        exit sent;

      var helper := typeOf(PipelineDispatchProxy<TService>).GetMethod('ResultAsync',
        BindingFlags.Instance or BindingFlags.NonPublic);
      exit helper.MakeGenericMethod(returnType.GetGenericArguments).Invoke(self, [sent]);
    end;
  end;
end.
