import SwiftUI
import XCTest
@testable import PokeTokenBar

@MainActor
final class PokemonSelectionHoverTests: XCTestCase {
    func testOwnedStatsAndSavedMovesAreIndividualAndOrdered() throws {
        var profile = PokemonProfile.generate(seed: 5)
        profile.level = 100
        profile.ivs = PokemonIVs(hp: 31, attack: 31, defense: 31, specialAttack: 31, specialDefense: 31, speed: 31)
        profile.moves = ["flamethrower", "protect", "roost", "solar-beam"].map {
            PokemonKnownMove(name: $0, learnedAtLevel: 1)
        }
        let entry = DexEntry(baseID: 4, finalID: 6, chainOrder: [4, 5, 6], rarity: .common,
                             caughtAt: nil, nature: .adamant, profile: profile)
        let preview = PokemonHoverInfo(item: .dexEntry(entry))
        XCTAssertEqual(preview.stats, [297, 224, 192, 228, 206, 236])
        XCTAssertEqual(preview.moves, ["flamethrower", "protect", "roost", "solar-beam"])
        var second = entry
        second.profile?.ivs.attack = 0
        second.profile?.moves = [.init(name: "fly", learnedAtLevel: 1)]
        let other = PokemonHoverInfo(item: .dexEntry(second))
        XCTAssertNotEqual(other.stats, preview.stats)
        XCTAssertEqual(other.moves, ["fly"])
    }

    func testRegisteredPreviewUsesBattleValuesAndMoves() throws {
        let pokemon = BattlePokemon(id: "chosen", speciesID: 6, species: "charizard", displayName: "",
            level: 50, ability: "blaze", nature: "hardy", gender: "", shiny: false, form: nil, ivs: [:],
            stats: ["hp": 121, "atk": 77, "def": 78, "spa": 99, "spd": 80, "spe": 114],
            moves: ["protect", "fly"])
        let preview = PokemonHoverInfo(pokemon: pokemon)
        XCTAssertEqual(preview.stats, [121, 77, 78, 99, 80, 114])
        XCTAssertEqual(preview.moves, pokemon.moves)
        XCTAssertEqual(preview.level, 50)
    }

    func testActiveTradePreviewFillsMissingMovesWithoutChangingTheProfile() throws {
        var active = MonState(baseID: 25, pathIDs: [25], stageIndex: 0, usedAtStage: 0,
                              rarity: .common, totalForms: 2)
        active.profile = PokemonProfile.generate(seed: 2)
        let details = PokemonDetails(speciesID: 25, name: "pikachu", height: 4, weight: 60,
            baseExperience: nil, genderRate: 4, types: ["electric"],
            baseStats: PokemonSelectionSearch.baseStats(25, form: nil), abilities: [],
            moves: [.init(name: "thunder-shock", learnMethods: [.init(method: "level-up", level: 1)])])
        let info = PokemonHoverInfo(item: .activeMon(active), details: details)
        XCTAssertEqual(info.moves, ["thunder-shock"])
        XCTAssertEqual(info.stats.count, 6)
        XCTAssertEqual(active.profile?.moves, [])
    }

    func testDelayAndCancellation() async throws {
        let hover = PokemonHoverDelay()
        var shown = false
        hover.start { shown = true }
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertFalse(shown)
        hover.cancel()
        let start = ContinuousClock.now
        let appeared = expectation(description: "말풍선 표시")
        hover.start {
            XCTAssertGreaterThanOrEqual(start.duration(to: .now), .seconds(2))
            appeared.fulfill()
        }
        await fulfillment(of: [appeared], timeout: 4)
        XCTAssertFalse(shown)
    }
}

private final class HoverTestWindow: NSWindow {
    override var mouseLocationOutsideOfEventStream: NSPoint { NSPoint(x: 90, y: 20) }

    override func addChildWindow(_ child: NSWindow, ordered place: NSWindow.OrderingMode) {
        child.alphaValue = 0
        super.addChildWindow(child, ordered: place)
    }
}

extension PokemonSelectionHoverTests {
    func testAttachedBubbleIgnoresClicksAndDisappearsWhenRowLeaves() async throws {
        var profile = PokemonProfile.generate(seed: 23)
        profile.level = 100
        profile.moves = ["flamethrower", "solar-beam", "roost", "protect"].map {
            PokemonKnownMove(name: $0, learnedAtLevel: 1)
        }
        let entry = DexEntry(baseID: 4, finalID: 6, chainOrder: [4, 5, 6], rarity: .common,
                             caughtAt: nil, nature: .adamant, profile: profile)
        let info = PokemonHoverInfo(item: .dexEntry(entry))
        let screen = try XCTUnwrap(NSScreen.main).visibleFrame
        let frame = NSRect(x: screen.maxX - 210, y: screen.minY + 30, width: 200, height: 40)
        let window = HoverTestWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.ignoresMouseEvents = true
        window.alphaValue = 0
        defer { window.close() }
        let anchor = PokemonHoverAnchor(language: .ko, store: nil) { _ in info }
        let hosting = NSHostingView(rootView: AnyView(anchor.frame(width: 200, height: 40)))
        window.contentView = hosting
        window.orderFront(nil)
        hosting.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertTrue(window.childWindows?.isEmpty ?? true)
        var changed = entry
        changed.profile?.level = 99
        let updated = PokemonHoverInfo(item: .dexEntry(changed))
        let updatedAnchor = PokemonHoverAnchor(language: .ko, store: nil) { _ in updated }
        hosting.rootView = AnyView(updatedAnchor.frame(width: 200, height: 40))
        hosting.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .seconds(2))
        let bubble = try XCTUnwrap(window.childWindows?.first)
        XCTAssertEqual((bubble.contentView as? NSHostingView<PokemonHoverCard>)?.rootView.info, updated)
        XCTAssertTrue(bubble.ignoresMouseEvents)
        XCTAssertTrue(screen.contains(bubble.frame))
        XCTAssertGreaterThan(bubble.frame.height, 140)
        XCTAssertLessThan(bubble.frame.maxX, frame.minX + 90)
        hosting.rootView = AnyView(anchor.frame(width: 200, height: 40))
        hosting.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual((bubble.contentView as? NSHostingView<PokemonHoverCard>)?.rootView.info, info)
        hosting.rootView = AnyView(EmptyView())
        hosting.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertTrue(window.childWindows?.isEmpty ?? true)
        XCTAssertFalse(bubble.isVisible)
    }
}
