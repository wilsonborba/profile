import '../../../domain/services/profile_controller.dart';

/// Presentation handler coordinating Auth-First bootstrap actions with
/// [ProfileController] without placing business logic in widgets.
class ProfileBootstrapHandler {
  const ProfileBootstrapHandler(this.controller);

  final ProfileController controller;

  Future<void> initialize({Uri? launchUri, String? origin}) {
    if (controller.hasBootstrapped) {
      return Future<void>.value();
    }
    return controller.bootstrap(launchUri: launchUri, origin: origin);
  }

  Future<void> refresh() => controller.refresh();

  Future<void> signIn() async {
    await controller.signIn();
  }

  Future<void> signOut() => controller.signOut();

  void openExternalUri(Uri uri) => controller.openExternalUri(uri);
}
