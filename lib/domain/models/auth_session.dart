import 'package:flutter/foundation.dart';

/// Lifecycle state of the wildcard `.asodya.com` browser SSO session.
enum AuthSessionStatus {
  checking,
  authenticated,
  unauthenticated,
  error,
}

/// Immutable snapshot of the active Profile authentication session.
@immutable
class AuthSessionState {
  const AuthSessionState({
    required this.status,
    this.userUuidId,
    this.email,
    this.displayName,
    this.errorCode,
    this.errorMessage,
  });

  const AuthSessionState.checking()
    : status = AuthSessionStatus.checking,
      userUuidId = null,
      email = null,
      displayName = null,
      errorCode = null,
      errorMessage = null;

  const AuthSessionState.unauthenticated()
    : status = AuthSessionStatus.unauthenticated,
      userUuidId = null,
      email = null,
      displayName = null,
      errorCode = null,
      errorMessage = null;

  const AuthSessionState.authenticated({
    required String this.userUuidId,
    required String this.email,
    this.displayName,
  }) : status = AuthSessionStatus.authenticated,
       errorCode = null,
       errorMessage = null;

  const AuthSessionState.error({
    required String code,
    required String message,
  }) : status = AuthSessionStatus.error,
       userUuidId = null,
       email = null,
       displayName = null,
       errorCode = code,
       errorMessage = message;

  final AuthSessionStatus status;
  final String? userUuidId;
  final String? email;
  final String? displayName;
  final String? errorCode;
  final String? errorMessage;

  bool get isChecking => status == AuthSessionStatus.checking;
  bool get isAuthenticated => status == AuthSessionStatus.authenticated;
  bool get isUnauthenticated => status == AuthSessionStatus.unauthenticated;
  bool get hasError => status == AuthSessionStatus.error;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthSessionState &&
          runtimeType == other.runtimeType &&
          status == other.status &&
          userUuidId == other.userUuidId &&
          email == other.email &&
          displayName == other.displayName &&
          errorCode == other.errorCode &&
          errorMessage == other.errorMessage;

  @override
  int get hashCode => Object.hash(
    status,
    userUuidId,
    email,
    displayName,
    errorCode,
    errorMessage,
  );
}
