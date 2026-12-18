import Foundation

enum FriendshipBattleEvent: String {
    case lineup
    case defeat

    var adjustment: Int { self == .lineup ? 5 : -10 }
    func receipt(for match: String) -> String { "\(match):\(rawValue)" }
}

extension BattlePokemon {
    func withLineupFriendship(_ current: Int?) -> Self {
        guard let current else { return self }
        var member = self
        member.friendship = min(PokemonProfile.maximumFriendship, current + FriendshipBattleEvent.lineup.adjustment)
        return member
    }
}

extension CompanionState {
    mutating func awardFriendshipCandy(_ earned: Bool?) {
        guard earned == true else { return }
        let key = ItemKind.rareCandy.rawValue
        inventory[key] = min(Int.max - 2, max(0, inventory[key, default: 0])) + 2
    }

    @discardableResult
    mutating func updateFriendship(
        for individualIDs: Set<String>, applying update: (inout PokemonProfile) -> Bool
    ) -> Bool {
        var remaining = individualIDs
        if var profile = active?.profile, remaining.remove(profile.instanceID) != nil {
            awardFriendshipCandy(update(&profile))
            active?.profile = profile
        }
        for index in dex.indices where !dex[index].isReleased {
            guard !remaining.isEmpty else { break }
            guard var profile = dex[index].profile, remaining.remove(dex[index].id) != nil else { continue }
            awardFriendshipCandy(update(&profile))
            dex[index].profile = profile
        }
        return remaining.count != individualIDs.count
    }

    mutating func recordFriendshipBattle(_ event: FriendshipBattleEvent, match: String, lineup: [String]) -> Bool {
        let receipt = event.receipt(for: match)
        guard friendshipBattleReceipts?.contains(receipt) != true,
              updateFriendship(for: Set(lineup), applying: { $0.adjustFriendship(by: event.adjustment) })
        else { return false }
        if friendshipBattleReceipts == nil { friendshipBattleReceipts = [] }
        friendshipBattleReceipts?.insert(receipt)
        return true
    }
}
