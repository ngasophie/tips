import Foundation
import Observation
import RevenueCat
import StoreKit

/// One subscription option on the paywall, whichever store it came from.
struct ProPlan: Identifiable, Sendable {
    let id: String
    let price: Decimal
    /// "$29.99", in the shopper's own currency.
    let displayPrice: String
    let currencyCode: String?
    /// The store's own locale for this price, so "a month" matches the main price.
    let localeIdentifier: String?

    /// Another amount in the same currency, e.g. the price per month.
    func formatted(_ amount: Decimal) -> String {
        guard let currencyCode else { return amount.formatted(.number.precision(.fractionLength(2))) }
        let locale = localeIdentifier.map { Locale(identifier: $0) } ?? .current
        return amount.formatted(.currency(code: currencyCode).locale(locale))
    }
}

/// Counted Pro subscriptions.
///
/// With a RevenueCat key every purchase goes through RevenueCat (offering "default",
/// entitlement "counted_pro"), so revenue shows in its dashboard. Without a key (unit tests,
/// or a build before RevenueCat is set up) it uses StoreKit 2 directly.
@MainActor
@Observable
final class ProStore {
    static let monthlyID = "com.ngatrinh.counted.pro.monthly"
    static let yearlyID = "com.ngatrinh.counted.pro.yearly"
    static let displayOrder = [yearlyID, monthlyID]
    /// The RevenueCat entitlement every Pro plan unlocks.
    static let entitlementID = "counted_pro"

    private(set) var products: [ProPlan] = []
    private(set) var isPro = false
    private(set) var isWorking = false
    private(set) var message: String?
    /// Called whenever the entitlement is re-checked.
    @ObservationIgnored var onChange: ((Bool) -> Void)?

    /// The subscription plans, best value first.
    var plans: [ProPlan] { Self.displayOrder.compactMap { id in products.first { $0.id == id } } }

    /// True when purchases go through RevenueCat.
    let usesRevenueCat: Bool
    @ObservationIgnored private let apiKey: String?
    @ObservationIgnored private var updatesTask: Task<Void, Never>?
    @ObservationIgnored private var customerTask: Task<Void, Never>?
    @ObservationIgnored private var storeKitProducts: [String: Product] = [:]
    @ObservationIgnored private var packages: [String: Package] = [:]
    @ObservationIgnored private var started = false

    /// `apiKey` is RevenueCat's public SDK key (`appl_…`, or `test_…` for its Test Store);
    /// nil or empty uses StoreKit 2 directly.
    init(apiKey: String? = nil) {
        let key = apiKey?.trimmingCharacters(in: .whitespaces)
        self.apiKey = key?.isEmpty == false ? key : nil
        self.usesRevenueCat = self.apiKey != nil
    }

    func start() {
        guard !started else { return }
        started = true
        if let apiKey {
            #if DEBUG
            Purchases.logLevel = .debug
            #else
            Purchases.logLevel = .warn
            #endif
            Purchases.configure(withAPIKey: apiKey)
            customerTask = Task { [weak self] in
                for await info in Purchases.shared.customerInfoStream {
                    self?.apply(info)
                }
            }
        } else {
            updatesTask = Task { [weak self] in
                for await update in Transaction.updates {
                    if case .verified(let transaction) = update { await transaction.finish() }
                    await self?.refresh()
                }
            }
        }
        Task {
            await loadProducts()
            await refresh()
        }
    }

    func product(_ id: String) -> ProPlan? {
        products.first { $0.id == id }
    }

    func loadProducts() async {
        #if DEBUG
        // `-fakeprices` shows the real US prices without a store, for screenshots.
        if ProcessInfo.processInfo.arguments.contains("-fakeprices") {
            func plan(_ id: String, _ price: Decimal, _ text: String) -> ProPlan {
                ProPlan(id: id, price: price, displayPrice: text, currencyCode: "USD", localeIdentifier: "en_US")
            }
            products = [plan(Self.yearlyID, 17.99, "$17.99"), plan(Self.monthlyID, 2.99, "$2.99")]
            return
        }
        #endif
        var loaded: [ProPlan] = []
        do {
            if usesRevenueCat {
                let offering = try await Purchases.shared.offerings().current
                let available = offering?.availablePackages ?? []
                packages = Dictionary(available.map { ($0.storeProduct.productIdentifier, $0) }, uniquingKeysWith: { first, _ in first })
                loaded = Self.displayOrder.compactMap { id in packages[id].map { Self.plan(from: $0.storeProduct) } }
            } else {
                let found = try await Product.products(for: Self.displayOrder)
                storeKitProducts = Dictionary(found.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
                loaded = Self.displayOrder.compactMap { id in found.first { $0.id == id }.map(Self.plan(from:)) }
            }
        } catch {
            message = localized("Prices could not be loaded. Check your connection and try again.")
        }
        products = loaded
        if loaded.isEmpty, message == nil {
            message = localized("Prices could not be loaded. Check your connection and try again.")
        }
    }

    func refresh() async {
        if usesRevenueCat {
            if let info = try? await Purchases.shared.customerInfo() { apply(info) }
            return
        }
        var active = false
        for await entitlement in Transaction.currentEntitlements {
            guard case .verified(let transaction) = entitlement, transaction.revocationDate == nil else { continue }
            if Self.displayOrder.contains(transaction.productID) { active = true }
        }
        // currentEntitlements can lag right after a purchase, so also trust the latest
        // transaction of each plan while it has not expired or been revoked.
        if !active {
            for id in Self.displayOrder {
                guard let latest = await Transaction.latest(for: id), case .verified(let transaction) = latest,
                      transaction.revocationDate == nil else { continue }
                if let expiry = transaction.expirationDate, expiry <= Date() { continue }
                active = true
                break
            }
        }
        publish(active)
    }

    /// Returns true when the purchase went through.
    func purchase(_ plan: ProPlan) async -> Bool {
        isWorking = true
        message = nil
        defer { isWorking = false }
        if usesRevenueCat {
            guard let package = packages[plan.id] else { return false }
            do {
                let result = try await Purchases.shared.purchase(package: package)
                apply(result.customerInfo)
                return !result.userCancelled && isPro
            } catch let error as ErrorCode where error == .purchaseCancelledError {
                return false
            } catch {
                message = localized("The purchase did not go through.") + " (\(error.localizedDescription))"
                return false
            }
        }
        guard let product = storeKitProducts[plan.id] else { return false }
        do {
            switch try await product.purchase() {
            case .success(let result):
                if case .verified(let transaction) = result {
                    await transaction.finish()
                    await refresh()
                    return isPro
                }
                message = localized("The purchase could not be verified.")
            case .pending:
                message = localized("The purchase is waiting for approval.")
            default:
                break
            }
        } catch {
            message = localized("The purchase did not go through.") + " (\(error.localizedDescription))"
        }
        return false
    }

    func restore() async {
        isWorking = true
        message = nil
        defer { isWorking = false }
        do {
            if usesRevenueCat {
                apply(try await Purchases.shared.restorePurchases())
            } else {
                try await AppStore.sync()
                await refresh()
            }
            if !isPro {
                message = localized("No purchases were found to restore.")
            }
        } catch {
            message = localized("Purchases could not be restored.") + " (\(error.localizedDescription))"
        }
    }

    // MARK: Private

    private func apply(_ info: CustomerInfo) {
        publish(info.entitlements[Self.entitlementID]?.isActive == true)
    }

    fileprivate var forced: Bool?

    fileprivate func publish(_ pro: Bool) {
        isPro = forced ?? pro
        onChange?(pro)
    }

    private static func plan(from product: Product) -> ProPlan {
        ProPlan(
            id: product.id, price: product.price, displayPrice: product.displayPrice,
            currencyCode: product.priceFormatStyle.currencyCode,
            localeIdentifier: product.priceFormatStyle.locale.identifier)
    }

    private static func plan(from product: StoreProduct) -> ProPlan {
        ProPlan(
            id: product.productIdentifier, price: product.price, displayPrice: product.localizedPriceString,
            currencyCode: product.currencyCode,
            localeIdentifier: product.priceFormatter?.locale.identifier)
    }
}


extension ProStore {
    /// Used by the `-pro` launch argument and previews.
    func forcePro(_ value: Bool) { forced = value; publish(value) }
}
