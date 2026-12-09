import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'gateways.dart';
import 'mock_gateways.dart';

/// 技术接入 Poka 后，只需在这里把 Mock 换成 Real 实现。
final Provider<AuthGateway> authGatewayProvider = Provider<AuthGateway>(
  (Ref ref) => MockAuthGateway(),
);

final Provider<ProfileGateway> profileGatewayProvider =
    Provider<ProfileGateway>((Ref ref) => const MockProfileGateway());

final Provider<ImGateway> imGatewayProvider = Provider<ImGateway>(
  (Ref ref) => MockImGateway(),
);

final Provider<CallGateway> callGatewayProvider = Provider<CallGateway>(
  (Ref ref) => MockCallGateway(),
);
