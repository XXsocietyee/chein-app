import CheinRoute
import Foundation
import L15Account

/// 登录的设备 (lane st-devices) on live data: `SessionDevicesContract` through the session's composition transport.
/// The routes are a backend draft; until the transport admits them the gate refuses the request, which maps to
/// `.unavailable` (the page says it is not offered and the settings row stays hidden), never to an error.
@MainActor final class SignedInDevicesLive: SignedInDevicesData {
    private let session: AppSession

    init(session: AppSession) {
        self.session = session
    }

    var isSignedIn: Bool { session.isSignedIn }

    func devicesList() async -> SignedInDevicesRead {
        switch await send({ try SessionDevicesContract.listRequest(baseURL: $0, token: $1) }) {
        case .failure(let failure):
            return Self.read(failure)
        case .success(let (data, status)):
            switch SessionDevicesContract.parseList(status: status, body: data) {
            case .success(let devices):
                return .loaded(devices.map(Self.device))
            case .failure(let failure):
                return Self.read(failure)
            }
        }
    }

    func devicesRevoke(deviceID: String) async -> SignedInDevicesRevoke {
        await revoke { try SessionDevicesContract.revokeRequest(baseURL: $0, token: $1, deviceID: deviceID) }
    }

    func devicesRevokeOthers() async -> SignedInDevicesRevoke {
        await revoke { try SessionDevicesContract.revokeOthersRequest(baseURL: $0, token: $1) }
    }

    private func revoke(_ make: (URL, String) throws -> URLRequest) async -> SignedInDevicesRevoke {
        switch await send(make) {
        case .failure(let failure):
            return Self.revoke(failure)
        case .success(let (data, status)):
            switch SessionDevicesContract.parseRevoked(status: status, body: data) {
            case .success(let count):
                return .revoked(count)
            case .failure(let failure):
                return Self.revoke(failure)
            }
        }
    }

    /// One request with this session's token; nothing is logged.
    private func send(_ make: (URL, String) throws -> URLRequest) async -> Result<(Data, Int), SessionDevicesFailure> {
        guard session.isSignedIn, let token = session.token else { return .failure(.signedOut) }
        guard let api = session.regionalConfiguration?.apiConfiguration else { return .failure(.unavailable) }
        do {
            let request = try make(api.baseURL, token)
            let (data, status) = try await session.runtimeHTTPTransport.send(request)
            return .success((data, status))
        } catch {
            return .failure(SessionDevicesContract.failure(for: error))
        }
    }

    private static func device(_ row: SessionDevice) -> SignedInDevice {
        let kind: SignedInDeviceKind = switch row.clientType {
        case .app: .app
        case .miniProgram: .miniProgram
        case .unknown: .unknown
        }
        return SignedInDevice(id: row.deviceID, name: row.deviceName, kind: kind, system: row.system,
                              signedInAt: row.signedInAt, lastActiveAt: row.lastActiveAt, current: row.current)
    }

    private static func read(_ failure: SessionDevicesFailure) -> SignedInDevicesRead {
        switch failure {
        case .signedOut: .signedOut
        case .unavailable: .unavailable
        case .rateLimited: .rateLimited
        case .notFound, .isCurrent, .network, .rejected: .failed
        }
    }

    private static func revoke(_ failure: SessionDevicesFailure) -> SignedInDevicesRevoke {
        switch failure {
        case .signedOut: .signedOut
        case .unavailable: .unavailable
        case .rateLimited: .rateLimited
        case .notFound: .notFound
        case .isCurrent, .network, .rejected: .failed
        }
    }
}

@MainActor enum SignedInDevicesLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(SignedInDevicesData.self, SignedInDevicesLive(session: session))
    }
}
