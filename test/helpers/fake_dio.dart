import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Records every request a service makes and answers with a canned response,
/// so a test can assert on the exact path / query / body without a backend.
class FakeHttpAdapter implements HttpClientAdapter {
  FakeHttpAdapter(ResponseBody Function(RequestOptions options) respond) : _respond = ((o) async => respond(o));

  /// Like the default constructor, but the answer may arrive later — lets a
  /// test hold a response back (via a `Completer`) to exercise out-of-order
  /// replies.
  FakeHttpAdapter.async(this._respond);

  final Future<ResponseBody> Function(RequestOptions options) _respond;
  final List<RequestOptions> requests = [];

  RequestOptions get last => requests.last;

  /// Requests made to [path], oldest first.
  List<RequestOptions> to(String path) => requests.where((r) => r.path == path).toList();

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    return _respond(options);
  }

  @override
  void close({bool force = false}) {}
}

/// A JSON `ApiResponse` envelope: `{success: true, data: ...}` for 2xx,
/// otherwise the error shape `{success: false, code, message}`.
ResponseBody apiOk(Object? data, {int status = 200}) => _json({'success': true, 'data': data}, status);

ResponseBody apiError(String code, {String message = 'Backend message', int status = 400}) =>
    _json({'success': false, 'code': code, 'message': message}, status);

ResponseBody _json(Object body, int status) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

Dio fakeDio(FakeHttpAdapter adapter) => Dio(BaseOptions(baseUrl: 'http://fake.test'))..httpClientAdapter = adapter;
