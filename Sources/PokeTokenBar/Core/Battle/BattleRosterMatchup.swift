import Foundation

struct BattleRosterMatchup {
    enum Advantage { case strong, weak, neutral }
    let multiplier: Double?
    var advantage: Advantage {
        guard let multiplier else { return .neutral }
        return multiplier > 1 ? .strong : multiplier < 1 ? .weak : .neutral
    }

    private static let chart:[String:[String:Double]] = {
        let bundled=Bundle.main.resourceURL?.appendingPathComponent("BattleText/type-chart.json")
        let url=bundled.flatMap { FileManager.default.fileExists(atPath:$0.path) ? $0:nil }
            ?? AppResources.module.url(forResource:"type-chart",withExtension:"json",subdirectory:"BattleText")!
        return try! JSONDecoder().decode([String:[String:Double]].self,from:Data(contentsOf:url))
    }()

    static func evaluate(_ own: BattlePokemon, against opponent: BattleRosterMember) -> Self {
        evaluate(moves: own.moves, speciesID: own.speciesID, form: own.form, ivs: own.ivs,
                 against: BattleTextCatalog.shared.pokemonTypes(opponent.speciesID, form: opponent.form))
    }

    static func evaluate(moves: [String], speciesID: Int, form: PokemonForm?, ivs: [String: Int],
                         against types: [String]) -> Self {
        let catalog = BattleTextCatalog.shared
        let defenses = types.map { $0.lowercased() }
        let multipliers = moves.compactMap { move -> Double? in
            let key = BattleTextCatalog.key(move)
            let hiddenPower = key.hasPrefix("hiddenpower")
            guard let category = catalog.moves[hiddenPower ? "hiddenpower" : key]?.category,
                  category == "Physical" || category == "Special" else { return nil }
            if key == "struggle" { return 1 }
            let attack = hiddenPower ? hiddenPowerType(ivs) : catalog.moveType(move, speciesID: speciesID, form: form)
            guard let row = chart[attack] else { return nil }
            return defenses.reduce(1.0) { $0 * (row[$1] ?? 1) }
        }
        return Self(multiplier: multipliers.max())
    }

    private static func hiddenPowerType(_ ivs: [String: Int]) -> String {
        let types = ["fighting", "flying", "poison", "ground", "rock", "bug", "ghost", "steel",
                     "fire", "water", "grass", "electric", "psychic", "ice", "dragon", "dark"]
        let stats = ["hp", "atk", "def", "spe", "spa", "spd"]
        let bits = stats.enumerated().reduce(0) { result, stat in
            result + (((ivs[stat.element] ?? 31) & 1) << stat.offset)
        }
        return types[bits * 15 / 63]
    }
}
