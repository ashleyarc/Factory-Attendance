import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:internet_connection_checker_plus/internet_connection_checker_plus.dart';

// ═════════════════════════════════════════════════════════════════════════════
// ABSTRACTION
// ═════════════════════════════════════════════════════════════════════════════

/// Contract for checking internet reachability.
///
/// Using an abstract class allows the concrete [NetworkInfoImpl] to be
/// swapped for a [MockNetworkInfo] in tests without touching call-sites.
abstract class NetworkInfo {
  /// Returns `true` if the device has a working internet connection.
  Future<bool> get isConnected;

  /// Emits `true`/`false` whenever connectivity changes.
  Stream<bool> get onConnectivityChanged;
}

// ═════════════════════════════════════════════════════════════════════════════
// IMPLEMENTATION
// ═════════════════════════════════════════════════════════════════════════════

/// Concrete [NetworkInfo] that combines two checks:
///
/// 1. **[Connectivity]** – detects whether the adapter reports a network
///    interface (WiFi, mobile, ethernet). This is fast but does NOT guarantee
///    internet reachability (e.g. captive portals, VPNs).
///
/// 2. **[InternetConnection]** – performs an actual TCP/DNS probe to confirm
///    traffic can reach the internet. Slower but reliable.
///
/// [isConnected] runs both checks and returns `true` only when the probe
/// succeeds. The stream uses [Connectivity] for instant UI feedback.
class NetworkInfoImpl implements NetworkInfo {
  const NetworkInfoImpl({
    required Connectivity connectivity,
    required InternetConnection internetConnection,
  })  : _connectivity = connectivity,
        _internet = internetConnection;

  final Connectivity _connectivity;
  final InternetConnection _internet;

  // ── isConnected ───────────────────────────────────────────────────────────

  /// Performs a real internet probe. Use this before any Firestore/Storage
  /// call that must not silently queue data when offline.
  @override
  Future<bool> get isConnected async {
    try {
      // Fast-fail: if no network adapter is active, skip the probe.
      final List<ConnectivityResult> results =
          await _connectivity.checkConnectivity();

      if (results.contains(ConnectivityResult.none) &&
          results.length == 1) {
        return false;
      }

      // Real probe: attempts TCP connection to well-known hosts.
      return await _internet.hasInternetAccess;
    } catch (_) {
      return false;
    }
  }

  // ── onConnectivityChanged ────────────────────────────────────────────────

  /// Emits `true` when any non-none interface appears; `false` otherwise.
  ///
  /// Backed by [Connectivity.onConnectivityChanged] for low latency.
  /// Note: `true` here means *a network interface is active*, not that the
  /// internet is reachable – use [isConnected] for that guarantee.
  @override
  Stream<bool> get onConnectivityChanged {
    return _connectivity.onConnectivityChanged.map(
      (List<ConnectivityResult> results) =>
          !results.contains(ConnectivityResult.none) || results.length > 1,
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// RIVERPOD PROVIDER  (wire up in providers.dart or a dedicated providers file)
// ═════════════════════════════════════════════════════════════════════════════
//
// Example registration in your providers file:
//
// ```dart
// final connectivityProvider = Provider<Connectivity>((ref) => Connectivity());
//
// final internetConnectionProvider = Provider<InternetConnection>(
//   (ref) => InternetConnection(),
// );
//
// final networkInfoProvider = Provider<NetworkInfo>((ref) {
//   return NetworkInfoImpl(
//     connectivity:       ref.read(connectivityProvider),
//     internetConnection: ref.read(internetConnectionProvider),
//   );
// });
//
// /// Reactive boolean stream provider – drives the offline banner in the UI.
// final isConnectedProvider = StreamProvider<bool>((ref) {
//   return ref.read(networkInfoProvider).onConnectivityChanged;
// });
// ```
