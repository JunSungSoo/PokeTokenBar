import SwiftUI

struct PokemonSearchField: View {
    let language: AppLanguage
    @Binding var filter: PokemonSelectionSearch
    var compact = false

    var body: some View {
        let localization = L(language)
        HStack(spacing: 6) {
            searchBox(localization)
            Menu {
                Picker(localization.sortTitle, selection: $filter.sort) {
                    ForEach(PokemonSelectionSearch.Sort.allCases, id: \.self) { option in
                        Text(localization.selectionSortLabel(option)).tag(option)
                    }
                }.pickerStyle(.inline)
            } label: {
                if compact {
                    Image(systemName: "arrow.up.arrow.down")
                } else {
                    Text(localization.selectionSortLabel(filter.sort)).lineLimit(1)
                }
            }
            .controlSize(compact ? .small : .regular)
            .fixedSize()
            .accessibilityLabel(localization.sortTitle)
            .accessibilityValue(localization.selectionSortLabel(filter.sort))
            .help(localization.sortTitle + " · " + localization.selectionSortLabel(filter.sort))
        }
    }

    private func searchBox(_ localization: L) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField(localization.dexSearchPlaceholder, text: $filter.query)
                .textFieldStyle(.plain)
            if !filter.query.isEmpty {
                Button { filter.query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(localization.clearFilters)
            }
        }
        .font(.callout)
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.secondary.opacity(0.2), lineWidth: 0.5))
    }
}

extension L {
    func selectionSortLabel(_ option: PokemonSelectionSearch.Sort) -> String {
        switch option {
        case .graduated:
            t("최근 졸업순", "Latest graduates", "卒業が新しい順", "Graduación reciente", "Diplômés récents",
              "Recém-formados", "Neueste Abschlüsse", "Новые выпускники")
        case .statsDescending:
            t("종족값 내림차순", "Base total ↓", "種族値合計（降順）", "Total base ↓", "Total de base ↓",
              "Total base ↓", "Basiswerte ↓", "Сумма базовых ↓")
        case .statsAscending:
            t("종족값 오름차순", "Base total ↑", "種族値合計（昇順）", "Total base ↑", "Total de base ↑",
              "Total base ↑", "Basiswerte ↑", "Сумма базовых ↑")
        case .recentlyUsed:
            t("최근 사용순", "Recently used", "最近使った順", "Uso reciente", "Utilisés récemment",
              "Uso recente", "Zuletzt verwendet", "Недавно использованные")
        }
    }
}
