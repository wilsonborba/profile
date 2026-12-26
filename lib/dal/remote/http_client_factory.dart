import 'package:http/http.dart' as http;

import 'http_client_stub.dart'
    if (dart.library.js_interop) 'http_client_web.dart'
    as impl;

/// Creates an `http.Client` configured to send wildcard `.asodya.com` browser
/// cookies (`sid` and `csrf`) on web builds.
http.Client createCredentialsHttpClient() => impl.createCredentialsHttpClient();
