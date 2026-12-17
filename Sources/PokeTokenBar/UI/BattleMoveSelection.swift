struct BattleMoveSelection {
    private var previousTurn: Int?
    private var movesByPokemon: [String: String] = [:]

    mutating func record(_ choices: [Int: BattleAction], in frame: BattleFrame) {
        guard !frame.slots.contains(where: \.mustSwitch) else { return }
        previousTurn = frame.turn
        movesByPokemon = [:]
        let active = frame.own.filter(\.active)
        for slot in frame.slots {
            guard active.indices.contains(slot.slot),
                  let choice = choices[slot.slot], choice.kind == "move",
                  let move = slot.moves.first(where: { $0.index == choice.index }) else { continue }
            movesByPokemon[active[slot.slot].id] = move.apiName ?? move.name
        }
    }

    func defaults(in frame: BattleFrame) -> [Int: BattleAction] {
        let active = frame.own.filter(\.active)
        var choices: [Int: BattleAction] = [:]
        for slot in frame.slots {
            if slot.canPass {
                choices[slot.slot] = .pass
                continue
            }
            guard previousTurn == frame.turn - 1, !frame.preview, !frame.waiting, !frame.ended,
                  !slot.mustSwitch, active.indices.contains(slot.slot),
                  let name = movesByPokemon[active[slot.slot].id],
                  let move = slot.moves.first(where: { ($0.apiName ?? $0.name) == name && !$0.disabled && $0.pp > 0 }),
                  !move.targetRequired || !move.targets.isEmpty else { continue }
            choices[slot.slot] = .init(kind: "move", index: move.index,
                                       target: move.targetRequired ? (move.targets.first?.location ?? 0) : 0)
        }
        return choices
    }
}
