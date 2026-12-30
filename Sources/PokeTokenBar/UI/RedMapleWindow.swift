import AppKit
import SwiftUI

/// A standalone window survives dismissal of the transient menu-bar popover.
@MainActor
final class PokemonItemWindowController: NSObject, NSWindowDelegate {
    static let shared=PokemonItemWindowController()
    private var windows: [ItemKind: NSWindow] = [:]

    func show(store: CompanionStore, kind: ItemKind) {
        if let window = windows[kind] {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: PokemonItemSelectionView.minimumWidth(for: kind), height: 560),
            styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = store.l.itemName(kind)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentViewController = NSHostingController(rootView: PokemonItemSelectionView(store: store, kind: kind))
        windows[kind] = window
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow,
              let kind = windows.first(where: { $0.value === window })?.key else { return }
        windows.removeValue(forKey: kind)
    }
}

@MainActor
struct PokemonItemSelectionView:View {
    let store:CompanionStore
    let kind: ItemKind
    @State private var searchFilter = PokemonSelectionSearch()
    @State private var selectedID: String?
    @State private var result: Bool?

    static func minimumWidth(for kind: ItemKind) -> CGFloat { kind == .shinyMedicine ? 680 : 500 }

    private var isShinyMedicine: Bool { kind == .shinyMedicine }
    private var targets: [DexEntry] { isShinyMedicine ? store.shinyMedicineTargets : store.redMapleTargets }
    private var accessibilityPrefix: String { isShinyMedicine ? "shiny-medicine" : "red-maple" }
    var body:some View {
        let targets = targets
        let visibleTargets = searchFilter.entries(targets, in: store.state)
        let selection = visibleTargets.first { $0.id == selectedID }
        VStack(alignment:.leading,spacing:12) {
            HStack(spacing:10) {
                ItemIconView(kind: kind)
                VStack(alignment:.leading,spacing:4) {
                    Text(isShinyMedicine ? store.l.shinyMedicineChoose : store.l.redMapleChoose).font(.headline)
                    if !isShinyMedicine {
                        Text(store.l.redMapleHint).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Text("×\(store.itemCount(kind))").monospacedDigit()
            }
            HStack(alignment: .top, spacing: 12) {
                if isShinyMedicine {
                    shinyPreview(selection)
                }
                targetPicker(visibleTargets, hasTargets: !targets.isEmpty)
            }
            Divider()
            HStack {
                if let result {
                    Text(result ? (isShinyMedicine ? store.l.shinyMedicineApplied : store.l.redMapleApplied) : store.l.itemUseFailed)
                        .font(.caption).foregroundStyle(result ? .green : .red)
                }
                Spacer()
                Button(store.l.useItem) {
                    guard let selection else { return }
                    result = isShinyMedicine ? store.useShinyMedicine(entryID: selection.id) : store.useRedMaple(entryID: selection.id)
                }
                .buttonStyle(.borderedProminent)
                .disabled(store.itemCount(kind) == 0 || selection == nil)
                .accessibilityIdentifier(accessibilityPrefix + "-apply")
            }
        }.padding(16).frame(minWidth: Self.minimumWidth(for: kind), minHeight: 560)
    }

    private func targetPicker(_ visibleTargets: [DexEntry], hasTargets: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            PokemonSearchField(language: store.language, filter: $searchFilter)
            ScrollView {
                LazyVStack(spacing:8) {
                    if !hasTargets { Text(isShinyMedicine ? store.l.useNeedsPokemon : store.l.redMapleEmpty).padding() }
                    if hasTargets && visibleTargets.isEmpty {
                        Text(store.l.noSearchResults).font(.caption).foregroundStyle(.secondary).padding()
                    }
                    ForEach(visibleTargets) { entry in
                        Button {
                            selectedID = entry.id
                            result = nil
                        } label: {
                            HStack(spacing:10) {
                                SpriteView(speciesID:entry.finalID,size:52,animated:true,shiny:entry.isShiny,form:entry.form)
                                VStack(alignment:.leading,spacing:5) {
                                    Text(BattleTextCatalog.shared.speciesName(entry.finalID,language:store.language)).font(.headline)
                                    if isShinyMedicine, let caughtAt = entry.caughtAt {
                                        Text(caughtAt.formatted(date: .abbreviated, time: .standard))
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                    if let profile=entry.profile {
                                        Text(PokemonStatCalculator.order.map { stat in
                                            store.l.statLabel(stat)+" "+PokemonStatGrade.label(iv:profile.ivs[stat])
                                        }.joined(separator:" · "))
                                        .font(.caption).foregroundStyle(.secondary)
                                        .fixedSize(horizontal:false,vertical:true)
                                    }
                                }
                                Spacer(minLength:0)
                                Image(systemName:selectedID == entry.id ? "checkmark.circle.fill":"circle")
                                    .foregroundStyle(selectedID == entry.id ? Color.accentColor:Color.secondary)
                            }
                            .padding(10).frame(maxWidth:.infinity,alignment:.leading)
                            .background(selectedID == entry.id ? Color.accentColor.opacity(0.14):Color.secondary.opacity(0.06))
                            .clipShape(RoundedRectangle(cornerRadius:10))
                        }.buttonStyle(.plain).accessibilityIdentifier(accessibilityPrefix + "-target-" + entry.id)
                            .pokemonHover(entry, store: store)
                    }
                }.reservesScrollerLane()
            }
        }
    }

    private func shinyPreview(_ entry: DexEntry?) -> some View {
        VStack(spacing: 9) {
            Text(store.l.shinyMedicinePreview).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            if let entry {
                ShinyMedicinePreviewImage(entry: entry, localization: store.l)
                    .id(SpriteStore.cacheKey(speciesID: entry.finalID, animated: true, shiny: true, form: entry.form))
                Text(PokemonForm.displayName(BattleTextCatalog.shared.speciesName(entry.finalID, language: store.language),
                                             speciesID: entry.finalID, form: entry.form, language: store.language))
                    .font(.callout.weight(.semibold))
                    .lineLimit(2)
            } else {
                Image(systemName: "sparkles")
                    .font(.system(size: 30))
                    .foregroundStyle(.tertiary)
                    .frame(height: 120)
                    .accessibilityHidden(true)
            }
        }
        .multilineTextAlignment(.center)
        .padding(12)
        .frame(width: 168)
        .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
        .accessibilityIdentifier("shiny-medicine-preview")
    }
}

@MainActor
private struct ShinyMedicinePreviewImage: View {
    let entry: DexEntry
    let localization: L
    @State private var image: NSImage?
    @State private var finishedLoading = false

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image).resizable().interpolation(.none).scaledToFit()
                    .accessibilityHidden(true)
            } else if finishedLoading {
                Text(localization.shinyMedicinePreviewUnavailable).font(.caption).foregroundStyle(.secondary)
            } else {
                ProgressView().controlSize(.small).accessibilityLabel(localization.shinyMedicinePreview)
            }
        }
        .frame(width: 120, height: 120)
        .task {
            if let cached = SpriteLoader.cachedImage(speciesID: entry.finalID, shiny: true, form: entry.form,
                                                     allowPlainFallback: false) {
                image = cached
                return
            }
            let loaded = await SpriteLoader.image(speciesID: entry.finalID, animated: true, shiny: true,
                                                 form: entry.form, allowPlainFallback: false)
            guard !Task.isCancelled else { return }
            image = loaded
            finishedLoading = true
        }
    }
}
