import SwiftUI

enum MarketsSubMode: String, CaseIterable, Identifiable {
    case watchlist = "Stocks & Crypto"
    case currency = "Currency"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .watchlist: return "chart.line.uptrend.xyaxis"
        case .currency: return "dollarsign.arrow.circlepath"
        }
    }
}

struct MarketsHubView: View {
    @ObservedObject var marketService: MarketWatchService
    @ObservedObject var currencyService: CurrencyService
    @Binding var subMode: MarketsSubMode

    @Namespace private var modeNS
    @State private var tickerInput: String = ""
    @State private var selectedKind: MarketAssetKind = .stock

    private let columns = [
        GridItem(.flexible(), spacing: 9),
        GridItem(.flexible(), spacing: 9)
    ]

    var body: some View {
        VStack(spacing: 8) {
            // Top Liquid Glass sub-mode switcher + refresh controls
            HStack(spacing: 8) {
                HStack(spacing: 2) {
                    ForEach(MarketsSubMode.allCases) { mode in
                        let isSelected = (subMode == mode)
                        Button(action: {
                            withAnimation(NotchSpring.snappy) {
                                subMode = mode
                            }
                            if mode == .watchlist {
                                marketService.refreshIfStale()
                            } else {
                                currencyService.refreshRatesIfStale()
                            }
                        }) {
                            HStack(spacing: 5) {
                                Image(systemName: mode.icon)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(isSelected ? .white : .white.opacity(0.55))
                                Text(mode.rawValue)
                                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium, design: .rounded))
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4.5)
                            .foregroundColor(isSelected ? .white : .white.opacity(0.58))
                            .background {
                                if isSelected {
                                    Capsule()
                                        .fill(Color.white.opacity(0.15))
                                        .overlay(
                                            Capsule()
                                                .strokeBorder(
                                                    LinearGradient(
                                                        colors: [Color.white.opacity(0.32), Color.white.opacity(0.08)],
                                                        startPoint: .top,
                                                        endPoint: .bottom
                                                    ),
                                                    lineWidth: 0.85
                                                )
                                        )
                                        .matchedGeometryEffect(id: "marketsSubPill", in: modeNS)
                                }
                            }
                            .contentShape(Capsule())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.96))
                    }
                }
                .padding(2.5)
                .background(
                    ZStack {
                        Capsule().fill(Color.black.opacity(0.32))
                        Capsule().fill(.ultraThinMaterial)
                    }
                )
                .overlay(
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.18), Color.white.opacity(0.05)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 0.8
                        )
                )

                Spacer()

                if subMode == .watchlist {
                    if let err = marketService.addErrorMessage {
                        Text(err)
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundColor(Color(red: 0.98, green: 0.45, blue: 0.42))
                            .lineLimit(1)
                    }

                    Button(action: { marketService.refreshAll() }) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 9.5, weight: .semibold))
                                .rotationEffect(.degrees(marketService.isRefreshing ? 360 : 0))
                                .animation(
                                    marketService.isRefreshing
                                        ? .linear(duration: 0.85).repeatForever(autoreverses: false)
                                        : .default,
                                    value: marketService.isRefreshing
                                )
                            Text(refreshTimestampText)
                                .font(.system(size: 9.5, weight: .medium, design: .rounded))
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .background(Color.white.opacity(0.08))
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.7))
                        .foregroundColor(.white.opacity(0.75))
                        .clipShape(Capsule())
                        .contentShape(Capsule())
                    }
                    .buttonStyle(TactileSpringButtonStyle(scale: 0.95))
                    .help("Refresh live stock & crypto quotes")
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 2)

            // Active sub-mode body
            Group {
                switch subMode {
                case .watchlist:
                    watchlistBody
                        .transition(.liquidMorph)
                case .currency:
                    CurrencyView(currency: currencyService)
                        .transition(.liquidMorph)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(NotchSpring.snappy, value: subMode)
        }
    }

    // MARK: - Live Stocks & Crypto Watchlist

    private var watchlistBody: some View {
        VStack(spacing: 8) {
            // Compact Add Ticker bar + quick presets
            HStack(spacing: 6) {
                // Stock / Crypto mini selector
                HStack(spacing: 1) {
                    ForEach(MarketAssetKind.allCases) { kind in
                        let active = (selectedKind == kind)
                        Button(action: {
                            withAnimation(NotchSpring.snappy) {
                                selectedKind = kind
                            }
                        }) {
                            Text(kind.rawValue)
                                .font(.system(size: 9.5, weight: active ? .semibold : .medium, design: .rounded))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4.5)
                                .background(active ? Color.white.opacity(0.16) : Color.clear)
                                .foregroundColor(active ? .white : .white.opacity(0.52))
                                .clipShape(Capsule())
                                .contentShape(Capsule())
                        }
                        .buttonStyle(TactileSpringButtonStyle(scale: 0.95))
                    }
                }
                .padding(2)
                .background(Color.black.opacity(0.30))
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.10), lineWidth: 0.75))
                .clipShape(Capsule())

                // Ticker input
                HStack(spacing: 5) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.42))
                    TextField(
                        selectedKind == .crypto
                            ? "Add crypto (e.g. BTC, DOGE, XRP)"
                            : "Add ticker (e.g. AAPL, 0700.HK, TSLA)",
                        text: $tickerInput
                    )
                    .textFieldStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white)
                    .onSubmit { submitTicker() }
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5.5)
                .background(Color.black.opacity(0.28))
                .overlay(
                    RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.11), lineWidth: 0.75)
                )
                .clipShape(RoundedRectangle(cornerRadius: 8.5, style: .continuous))

                let canAdd = !tickerInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                Button(action: submitTicker) {
                    HStack(spacing: 3.5) {
                        Image(systemName: "plus")
                            .font(.system(size: 9, weight: .bold))
                        Text("Add")
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5.5)
                    .background(canAdd ? Color.white.opacity(0.92) : Color.white.opacity(0.10))
                    .foregroundColor(canAdd ? .black : .white.opacity(0.40))
                    .clipShape(Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(TactileSpringButtonStyle(scale: 0.95))
                .disabled(!canAdd)

                // Quick-add chips for popular tickers not yet in watchlist
                let missingPresets = MarketWatchService.quickPresets.filter { preset in
                    !marketService.items.contains(where: { $0.symbol.caseInsensitiveCompare(preset.symbol) == .orderedSame })
                }
                if !missingPresets.isEmpty {
                    HStack(spacing: 4) {
                        ForEach(missingPresets.prefix(3), id: \.symbol) { preset in
                            Button(action: {
                                marketService.addTicker(raw: preset.symbol, preferredKind: preset.kind)
                            }) {
                                Text("+\(preset.symbol)")
                                    .font(.system(size: 9.5, weight: .medium, design: .rounded))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 4.5)
                                    .background(Color.white.opacity(0.06))
                                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.10), lineWidth: 0.65))
                                    .foregroundColor(.white.opacity(0.68))
                                    .clipShape(Capsule())
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(TactileSpringButtonStyle(scale: 0.94))
                            .help("Add \(preset.name) (\(preset.symbol))")
                        }
                    }
                }
            }
            .padding(.horizontal, 16)

            // Watchlist Grid
            if marketService.items.isEmpty {
                VStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.06))
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.8))
                            .frame(width: 40, height: 40)
                        Image(systemName: "chart.line.uptrend.xyaxis")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.white.opacity(0.48))
                    }
                    Text("No tickers watched yet")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.84))
                    Text("Add US stocks (AAPL, NVDA), HK stocks (0700.HK), or crypto (BTC, ETH, SOL) above.")
                        .font(.system(size: 10.5))
                        .foregroundColor(.white.opacity(0.45))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .liquidGlassSurface(cornerRadius: 13, tint: .white, tintOpacity: 0.035)
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            } else {
                PullToRefreshContainer(
                    isRefreshing: marketService.isRefreshing,
                    dots: 6,
                    spinSpeed: 58,
                    accentColor: Color(red: 0.56, green: 0.88, blue: 1.0),
                    onRefresh: { marketService.refreshAll() }
                ) {
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVGrid(columns: columns, spacing: 8) {
                            ForEach(Array(marketService.items.enumerated()), id: \.element.id) { idx, item in
                                MarketTickerCard(
                                    item: item,
                                    onTogglePin: { marketService.togglePin(item.id) },
                                    onRemove: { marketService.removeItem(item.id) }
                                )
                                .staggeredEntrance(index: idx)
                                .transition(.autoAnimateItem)
                                .scrollDrivenDepth()
                            }
                        }
                        .autoAnimateList(value: marketService.items.map(\.id))
                        .padding(.horizontal, 16)
                        .padding(.bottom, 12)
                    }
                }
            }
        }
    }

    private func submitTicker() {
        let trimmed = tickerInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        marketService.addTicker(raw: trimmed, preferredKind: selectedKind)
        tickerInput = ""
    }

    private var refreshTimestampText: String {
        if marketService.isRefreshing {
            return "Updating…"
        }
        guard let date = marketService.lastRefreshDate else {
            return "Refresh"
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }
}

// MARK: - Individual Liquid Glass Stock / Crypto Card

private struct MarketTickerCard: View {
    let item: MarketWatchItem
    let onTogglePin: () -> Void
    let onRemove: () -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            // Left: Symbol, badge & name
            VStack(alignment: .leading, spacing: 2.5) {
                HStack(spacing: 5) {
                    Text(item.symbol)
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)

                    MetalBadge(
                        text: item.kind == .crypto ? "CRYPTO" : "STOCK",
                        preset: item.kind == .crypto ? .gold : .silver
                    )
                }

                Text(item.displayName)
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.50))
                    .lineLimit(1)
            }
            .frame(minWidth: 92, alignment: .leading)

            // Center: Live Mini Sparkline Chart
            MarketSparkline(values: item.sparkline, color: item.trendColor)
                .frame(width: 64, height: 24)

            Spacer(minLength: 2)

            // Right: Live Price + % Change Pill
            VStack(alignment: .trailing, spacing: 2.5) {
                Text(item.formattedPrice)
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.95))
                    .lineLimit(1)
                    .contentTransition(.numericText())

                if let err = item.errorMessage, item.price == nil {
                    Text(err)
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundColor(.white.opacity(0.42))
                } else {
                    HStack(spacing: 2) {
                        Image(systemName: item.isPositive ? "arrow.up.right" : "arrow.down.right")
                            .font(.system(size: 7.5, weight: .bold))
                        Text(item.formattedChange)
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    }
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 1.5)
                    .background(item.trendColor.opacity(0.16))
                    .foregroundColor(item.trendColor)
                    .clipShape(Capsule())
                }
            }

            // Pin to notch & remove controls
            VStack(spacing: 4) {
                Button(action: onTogglePin) {
                    Image(systemName: item.isPinnedToNotch ? "pin.fill" : "pin")
                        .font(.system(size: 9, weight: .semibold))
                        .frame(width: 19, height: 19)
                        .background(item.isPinnedToNotch ? Color.white.opacity(0.22) : Color.white.opacity(isHovered ? 0.10 : 0.05))
                        .foregroundColor(item.isPinnedToNotch ? .white : .white.opacity(isHovered ? 0.78 : 0.45))
                        .clipShape(Circle())
                }
                .buttonStyle(TactileSpringButtonStyle(scale: 0.90))
                .help(item.isPinnedToNotch ? "Unpin from notch" : "Pin live price to notch")

                Button(action: onRemove) {
                    Image(systemName: "xmark")
                        .font(.system(size: 8, weight: .bold))
                        .frame(width: 19, height: 19)
                        .background(Color.white.opacity(isHovered ? 0.10 : 0.04))
                        .foregroundColor(.white.opacity(isHovered ? 0.72 : 0.36))
                        .clipShape(Circle())
                }
                .buttonStyle(TactileSpringButtonStyle(scale: 0.90))
                .help("Remove \(item.symbol)")
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8.5)
        .liquidGlassSurface(
            cornerRadius: 12.5,
            tint: .white,
            tintOpacity: item.isPinnedToNotch ? 0.075 : 0.045
        )
        .borderBeam(
            size: .sm,
            colorVariant: .ocean,
            strength: 0.68,
            active: item.isPinnedToNotch,
            cornerRadius: 15.5,
            duration: 5.2
        )
        .cursorSpecularGlow(cornerRadius: 12.5, color: .white)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.14)) {
                isHovered = hovering
            }
        }
    }
}

// MARK: - Anime.js-Inspired Animated Vector Sparkline

private struct MarketSparkline: View {
    let values: [Double]
    let color: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawProgress: CGFloat = 0

    var body: some View {
        ZStack {
            // Subtle dashed telemetry reference baseline & soft area fill
            Canvas { context, size in
                var baseline = Path()
                baseline.move(to: CGPoint(x: 0, y: size.height * 0.5))
                baseline.addLine(to: CGPoint(x: size.width, y: size.height * 0.5))
                context.stroke(
                    baseline,
                    with: .color(Color.white.opacity(0.08)),
                    style: StrokeStyle(lineWidth: 0.6, dash: [2, 3])
                )

                guard values.count >= 2 else { return }
                var area = SparklineCurveShape(values: values).path(in: CGRect(origin: .zero, size: size))
                area.addLine(to: CGPoint(x: size.width, y: size.height))
                area.addLine(to: CGPoint(x: 0, y: size.height))
                area.closeSubpath()

                context.fill(
                    area,
                    with: .linearGradient(
                        Gradient(colors: [color.opacity(0.24), color.opacity(0.0)]),
                        startPoint: CGPoint(x: 0, y: 0),
                        endPoint: CGPoint(x: 0, y: size.height)
                    )
                )
            }
            .opacity(Double(drawProgress))

            // Anime.js-style left-to-right vector path stroke draw
            SparklineCurveShape(values: values)
                .trim(from: 0, to: reduceMotion ? 1.0 : drawProgress)
                .stroke(
                    color.opacity(values.count >= 2 ? 0.95 : 0.16),
                    style: StrokeStyle(lineWidth: values.count >= 2 ? 1.6 : 1.0, lineCap: .round, lineJoin: .round)
                )

            // Glowing live quote beacon revealed at the rightmost tip
            if values.count >= 2 {
                GeometryReader { geo in
                    let minV = values.min() ?? 0
                    let maxV = values.max() ?? 1
                    let span = max(maxV - minV, max(abs(minV) * 0.001, 0.000001))
                    let padY: CGFloat = 2.5
                    let usableH = max(1, geo.size.height - padY * 2)
                    let lastNorm = CGFloat(((values.last ?? minV) - minV) / span)
                    let tipY = geo.size.height - padY - lastNorm * usableH

                    ZStack {
                        Circle()
                            .fill(color.opacity(0.32))
                            .frame(width: 8, height: 8)
                        Circle()
                            .fill(Color.white)
                            .frame(width: 3.6, height: 3.6)
                    }
                    .position(x: geo.size.width, y: tipY)
                    .scaleEffect(drawProgress > 0.92 || reduceMotion ? 1.0 : 0.01)
                    .opacity(drawProgress > 0.85 || reduceMotion ? 1.0 : 0.0)
                }
            }
        }
        .onAppear {
            triggerDraw()
        }
        .onChange(of: values) { _, _ in
            triggerDraw()
        }
    }

    private func triggerDraw() {
        if reduceMotion {
            drawProgress = 1.0
            return
        }
        drawProgress = 0.0
        withAnimation(.easeOut(duration: 0.62)) {
            drawProgress = 1.0
        }
    }
}
