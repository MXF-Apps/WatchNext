import Foundation
import Testing
@testable import WatchNextAppearance

struct TitleScaleLimitTests {
    private func makeDefaults() -> UserDefaults {
        let suite = "WatchNextAppearanceTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    @Test
    func missingValueNeverShrinks() {
        #expect(TitleScaleLimit.load(from: makeDefaults()) == .full)
    }

    @Test
    func storedPercentageIsRead() {
        let defaults = makeDefaults()
        defaults.set(60, forKey: TitleScaleLimit.storageKey)
        #expect(TitleScaleLimit.load(from: defaults) == .sixty)
        #expect(TitleScaleLimit.load(from: defaults).factor == 0.6)
    }

    @Test(arguments: [55, 0, 150, -70])
    func unknownPercentageFallsBack(_ stored: Int) {
        let defaults = makeDefaults()
        defaults.set(stored, forKey: TitleScaleLimit.storageKey)
        #expect(TitleScaleLimit.load(from: defaults) == .default)
    }
}
