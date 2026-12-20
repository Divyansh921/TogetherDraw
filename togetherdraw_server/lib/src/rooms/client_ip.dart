import 'package:serverpod/serverpod.dart';

/// Returns the peer IP address of the caller.
///
/// Uses the direct connection address rather than `Forwarded` /
/// `X-Forwarded-For` headers so clients cannot spoof their way around the
/// per-IP join rate limit. Internal and test sessions have no request and
/// fall back to `'unknown'`.
String clientIpFromSession(Session session) {
  final request = session.request;
  if (request == null) {
    return 'unknown';
  }
  return request.connectionInfo.remote.address.toString();
}
