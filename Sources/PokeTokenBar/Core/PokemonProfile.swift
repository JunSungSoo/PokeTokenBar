import Foundation

/// Immutable PokéAPI combat metadata for one default Pokémon form.
/// This is cached separately from the user's save; only rolled individual values live in `PokemonProfile`.
struct PokemonDetails: Codable, Sendable, Equatable {
    let speciesID: Int
    let name: String
    let height: Int                 // PokéAPI decimetres
    let weight: Int                 // PokéAPI hectograms
    let baseExperience: Int?
    let genderRate: Int             // female eighths; -1 = genderless
    let types: [String]
    let baseStats: [String: Int]
    let abilities: [PokemonAbilityOption]
    let moves: [PokemonMoveOption]

    var baseStatTotal: Int { baseStats.values.reduce(0, +) }

    /// Arceus forms share stats, battle abilities and the BW2 learnset; only their type differs.
    /// Project for presentation rather than changing the species cache or the saved individual.
    func displayed(form: PokemonForm?) -> PokemonDetails {
        guard speciesID == 493 else { return self }
        return PokemonDetails(speciesID: speciesID, name: name, height: height, weight: weight,
            baseExperience: baseExperience, genderRate: genderRate,
            types: BattleTextCatalog.shared.pokemonTypes(speciesID, form: form),
            baseStats: baseStats, abilities: PokemonLoadout.abilityOptions(details: self,
                form: PokemonForm.resolved(speciesID: speciesID, form: form)), moves: moves)
    }

    /// Invariant: hatchable species are capped at Gen V by animated-sprite availability.
    /// Keep this learnset selection in sync if that species bound is ever raised.
    static let preferredVersionGroup = "black-2-white-2"

    func levelUpMoves(through level: Int) -> [PokemonKnownMove] {
        var bestByName: [String: Int] = [:]
        for move in moves {
            let matching = move.learnMethods.filter {
                $0.method == "level-up" && $0.level <= level
            }
            guard let learnedAt = matching.map(\.level).min() else { continue }
            bestByName[move.name] = min(bestByName[move.name] ?? learnedAt, learnedAt)
        }
        return bestByName.map { PokemonKnownMove(name: $0.key, learnedAtLevel: $0.value) }
            .sorted {
                if $0.learnedAtLevel != $1.learnedAtLevel { return $0.learnedAtLevel < $1.learnedAtLevel }
                return $0.name < $1.name
            }
    }
}

struct PokemonAbilityOption: Codable, Sendable, Equatable {
    let name: String
    let slot: Int
    let isHidden: Bool
}

struct PokemonMoveOption: Codable, Sendable, Equatable, Identifiable {
    var id: String { name }
    let name: String
    let learnMethods: [PokemonMoveLearnMethod]
}

struct PokemonMoveLearnMethod: Codable, Sendable, Equatable {
    let method: String
    let level: Int
}

enum PokemonGender: String, Codable, Sendable, CaseIterable {
    case male
    case female
    case genderless
}

struct PokemonIVs: Codable, Sendable, Equatable {
    var hp: Int
    var attack: Int
    var defense: Int
    var specialAttack: Int
    var specialDefense: Int
    var speed: Int

    subscript(stat: String) -> Int {
        switch stat {
        case "hp": return hp
        case "attack": return attack
        case "defense": return defense
        case "special-attack": return specialAttack
        case "special-defense": return specialDefense
        case "speed": return speed
        default: return 0
        }
    }
}

struct PokemonKnownMove: Codable, Sendable, Equatable, Identifiable {
    var id: String { name }
    let name: String
    let learnedAtLevel: Int
}

/// Values that make one caught Pokémon distinct from another.
/// `seed` keeps deferred/offline enrichment deterministic; explicit results are persisted once resolved.
struct PokemonProfile: Codable, Sendable, Equatable {
    var instanceID: String
    var seed: UInt64
    var gender: PokemonGender?
    var ivs: PokemonIVs
    var abilitySlot: Int?
    var abilityName: String?
    var abilityIsHidden: Bool
    var level: Int
    /// Earned growth in standard-balance units, independent of difficulty and repeat boosts.
    var growthTokens: Int
    var moves: [PokemonKnownMove]
    var hasCustomMoves: Bool? = nil
    var hasCustomAbility: Bool? = nil
    /// Resolution identity separates a metadata refresh from evolution/form changes.
    var loadoutSpeciesID: Int? = nil
    var loadoutForm: PokemonForm? = nil
    var automaticMovesLevel: Int? = nil
    var friendship: Int? = nil
    var friendshipGrowthCredit: Int? = nil
    var friendshipCandyRewardClaimed: Bool? = nil
    var floatingFriendshipSeconds: TimeInterval? = nil
    var startsAtLevelOne: Bool? = nil

    static let startingFriendship = 70
    static let maximumFriendship = 255
    private static let graduationFriendshipGain = 80

    var effectiveFriendship: Int {
        min(Self.maximumFriendship, max(0, friendship ?? Self.maximumFriendship))
    }

    @discardableResult
    mutating func adjustFriendship(by delta: Int) -> Bool {
        let previous = effectiveFriendship
        let next = min(Self.maximumFriendship, max(0, previous + delta))
        friendship = next
        let earned = previous < Self.maximumFriendship && next == Self.maximumFriendship
            && friendshipCandyRewardClaimed != true
        if previous == Self.maximumFriendship || earned { friendshipCandyRewardClaimed = true }
        return earned
    }

    mutating func addFloatingFriendshipTime(_ seconds: TimeInterval) -> Bool {
        let total = (floatingFriendshipSeconds ?? 0) + seconds
        let hours = (total / 3600).rounded(.down)
        floatingFriendshipSeconds = total.truncatingRemainder(dividingBy: 3600)
        return hours > 0 && adjustFriendship(by: Int(min(hours, 26)) * 10)
    }

    static func generate(seed: UInt64, growthTokens: Int = 0,
                         instanceID: String = UUID().uuidString, startsAtLevelOne: Bool = false) -> PokemonProfile {
        var random = ProfileRNG(seed: seed)
        let ivs = PokemonIVs(
            hp: Int(random.next() % 32),
            attack: Int(random.next() % 32),
            defense: Int(random.next() % 32),
            specialAttack: Int(random.next() % 32),
            specialDefense: Int(random.next() % 32),
            speed: Int(random.next() % 32))
        return PokemonProfile(
            instanceID: instanceID,
            seed: seed,
            gender: nil,
            ivs: ivs,
            abilitySlot: nil,
            abilityName: nil,
            abilityIsHidden: false,
            level: startsAtLevelOne ? 1 : 5,
            growthTokens: max(0, growthTokens),
            moves: [], startsAtLevelOne: startsAtLevelOne ? true : nil)
    }

    /// Ditto's disguise is a different species identity, not an evolution. Keep the individual
    /// values, but reroll every species-dependent field once Ditto's own metadata is available.
    mutating func rebaseForSpeciesIdentity(from oldRarity: Rarity, to rarity: Rarity) {
        let fraction = min(1, Double(max(0, growthTokens)) / Double(PokemonBalance.graduationTotal(oldRarity)))
        let rebasedGrowth = Int((fraction * Double(PokemonBalance.graduationTotal(rarity))).rounded(.down))
        gender = nil
        abilitySlot = nil
        abilityName = nil
        abilityIsHidden = false
        moves = []
        hasCustomMoves = nil
        hasCustomAbility = nil
        loadoutSpeciesID = nil; loadoutForm = nil; automaticMovesLevel = nil
        if friendship != nil, friendshipGrowthCredit == nil {
            friendshipGrowthCredit = Self.friendshipGrowthCredit(for: fraction)
        }
        growthTokens = rebasedGrowth
        advanceGrowth(to: rebasedGrowth, rarity: rarity)
    }

    mutating func enrich(with details: PokemonDetails, form: PokemonForm? = nil) {
        let resolvedForm = PokemonForm.resolved(speciesID: details.speciesID, form: form)
        let changedSpecies = loadoutSpeciesID.map { $0 != details.speciesID || loadoutForm != resolvedForm } ?? false
        var random = ProfileRNG(seed: seed ^ 0xA11B_1E5D_9EED)
        if gender == nil {
            if details.genderRate < 0 {
                gender = .genderless
            } else {
                gender = Int(random.next() % 8) < details.genderRate ? .female : .male
            }
        }

        let normal = details.abilities.filter { !$0.isHidden }.sorted { $0.slot < $1.slot }
        let hidden = details.abilities.filter(\.isHidden).sorted { $0.slot < $1.slot }
        if abilitySlot == nil {
            // Hidden abilities are deliberately rare; regular slots are otherwise evenly selected.
            if !hidden.isEmpty, random.next() % 128 == 0 {
                abilitySlot = hidden[Int(random.next() % UInt64(hidden.count))].slot
                abilityIsHidden = true
            } else if !normal.isEmpty {
                abilitySlot = normal[Int(random.next() % UInt64(normal.count))].slot
                abilityIsHidden = false
            } else if let fallback = details.abilities.sorted(by: { $0.slot < $1.slot }).first {
                abilitySlot = fallback.slot
                abilityIsHidden = fallback.isHidden
            }
        }
        let chosen = details.abilities.first { $0.slot == abilitySlot && $0.isHidden == abilityIsHidden }
            ?? details.abilities.first { $0.slot == abilitySlot }
            ?? normal.first
            ?? hidden.first
        if hasCustomAbility == true {
            let legal = PokemonLoadout.abilityOptions(details: details, form: form)
            if !legal.contains(where: { BattleTextCatalog.key($0.name) == BattleTextCatalog.key(abilityName ?? "") }),
               let replacement = legal.first(where: { $0.slot == abilitySlot && $0.isHidden == abilityIsHidden })
                    ?? legal.first(where: { !$0.isHidden }) ?? legal.first {
                abilityName = replacement.name
                abilitySlot = replacement.slot
                abilityIsHidden = replacement.isHidden
            }
        } else if abilityName == nil || changedSpecies {
            abilityName = chosen?.name
            if let chosen { abilitySlot = chosen.slot; abilityIsHidden = chosen.isHidden }
        }

        // Modern API defaults can differ from BW2 (e.g. Gengar's Cursed Body).
        // Repair only a real API ability; arbitrary incompatible saved names still fail validation.
        let historicalAbilities = PokemonLoadout.abilityOptions(details: details, form: form)
        if let name = abilityName,
           details.abilities.contains(where: { BattleTextCatalog.key($0.name) == BattleTextCatalog.key(name) }),
           !historicalAbilities.contains(where: { BattleTextCatalog.key($0.name) == BattleTextCatalog.key(name) }),
           let replacement = historicalAbilities.first(where: { $0.slot == abilitySlot && $0.isHidden == abilityIsHidden })
                ?? historicalAbilities.first(where: { !$0.isHidden }) ?? historicalAbilities.first {
            abilityName = replacement.name
            abilitySlot = replacement.slot
            abilityIsHidden = replacement.isHidden
        }

        // Automatic moveset: the four most recently learned legal level-up moves.
        if hasCustomMoves != true && (moves.isEmpty || changedSpecies || automaticMovesLevel.map { $0 != level } == true) {
            moves = Array(details.levelUpMoves(through: level).suffix(4))
        }
        loadoutSpeciesID = details.speciesID
        loadoutForm = resolvedForm
        automaticMovesLevel = level
    }

    mutating func applyGrowth(_ delta: Int, rarity: Rarity) {
        advanceGrowth(to: growthTokens + max(0, delta), rarity: rarity)
    }

    /// Difficulty changes and imports cannot undo an already-earned level.
    @discardableResult
    mutating func advanceGrowth(to candidate: Int, rarity: Rarity) -> Bool {
        let total = max(1, PokemonBalance.graduationTotal(rarity))
        let previousCredit = friendshipGrowthCredit ?? Self.friendshipGrowthCredit(for: Double(growthTokens) / Double(total))
        growthTokens = min(SaveTransfer.maxTokenValue, max(growthTokens, max(0, candidate)))
        let progress = min(1, Double(growthTokens) / Double(total))
        let startingLevel = startsAtLevelOne == true ? 1 : 5
        let earnedLevel = startingLevel + Int((progress * Double(100 - startingLevel)).rounded(.down))
        level = min(100, max(level, earnedLevel))
        guard friendship != nil else { return false }
        let credit = max(previousCredit, Self.friendshipGrowthCredit(for: progress))
        friendshipGrowthCredit = credit
        return credit > previousCredit && adjustFriendship(by: credit - previousCredit)
    }

    private static func friendshipGrowthCredit(for progress: Double) -> Int {
        Int((min(1, max(0, progress)) * Double(graduationFriendshipGain)).rounded(.down))
    }

    mutating func sanitize() {
        if friendship != nil { friendship = effectiveFriendship }
        if let credit = friendshipGrowthCredit {
            friendshipGrowthCredit = min(Self.graduationFriendshipGain, max(0, credit))
        }
        if let seconds = floatingFriendshipSeconds, !(0..<3600).contains(seconds) {
            floatingFriendshipSeconds = nil
        }
        level = min(100, max(startsAtLevelOne == true ? 1 : 5, level))
        growthTokens = min(SaveTransfer.maxTokenValue, max(0, growthTokens))
        ivs.hp = min(31, max(0, ivs.hp))
        ivs.attack = min(31, max(0, ivs.attack))
        ivs.defense = min(31, max(0, ivs.defense))
        ivs.specialAttack = min(31, max(0, ivs.specialAttack))
        ivs.specialDefense = min(31, max(0, ivs.specialDefense))
        ivs.speed = min(31, max(0, ivs.speed))
        moves = Array(moves.prefix(4)).map {
            PokemonKnownMove(name: String($0.name.prefix(80)), learnedAtLevel: min(100, max(0, $0.learnedAtLevel)))
        }
        if instanceID.isEmpty { instanceID = UUID().uuidString }
    }
}

/// Show each IV value as a one-based rank (1–32); battle math stays unchanged.
enum PokemonStatGrade {
    static func rank(iv:Int)->Int {min(31,max(0,iv))+1}
    static func label(iv:Int)->String {"★(\(rank(iv:iv)))"}
}

struct PokemonComputedStat: Identifiable, Sendable, Equatable {
    var id: String { name }
    let name: String
    let base: Int
    let iv: Int
    let value: Int
}

enum PokemonStatCalculator {
    static let order = ["hp", "attack", "defense", "special-attack", "special-defense", "speed"]
    /// 본가 규칙: 껍질몬은 레벨·개체값과 무관하게 HP 가 항상 1.
    static let shedinjaSpeciesID = 292

    static func displayScaleMaximum(for values: [Int]) -> Int {
        let highest = max(300, values.max() ?? 300)
        let remainder = highest % 100
        return remainder == 0 ? highest : highest + (100 - remainder)
    }

    static func stats(details: PokemonDetails, profile: PokemonProfile,
                      nature: PokemonNature?) -> [PokemonComputedStat] {
        stats(baseStats:details.baseStats,speciesID:details.speciesID,profile:profile,nature:nature)
    }

    static func stats(baseStats:[String:Int], speciesID:Int, profile:PokemonProfile,
                      nature:PokemonNature?) -> [PokemonComputedStat] {
        order.compactMap { name in
            guard let base = baseStats[name] else { return nil }
            let iv = profile.ivs[name]
            let level = profile.level
            let value: Int
            if name == "hp" {
                value = speciesID == shedinjaSpeciesID ? 1 : ((2 * base + iv) * level) / 100 + level + 10
            } else {
                let neutral = ((2 * base + iv) * level) / 100 + 5
                value = Int((Double(neutral) * (nature?.modifier(for: name) ?? 1)).rounded(.down))
            }
            return PokemonComputedStat(name: name, base: base, iv: iv, value: value)
        }
    }
}

extension PokemonNature {
    /// Main-series nature modifiers. Neutral natures return 1.0 for every stat.
    func modifier(for stat: String) -> Double {
        let pair: (up: String, down: String)?
        switch self {
        case .lonely:  pair = ("attack", "defense")
        case .brave:   pair = ("attack", "speed")
        case .adamant: pair = ("attack", "special-attack")
        case .naughty: pair = ("attack", "special-defense")
        case .bold:    pair = ("defense", "attack")
        case .relaxed: pair = ("defense", "speed")
        case .impish:  pair = ("defense", "special-attack")
        case .lax:     pair = ("defense", "special-defense")
        case .timid:   pair = ("speed", "attack")
        case .hasty:   pair = ("speed", "defense")
        case .jolly:   pair = ("speed", "special-attack")
        case .naive:   pair = ("speed", "special-defense")
        case .modest:  pair = ("special-attack", "attack")
        case .mild:    pair = ("special-attack", "defense")
        case .quiet:   pair = ("special-attack", "speed")
        case .rash:    pair = ("special-attack", "special-defense")
        case .calm:    pair = ("special-defense", "attack")
        case .gentle:  pair = ("special-defense", "defense")
        case .sassy:   pair = ("special-defense", "speed")
        case .careful: pair = ("special-defense", "special-attack")
        case .hardy, .docile, .serious, .bashful, .quirky: pair = nil
        }
        guard let pair else { return 1 }
        if stat == pair.up { return 1.1 }
        if stat == pair.down { return 0.9 }
        return 1
    }
}

private struct ProfileRNG: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}

enum PokemonProfileMigration {
    /// Stable across processes (unlike Swift's randomized `Hasher`).
    static func seed(_ text: String) -> UInt64 {
        text.utf8.reduce(0xcbf2_9ce4_8422_2325) { hash, byte in
            (hash ^ UInt64(byte)) &* 0x0000_0100_0000_01B3
        }
    }
}
