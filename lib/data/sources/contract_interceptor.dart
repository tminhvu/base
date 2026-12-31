// lib/data/sources/contract_interceptor.dart

import 'package:dio/dio.dart';

import '../contract/contract_watch.dart';

/// Has every answer held to the contract, and passes it on as it is.
class ContractInterceptor extends Interceptor {
  const ContractInterceptor(this._watch);

  final ContractWatch Function() _watch;

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    _look(response);
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.response case final response?) _look(response);
    handler.next(err);
  }

  void _look(Response<dynamic> response) {
    final RequestOptions(:method, :uri) = response.requestOptions;
    final status = response.statusCode;
    if (status == null) return;
    _watch().answered(
      method: method,
      path: uri.path,
      status: status,
      body: response.data,
    );
  }
}
