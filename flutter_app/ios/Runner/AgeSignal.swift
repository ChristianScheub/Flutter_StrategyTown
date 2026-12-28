import Flutter
import UIKit

#if canImport(DeclaredAgeRange)
import DeclaredAgeRange
#endif

/// Asks iOS for the age range (lib/services/age_signal), and only where it says age rules apply to this person: nobody
/// else sees Apple's sheet. Whether the sheet appears again after a "no" is the system's choice; the app keeps nothing
/// about it. The answer is not read, and a failure is not reported: nothing in the game depends on either.
enum AgeSignal {
  static func ask() {
    #if canImport(DeclaredAgeRange)
    guard #available(iOS 26.2, *) else { return }
    Task { @MainActor in
      guard (try? await AgeRangeService.shared.isEligibleForAgeFeatures) == true,
        let presenter = presenter()
      else { return }
      // The bounds of the law's four groups: under 13, 13 to 15, 16 to 17, 18 and over.
      _ = try? await AgeRangeService.shared.requestAgeRange(ageGates: 13, 16, 18, in: presenter)
    }
    #endif
  }

  private static func presenter() -> UIViewController? {
    UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
      .first { $0.isKeyWindow }?
      .rootViewController
  }
}
