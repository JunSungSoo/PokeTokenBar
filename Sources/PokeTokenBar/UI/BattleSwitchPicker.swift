import SwiftUI

struct BattleSwitchOption {
    let pokemon: BattleCombatant
    let moves: [String]
    let matchups: [BattleRosterMatchup]

    init(pokemon: BattleCombatant, registered: BattlePokemon?, opponents: [BattleCombatant]) {
        self.pokemon = pokemon
        let moves = pokemon.moveIDs ?? registered?.moves ?? []
        self.moves = moves
        matchups = opponents.map { opponent in
            guard opponent.active, !opponent.fainted else { return BattleRosterMatchup(multiplier: nil) }
            let types = opponent.visibleTypes
                ?? BattleHeldItems.mega(speciesID: opponent.speciesID, form: opponent.form)?.types
                ?? BattleTextCatalog.shared.pokemonTypes(opponent.speciesID, form: opponent.form)
            return BattleRosterMatchup.evaluate(moves: moves, speciesID: pokemon.speciesID, form: pokemon.form,
                                                ivs: registered?.ivs ?? [:], against: types)
        }
    }

    func itemName(_ language: AppLanguage) -> String {
        L(language).battleCurrentItem(pokemon.item)
    }

    static func action(for id: String, in party: [BattleCombatant], slot: BattleSlot,
                       choices: [Int: BattleAction]) -> BattleAction? {
        guard !slot.canPass, !slot.trapped || slot.mustSwitch,
              let index = party.firstIndex(where: { $0.id == id }),
              !party[index].active, !party[index].fainted,
              !choices.contains(where: { otherSlot, action in
                  otherSlot != slot.slot && action.kind == "switch" && action.index == index + 1
              }) else { return nil }
        return BattleAction(kind: "switch", index: index + 1, target: 0)
    }
}

struct BattleSwitchPicker: View {
    let party: [BattleCombatant]
    let opponents: [BattleCombatant]
    let registeredTeam: [BattlePokemon]
    let slot: BattleSlot
    let choices: [Int: BattleAction]
    let language: AppLanguage
    let onSelect: (String) -> Void
    let onCancel: () -> Void

    private var localization: L { L(language) }
    private var catalog: BattleTextCatalog { .shared }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Label(localization.battleSwitch, systemImage: "arrow.left.arrow.right")
                    .font(.title3.bold())
                if let active = party.filter(\.active).dropFirst(slot.slot).first {
                    Text(name(active)).foregroundStyle(.secondary)
                }
                Spacer()
                Button(localization.cancel, action: onCancel).keyboardShortcut(.cancelAction)
            }
            if !opponents.isEmpty {
                HStack(spacing: 14) {
                    ForEach(Array(opponents.enumerated()), id: \.element.id) { index, target in
                        HStack(spacing: 5) {
                            if opponents.count > 1 {
                                Image(systemName: index == 0 ? "arrow.left" : "arrow.right")
                            }
                            Text(name(target)).fontWeight(.semibold)
                            Text(target.fainted ? localization.battleEvent("faint") : typeNames(target))
                                .foregroundStyle(.secondary)
                        }.frame(maxWidth: .infinity)
                    }
                }.font(.callout).padding(.vertical, 8)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
            }
            Grid(horizontalSpacing: 10, verticalSpacing: 10) {
                ForEach(0..<(party.count + 1) / 2, id: \.self) { row in
                    GridRow {
                        ForEach(0..<2, id: \.self) { column in
                            let index = 2 * row + column
                            if party.indices.contains(index) {
                                card(party[index])
                            } else {
                                Color.clear.gridCellUnsizedAxes([.vertical, .horizontal])
                            }
                        }
                    }
                }
            }
        }
        .padding(16).frame(width: 620)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func name(_ pokemon: BattleCombatant) -> String {
        pokemon.mega == true ? catalog.pokemonName(pokemon.name, language: language)
                             : catalog.speciesName(pokemon.speciesID, language: language)
    }

    private func typeNames(_ pokemon: BattleCombatant) -> String {
        guard let types = pokemon.visibleTypes else {
            return catalog.speciesTypeNames(pokemon.speciesID, form: pokemon.form, language: language)
        }
        return types.map { catalog.typeName($0, language: language) }.joined(separator: " / ")
    }

    private func card(_ pokemon: BattleCombatant) -> some View {
        let registered = registeredTeam.first { $0.id == pokemon.id }
        let option = BattleSwitchOption(pokemon: pokemon, registered: registered, opponents: opponents)
        let action = BattleSwitchOption.action(for: pokemon.id, in: party, slot: slot, choices: choices)
        let selected = action != nil && choices[slot.slot] == action
        let moveNames = option.moves.map { catalog.moveName($0, language: language) }
        let hints = zip(opponents, option.matchups).compactMap { target, matchup -> String? in
            guard target.active, !target.fainted else { return nil }
            return name(target) + " · " + localization.battleAttackMatchup(matchup)
        }
        return Button { onSelect(pokemon.id) } label: {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 10) {
                    SpriteView(speciesID: pokemon.speciesID, size: 46, shiny: pokemon.shiny, form: pokemon.form)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(name(pokemon)).font(.headline)
                            if !pokemon.status.isEmpty && !pokemon.fainted {
                                Text(localization.battleStatus(pokemon.status)).foregroundStyle(.orange)
                            }
                            Spacer(minLength: 2)
                            if pokemon.fainted {
                                Text(localization.battleEvent("faint"))
                            } else if pokemon.active {
                                Text(localization.battleInPlay)
                            } else if action == nil || selected {
                                Label(localization.battleSelected, systemImage: "checkmark.circle.fill")
                                    .foregroundStyle(Color.accentColor)
                            }
                        }.font(.caption).lineLimit(1).minimumScaleFactor(0.75)
                        HStack(spacing: 8) {
                            let fraction = min(1, max(0, CGFloat(pokemon.hp) / CGFloat(max(1, pokemon.maxHP))))
                            Capsule().fill(.quaternary).frame(height: 6)
                                .overlay(alignment: .leading) {
                                    GeometryReader { geometry in
                                        Capsule().fill(fraction <= 0.25 ? Color.red : fraction <= 0.5 ? .orange : .green)
                                            .frame(width: geometry.size.width * fraction)
                                    }
                                }
                            Text("HP \(pokemon.hp)/\(pokemon.maxHP)").monospacedDigit().font(.caption)
                        }
                        Label(option.itemName(language), systemImage: "bag").font(.caption).foregroundStyle(.secondary)
                    }
                }
                Divider()
                Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 4) {
                    ForEach(0..<2, id: \.self) { row in
                        GridRow {
                            ForEach(0..<2, id: \.self) { column in
                                let index = 2 * row + column
                                Text(moveNames.indices.contains(index) ? moveNames[index] : "—")
                                    .foregroundStyle(moveNames.indices.contains(index) ? .primary : .tertiary)
                                    .lineLimit(1).minimumScaleFactor(0.75)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                }.font(.callout)
            }
            .padding(11).frame(maxWidth: .infinity)
            .background(selected ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.045),
                        in: RoundedRectangle(cornerRadius: 10))
            .overlay { BattleSwitchBorder(matchups: option.matchups) }
            .opacity(pokemon.fainted ? 0.8 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(action == nil)
        .accessibilityIdentifier("battle-switch-target-" + pokemon.id)
        .accessibilityLabel(localization.battleSwitchSummary(pokemon))
        .accessibilityValue((moveNames + hints).joined(separator: " · "))
        .help(hints.joined(separator: "\n"))
    }
}

struct BattleSwitchBorder: View {
    let matchups: [BattleRosterMatchup]

    var body: some View {
        let left = matchups.first?.borderColor ?? .clear
        let right = matchups.last?.borderColor ?? .clear
        RoundedRectangle(cornerRadius: 10).strokeBorder(
            LinearGradient(stops: [.init(color: left, location: 0.5), .init(color: right, location: 0.5)],
                           startPoint: .leading, endPoint: .trailing), lineWidth: 2)
    }
}
