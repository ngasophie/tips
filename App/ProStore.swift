import Foundation
import Observation
import StoreKit

enum ProPlan: String, CaseIterable, Identifiable {
    case yearly = "com.ngatrinh.counted.pro.yearly"
    case monthly = "com.ngatrinh.counted.pro.monthly"
    var id: String { rawValue }
}

/// Counted Pro: an auto-renewing subscription (monthly or yearly), bought through StoreKit 2.
@MainActor
@Observable
final class ProStore {
    private(set) var isPro = false
    private(set) var prices: [ProPlan: String] = [:]
    private(set) var isWorking = false
    private(set) var message: String?
    @ObservationIgnored private var products: [ProPlan: Product] = [:]
    @ObservationIgnored private var updates: Task<Void, Never>?
    @ObservationIgnored private var started = false
    @ObservationIgnored private var forced: Bool?

    func start() {
        guard !started else { return }
        started = true
        updates = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let t) = update { await t.finish() }
                await self?.refresh()
            }
        }
        Task {
            await loadProducts()
            await refresh()
        }
    }

    func loadProducts() async {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-fakeprices") {
            prices = [.yearly: "$17.99", .monthly: "$2.99"]
            return
        }
        #endif
        do {
            let found = try await Product.products(for: ProPlan.allCases.map(\.rawValue))
            for p in found { if let plan = ProPlan(rawValue: p.id) { products[plan] = p; prices[plan] = p.displayPrice } }
            if products.isEmpty { message = "The prices could not be loaded. Check your connection and try again." }
        } catch {
            message = "The prices could not be loaded. Check your connection and try again."
        }
    }

    func refresh() async {
        var active = false
        for await entitlement in Transaction.currentEntitlements {
            if case .verified(let t) = entitlement, ProPlan(rawValue: t.productID) != nil, t.revocationDate == nil { active = true }
        }
        isPro = forced ?? active
    }

    /// True when the purchase went through.
    func purchase(_ plan: ProPlan) async -> Bool {
        guard let product = products[plan] else {
            if prices.isEmpty { await loadProducts() }
            return false
        }
        isWorking = true
        message = nil
        defer { isWorking = false }
        do {
            switch try await product.purchase() {
            case .success(let result):
                if case .verified(let t) = result {
                    await t.finish()
                    await refresh()
                    return isPro
                }
                message = "The purchase could not be verified."
            case .pending:
                message = "The purchase is waiting for approval."
            default:
                break
            }
        } catch {
            message = "The purchase did not go through. (\(error.localizedDescription))"
        }
        return false
    }

    func restore() async {
        isWorking = true
        message = nil
        defer { isWorking = false }
        do {
            try await AppStore.sync()
            await refresh()
            if !isPro { message = "No subscription was found to restore." }
        } catch {
            message = "Purchases could not be restored. (\(error.localizedDescription))"
        }
    }

    /// Used by the `-pro` launch argument.
    func forcePro(_ value: Bool) { forced = value; isPro = value }
}
