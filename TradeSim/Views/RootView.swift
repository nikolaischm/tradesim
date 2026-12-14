import SwiftUI

struct RootView: View {
    @EnvironmentObject var store: PortfolioStore
    @EnvironmentObject var market: MarketService
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Group {
            if store.onboarded {
                TabView {
                    PortfolioView()
                        .tabItem { Label("Portfolio", systemImage: "chart.pie.fill") }
                    MarketsView()
                        .tabItem { Label("Märkte", systemImage: "chart.line.uptrend.xyaxis") }
                    HistoryView()
                        .tabItem { Label("Verlauf", systemImage: "clock.arrow.circlepath") }
                    SettingsView()
                        .tabItem { Label("Konto", systemImage: "person.crop.circle") }
                }
                .tint(Theme.accent)
            } else {
                OnboardingView()
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { market.start() }
        .onChange(of: phase) { _, p in
            if p == .active { market.reconnect() }
        }
        .onReceive(market.$quotes) { q in
            store.tick(q.mapValues(\.price))
        }
        .overlay(alignment: .top) {
            if let n = store.notice {
                Text(n)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16).padding(.vertical, 12)
                    .background(Theme.card2)
                    .clipShape(Capsule())
                    .shadow(radius: 10)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .task(id: n) {
                        try? await Task.sleep(nanoseconds: 3_000_000_000)
                        withAnimation { store.notice = nil }
                    }
            }
        }
        .animation(.spring(duration: 0.35), value: store.notice)
    }
}

struct OnboardingView: View {
    @EnvironmentObject var store: PortfolioStore
    @State private var amount: Double = 10
    @State private var custom = ""

    private let presets: [Double] = [10, 100, 1_000, 10_000]

    var body: some View {
        VStack(spacing: 28) {
            Spacer()
            ZStack {
                RoundedRectangle(cornerRadius: 26).fill(Theme.accent).frame(width: 96, height: 96)
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.system(size: 44, weight: .bold)).foregroundStyle(.black)
            }
            VStack(spacing: 8) {
                Text("Willkommen bei TradeSim").font(.title.bold())
                Text("Handle Krypto & Aktien mit Live-Kursen – nur mit Spielgeld.")
                    .foregroundStyle(Theme.text2).multilineTextAlignment(.center)
            }
            VStack(alignment: .leading, spacing: 12) {
                Text("Startkapital").font(.headline)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(presets, id: \.self) { p in
                        Button {
                            amount = p; custom = ""
                        } label: {
                            Text(Fmt.eur(p))
                                .font(.headline)
                                .frame(maxWidth: .infinity).padding(.vertical, 14)
                                .foregroundStyle(amount == p && custom.isEmpty ? .black : .white)
                                .background(amount == p && custom.isEmpty ? Theme.accent : Theme.card)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                        .buttonStyle(.plain)
                    }
                }
                TextField("Eigener Betrag in €", text: $custom)
                    .keyboardType(.decimalPad)
                    .padding(14)
                    .background(Theme.card)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            Spacer()
            Button {
                let c = Double(custom.replacingOccurrences(of: ",", with: ".")) ?? 0
                store.reset(capital: c > 0 ? c : amount)
            } label: {
                Text("Los geht's")
                    .font(.headline).foregroundStyle(.black)
                    .frame(maxWidth: .infinity).padding(.vertical, 16)
                    .background(Theme.accent).clipShape(Capsule())
            }
        }
        .padding(24)
        .background(Theme.bg.ignoresSafeArea())
    }
}
