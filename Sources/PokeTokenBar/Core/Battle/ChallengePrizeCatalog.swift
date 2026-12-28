import Foundation

struct ChallengePrizeChoice: Codable, Equatable, Sendable {
    let speciesID: Int
    let isShiny: Bool
}

enum ChallengePrizeCatalog {
    private struct Species {
        let parentID: Int?
        let rarity: Rarity
    }

    private static let species: [Int: Species] = {
        guard let file = AppResources.module.url(forResource: "pokemon_species", withExtension: "csv",
                                                 subdirectory: "PokeRoguePlayer/original/physical"),
              let csv = try? String(contentsOf: file, encoding: .utf8) else { return [:] }
        let lines = csv.split(whereSeparator: \.isNewline)
        let header = lines.first?.split(separator: ",") ?? []
        guard let idColumn = header.firstIndex(of: "id"),
              let parentColumn = header.firstIndex(of: "evolves_from_species_id"),
              let rateColumn = header.firstIndex(of: "capture_rate"),
              let legendaryColumn = header.firstIndex(of: "is_legendary"),
              let mythicalColumn = header.firstIndex(of: "is_mythical") else { return [:] }
        let lastColumn = max(idColumn, parentColumn, rateColumn, legendaryColumn, mythicalColumn)
        var species: [Int: Species] = [:]
        for line in lines.dropFirst() {
            let columns = line.split(separator: ",", omittingEmptySubsequences: false)
            guard columns.indices.contains(lastColumn), let id = Int(columns[idColumn]),
                  PokemonAssets.animatedSpeciesIDs.contains(id),
                  let captureRate = Int(columns[rateColumn]) else { continue }
            species[id] = Species(parentID: Int(columns[parentColumn]),
                                  rarity: Rarity.from(captureRate: captureRate,
                                                      isLegendary: columns[legendaryColumn] == "1",
                                                      isMythical: columns[mythicalColumn] == "1"))
        }
        return species
    }()

    static let baseSpeciesIDs: [Int] = species.keys.filter(contains).sorted()

    private static let childrenByParent: [Int: [Int]] = {
        var children: [Int: [Int]] = [:]
        for id in species.keys.sorted() {
            if let parentID = species[id]?.parentID { children[parentID, default: []].append(id) }
        }
        return children
    }()

    static func contains(_ speciesID: Int) -> Bool {
        guard let entry = species[speciesID] else { return false }
        return entry.parentID == nil
    }

    static func line(for speciesID: Int) -> EvoLine? {
        guard contains(speciesID), let entry = species[speciesID] else { return nil }
        var names: [Int: [String: String]] = [:]
        func tree(at id: Int) -> EvoNode {
            names[id] = BattleTextCatalog.shared.species[String(id)]
            return EvoNode(speciesID: id, children: (childrenByParent[id] ?? []).map(tree(at:)))
        }
        let root = tree(at: speciesID)
        return EvoLine(baseID: speciesID, tree: root, rarity: entry.rarity, names: names)
    }
}
