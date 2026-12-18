enum PokemonSelectionSearch {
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
