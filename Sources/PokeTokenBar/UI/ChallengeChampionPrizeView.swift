import SwiftUI

@MainActor
struct ChallengeChampionPrizeView: View {
    let model: ChallengeUIModel
    let onClose: () -> Void
    @State private var search = ""
    private var language: AppLanguage { model.store.language }
    private var localization: L { model.store.l }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(localization.challengeChampionPrize, systemImage: "trophy.fill").font(.title2.bold())
            if model.championPrizeAlreadyGranted {
                Label(localization.challengeRewardDone, systemImage: "checkmark.seal.fill").foregroundStyle(.green)
                Spacer()
            } else {
                HStack(spacing: 16) {
                    Label(localization.challengeChampionCurrency, systemImage: "creditcard.fill")
                    Label("\(localization.itemName(.shinyMedicine)) ×\(ChallengeChampionReward.shinyDewCount)", systemImage: "drop.fill")
                }.font(.callout.weight(.semibold))
                Divider()
                Text(localization.challengeChampionPokemonHint).font(.callout).foregroundStyle(.secondary)
                HStack(alignment: .top, spacing: 16) {
                    speciesPicker
                    preview
                }
            }
            Divider()
            HStack {
                Button(localization.challengePrizeLater, action: onClose)
                Spacer()
                Button(model.championPrizeAlreadyGranted ? localization.challengeClose : localization.challengePrizeClaim) {
                    if model.claimChampionPrize() { onClose() }
                }
                .buttonStyle(.borderedProminent)
                .disabled(!model.canClaimChampionPrize)
                .accessibilityIdentifier("challenge-champion-prize-claim")
            }
        }.padding(20)
         .onAppear { model.configureChampionReward() }
    }

    private var speciesPicker: some View {
        let matcher = CompanionStore.DexSearchMatcher(search)
        let species = ChallengePrizeCatalog.baseSpeciesIDs.filter { matcher?.matchesPokemon(speciesID: $0) != false }
        return VStack(alignment: .leading, spacing: 10) {
            TextField(localization.dexSearchPlaceholder, text: $search)
                .accessibilityIdentifier("challenge-champion-prize-search")
            ScrollView {
                LazyVStack(spacing: 6) {
                    if species.isEmpty {
                        Text(localization.noSearchResults).font(.caption).foregroundStyle(.secondary)
                    }
                    ForEach(species, id: \.self) { speciesID in
                        let selected = model.championPrizeSpeciesID == speciesID
                        Button { model.championPrizeSpeciesID = speciesID } label: {
                            HStack(spacing: 10) {
                                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(selected ? Color.accentColor : Color.secondary)
                                Text("#\(speciesID)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                                    .frame(width: 42, alignment: .leading)
                                Text(BattleTextCatalog.shared.speciesName(speciesID, language: language))
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .padding(9)
                            .background(selected ? Color.accentColor.opacity(0.16) : Color.secondary.opacity(0.06),
                                        in: RoundedRectangle(cornerRadius: 8))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("challenge-champion-prize-species-\(speciesID)")
                    }
                }.reservesScrollerLane()
            }
        }.frame(maxWidth: .infinity)
    }

    private var preview: some View {
        VStack(spacing: 12) {
            Picker(localization.dexShinyLabel, selection: Bindable(model).championPrizeIsShiny) {
                Text(localization.dexNormalLabel).tag(false)
                Text(localization.dexShinyLabel).tag(true)
            }
            .pickerStyle(.segmented).labelsHidden()
            .accessibilityIdentifier("challenge-champion-prize-appearance")
            if let speciesID = model.championPrizeSpeciesID {
                SpriteView(speciesID: speciesID, size: 120, shiny: model.championPrizeIsShiny).frame(height: 142)
                Text(BattleTextCatalog.shared.speciesName(speciesID, language: language)).font(.headline)
                Text("\(localization.level) 1").font(.callout).foregroundStyle(.secondary)
            }
        }.frame(width: 180)
    }
}
