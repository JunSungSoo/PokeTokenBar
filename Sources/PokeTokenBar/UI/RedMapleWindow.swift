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
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 560),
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

    private var isShinyMedicine: Bool { kind == .shinyMedicine }
    private var targets: [DexEntry] { isShinyMedicine ? store.shinyMedicineTargets : store.redMapleTargets }
    private var accessibilityPrefix: String { isShinyMedicine ? "shiny-medicine" : "red-maple" }
    var body:some View {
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
            PokemonSearchField(language: store.language, filter: $searchFilter)
            let visibleTargets = searchFilter.entries(targets, in: store.state)
            ScrollView {
                LazyVStack(spacing:8) {
                    if targets.isEmpty { Text(isShinyMedicine ? store.l.useNeedsPokemon : store.l.redMapleEmpty).padding() }
                    if !targets.isEmpty && visibleTargets.isEmpty {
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
            Divider()
            HStack {
                if let result {
                    Text(result ? (isShinyMedicine ? store.l.shinyMedicineApplied : store.l.redMapleApplied) : store.l.itemUseFailed)
                        .font(.caption).foregroundStyle(result ? .green : .red)
                }
                Spacer()
                Button(store.l.useItem) {
                    guard let selectedID else { return }
                    result = isShinyMedicine ? store.useShinyMedicine(entryID: selectedID) : store.useRedMaple(entryID: selectedID)
                }
                .buttonStyle(.borderedProminent)
                .disabled(store.itemCount(kind) == 0 || !visibleTargets.contains(where: { $0.id == selectedID }))
                .accessibilityIdentifier(accessibilityPrefix + "-apply")
            }
        }.padding(16).frame(minWidth:500,minHeight:560)
    }
}
