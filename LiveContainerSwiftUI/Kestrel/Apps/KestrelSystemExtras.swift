import SwiftUI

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
