import SwiftUI
import UniformTypeIdentifiers
import CountedCore

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var editing: Job?
    @State private var addingJob: Job?
    @State private var goalText = ""
    @State private var importing = false
    @State private var importMessage: String?
    @State private var confirmErase = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Jobs") {
                    ForEach(model.ledger.jobs) { job in
                        Button { editing = job } label: {
                            HStack {
                                Text(job.name).foregroundStyle(Tokens.text)
                                Spacer()
                                Text(job.wage > 0 ? String(localized: "\(job.wage.money)/hr") : String(localized: "No wage")).font(.ui(.footnote)).foregroundStyle(Tokens.muted)
                            }
                        }
                        .swipeActions { if model.ledger.jobs.count > 1 { Button("Delete", role: .destructive) { model.delete(job: job.id) } } }
                    }
                    Button { model.requirePro { addingJob = Job(name: "") } } label: {
                        Label(model.isPro ? String(localized: "Add a job") : String(localized: "Add a job · Pro"), systemImage: "plus")
                    }
                }
                Section {
                    HStack {
                        Text("Monthly goal")
                        Spacer()
                        if model.isPro {
                            TextField("None", text: $goalText).keyboardType(.decimalPad).multilineTextAlignment(.trailing).font(.money(17, .medium)).frame(maxWidth: 120)
                                .onSubmit { model.setGoal(Double(goalText.replacingOccurrences(of: ",", with: "."))) }
                        } else {
                            Button("Pro") { model.showsPaywall = true }.font(.ui(.subheadline, .heavy))
                        }
                    }
                    Toggle("Daily reminder", isOn: Binding(
                        get: { model.ledger.settings.reminderMinutes != nil },
                        set: { on in Task { await model.setReminder(minutes: on ? 23 * 60 : nil) } }))
                    if let minutes = model.ledger.settings.reminderMinutes {
                        DatePicker("Time", selection: Binding(
                            get: { Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date() },
                            set: { d in
                                let c = Calendar.current.dateComponents([.hour, .minute], from: d)
                                Task { await model.setReminder(minutes: (c.hour ?? 23) * 60 + (c.minute ?? 0)) }
                            }), displayedComponents: .hourAndMinute)
                    }
                }
                Section("Data") {
                    Button { model.requirePro { importing = true } } label: {
                        Label(model.isPro ? String(localized: "Import shifts from CSV") : String(localized: "Import shifts from CSV · Pro"), systemImage: "square.and.arrow.down")
                    }
                    if let importMessage { Text(importMessage).font(.ui(.footnote)).foregroundStyle(Tokens.muted) }
                    Button("Delete all data", role: .destructive) { confirmErase = true }
                }
                Section("Counted Pro") {
                    if model.isPro {
                        Label("Pro is active", systemImage: "checkmark.seal.fill").foregroundStyle(Tokens.green)
                        Toggle("iCloud sync", isOn: Bindable(model).syncEnabled)
                        if model.syncEnabled && model.syncStatus == .tooLarge {
                            Text("Your shifts are too many to sync with iCloud. They are still saved on this iPhone.").font(.ui(.footnote)).foregroundStyle(Tokens.tipOut)
                        }
                        Button("Manage subscription") { openURL(URL(string: "https://apps.apple.com/account/subscriptions")!) }
                    } else {
                        Button("See Counted Pro") { model.showsPaywall = true }
                    }
                    Button("Restore purchases") { Task { await model.pro.restore() } }
                    if let message = model.pro.message { Text(message).font(.ui(.footnote)).foregroundStyle(Tokens.muted) }
                }
                Section {
                    Link("Privacy policy", destination: URL(string: "https://www.tnpixel.com/privacy-policy")!)
                    Link("Terms of use", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                } footer: {
                    Text("Counted keeps your shifts on this iPhone. It does not give tax advice: check your totals against your tax forms.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
            .onAppear { if let g = model.ledger.settings.monthlyGoal { goalText = g == g.rounded() ? String(Int(g)) : String(g) } }
            .onDisappear { if model.isPro { model.setGoal(Double(goalText.replacingOccurrences(of: ",", with: "."))) } }
            .sheet(item: $editing) { job in JobEditor(job: job, isNew: false) { model.save(job: $0) } }
            .sheet(item: $addingJob) { job in JobEditor(job: job, isNew: true) { model.save(job: $0) } }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.commaSeparatedText, .plainText]) { result in
                guard case .success(let url) = result else { return }
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                guard let text = try? String(contentsOf: url, encoding: .utf8) else { importMessage = String(localized: "That file could not be read."); return }
                let r = model.importCSV(text)
                importMessage = r.added == 0 && r.skipped > 0
                    ? String(localized: "No shifts were imported. The file needs a date column.")
                    : String(localized: "Shifts imported: \(r.added)") + (r.skipped > 0 ? " · " + String(localized: "Skipped: \(r.skipped)") : "")
            }
            .confirmationDialog("Delete all shifts and jobs from this iPhone?", isPresented: $confirmErase, titleVisibility: .visible) {
                Button("Delete everything", role: .destructive) { Task { await model.eraseEverything() } }
            }
        }
    }
}
