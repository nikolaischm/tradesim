import SwiftUI

struct TradeSheet: View {
    let asset: Asset
    @EnvironmentObject var store: PortfolioStore
    @EnvironmentObject var market: MarketService
    @Environment(\.dismiss) private var dismiss

    @State private var leveraged: Bool
    @State private var side: Side
    @State private var leverage: Double = 10
    @State private var amountText = ""
    @State private var error: String?
    @FocusState private var focused: Bool

    init(asset: Asset, side: Side, leveraged: Bool) {
        self.asset = asset
        _side = State(initialValue: side)
        _leveraged = State(initialValue: leveraged)
    }

    private var price: Double? { market.price(asset.id) }
    private var amount: Double { Double(amountText.replacingOccurrences(of: ",", with: ".")) ?? 0 }
    private var lev: Double { leveraged ? leverage : 1 }
    private var effSide: Side { leveraged ? side : .long }
    private var notional: Double { amount * lev }
    private var fee: Double { notional * PortfolioStore.feeRate }

    private var liqPrice: Double? {
        guard leveraged, let p = price else { return nil }
        let mm = PortfolioStore.maintenance
        return effSide == .long ? p * (1 - 1 / lev + mm) : p * (1 + 1 / lev - mm)
    }

    private var chips: [Double] {
        [2, 5, 10, 25, 50, 100].filter { $0 <= Double(asset.maxLeverage) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    Picker("", selection: $leveraged) {
                        Text("Kaufen").tag(false)
                        Text("Hebel").tag(true)
                    }
                    .pickerStyle(.segmented)

                    HStack {
                        AssetIcon(asset: asset, size: 28)
                        Text(asset.name).font(.headline)
                        Spacer()
                        Text(price.map(Fmt.eur) ?? "–").monospacedDigit().foregroundStyle(Theme.text2)
                    }

                    if leveraged { leverageSection }

                    VStack(spacing: 6) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            TextField("0", text: $amountText)
                                .keyboardType(.decimalPad)
                                .focused($focused)
                                .multilineTextAlignment(.center)
                                .font(.system(size: 52, weight: .bold, design: .rounded))
                                .fixedSize()
                            Text("€").font(.system(size: 34, weight: .bold, design: .rounded))
                                .foregroundStyle(Theme.text2)
                        }
                        .frame(maxWidth: .infinity)
                        .onTapGesture { focused = true }
                        Text("Verfügbar: \(Fmt.eur(store.cash))")
                            .font(.subheadline).foregroundStyle(Theme.text2)
                    }

                    HStack(spacing: 8) {
                        ForEach([0.25, 0.5, 0.75, 1.0], id: \.self) { f in
                            Button {
                                let m = floor(store.maxMargin(leverage: lev) * f * 100) / 100
                                amountText = String(format: "%.2f", m).replacingOccurrences(of: ".", with: ",")
                            } label: {
                                Text(f == 1 ? "Max" : "\(Int(f * 100)) %")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity).padding(.vertical, 10)
                                    .background(Theme.card).clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Card {
                        VStack(spacing: 12) {
                            InfoRow(title: "Positionsgröße", value: Fmt.eur(notional))
                            InfoRow(title: "Menge",
                                    value: price.map { "\(Fmt.qty(notional / $0)) \(asset.id)" } ?? "–")
                            InfoRow(title: "Gebühr (0,1 %)", value: Fmt.eur(fee))
                            if let liq = liqPrice {
                                InfoRow(title: "Liquidationspreis", value: Fmt.eur(liq), color: Theme.red)
                            }
                            InfoRow(title: "Gesamt abgebucht", value: Fmt.eur(amount + fee))
                        }
                    }

                    if leveraged {
                        Text("Bei \(Fmt.lev(lev)) Hebel reicht eine Kursbewegung von ca. \(String(format: "%.1f", 100 / lev).replacingOccurrences(of: ".", with: ",")) % gegen dich und dein Einsatz ist weg (Liquidation).")
                            .font(.caption).foregroundStyle(Theme.text2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if let error {
                        Text(error).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.red)
                    }
                }
                .padding()
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle(leveraged ? "Hebel-Trade" : "Kaufen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Fertig") { focused = false }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button(action: submit) {
                    Text(buttonTitle)
                        .font(.headline)
                        .foregroundStyle(effSide == .short ? .white : .black)
                        .frame(maxWidth: .infinity).padding(.vertical, 16)
                        .background(effSide == .short ? Theme.red : Theme.accent)
                        .clipShape(Capsule())
                        .opacity(amount > 0 && price != nil ? 1 : 0.4)
                }
                .disabled(amount <= 0 || price == nil)
                .padding()
                .background(Theme.bg)
            }
            .onAppear { focused = true }
        }
    }

    private var leverageSection: some View {
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                sideButton(.long, "Long", "arrow.up.right", Theme.accent)
                sideButton(.short, "Short", "arrow.down.right", Theme.red)
            }
            VStack(spacing: 8) {
                HStack {
                    Text("Hebel").foregroundStyle(Theme.text2)
                    Spacer()
                    Text(Fmt.lev(leverage))
                        .font(.title2.bold()).monospacedDigit()
                        .foregroundStyle(effSide == .long ? Theme.accent : Theme.red)
                }
                Slider(value: $leverage, in: 1...Double(asset.maxLeverage), step: 1)
                    .tint(effSide == .long ? Theme.accent : Theme.red)
                    .onChange(of: leverage) { _, _ in UISelectionFeedbackGenerator().selectionChanged() }
                HStack(spacing: 6) {
                    ForEach(chips, id: \.self) { c in
                        Button { leverage = c } label: {
                            Text(Fmt.lev(c))
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity).padding(.vertical, 7)
                                .foregroundStyle(leverage == c ? .black : .white)
                                .background(leverage == c ? (effSide == .long ? Theme.accent : Theme.red) : Theme.card2)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(16)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 18))
        }
    }

    private func sideButton(_ s: Side, _ title: String, _ icon: String, _ color: Color) -> some View {
        Button { side = s } label: {
            Label(title, systemImage: icon)
                .font(.headline)
                .frame(maxWidth: .infinity).padding(.vertical, 12)
                .foregroundStyle(side == s ? (s == .long ? .black : .white) : Theme.text2)
                .background(side == s ? color : Theme.card)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var buttonTitle: String {
        if !leveraged { return "\(asset.name) kaufen" }
        return "\(effSide == .long ? "Long" : "Short") \(Fmt.lev(lev)) eröffnen"
    }

    private func submit() {
        do {
            try store.open(asset: asset, side: effSide, leverage: lev, spot: !leveraged,
                           margin: amount, price: price)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            dismiss()
        } catch {
            self.error = error.localizedDescription
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
    }
}
