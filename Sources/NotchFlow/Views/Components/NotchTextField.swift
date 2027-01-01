import AppKit
import SwiftUI

// MARK: - Clean Hairline-Edge Native TextField (macOS 14+ Dark Spatial Style)
// Mirrors the clean self-contained TextField spec:
// - Dark obsidian surface with crisp 0.5pt hairline edge
// - Hover gently strengthens edge; focus firms edge to 1pt with NO heavy outer ring
// - Click anywhere on the box focuses the input
// - Optional label / "Optional" tag, hint/error swap with horizontal nudge, prefix/suffix,
//   inline clear (×) + Escape-to-clear, inline copy with drawn checkmark, and tabular character counter.

enum NotchTextFieldSize {
    case sm // 28pt
    case md // 32pt
    case lg // 36pt

    var height: CGFloat {
        switch self {
        case .sm: return 28
        case .md: return 32
        case .lg: return 36
        }
    }

    var horizontalPadding: CGFloat {
        switch self {
        case .sm: return 8
        case .md: return 10
        case .lg: return 12
        }
    }

    var fontSize: CGFloat {
        switch self {
        case .sm: return 11.5
        case .md: return 12.5
        case .lg: return 13.5
        }
    }

    var cornerRadius: CGFloat {
        switch self {
        case .sm: return 8
        case .md: return 9
        case .lg: return 10
        }
    }
}

struct NotchTextField: View {
    @Binding var text: String
    var placeholder: String = ""
    var label: String? = nil
    var optional: Bool = false
    var hint: String? = nil
    var error: String? = nil
    var prefixIcon: String? = nil
    var prefixText: String? = nil
    var suffixText: String? = nil
    var size: NotchTextFieldSize = .sm
    var clearable: Bool = true
    var copyable: Bool = false
    var maxLength: Int? = nil
    var showCounter: Bool = false
    var fontDesign: Font.Design = .rounded
    var fontWeight: Font.Weight = .medium
    var isReadOnly: Bool = false
    var isDisabled: Bool = false
    var onClear: (() -> Void)? = nil
    var onSubmit: (() -> Void)? = nil

    @FocusState private var isFocused: Bool
    @State private var isHovered: Bool = false
    @State private var isCopied: Bool = false
    @State private var nudgeOffset: CGFloat = 0

    private var isInvalid: Bool {
        if let err = error, !err.isEmpty { return true }
        if let limit = maxLength, text.count > limit { return true }
        return false
    }

    private var canShowClear: Bool {
        clearable && !isDisabled && !isReadOnly && !text.isEmpty
    }

    private var hasTrailingAction: Bool {
        canShowClear || copyable
    }

    private var activeMessage: String? {
        if let err = error, !err.isEmpty { return err }
        if let h = hint, !h.isEmpty { return h }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if let label = label, !label.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(label)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.90))
                    if optional {
                        Text("Optional")
                            .font(.system(size: 10, weight: .regular, design: .rounded))
                            .foregroundColor(.white.opacity(0.44))
                    }
                }
            }

            // Input Box: crisp hairline edge that firms up cleanly on focus (no glow ring)
            HStack(spacing: 6) {
                if let icon = prefixIcon {
                    Image(systemName: icon)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(
                            isFocused
                                ? .white.opacity(0.76)
                                : .white.opacity(0.48)
                        )
                        .animation(.easeOut(duration: 0.14), value: isFocused)
                }

                if let pText = prefixText, !pText.isEmpty {
                    Text(pText)
                        .font(.system(size: size.fontSize, weight: .regular, design: fontDesign))
                        .foregroundColor(.white.opacity(0.46))
                        .lineLimit(1)
                        .truncationMode(.head)
                        .padding(.trailing, -2)
                }

                TextField(placeholder, text: $text)
                    .textFieldStyle(.plain)
                    .font(.system(size: size.fontSize, weight: fontWeight, design: fontDesign))
                    .foregroundColor(.white.opacity(isDisabled ? 0.50 : 0.92))
                    .focused($isFocused)
                    .disabled(isDisabled || isReadOnly)
                    .onSubmit {
                        onSubmit?()
                    }
                    .onChange(of: text) { _, newValue in
                        if let limit = maxLength, newValue.count > limit {
                            text = String(newValue.prefix(limit))
                        }
                    }
                    .onKeyPress(.escape) {
                        guard canShowClear else { return .ignored }
                        performClear()
                        return .handled
                    }

                if let sText = suffixText, !sText.isEmpty {
                    Text(sText)
                        .font(.system(size: size.fontSize - 0.5, weight: .medium, design: .monospaced))
                        .foregroundColor(.white.opacity(0.46))
                        .lineLimit(1)
                }

                if canShowClear {
                    Button(action: performClear) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12, weight: .medium))
                            .frame(width: min(24, size.height - 6), height: min(24, size.height - 6))
                            .foregroundColor(.white.opacity(0.48))
                            .background(Color.white.opacity(0.001))
                            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                    .buttonStyle(NotchGhostActionStyle())
                    .help("Clear (Esc)")
                    .transition(.scale(scale: 0.72).combined(with: .opacity))
                }

                if copyable {
                    Button(action: performCopy) {
                        Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 11, weight: isCopied ? .bold : .medium))
                            .frame(width: min(24, size.height - 6), height: min(24, size.height - 6))
                            .foregroundColor(
                                isCopied
                                    ? Color(red: 0.49, green: 0.81, blue: 0.62)
                                    : .white.opacity(0.50)
                            )
                            .contentTransition(.symbolEffect(.replace))
                            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                    .buttonStyle(NotchGhostActionStyle())
                    .disabled(isDisabled || text.isEmpty)
                    .help(isCopied ? "Copied" : "Copy")
                }
            }
            .padding(.leading, size.horizontalPadding)
            .padding(.trailing, hasTrailingAction ? max(4, size.horizontalPadding - 4) : size.horizontalPadding)
            .frame(height: size.height)
            .background(
                RoundedRectangle(cornerRadius: size.cornerRadius, style: .continuous)
                    .fill(boxBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: size.cornerRadius, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: borderWidth)
            )
            .shadow(color: Color.black.opacity(isReadOnly || isDisabled ? 0.16 : 0.38), radius: 2, x: 0, y: 1)
            .offset(x: nudgeOffset)
            .opacity(isDisabled ? 0.55 : 1.0)
            .contentShape(RoundedRectangle(cornerRadius: size.cornerRadius, style: .continuous))
            .onTapGesture {
                guard !isDisabled && !isReadOnly else { return }
                isFocused = true
            }
            .onHover { hovering in
                withAnimation(.easeOut(duration: 0.14)) {
                    isHovered = hovering
                }
            }
            .animation(.easeOut(duration: 0.14), value: isFocused)
            .animation(.easeOut(duration: 0.14), value: canShowClear)
            .onChange(of: isInvalid) { _, invalidNow in
                if invalidNow {
                    triggerInvalidNudge()
                }
            }

            if activeMessage != nil || (showCounter && maxLength != nil) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if let msg = activeMessage {
                        Text(msg)
                            .font(.system(size: 10.5, weight: .regular, design: .rounded))
                            .foregroundColor(
                                isInvalid
                                    ? Color(red: 1.0, green: 0.54, blue: 0.48)
                                    : .white.opacity(0.46)
                            )
                            .lineLimit(2)
                            .transition(.opacity.combined(with: .offset(y: -2)))
                    }

                    Spacer(minLength: 0)

                    if showCounter, let limit = maxLength {
                        Text("\(text.count)/\(limit)")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .monospacedDigit()
                            .foregroundColor(
                                text.count > limit
                                    ? Color(red: 1.0, green: 0.54, blue: 0.48)
                                    : (text.count == limit ? .white.opacity(0.65) : .white.opacity(0.32))
                            )
                    }
                }
                .animation(.easeOut(duration: 0.22), value: activeMessage)
            }
        }
    }

    // MARK: - Surface & Hairline Edge States (Dark Mode Clean Spec)

    private var boxBackground: Color {
        if isReadOnly || isDisabled {
            return Color.white.opacity(0.03)
        }
        return Color(red: 0.085, green: 0.095, blue: 0.125).opacity(0.86)
    }

    private var borderColor: Color {
        if isInvalid {
            return isFocused
                ? Color(red: 1.0, green: 0.39, blue: 0.41).opacity(0.78)
                : Color(red: 1.0, green: 0.42, blue: 0.37).opacity(0.52)
        }
        if isDisabled || isReadOnly {
            return Color.white.opacity(0.11)
        }
        if isFocused {
            // Focus firms up the edge cleanly – NO glow ring
            return Color.white.opacity(0.34)
        }
        if isHovered {
            return Color.white.opacity(0.22)
        }
        return Color.white.opacity(0.14)
    }

    private var borderWidth: CGFloat {
        (isFocused || isInvalid) ? 1.0 : 0.65
    }

    // MARK: - Actions

    private func performClear() {
        text = ""
        isFocused = true
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .default)
        onClear?()
    }

    private func performCopy() {
        guard !text.isEmpty else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .default)
        withAnimation(.easeOut(duration: 0.18)) {
            isCopied = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            withAnimation(.easeOut(duration: 0.18)) {
                isCopied = false
            }
        }
    }

    private func triggerInvalidNudge() {
        withAnimation(.easeOut(duration: 0.09)) { nudgeOffset = -3 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) {
            withAnimation(.easeOut(duration: 0.11)) { nudgeOffset = 2 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.20) {
            withAnimation(.easeOut(duration: 0.11)) { nudgeOffset = 0 }
        }
    }
}

private struct NotchGhostActionStyle: ButtonStyle {
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(Color.white.opacity(configuration.isPressed ? 0.12 : (hovered ? 0.07 : 0.0)))
            )
            .scaleEffect(configuration.isPressed ? 0.92 : 1.0)
            .animation(.easeOut(duration: 0.12), value: hovered)
            .animation(.easeOut(duration: 0.10), value: configuration.isPressed)
            .onHover { hovered = $0 }
    }
}
