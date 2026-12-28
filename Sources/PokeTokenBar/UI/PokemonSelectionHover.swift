import SwiftUI

struct PokemonHoverInfo: Equatable {
    let speciesID: Int
    let level: Int
    let stats: [Int]
    let moves: [String]

    init(item: TradeItem, details: PokemonDetails? = nil) {
        let nature: PokemonNature?
        let profile: PokemonProfile?
        switch item {
        case .dexEntry(let entry):
            nature = entry.nature
            profile = entry.profile
        case .activeMon(let active):
            nature = active.nature
            profile = active.profile
        }
        speciesID = item.displaySpeciesID
        level = profile?.level ?? 0
        guard var profile else {
            stats = []
            moves = []
            return
        }
        if profile.moves.isEmpty, let details {
            profile.enrich(with: details, form: item.displayForm)
        }
        moves = profile.moves.prefix(4).map(\.name)
        // Match the default-form stats used by the Pokédex and BattleTeamBuilder.
        let bases = details?.baseStats ?? PokemonSelectionSearch.baseStats(speciesID, form: nil)
        stats = PokemonStatCalculator.stats(baseStats: bases, speciesID: speciesID, profile: profile,
                                            nature: nature).map(\.value)
    }

    init(pokemon: BattlePokemon) {
        speciesID = pokemon.speciesID
        level = pokemon.level
        stats = PokemonStatCalculator.order.compactMap { name in
            BattleTeamBuilder.statNames[name].flatMap { pokemon.stats[$0] }
        }
        moves = Array(pokemon.moves.prefix(4))
    }
}

@MainActor
final class PokemonHoverDelay {
    private var task: Task<Void, Never>?

    func start(_ show: @escaping @MainActor () async -> Void) {
        cancel()
        task = Task {
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            await show()
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
    }
}

extension View {
    func pokemonHover(_ entry: DexEntry, store: CompanionStore) -> some View {
        pokemonHover(.dexEntry(entry), store: store)
    }

    func pokemonHover(_ item: TradeItem, store: CompanionStore) -> some View {
        modifier(PokemonHoverModifier(id: item.id, language: store.language, store: store) { details in
            PokemonHoverInfo(item: item, details: details ?? store.pokemonDetailsByID[item.displaySpeciesID])
        })
    }

    @ViewBuilder
    func pokemonHover(_ pokemon: BattlePokemon?, language: AppLanguage) -> some View {
        if let pokemon {
            modifier(PokemonHoverModifier(id: pokemon.id, language: language, store: nil) { _ in
                PokemonHoverInfo(pokemon: pokemon)
            })
        } else {
            self
        }
    }
}

private struct PokemonHoverModifier: ViewModifier {
    let id: String
    let language: AppLanguage
    let store: CompanionStore?
    let info: @MainActor (PokemonDetails?) -> PokemonHoverInfo
    @State private var hovering = false

    func body(content: Content) -> some View {
        content.contentShape(Rectangle())
            .onHover { hovering = $0 }
            .background {
                if hovering {
                    PokemonHoverAnchor(language: language, store: store, info: info)
                        .id(id).allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .onDisappear { hovering = false }
    }
}

struct PokemonHoverAnchor: NSViewRepresentable {
    let language: AppLanguage
    let store: CompanionStore?
    let info: @MainActor (PokemonDetails?) -> PokemonHoverInfo

    func makeNSView(context: Context) -> AnchorView {
        let view = AnchorView()
        view.delay.start { [weak view] in view?.refresh() }
        return view
    }

    func updateNSView(_ view: AnchorView, context: Context) {
        view.preview = self
        if view.panel != nil { view.refresh() }
    }

    static func dismantleNSView(_ view: AnchorView, coordinator: ()) {
        view.dismiss()
    }

    final class AnchorView: NSView {
        let delay = PokemonHoverDelay()
        var preview: PokemonHoverAnchor?
        private(set) var panel: NSPanel?
        private var detailTask: Task<Void, Never>?
        private var lastInfo: PokemonHoverInfo?
        private var lastLanguage: AppLanguage?

        func refresh() {
            guard let preview, containsPointer else { dismiss(); return }
            let initial = preview.info(nil)
            guard lastInfo != initial || lastLanguage != preview.language else { return }
            lastInfo = initial
            lastLanguage = preview.language
            detailTask?.cancel()
            let needsMoves = initial.moves.isEmpty && preview.store != nil && initial.level > 0
            show(initial, language: preview.language, loading: needsMoves)
            guard needsMoves, let store = preview.store else { return }
            detailTask = Task { [weak self] in
                let details = await store.previewDetails(speciesID: initial.speciesID)
                guard !Task.isCancelled, let self, containsPointer else { return }
                show(preview.info(details), language: preview.language, unavailable: details == nil)
            }
        }

        var containsPointer: Bool {
            guard let window, window.isVisible, !isHiddenOrHasHiddenAncestor else { return false }
            return visibleRect.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil))
        }

        override func viewWillMove(toWindow newWindow: NSWindow?) {
            if newWindow == nil { dismiss() }
            super.viewWillMove(toWindow: newWindow)
        }

        func dismiss() {
            delay.cancel()
            detailTask?.cancel()
            detailTask = nil
            preview = nil
            lastInfo = nil
            lastLanguage = nil
            if let panel { panel.parent?.removeChildWindow(panel) }
            panel?.orderOut(nil)
            panel = nil
        }

        func show(_ info: PokemonHoverInfo, language: AppLanguage, loading: Bool = false, unavailable: Bool = false) {
            guard let window else { return }
            let pointer = window.convertPoint(toScreen: window.mouseLocationOutsideOfEventStream)
            guard let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) }) else { return }
            let visible = screen.visibleFrame.insetBy(dx: 6, dy: 6)
            let bubble = panel ?? NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                          backing: .buffered, defer: false)
            bubble.isOpaque = false
            bubble.backgroundColor = .clear
            bubble.ignoresMouseEvents = true
            bubble.hasShadow = true
            bubble.animationBehavior = .none
            bubble.appearance = window.effectiveAppearance
            let onRight = pointer.x + 16 + PokemonHoverCard.width <= visible.maxX
            var card = PokemonHoverCard(info: info, language: language, loading: loading,
                                        unavailable: unavailable, onRight: onRight)
            let host = NSHostingView(rootView: card)
            let size = host.fittingSize
            let x = onRight ? pointer.x + 16 : pointer.x - size.width - 12
            let y = min(visible.maxY - size.height, max(visible.minY, pointer.y - size.height / 2))
            card.tailOffset = min(size.height - 20, max(20, size.height + y - pointer.y)) - size.height / 2
            host.rootView = card
            bubble.contentView = host
            bubble.setFrame(NSRect(origin: NSPoint(x: max(visible.minX, x), y: y), size: size), display: true)
            if panel == nil {
                window.addChildWindow(bubble, ordered: .above)
                panel = bubble
            }
            bubble.orderFront(nil)
        }
    }
}

struct PokemonHoverCard: View {
    static let width: CGFloat = 274
    let info: PokemonHoverInfo
    let language: AppLanguage
    var loading = false
    var unavailable = false
    var onRight = true
    var tailOffset: CGFloat = 0
    private var localization: L { L(language) }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text(BattleTextCatalog.shared.speciesName(info.speciesID, language: language)).font(.headline)
                Spacer()
                if info.level > 0 { Text("Lv. \(info.level)").monospacedDigit().foregroundStyle(.secondary) }
            }
            if info.stats.count == PokemonStatCalculator.order.count {
                Grid(horizontalSpacing: 16, verticalSpacing: 5) {
                    ForEach(0..<3, id: \.self) { row in
                        GridRow {
                            stat(row)
                            stat(row + 3)
                        }
                    }
                }
            } else {
                Text(localization.pokemonDetailsUnavailable).foregroundStyle(.secondary)
            }
            Divider()
            Text(localization.activeMoves).font(.caption.bold()).foregroundStyle(.secondary)
            if info.moves.isEmpty {
                Text(loading ? localization.loadingPokemonDetails :
                        (unavailable ? localization.pokemonDetailsUnavailable : localization.noLevelMoves))
                    .foregroundStyle(.secondary)
            } else {
                ForEach(info.moves.indices, id: \.self) { index in
                    let move = info.moves[index]
                    Text(BattleTextCatalog.shared.moves[BattleTextCatalog.key(move)]?.names[language.battleCatalogKey] ?? move)
                }
            }
        }
        .font(.callout)
        .padding(13)
        .frame(width: Self.width - 8)
        .fixedSize(horizontal: false, vertical: true)
        .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.secondary.opacity(0.3), lineWidth: 1))
        .overlay(alignment: onRight ? .leading : .trailing) {
            Rectangle().fill(Color(nsColor: .windowBackgroundColor))
                .frame(width: 11, height: 11)
                .rotationEffect(.degrees(45))
                .offset(x: onRight ? -5 : 5, y: tailOffset)
        }
        .padding(onRight ? .leading : .trailing, 8)
    }

    private func stat(_ index: Int) -> some View {
        HStack(spacing: 4) {
            Text(localization.statLabel(PokemonStatCalculator.order[index])).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            Text(String(info.stats[index])).monospacedDigit().fontWeight(.semibold)
        }
    }
}
