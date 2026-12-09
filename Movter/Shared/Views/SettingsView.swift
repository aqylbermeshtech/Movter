//
//  SettingsView.swift
//  Movter
//

import Combine
import StoreKit
import SwiftUI
import UIKit
import UniformTypeIdentifiers

// MARK: - Settings Model & Store

enum SettingsAccentColor: String, CaseIterable, Identifiable {
    case yellow
    case cyan
    case green
    case pink
    case red
    case blue

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .yellow: return Color(red: 0.96, green: 0.80, blue: 0.08)
        case .cyan:   return Color(red: 0.16, green: 0.80, blue: 0.84)
        case .green:  return Color(red: 0.18, green: 0.78, blue: 0.35)
        case .pink:   return Color(red: 0.91, green: 0.29, blue: 0.62)
        case .red:    return Color(red: 0.94, green: 0.27, blue: 0.24)
        case .blue:   return Color(red: 0.22, green: 0.52, blue: 0.98)
        }
    }

    var displayName: String {
        rawValue.capitalized
    }
}

enum ReleaseRegionOption: String, CaseIterable, Identifiable {
    case followDevice = "Follow Device"
    case unitedStates = "United States"
    case unitedKingdom = "United Kingdom"
    case canada = "Canada"
    case kazakhstan = "Kazakhstan"
    case japan = "Japan"
    case southKorea = "South Korea"
    case france = "France"
    case germany = "Germany"

    var id: String { rawValue }
}

@MainActor
final class AppSettingsStore: ObservableObject {
    static let shared = AppSettingsStore()

    private enum Keys {
        static let releaseRegion = "movter.settings.releaseRegion"
        static let trackMovies = "movter.settings.trackMovies"
        static let includeSpecials = "movter.settings.includeSpecials"
        static let stubPopup = "movter.settings.stubPopup"
        static let accentColor = "movter.settings.accentColor"
        static let leftHandedLayout = "movter.settings.leftHandedLayout"
        static let liveActivities = "movter.settings.liveActivities"
    }

    private let defaults: UserDefaults

    @Published var releaseRegion: ReleaseRegionOption {
        didSet { defaults.set(releaseRegion.rawValue, forKey: Keys.releaseRegion) }
    }

    @Published var trackMovies: Bool {
        didSet { defaults.set(trackMovies, forKey: Keys.trackMovies) }
    }

    @Published var includeSpecials: Bool {
        didSet { defaults.set(includeSpecials, forKey: Keys.includeSpecials) }
    }

    @Published var stubPopup: Bool {
        didSet { defaults.set(stubPopup, forKey: Keys.stubPopup) }
    }

    @Published var accentColor: SettingsAccentColor {
        didSet { defaults.set(accentColor.rawValue, forKey: Keys.accentColor) }
    }

    @Published var leftHandedLayout: Bool {
        didSet { defaults.set(leftHandedLayout, forKey: Keys.leftHandedLayout) }
    }

    @Published var liveActivities: Bool {
        didSet { defaults.set(liveActivities, forKey: Keys.liveActivities) }
    }

    @Published var selectedTheme: AppTheme {
        didSet { ThemeManager.shared.selectTheme(selectedTheme) }
    }

    private init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let savedRegion = defaults.string(forKey: Keys.releaseRegion)
            .flatMap(ReleaseRegionOption.init(rawValue:)) ?? .followDevice
        let savedAccent = defaults.string(forKey: Keys.accentColor)
            .flatMap(SettingsAccentColor.init(rawValue:)) ?? .yellow

        self.releaseRegion = savedRegion
        self.trackMovies = defaults.object(forKey: Keys.trackMovies) as? Bool ?? true
        self.includeSpecials = defaults.object(forKey: Keys.includeSpecials) as? Bool ?? true
        self.stubPopup = defaults.object(forKey: Keys.stubPopup) as? Bool ?? true
        self.accentColor = savedAccent
        self.leftHandedLayout = defaults.bool(forKey: Keys.leftHandedLayout)
        self.liveActivities = defaults.object(forKey: Keys.liveActivities) as? Bool ?? true
        self.selectedTheme = ThemeManager.shared.currentTheme
    }
}

// MARK: - Settings View

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.requestReview) private var requestReview

    @ObservedObject private var settings = AppSettingsStore.shared

    let onRefreshLibrary: (() -> Void)?
    let onDeleteLibrary: (() -> Void)?

    @State private var isShowingProAlert = false
    @State private var isShowingLetterboxdImport = false
    @State private var isShowingDeleteConfirmation = false
    @State private var isShowingPrivacyPolicy = false
    @State private var didRefreshLibrary = false

    init(
        onRefreshLibrary: (() -> Void)? = nil,
        onDeleteLibrary: (() -> Void)? = nil
    ) {
        self.onRefreshLibrary = onRefreshLibrary
        self.onDeleteLibrary = onDeleteLibrary
    }

    private var accent: Color {
        settings.accentColor.color
    }

    private var versionString: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "Version \(version) (\(build))"
    }

    private var diagnosticsSummary: String {
        """
        Movter Diagnostics
        \(versionString)
        Theme: \(settings.selectedTheme.displayName)
        Region: \(settings.releaseRegion.rawValue)
        OS: \(UIDevice.current.systemName) \(UIDevice.current.systemVersion)
        Device: \(UIDevice.current.model)
        """
    }

    var body: some View {
        NavigationStack {
            List {
                headerSection
                proSection
                generalSection
                appearanceSection
                notificationsSection
                libraryImportSection
                libraryManagementSection
                deleteLibrarySection
                communitySection
                makerCreditSection
                dataSourcesSection
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color(uiColor: .canvas).ignoresSafeArea())
            .tint(accent)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(accent)
                }
            }
            .alert("Movter Pro", isPresented: $isShowingProAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("All Movter Pro features — custom accent colors, Live Activities, and unlimited ticket stubs — are unlocked for free during beta.")
            }
            .alert("Delete Library?", isPresented: $isShowingDeleteConfirmation) {
                Button("Delete Library", role: .destructive) {
                    onDeleteLibrary?()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This removes all saved items from your Watchlist, Coming Soon, Favorites, and Seen folders on this device.")
            }
            .sheet(isPresented: $isShowingLetterboxdImport) {
                LetterboxdImportSheet(accent: accent)
            }
            .sheet(isPresented: $isShowingPrivacyPolicy) {
                PrivacyPolicySheet(accent: accent)
            }
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        Section {
            VStack(spacing: 8) {
                MovterAppIconView(size: 74)
                    .padding(.bottom, 4)

                Text("Movter")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(Color(uiColor: .textPrimary))

                Text(versionString)
                    .font(.footnote)
                    .foregroundStyle(Color(uiColor: .textSecondary))

                Text("Track every film you love.")
                    .font(.subheadline)
                    .foregroundStyle(Color(uiColor: .textSecondary))
                    .padding(.top, 2)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
        }
    }

    // MARK: - Pro Banner

    private var proSection: some View {
        Section {
            Button {
                isShowingProAlert = true
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Color(uiColor: .textPrimary))
                        .frame(width: 24)

                    Text("Movter Pro")
                        .foregroundStyle(Color(uiColor: .textPrimary))

                    Spacer()

                    Text("Free in beta")
                        .font(.subheadline)
                        .foregroundStyle(accent)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color(uiColor: .textSecondary))
                }
            }
            .listRowBackground(Color(uiColor: .surface))
        }
    }

    // MARK: - General

    private var generalSection: some View {
        Section {
            Button {
                openSystemSettings()
            } label: {
                HStack(spacing: 14) {
                    settingsLeadingIcon("globe")
                    Text("Language")
                        .foregroundStyle(Color(uiColor: .textPrimary))
                    Spacer()
                    Text("System Default")
                        .foregroundStyle(Color(uiColor: .textSecondary))
                    chevronIcon
                }
            }

            NavigationLink {
                ReleaseRegionPickerView(
                    selection: $settings.releaseRegion,
                    accent: accent
                )
            } label: {
                HStack(spacing: 14) {
                    settingsLeadingIcon("mappin.and.ellipse")
                    Text("Release Region")
                        .foregroundStyle(Color(uiColor: .textPrimary))
                    Spacer()
                    Text(settings.releaseRegion.rawValue)
                        .foregroundStyle(Color(uiColor: .textSecondary))
                }
            }

            Toggle(isOn: $settings.trackMovies) {
                HStack(spacing: 14) {
                    settingsLeadingIcon("film")
                    Text("Track Movies")
                }
            }

            Toggle(isOn: $settings.includeSpecials) {
                HStack(spacing: 14) {
                    settingsLeadingIcon("star")
                    Text("Include Specials")
                }
            }

            Toggle(isOn: $settings.stubPopup) {
                HStack(spacing: 14) {
                    settingsLeadingIcon("ticket")
                    Text("Stub Popup")
                }
            }
        } header: {
            Text("General")
        } footer: {
            Text("Pops open a ticket stub — with a die-cut sticker — when you rate a film or mark a movie seen. Your stubs collect either way.")
        }
        .listRowBackground(Color(uiColor: .surface))
    }

    // MARK: - Appearance

    private var appearanceSection: some View {
        Section {
            HStack(spacing: 14) {
                settingsLeadingIcon("circle.lefthalf.filled")
                Text("Theme")
                    .foregroundStyle(Color(uiColor: .textPrimary))
                Spacer()
                Menu {
                    ForEach(AppTheme.allCases, id: \.self) { theme in
                        Button {
                            settings.selectedTheme = theme
                        } label: {
                            if settings.selectedTheme == theme {
                                Label(theme.displayName, systemImage: "checkmark")
                            } else {
                                Text(theme.displayName)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(settings.selectedTheme.displayName)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(accent)
                }
            }

            HStack(alignment: .center, spacing: 14) {
                Image(systemName: "paintpalette")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(accent)
                    .frame(width: 24)

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Text("Accent Color")
                            .foregroundStyle(Color(uiColor: .textPrimary))
                        ProPillBadge(accent: accent)
                    }

                    HStack(spacing: 14) {
                        ForEach(SettingsAccentColor.allCases) { option in
                            let isSelected = settings.accentColor == option
                            Button {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                    settings.accentColor = option
                                }
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(option.color)
                                        .frame(width: 26, height: 26)

                                    if isSelected {
                                        Circle()
                                            .strokeBorder(option.color, lineWidth: 2)
                                            .frame(width: 34, height: 34)
                                    }
                                }
                                .frame(width: 34, height: 34)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(option.displayName)
                        }
                    }
                }
                .padding(.vertical, 4)
            }

            Toggle(isOn: $settings.leftHandedLayout) {
                HStack(spacing: 14) {
                    settingsLeadingIcon("hand.raised")
                    Text("Left-Handed Layout")
                }
            }
        } header: {
            Text("Appearance")
        } footer: {
            Text("Left-Handed Layout moves quick action buttons to the left side of rows for easier thumb reach.")
        }
        .listRowBackground(Color(uiColor: .surface))
    }

    // MARK: - Notifications

    private var notificationsSection: some View {
        Section {
            HStack(spacing: 14) {
                Image(systemName: "bell.slash")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(accent)
                    .frame(width: 24)

                Text("Release Reminders")
                    .foregroundStyle(Color(uiColor: .textPrimary))

                Spacer()

                Text("Off")
                    .foregroundStyle(Color(uiColor: .textSecondary))
            }

            Button {
                openSystemSettings()
            } label: {
                Text("Turn On in Settings")
                    .foregroundStyle(accent)
            }

            Toggle(isOn: $settings.liveActivities) {
                HStack(spacing: 14) {
                    settingsLeadingIcon("clock.badge")
                    Text("Live Activities")
                    ProPillBadge(accent: accent)
                }
            }
        } header: {
            Text("Notifications")
        } footer: {
            Text("Get notified the moment a movie in your Coming Soon list releases. Live Activities put a live countdown on your Lock Screen and Dynamic Island.")
        }
        .listRowBackground(Color(uiColor: .surface))
    }

    // MARK: - Library (Import from Letterboxd only)

    private var libraryImportSection: some View {
        Section {
            Button {
                isShowingLetterboxdImport = true
            } label: {
                HStack(spacing: 14) {
                    LetterboxdIconBadge()

                    Text("Import from Letterboxd")
                        .foregroundStyle(Color(uiColor: .textPrimary))

                    Spacer()

                    chevronIcon
                }
            }
        } header: {
            Text("Library")
        }
        .listRowBackground(Color(uiColor: .surface))
    }

    // MARK: - Library Management

    private var libraryManagementSection: some View {
        Section {
            Button {
                onRefreshLibrary?()
                didRefreshLibrary = true
                Task {
                    try? await Task.sleep(for: .seconds(1.5))
                    didRefreshLibrary = false
                }
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: didRefreshLibrary ? "checkmark.circle" : "arrow.triangle.2.circlepath")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(accent)
                        .frame(width: 24)

                    Text(didRefreshLibrary ? "Library Refreshed" : "Refresh Media Library")
                        .foregroundStyle(accent)
                }
            }

            ShareLink(item: diagnosticsSummary) {
                HStack(spacing: 14) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(accent)
                        .frame(width: 24)

                    Text("Share Diagnostics")
                        .foregroundStyle(accent)
                }
            }
        } header: {
            Text("Maintenance")
        }
        .listRowBackground(Color(uiColor: .surface))
    }

    private var deleteLibrarySection: some View {
        Section {
            Button(role: .destructive) {
                isShowingDeleteConfirmation = true
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "trash")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Color.red)
                        .frame(width: 24)

                    Text("Delete Library...")
                        .foregroundStyle(Color.red)
                }
            }
        }
        .listRowBackground(Color(uiColor: .surface))
    }

    // MARK: - Community & Support

    private var communitySection: some View {
        Section {
            Button {
                requestReview()
            } label: {
                accentActionRow(icon: "star", title: "Leave a Rating")
            }

            ShareLink(
                item: URL(string: "https://github.com/aqylbermeshtech/Movter")!,
                subject: Text("Movter"),
                message: Text("Check out Movter — track films, swipe to discover, and collect ticket stubs.")
            ) {
                accentActionRow(icon: "square.and.arrow.up", title: "Share Movter")
            }

            Button {
                if let url = URL(string: "https://github.com/aqylbermesh") {
                    openURL(url)
                }
            } label: {
                accentActionRow(icon: "at", title: "Follow @aqylbermesh")
            }

            Button {
                if let url = URL(string: "mailto:support@aqylbermesh.dev?subject=Movter%20Feedback") {
                    openURL(url)
                }
            } label: {
                accentActionRow(icon: "envelope", title: "Contact Support")
            }

            Button {
                isShowingPrivacyPolicy = true
            } label: {
                accentActionRow(icon: "hand.raised", title: "Privacy Policy")
            }
        } footer: {
            Text("Ratings and shares help a small app get found — thank you.")
        }
        .listRowBackground(Color(uiColor: .surface))
    }

    // MARK: - Maker Credit

    private var makerCreditSection: some View {
        Section {
            Button {
                if let url = URL(string: "https://github.com/aqylbermesh") {
                    openURL(url)
                }
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(accent.opacity(0.2))
                            .frame(width: 40, height: 40)

                        Circle()
                            .strokeBorder(accent.opacity(0.6), lineWidth: 1.5)
                            .frame(width: 40, height: 40)

                        Text("AB")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(accent)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Made by aqylbermesh")
                            .font(.subheadline)
                            .foregroundStyle(Color(uiColor: .textSecondary))

                        Text("@aqylbermesh")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(accent)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
            }
            .buttonStyle(.plain)
            .listRowBackground(Color.clear)
        }
    }

    // MARK: - Data Sources

    private var dataSourcesSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 22) {
                Text("Data Sources")
                    .font(.headline)
                    .foregroundStyle(Color(uiColor: .textSecondary))

                // TMDB
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text("TMDB")
                            .font(.system(size: 20, weight: .heavy, design: .rounded))
                            .tracking(1.6)
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.56, green: 0.81, blue: 0.63),
                                        Color(red: 0.01, green: 0.71, blue: 0.89)
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )

                        Capsule()
                            .fill(Color(red: 0.01, green: 0.71, blue: 0.89))
                            .frame(width: 44, height: 15)
                    }

                    Text("This product uses the TMDB API but is not endorsed or certified by TMDB.")
                        .font(.subheadline)
                        .foregroundStyle(Color(uiColor: .textSecondary))

                    Link("themoviedb.org", destination: URL(string: "https://www.themoviedb.org")!)
                        .font(.subheadline)
                        .foregroundStyle(accent)
                }

                // TVmaze
                VStack(alignment: .leading, spacing: 8) {
                    Text("TVmaze")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Color(uiColor: .textPrimary))

                    Text("Episode air times are provided by the TVmaze API.")
                        .font(.subheadline)
                        .foregroundStyle(Color(uiColor: .textSecondary))

                    Link("tvmaze.com", destination: URL(string: "https://www.tvmaze.com")!)
                        .font(.subheadline)
                        .foregroundStyle(accent)
                }

                // TheTVDB
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 3) {
                        Text("tv")
                            .font(.system(size: 16, weight: .black, design: .rounded))
                            .foregroundStyle(Color.black)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(Color(red: 0.42, green: 0.80, blue: 0.45))
                            )
                            .rotationEffect(.degrees(-6))

                        Text("db")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(Color(uiColor: .textPrimary))
                    }

                    Text("Metadata provided by TheTVDB. Please consider adding missing information or subscribing.")
                        .font(.subheadline)
                        .foregroundStyle(Color(uiColor: .textSecondary))

                    Link("thetvdb.com", destination: URL(string: "https://thetvdb.com")!)
                        .font(.subheadline)
                        .foregroundStyle(accent)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Movter is not affiliated with, endorsed by, or certified by TMDB or TVmaze.")
                    Text("Movter is not affiliated with or endorsed by Letterboxd.")
                }
                .font(.footnote)
                .foregroundStyle(Color(uiColor: .textSecondary))
                .padding(.top, 4)
            }
            .padding(.vertical, 8)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 24, trailing: 4))
        }
    }

    // MARK: - Helpers

    private func settingsLeadingIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(Color(uiColor: .textPrimary))
            .frame(width: 24)
    }

    private func accentActionRow(icon: String, title: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(accent)
                .frame(width: 24)

            Text(title)
                .foregroundStyle(accent)
        }
    }

    private var chevronIcon: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Color(uiColor: .textSecondary))
    }

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        openURL(url)
    }
}

// MARK: - Supporting Views

private struct MovterAppIconView: View {
    let size: CGFloat

    private var bundleAppIcon: UIImage? {
        if let icons = Bundle.main.infoDictionary?["CFBundleIcons"] as? [String: Any],
           let primary = icons["CFBundlePrimaryIcon"] as? [String: Any],
           let files = primary["CFBundleIconFiles"] as? [String],
           let last = files.last,
           let image = UIImage(named: last) {
            return image
        }
        return UIImage(named: "AppIcon")
    }

    var body: some View {
        Group {
            if let image = bundleAppIcon {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    LinearGradient(
                        colors: [
                            Color(red: 0.14, green: 0.14, blue: 0.18),
                            Color(red: 0.06, green: 0.06, blue: 0.08)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )

                    Image(systemName: "film.stack.fill")
                        .font(.system(size: size * 0.44, weight: .semibold))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color.white, Color(white: 0.78)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.35), radius: 12, x: 0, y: 6)
    }
}

private struct ProPillBadge: View {
    let accent: Color

    var body: some View {
        Text("PRO")
            .font(.system(size: 10, weight: .bold))
            .tracking(0.6)
            .foregroundStyle(accent)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                Capsule(style: .continuous)
                    .fill(accent.opacity(0.18))
            )
    }
}

private struct LetterboxdIconBadge: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color(red: 0.12, green: 0.15, blue: 0.18))

            HStack(spacing: -2) {
                Circle()
                    .fill(Color(red: 1.00, green: 0.50, blue: 0.00))
                    .frame(width: 7, height: 7)
                Circle()
                    .fill(Color(red: 0.00, green: 0.88, blue: 0.33))
                    .frame(width: 7, height: 7)
                Circle()
                    .fill(Color(red: 0.25, green: 0.74, blue: 0.96))
                    .frame(width: 7, height: 7)
            }
        }
        .frame(width: 24, height: 24)
    }
}

private struct ReleaseRegionPickerView: View {
    @Binding var selection: ReleaseRegionOption
    let accent: Color

    var body: some View {
        List {
            ForEach(ReleaseRegionOption.allCases) { region in
                Button {
                    selection = region
                } label: {
                    HStack {
                        Text(region.rawValue)
                            .foregroundStyle(Color(uiColor: .textPrimary))
                        Spacer()
                        if selection == region {
                            Image(systemName: "checkmark")
                                .fontWeight(.semibold)
                                .foregroundStyle(accent)
                        }
                    }
                }
                .listRowBackground(Color(uiColor: .surface))
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color(uiColor: .canvas).ignoresSafeArea())
        .navigationTitle("Release Region")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct LetterboxdImportSheet: View {
    @Environment(\.dismiss) private var dismiss
    let accent: Color

    @State private var isPresentingFileImporter = false
    @State private var statusMessage: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                LetterboxdIconBadge()
                    .scaleEffect(2.4)
                    .padding(.top, 24)
                    .padding(.bottom, 12)

                Text("Import from Letterboxd")
                    .font(.title2.bold())
                    .foregroundStyle(Color(uiColor: .textPrimary))

                Text("Export your data from letterboxd.com/settings/data and select the ZIP archive or watchlist/watched CSV file to import into Movter.")
                    .font(.subheadline)
                    .foregroundStyle(Color(uiColor: .textSecondary))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)

                if let statusMessage {
                    Text(statusMessage)
                        .font(.footnote)
                        .foregroundStyle(accent)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }

                Button {
                    isPresentingFileImporter = true
                } label: {
                    Label("Choose Letterboxd Export", systemImage: "doc.badge.plus")
                        .font(.headline)
                        .foregroundStyle(Color.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(
                            Capsule(style: .continuous)
                                .fill(accent)
                        )
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)

                Spacer()
            }
            .background(Color(uiColor: .canvas).ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(accent)
                }
            }
            .fileImporter(
                isPresented: $isPresentingFileImporter,
                allowedContentTypes: [.commaSeparatedText, .zip],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    if let file = urls.first {
                        statusMessage = "Selected \"\(file.lastPathComponent)\". Ready to import."
                    }
                case .failure(let error):
                    statusMessage = error.localizedDescription
                }
            }
        }
        .presentationDetents([.medium])
    }
}

private struct PrivacyPolicySheet: View {
    @Environment(\.dismiss) private var dismiss
    let accent: Color

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Movter stores your Watchlist, Seen films, Favorites, and Ticket Stubs locally on your device.")
                    Text("Film metadata and artwork are fetched directly from TMDb. Movter does not sell your data or include third-party ad trackers.")
                }
                .font(.body)
                .foregroundStyle(Color(uiColor: .textSecondary))
                .padding(20)
            }
            .background(Color(uiColor: .canvas).ignoresSafeArea())
            .navigationTitle("Privacy Policy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(accent)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
