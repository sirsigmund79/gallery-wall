import HangPlanCore
import SwiftUI

struct SettingsView: View {
    @AppStorage(AppSettings.unitsKey) private var unitsRaw: String = AppSettings.defaultUnit.rawValue

    private var units: Binding<LengthUnit> {
        Binding(get: { LengthUnit(rawValue: unitsRaw) ?? AppSettings.defaultUnit }, set: { unitsRaw = $0.rawValue })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Units", selection: units) {
                        Text("Inches").tag(LengthUnit.inches)
                        Text("Centimetres").tag(LengthUnit.centimetres)
                        Text("Millimetres").tag(LengthUnit.millimetres)
                    }
                    .accessibilityIdentifier("settings.units")
                } footer: {
                    Text("Example: a sheet of A4 is \(Units.format(297, units.wrappedValue)) tall.")
                }

                Section("Privacy") {
                    Label("Your photos and measurements stay on this iPhone. No account, no uploads, no tracking.", systemImage: "lock.shield")
                        .font(.callout)
                }

                Section("About") {
                    LabeledContent("Version", value: Bundle.main.versionString)
                }
            }
            .navigationTitle("Settings")
        }
    }
}

extension Bundle {
    var versionString: String {
        let v = infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let b = infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(v) (\(b))"
    }
}

#Preview {
    SettingsView()
}
