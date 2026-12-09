//
//  GlassNavBarButtonGroup.swift
//  Movter
//

import SwiftUI
import UIKit

/// A reusable Liquid Glass navigation bar action cluster rendered inside a `GlassEffectContainer`.
///
/// Renders a grouped capsule containing multiple interactive bar buttons (such as a layout toggle
/// and an options menu) alongside an optional standalone circular glass button (such as Settings).
struct GlassNavBarButtonCluster<GroupedContent: View, TrailingContent: View>: View {
    private let spacing: CGFloat
    private let itemSpacing: CGFloat
    private let groupedContent: GroupedContent
    private let trailingContent: TrailingContent?

    init(
        spacing: CGFloat = 10,
        itemSpacing: CGFloat = 4,
        @ViewBuilder grouped: () -> GroupedContent,
        @ViewBuilder trailing: () -> TrailingContent
    ) {
        self.spacing = spacing
        self.itemSpacing = itemSpacing
        self.groupedContent = grouped()
        self.trailingContent = trailing()
    }

    var body: some View {
        GlassEffectContainer(spacing: spacing) {
            HStack(spacing: spacing) {
                HStack(spacing: itemSpacing) {
                    groupedContent
                }
                .padding(.horizontal, 6)
                .frame(height: 44)
                .glassEffect(.regular.interactive(), in: .capsule)

                if let trailingContent {
                    trailingContent
                        .frame(width: 44, height: 44)
                        .glassEffect(.regular.interactive(), in: .circle)
                }
            }
        }
    }
}

extension GlassNavBarButtonCluster where TrailingContent == EmptyView {
    init(
        spacing: CGFloat = 10,
        itemSpacing: CGFloat = 4,
        @ViewBuilder grouped: () -> GroupedContent
    ) {
        self.spacing = spacing
        self.itemSpacing = itemSpacing
        self.groupedContent = grouped()
        self.trailingContent = nil
    }
}

/// An icon button sized and styled for use inside `GlassNavBarButtonCluster`.
struct GlassNavBarIconButton: View {
    let systemImage: String
    let accessibilityLabel: String
    let action: () -> Void

    init(
        systemImage: String,
        accessibilityLabel: String,
        action: @escaping () -> Void
    ) {
        self.systemImage = systemImage
        self.accessibilityLabel = accessibilityLabel
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color(uiColor: .textPrimary))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 40, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }
}

/// An icon menu trigger sized and styled for use inside `GlassNavBarButtonCluster`.
struct GlassNavBarIconMenu<MenuContent: View>: View {
    let systemImage: String
    let accessibilityLabel: String
    private let content: MenuContent

    init(
        systemImage: String,
        accessibilityLabel: String,
        @ViewBuilder content: () -> MenuContent
    ) {
        self.systemImage = systemImage
        self.accessibilityLabel = accessibilityLabel
        self.content = content()
    }

    var body: some View {
        Menu {
            content
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color(uiColor: .textPrimary))
                .frame(width: 40, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }
}

// MARK: - SwiftUI Toolbar Convenience

extension View {
    /// Places a `GlassNavBarButtonCluster` in the trailing navigation bar without duplicating
    /// the system toolbar's shared glass background.
    func glassNavigationBarTrailingCluster<GroupedContent: View, TrailingContent: View>(
        spacing: CGFloat = 10,
        itemSpacing: CGFloat = 4,
        @ViewBuilder grouped: @escaping () -> GroupedContent,
        @ViewBuilder trailing: @escaping () -> TrailingContent
    ) -> some View {
        toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                GlassNavBarButtonCluster(
                    spacing: spacing,
                    itemSpacing: itemSpacing,
                    grouped: grouped,
                    trailing: trailing
                )
            }
            .sharedBackgroundVisibility(.hidden)
        }
    }

    /// Places a grouped-only `GlassNavBarButtonCluster` in the trailing navigation bar.
    func glassNavigationBarTrailingCluster<GroupedContent: View>(
        spacing: CGFloat = 10,
        itemSpacing: CGFloat = 4,
        @ViewBuilder grouped: @escaping () -> GroupedContent
    ) -> some View {
        toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                GlassNavBarButtonCluster(
                    spacing: spacing,
                    itemSpacing: itemSpacing,
                    grouped: grouped
                )
            }
            .sharedBackgroundVisibility(.hidden)
        }
    }
}

// MARK: - UIKit Bridge

extension UIBarButtonItem {
    /// Wraps a `GlassNavBarButtonCluster` (or any glass SwiftUI view) in a `UIBarButtonItem`
    /// with its shared navigation bar background hidden so only the `GlassEffectContainer` renders.
    @MainActor
    static func glassCluster<Content: View>(@ViewBuilder content: () -> Content) -> UIBarButtonItem {
        let host = UIHostingController(rootView: content())
        host.view.backgroundColor = .clear
        host.sizingOptions = .intrinsicContentSize
        let item = UIBarButtonItem(customView: host.view)
        item.hidesSharedBackground = true
        return item
    }
}

extension UIBarButtonItemGroup {
    /// Creates a native UIKit `UIBarButtonItemGroup` for grouped navigation bar items.
    @MainActor
    static func glassCapsule(
        items: [UIBarButtonItem],
        representativeItem: UIBarButtonItem? = nil
    ) -> UIBarButtonItemGroup {
        UIBarButtonItemGroup(barButtonItems: items, representativeItem: representativeItem)
    }
}
