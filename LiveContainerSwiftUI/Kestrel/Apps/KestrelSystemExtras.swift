import SwiftUI
import CryptoKit

// MARK: - Passcode

/// An optional passcode for Kestrel OS's lock screen. Only a salted hash is
/// kept, never the code itself.
enum KPasscode {
    private static let hashKey = "os.passcode.hash"
    private static let saltKey = "os.passcode.salt"

    static var isSet: Bool { UserDefaults.standard.string(forKey: hashKey) != nil }

    private static func hash(_ code: String, salt: String) -> String {
        SHA256.hash(data: Data((salt + code).utf8)).map { String(format: "%02x", $0) }.joined()
    }

    static func set(_ code: String) {
        let salt = UUID().uuidString
        UserDefaults.standard.set(salt, forKey: saltKey)
        UserDefaults.standard.set(hash(code, salt: salt), forKey: hashKey)
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: hashKey)
        UserDefaults.standard.removeObject(forKey: saltKey)
    }

    static func check(_ code: String) -> Bool {
        guard let stored = UserDefaults.standard.string(forKey: hashKey),
              let salt = UserDefaults.standard.string(forKey: saltKey) else { return true }
        return hash(code, salt: salt) == stored
    }
}

/// The keypad over the lock screen.
@available(iOS 26.0, *)
struct KPasscodePad: View {
    @EnvironmentObject private var os: OSState
    @State private var entry = ""
    @State private var wrong = false
    private let length = 6

    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
            VStack(spacing: 24) {
                Text(wrong ? "Wrong passcode. Try again." : "Enter Passcode").font(.title3.weight(.semibold))
                HStack(spacing: 16) {
                    ForEach(0..<length, id: \.self) { i in
                        Circle()
                            .strokeBorder(.primary, lineWidth: 1.5)
                            .background(Circle().fill(i < entry.count ? Color.primary : Color.clear))
                            .frame(width: 14, height: 14)
                    }
                }
                .offset(x: wrong ? 8 : 0)
                .animation(wrong ? .default.repeatCount(3, autoreverses: true).speed(4) : .default, value: wrong)
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(84), spacing: 22), count: 3), spacing: 18) {
                    ForEach(["1", "2", "3", "4", "5", "6", "7", "8", "9", "", "0", "⌫"], id: \.self) { key in
                        if key.isEmpty {
                            Color.clear.frame(width: 76, height: 76)
                        } else {
                            Button { press(key) } label: {
                                Text(key).font(.system(size: 32, weight: .regular, design: .rounded))
                                    .frame(width: 76, height: 76)
                                    .background(Circle().fill(.white.opacity(0.18)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                Button("Cancel") { withAnimation { os.askingPasscode = false }; entry = "" }
            }
        }
    }

    private func press(_ key: String) {
        KDevice.tap()
        wrong = false
        if key == "⌫" {
            if !entry.isEmpty { entry.removeLast() }
            return
        }
        guard entry.count < length else { return }
        entry += key
        if entry.count == length {
            if KPasscode.check(entry) {
                os.passcodeAccepted = true
                os.unlock()
            } else {
                wrong = true
                KDevice.tap(.heavy)
            }
            entry = ""
        }
    }
}

/// Settings section to set, change or remove the passcode.
@available(iOS 26.0, *)
struct KPasscodeSection: View {
    @State private var isSet = KPasscode.isSet
    @State private var asking = false
    @State private var first = ""
    @State private var message: String?

    var body: some View {
        Section {
            Button(isSet ? "Change Passcode" : "Turn Passcode On") { first = ""; asking = true }
            if isSet {
                Button("Turn Passcode Off", role: .destructive) { KPasscode.clear(); isSet = false }
            }
        } header: {
            Text("Lock Screen Passcode")
        } footer: {
            Text("A 6-digit code for Kestrel OS's lock screen. It locks Kestrel's screen only, not your iPad, and Kestrel locks at launch while it's on. If you forget it, delete and reinstall Kestrel OS.")
        }
        .alert("New 6-digit passcode", isPresented: $asking) {
            SecureField("Passcode", text: $first).keyboardType(.numberPad)
            Button("Cancel", role: .cancel) {}
            Button("Save") {
                let digits = first.filter(\.isNumber)
                if digits.count == 6 {
                    KPasscode.set(digits)
                    isSet = true
                    message = "Passcode saved."
                } else {
                    message = "Use exactly 6 digits."
                }
            }
        }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }
}

// MARK: - Display filters

/// Warm screen, grayscale and extra dim, over all of Kestrel OS.
@available(iOS 26.0, *)
struct KDisplayFilters: ViewModifier {
    @AppStorage("display.warm") private var warm = false
    @AppStorage("display.warmStrength") private var warmStrength = 0.35
    @AppStorage("display.warmScheduled") private var warmScheduled = false
    @AppStorage("display.warmFrom") private var warmFrom = 21
    @AppStorage("display.warmTo") private var warmTo = 7
    @AppStorage("display.gray") private var gray = false
    @AppStorage("display.dim") private var dim = 0.0

    private func warmNow(_ date: Date) -> Bool {
        guard warm else { return false }
        guard warmScheduled else { return true }
        let hour = Calendar.current.component(.hour, from: date)
        return warmFrom <= warmTo ? (hour >= warmFrom && hour < warmTo) : (hour >= warmFrom || hour < warmTo)
    }

    func body(content: Content) -> some View {
        content
            .grayscale(gray ? 1 : 0)
            .overlay {
                TimelineView(.everyMinute) { ctx in
                    ZStack {
                        if warmNow(ctx.date) {
                            Color(red: 1.0, green: 0.55, blue: 0.1).opacity(warmStrength * 0.45).blendMode(.multiply)
                        }
                        if dim > 0 {
                            Color.black.opacity(dim * 0.7)
                        }
                    }
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                }
            }
    }
}

@available(iOS 26.0, *)
struct KDisplayFilterSection: View {
    @AppStorage("display.warm") private var warm = false
    @AppStorage("display.warmStrength") private var warmStrength = 0.35
    @AppStorage("display.warmScheduled") private var warmScheduled = false
    @AppStorage("display.warmFrom") private var warmFrom = 21
    @AppStorage("display.warmTo") private var warmTo = 7
    @AppStorage("display.gray") private var gray = false
    @AppStorage("display.dim") private var dim = 0.0

    var body: some View {
        Section {
            Toggle("Warm Screen", isOn: $warm)
            if warm {
                HStack { Text("Warmth"); Slider(value: $warmStrength, in: 0.1...1) }
                Toggle("Only at Night", isOn: $warmScheduled)
                if warmScheduled {
                    Stepper("From \(warmFrom):00", value: $warmFrom, in: 0...23)
                    Stepper("Until \(warmTo):00", value: $warmTo, in: 0...23)
                }
            }
            Toggle("Grayscale", isOn: $gray)
            HStack { Text("Extra Dim"); Slider(value: $dim, in: 0...0.8) }
        } header: {
            Text("Screen Filters")
        } footer: {
            Text("These change how Kestrel OS looks, not apps you open from it.")
        }
    }
}
