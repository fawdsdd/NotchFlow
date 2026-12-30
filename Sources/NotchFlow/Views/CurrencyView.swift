import AppKit
import SwiftUI

struct CurrencyView: View {
    @ObservedObject var currency: CurrencyService
    @State private var swapRotation: Double = 0

    private let quickAmounts = ["100", "500", "1000", "5000"]

    var body: some View {
        let fromInfo = CurrencyInfo.info(for: currency.fromCode)
        let toInfo = CurrencyInfo.info(for: currency.toCode)

        HStack(spacing: 14) {
            // Left: Primary Interactive Converter Card
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Currency Converter", systemImage: "dollarsign.arrow.circlepath")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(.white.opacity(0.9))
                    Spacer()
                    Button(action: { currency.refreshRates() }) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 10, weight: .semibold))
                                .rotationEffect(.degrees(currency.isRefreshing ? 360 : 0))
                                .animation(
                                    currency.isRefreshing
                                        ? .linear(duration: 0.9).repeatForever(autoreverses: false)
                                        : .default,
                                    value: currency.isRefreshing
                                )
                            Text(rateStatusText)
                                .font(.system(size: 9.5, weight: .medium))
                        }
                        .foregroundColor(.white.opacity(0.55))
                    }
                    .buttonStyle(.plain)
                    .help("Refresh live exchange rates")
                }

                // Amount input + currency selector
                HStack(spacing: 8) {
                    Text(fromInfo.symbol)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.mint)

                    TextField("0", text: $currency.amountText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(.white)

                    currencyMenu(selection: $currency.fromCode)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .liquidGlassSurface(cornerRadius: 12, tint: .mint, tintOpacity: 0.06)

                // Quick amount pills + animated swap button
                HStack(spacing: 6) {
                    ForEach(quickAmounts, id: \.self) { preset in
                        Button(action: {
                            withAnimation(NotchSpring.snappy) {
                                currency.amountText = preset
                            }
                        }) {
                            Text(preset)
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3.5)
                                .background(currency.amountText == preset ? Color.mint.opacity(0.28) : Color.white.opacity(0.07))
                                .foregroundColor(currency.amountText == preset ? .mint : .white.opacity(0.75))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.95))
                    }

                    Spacer()

                    Button(action: {
                        withAnimation(NotchSpring.snappy) {
                            swapRotation += 180
                            currency.swapCurrencies()
                        }
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.up.arrow.down")
                                .font(.system(size: 10.5, weight: .bold))
                                .rotationEffect(.degrees(swapRotation))
                            Text("Swap")
                                .font(.system(size: 10.5, weight: .semibold))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.mint.opacity(0.22))
                        .foregroundColor(.mint)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.95))
                }

                // Converted output card (tap to copy)
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(toInfo.symbol)
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundColor(.mint)
                            Text(CurrencyService.formatMoney(currency.convertedResult, code: toInfo.code))
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                                .contentTransition(.numericText())
                                .animation(NotchSpring.snappy, value: currency.convertedResult)
                        }

                        Text("1 \(fromInfo.code) = \(String(format: "%.4f", currency.unitRate)) \(toInfo.code)")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundColor(.white.opacity(0.58))
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 6) {
                        currencyMenu(selection: $currency.toCode)

                        Button(action: { copyValue(currency.convertedResult, code: toInfo.code) }) {
                            Label(
                                currency.copiedCode == toInfo.code ? "Copied" : "Copy",
                                systemImage: currency.copiedCode == toInfo.code ? "checkmark" : "doc.on.doc"
                            )
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(currency.copiedCode == toInfo.code ? .green : .white.opacity(0.8))
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.95))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .liquidGlassSurface(cornerRadius: 13, tint: .mint, tintOpacity: 0.11, accentBorder: .mint, elevated: true)
                .cursorSpecularGlow(cornerRadius: 13, color: .mint)

                Spacer(minLength: 0)
            }
            .frame(width: 318)

            Rectangle()
                .fill(Color.white.opacity(0.10))
                .frame(width: 1)
                .padding(.vertical, 6)

            // Right: Live Multi-Currency Quick Board
            VStack(alignment: .leading, spacing: 8) {
                Text("Quick Board (\(currency.amountText.isEmpty ? "0" : currency.amountText) \(fromInfo.code))")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white.opacity(0.85))

                let gridCols = [
                    GridItem(.flexible(), spacing: 8),
                    GridItem(.flexible(), spacing: 8)
                ]

                LazyVGrid(columns: gridCols, spacing: 8) {
                    ForEach(Array(currency.quickConversions.enumerated()), id: \.element.info.code) { idx, entry in
                        Button(action: {
                            copyValue(entry.value, code: entry.info.code)
                        }) {
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Text("\(entry.info.flag) \(entry.info.code)")
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .foregroundColor(.white.opacity(0.92))
                                    Spacer()
                                    if currency.copiedCode == entry.info.code {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 10))
                                            .foregroundColor(.green)
                                            .symbolEffect(.bounce, value: currency.copiedCode)
                                    } else {
                                        Text(entry.info.symbol)
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundColor(.mint.opacity(0.85))
                                    }
                                }

                                Text(CurrencyService.formatMoney(entry.value, code: entry.info.code))
                                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                                    .contentTransition(.numericText())
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .liquidGlassSurface(
                                cornerRadius: 11,
                                tint: .mint,
                                tintOpacity: currency.toCode == entry.info.code ? 0.10 : 0.05,
                                accentBorder: currency.toCode == entry.info.code ? .mint : nil
                            )
                            .cursorSpecularGlow(cornerRadius: 11, color: .mint)
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.97))
                        .staggeredEntrance(index: idx)
                        .help("Click to copy \(entry.info.code) value")
                    }
                }

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .padding(.top, 4)
    }

    private func currencyMenu(selection: Binding<String>) -> some View {
        let info = CurrencyInfo.info(for: selection.wrappedValue)
        return Menu {
            ForEach(CurrencyInfo.supported) { item in
                Button(action: {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        selection.wrappedValue = item.code
                    }
                }) {
                    Text("\(item.flag) \(item.code) — \(item.name)")
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(info.flag)
                Text(info.code)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                Image(systemName: "chevron.down")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundColor(.white.opacity(0.6))
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(Color.white.opacity(0.14))
            .foregroundColor(.white)
            .clipShape(Capsule())
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
    }

    private var rateStatusText: String {
        if currency.isRefreshing { return "Updating…" }
        guard let date = currency.lastUpdated else { return "Offline rates" }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return "Live · \(formatter.localizedString(for: date, relativeTo: Date()))"
    }

    private func copyValue(_ value: Double, code: String) {
        let formatted = CurrencyService.formatMoney(value, code: code)
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(formatted, forType: .string)
        currency.markCopied(code: code)
    }
}
