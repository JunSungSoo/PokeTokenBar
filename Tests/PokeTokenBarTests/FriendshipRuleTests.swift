import XCTest
@testable import PokeTokenBar

final class FriendshipRuleTests: XCTestCase {
    func testGrowthAddsOnlyNewCreditAfterAnItemPenalty() {
        var profile = PokemonProfile.generate(seed: 1)
        profile.friendship = 70
        profile.advanceGrowth(to: 375_000_000, rarity: .common)
        XCTAssertEqual(profile.effectiveFriendship, 110)
        XCTAssertFalse(profile.adjustFriendship(by: -15))
        profile.advanceGrowth(to: 375_000_000, rarity: .common)
        XCTAssertEqual(profile.effectiveFriendship, 95)
        profile.advanceGrowth(to: 750_000_000, rarity: .common)
        XCTAssertEqual(profile.effectiveFriendship, 135)
    }

    func testReaching255PaysOnceAndClamps() throws {
        var profile = PokemonProfile.generate(seed: 1)
        profile.friendship = 250
        XCTAssertTrue(profile.adjustFriendship(by: 10))
        XCTAssertEqual(profile.effectiveFriendship, 255)
        XCTAssertFalse(profile.adjustFriendship(by: -10))
        profile = try JSONDecoder().decode(PokemonProfile.self, from: JSONEncoder().encode(profile))
        XCTAssertFalse(profile.adjustFriendship(by: 10))
        XCTAssertFalse(profile.adjustFriendship(by: -300))
        XCTAssertEqual(profile.effectiveFriendship, 0)
    }
}
