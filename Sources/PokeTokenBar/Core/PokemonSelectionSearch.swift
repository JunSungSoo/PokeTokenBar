import Foundation

protocol PokemonSelectionMember: Identifiable where ID == String {
    var speciesID: Int { get }
    var form: PokemonForm? { get }
}

extension BattleRosterMember: PokemonSelectionMember {}
extension BattlePokemon: PokemonSelectionMember {}

extension TradeItem: Identifiable {
    var id: String {
        switch self {
        case .dexEntry(let entry): entry.id
        case .activeMon(let active): active.profile?.instanceID ?? "active"
        }
    }
}

struct PokemonSelectionSearch {
    enum Sort: CaseIterable {
        case graduated, statsDescending, statsAscending, recentlyUsed
    }

    var query = ""
    var sort: Sort = .graduated

    private static let stats: [String: [String: Int]] = {
        guard let url = AppResources.module.url(forResource: "base-stats", withExtension: "json",
                                                subdirectory: "BattleText"),
              let data = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String: [String: Int]].self, from: data)) ?? [:]
    }()

    static func baseStats(_ speciesID: Int, form: PokemonForm?) -> [String: Int] {
        if let form, let values = stats["\(speciesID):\(form.rawValue)"] { return values }
        return stats[String(speciesID)] ?? [:]
    }

    static func baseStatTotal(_ speciesID: Int, form: PokemonForm?) -> Int {
        baseStats(speciesID, form: form).values.reduce(0, +)
    }

    func entries(_ entries: [DexEntry], in state: CompanionState) -> [DexEntry] {
        sorted(Self.entries(entries, query: query), in: state) { ($0.finalID, $0.form, $0.caughtAt) }
    }

    @MainActor
    func tradeOffers(in store: CompanionStore) -> [TradeItem] {
        var offers = Self.entries(store.tradeOfferableDexEntries, query: query).map(TradeItem.dexEntry)
        if let active = store.state.active,
           CompanionStore.DexSearchMatcher(query)?.matchesPokemon(speciesID: active.currentID) != false {
            offers.append(.activeMon(active))
        }
        return sorted(offers, in: store.state) { item in
            switch item {
            case .dexEntry(let entry): (entry.finalID, entry.form, entry.caughtAt)
            case .activeMon(let active): (active.currentID, active.form, nil)
            }
        }
    }

    func roster<Member: PokemonSelectionMember>(_ roster: [Member], in state: CompanionState) -> [Member] {
        let matches = Self.roster(roster, query: query, speciesID: \.speciesID)
        let dates = Dictionary(state.dex.map { ($0.id, $0.caughtAt ?? .distantPast) }, uniquingKeysWith: max)
        return sorted(matches, in: state) { ($0.speciesID, $0.form, dates[$0.id]) }
    }

    private func sorted<Member: Identifiable>(_ matches: [Member], in state: CompanionState,
        details: (Member) -> (speciesID: Int, form: PokemonForm?, graduation: Date?)
    ) -> [Member] where Member.ID == String {
        var ranks: [String: Int] = [:]
        if sort == .recentlyUsed {
            for (index, id) in state.recentPokemonIDs.enumerated() { ranks[id] = index }
        }
        let ranked = matches.map { member in
            let info = details(member)
            let rank: Int
            switch sort {
            case .graduated: rank = 0
            case .recentlyUsed: rank = ranks[member.id] ?? .max
            case .statsDescending, .statsAscending:
                let total = Self.baseStatTotal(info.speciesID, form: info.form)
                rank = total == 0 ? .max : (sort == .statsDescending ? -total : total)
            }
            return (member: member, rank: rank, graduation: info.graduation ?? .distantPast)
        }
        return ranked.sorted { first, second in
            if first.rank != second.rank { return first.rank < second.rank }
            return first.graduation > second.graduation
        }.map(\.member)
    }

    static func entries(_ entries: [DexEntry], query: String) -> [DexEntry] {
        guard let matcher = CompanionStore.DexSearchMatcher(query) else { return entries }
        return entries.filter { entry in
            let names = entry.names?[entry.finalID].map { Array($0.values) } ?? []
            return matcher.matchesPokemon(speciesID: entry.finalID, names: names)
        }
    }

    static func roster<Member>(_ roster: [Member], query: String, speciesID: KeyPath<Member, Int>) -> [Member] {
        guard let matcher = CompanionStore.DexSearchMatcher(query) else { return roster }
        return roster.filter { matcher.matchesPokemon(speciesID: $0[keyPath: speciesID]) }
    }
}
