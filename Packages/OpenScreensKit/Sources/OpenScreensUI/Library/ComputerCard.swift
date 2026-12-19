import OpenScreensCore
import SwiftUI

/// A computer in the library grid.
struct ComputerCard: View {
    @Environment(AppModel.self) private var model
    let computer: Computer
    var isSelected = false
    var isCompact = false

    @State private var isHovering = false

    private var isLive: Bool {
        model.sessions.session(for: computer.id)?.isConnected ?? false
    }

    private var outerRadius: CGFloat { isCompact ? 16 : 22 }
    private var artworkRadius: CGFloat { isCompact ? 12 : 16 }

    var body: some View {
        VStack(alignment: .leading, spacing: isCompact ? 6 : 10) {
            artwork
            VStack(alignment: .leading, spacing: isCompact ? 2 : 3) {
                HStack(spacing: 5) {
                    Text(computer.displayName)
                        .font(isCompact ? .subheadline.weight(.semibold) : .headline)
                        .lineLimit(1)
                    if computer.ssh.isEnabled {
                        Image(systemName: "lock.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .accessibilityLabel("Secure tunnel")
                    }
                }
                Text(subtitle)
                    .font(isCompact ? .caption : .subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if !computer.tags.isEmpty {
                    TagStrip(tags: computer.tags, limit: isCompact ? 2 : 3)
                        .padding(.top, 2)
                }
            }
            .padding(.horizontal, isCompact ? 2 : 4)
        }
        .padding(isCompact ? 6 : 8)
        .background {
            RoundedRectangle(cornerRadius: outerRadius, style: .continuous)
                .fill(isSelected ? AnyShapeStyle(Color.accentColor.opacity(0.18)) : AnyShapeStyle(.clear))
        }
        .overlay {
            RoundedRectangle(cornerRadius: outerRadius, style: .continuous)
                .strokeBorder(Color.accentColor, lineWidth: isSelected ? 2 : 0)
        }
        .contentShape(.rect(cornerRadius: outerRadius, style: .continuous))
        .scaleEffect(isHovering ? 1.015 : 1)
        .animation(.smooth(duration: 0.18), value: isHovering)
        .onHover { isHovering = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(.isButton)
    }

    private var artwork: some View {
        ComputerArtwork(computer: computer, showsPreview: model.settings.savesSessionPreviews)
            .aspectRatio(16 / 10, contentMode: .fit)
            .clipShape(.rect(cornerRadius: artworkRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: artworkRadius, style: .continuous)
                    .strokeBorder(.primary.opacity(0.08), lineWidth: 1)
            }
            .overlay(alignment: .topTrailing) {
                if computer.isFavorite {
                    Image(systemName: "star.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.yellow)
                        .padding(isCompact ? 5 : 7)
                        .glassSurface(in: Circle())
                        .padding(isCompact ? 6 : 8)
                        .accessibilityHidden(true)
                }
            }
            .overlay(alignment: .bottomLeading) {
                if isLive {
                    StatusPill("Connected", color: .green)
                        .glassSurface(in: Capsule())
                        .padding(isCompact ? 6 : 8)
                }
            }
            .shadow(color: .black.opacity(isHovering ? 0.22 : 0.12), radius: isHovering ? 14 : 8, y: 4)
    }

    private var subtitle: String {
        if let username = computer.username, !username.isEmpty {
            return "\(username) · \(computer.displayAddress)"
        }
        return computer.displayAddress
    }

    private var accessibilityText: String {
        var parts = [computer.displayName, computer.kind.title, computer.displayAddress]
        if !computer.tags.isEmpty { parts.append(computer.tags.joined(separator: ", ")) }
        if computer.isFavorite { parts.append(String(localized: "Favorite")) }
        if isLive { parts.append(String(localized: "Connected")) }
        return parts.joined(separator: ", ")
    }
}

/// A computer in the library list.
struct ComputerRow: View {
    @Environment(AppModel.self) private var model
    let computer: Computer

    var body: some View {
        HStack(spacing: 12) {
            ComputerIcon(kind: computer.kind, color: computer.accentColor, size: 34)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text(computer.displayName)
                        .font(.body.weight(.medium))
                        .lineLimit(1)
                    if computer.isFavorite {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(.yellow)
                            .accessibilityLabel("Favorite")
                    }
                }
                Text(computer.displayAddress)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 8)
            if !computer.tags.isEmpty {
                TagStrip(tags: computer.tags, limit: 4)
                    .frame(maxWidth: 260, alignment: .trailing)
            }
            if model.sessions.session(for: computer.id)?.isConnected ?? false {
                StatusPill("Connected", color: .green)
            } else if let last = computer.lastConnectedAt {
                Text(last.relativeDescription)
                    .font(.footnote)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 3)
        .contentShape(.rect)
    }
}

/// Compact tag badges shown on a computer card or in the list's tag column.
struct TagStrip: View {
    let tags: [String]
    var limit: Int = 3

    var body: some View {
        let shown = Array(tags.prefix(limit))
        let overflow = max(0, tags.count - shown.count)
        HStack(spacing: 4) {
            ForEach(shown, id: \.self) { tag in
                Text(tag)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.quaternary, in: .capsule)
            }
            if overflow > 0 {
                Text("+\(overflow)")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(.quaternary.opacity(0.6), in: .capsule)
            }
        }
    }
}
