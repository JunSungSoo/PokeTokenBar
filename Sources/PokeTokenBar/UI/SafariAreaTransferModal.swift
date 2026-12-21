import SwiftUI

/// Next-area picker shown after an area's tenth encounter, each area shown with its representative Pokémon.
@MainActor
struct SafariAreaTransferModal: View {
    let options: [SafariArea]
    let selectableAreas: [SafariArea]
    let catalog: SafariCatalog?
    let language: AppLanguage
    let confirm: (SafariArea) -> Void
    /// The overlay covers the window's own Finish button, which must stay reachable.
    let finish: () -> Void
    @State private var selected: SafariArea?
    private var l: L { L(language) }
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)
    var body: some View {
        ZStack {
            Color.black.opacity(0.35).contentShape(Rectangle()).onTapGesture { }
            VStack(spacing: 12) {
                Text(l.safariTravelTitle).font(.headline)
                Text(l.safariAreaFinishedMessage).multilineTextAlignment(.center)
                Text(l.safariTravelChooseMessage).multilineTextAlignment(.center)
                HStack(alignment: .top, spacing: 12) {
                    areaGrid
                    SafariFeaturedPokemonPanel(area: selected, catalog: catalog, language: language)
                }
                HStack(spacing: 12) {
                    SafariFinishButton(title: l.quit, enabled: true, identifier: "safari-picker-finish", action: finish).fixedSize()
                    SafariFinishButton(title: l.safariTravelButton, enabled: selected != nil, identifier: "safari-travel-confirm") {
                        if let selected { confirm(selected) }
                    }.fixedSize()
                }
            }
            .padding(20).frame(width: 620)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
            .shadow(radius: 16)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("safari-area-transfer")
        }
    }

    private var areaGrid: some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(options, id: \.self) { area in
                let locked = !selectableAreas.contains(area)
                VStack(spacing: 4) {
                    if let representative = catalog?.representative(in: area) {
                        SpriteView(speciesID: representative.id, size: 52, animated: true)
                        Text(BattleTextCatalog.shared.speciesName(representative.id, language: language))
                            .font(.caption2).lineLimit(1)
                    }
                    // Long area names wrap here; the native button keeps a short label so cards never overlap.
                    Text(l.safariArea(area)).font(.callout.weight(.semibold)).multilineTextAlignment(.center)
                        .lineLimit(2).minimumScaleFactor(0.75).frame(maxWidth: .infinity, minHeight: 34)
                    SafariFinishButton(title: l.safariTravelSelect, enabled: !locked,
                        identifier: "safari-travel-option-" + area.rawValue) { selected = area }.fixedSize()
                }
                .padding(6).frame(maxWidth: .infinity)
                .background(selected == area ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.06),
                            in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(selected == area ? Color.accentColor : Color.clear, lineWidth: 2))
                .contentShape(Rectangle())
                .onTapGesture { selected = area }
                .safariAreaLock(locked, message: l.safariFinalAreaOnly)
            }
        }
    }
}

extension View {
    func safariAreaLock(_ locked: Bool, message: String) -> some View {
        self.disabled(locked)
            .allowsHitTesting(!locked)
            .overlay {
                if locked {
                    RoundedRectangle(cornerRadius: 8).fill(.black.opacity(0.73))
                        .overlay {
                            Text(message)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white)
                                .multilineTextAlignment(.center)
                                .padding(5)
                        }
                        .allowsHitTesting(false)
                }
            }
    }
}

@MainActor
struct SafariFeaturedPokemonPanel: View {
    let area: SafariArea?
    let catalog: SafariCatalog?
    let language: AppLanguage

    var body: some View {
        let localization = L(language)
        VStack(alignment: .leading, spacing: 8) {
            Text(localization.safariFeaturedPokemon).font(.headline)
            if let area, let catalog {
                HStack(alignment: .firstTextBaseline) {
                    Text(localization.safariArea(area)).fontWeight(.semibold)
                    Spacer(minLength: 4)
                    Text(localization.safariBaseStatTotal)
                }
                .font(.caption).foregroundStyle(.secondary).reservesScrollerLane()
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(catalog.featuredSpecies(in: area)) { species in
                            HStack(spacing: 6) {
                                SpriteView(speciesID: species.id, size: 32, animated: false)
                                    .accessibilityHidden(true)
                                Text(BattleTextCatalog.shared.speciesName(species.id, language: language)).lineLimit(2)
                                Spacer(minLength: 2)
                                Text(species.bst.formatted()).monospacedDigit().foregroundStyle(.secondary)
                            }
                            .font(.callout)
                            .accessibilityElement(children: .combine)
                        }
                    }.reservesScrollerLane()
                }
                .id(area)
                .frame(maxHeight: 312)
            }
        }
        .padding(10)
        .frame(width: 202, alignment: .topLeading)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("safari-featured-pokemon")
    }
}
