import Foundation
import LocalAuthentication
import Observation

@Observable
@MainActor
final class BiometricLockManager {
    private let defaultsKey = "buildose.biometricLockEnabled"
    private(set) var isLocked: Bool = false
    var isEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isEnabled, forKey: defaultsKey)
            if !isEnabled {
                isLocked = false
            }
        }
    }

    var biometricName: String {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return "Passcode"
        }
        switch context.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        case .opticID: return "Optic ID"
        default: return "Biometrics"
        }
    }

    var canUseBiometrics: Bool {
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
    }

    init() {
        let enabled = UserDefaults.standard.bool(forKey: defaultsKey)
        self.isEnabled = enabled
        self.isLocked = enabled
    }

    func lockIfEnabled() {
        if isEnabled {
            isLocked = true
        }
    }

    func unlock() async -> Bool {
        let context = LAContext()
        context.localizedReason = "Unlock your Buildose workspace"
        do {
            let success = try await context.evaluatePolicy(
                .deviceOwnerAuthentication,
                localizedReason: "Unlock your Buildose workspace"
            )
            if success {
                isLocked = false
            }
            return success
        } catch {
            return false
        }
    }
}
