import SwiftUI

/// The sky behind Weather. It follows the hour and the condition: sun, stars,
/// clouds, rain or snow. It stands still with Reduce Motion on.
@available(iOS 26.0, *)
struct KSky: View {
    let symbol: String
    let hour: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private var isNight: Bool { hour < 6 || hour >= 20 }
    private var isLow: Bool { hour == 6 || hour == 7 || hour == 18 || hour == 19 }
    private var isRaining: Bool { symbol.contains("rain") }
    private var isSnowing: Bool { symbol.contains("snow") }
    private var isClear: Bool { symbol == "sun.max.fill" || symbol == "wind" }

    private var colors: [Color] {
        if isNight { return isClear ? [rgb(4, 9, 33), rgb(27, 40, 92)] : [rgb(11, 16, 32), rgb(38, 47, 71)] }
        if symbol.contains("bolt") { return [rgb(37, 43, 62), rgb(72, 80, 104)] }
        if isRaining { return [rgb(46, 66, 94), rgb(84, 107, 135)] }
        if isSnowing { return [rgb(70, 98, 138), rgb(125, 150, 184)] }
        if symbol == "cloud.fill" { return [rgb(66, 92, 126), rgb(110, 134, 163)] }
        if isLow { return [rgb(48, 58, 128), rgb(196, 98, 92)] }
        return [rgb(24, 88, 184), rgb(76, 146, 214)]
    }

    private func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255, green: g / 255, blue: b / 255) }

    /// The same made-up number between 0 and 1 for the same drop every time.
    private func spot(_ index: Int, _ salt: Double) -> Double {
        let value = sin(Double(index) * 12.9898 + salt * 78.233) * 43758.5453
        return value - value.rounded(.down)
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
            if isClear || symbol == "cloud.sun.fill" {
                GeometryReader { geo in
                    let size = min(geo.size.width, geo.size.height)
                    let light: Color = isNight ? .white.opacity(0.28) : isLow ? .orange.opacity(0.55) : .white.opacity(0.6)
                    RadialGradient(colors: [light, light.opacity(0.35), .clear], center: .center, startRadius: 0, endRadius: size * 0.34)
                        .frame(width: size, height: size)
                        .position(x: geo.size.width * 0.88, y: size * 0.06)
                }
            }
            let moves = isRaining || isSnowing || !isClear
            TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || scenePhase != .active || !moves)) { context in
                let time = context.date.timeIntervalSinceReferenceDate
                Canvas { drawing, size in
                    if isNight { stars(&drawing, size) }
                    if !isClear { clouds(&drawing, size, time) }
                    if isRaining { rain(&drawing, size, time) }
                    if isSnowing { snow(&drawing, size, time) }
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func stars(_ drawing: inout GraphicsContext, _ size: CGSize) {
        for i in 0..<90 {
            let r = 0.6 + spot(i, 3) * 1.1
            let at = CGRect(x: spot(i, 1) * size.width, y: spot(i, 2) * size.height * 0.75, width: r * 2, height: r * 2)
            drawing.fill(Path(ellipseIn: at), with: .color(.white.opacity((isClear ? 0.9 : 0.35) * (0.3 + spot(i, 4) * 0.7))))
        }
    }

    private func clouds(_ drawing: inout GraphicsContext, _ size: CGSize, _ time: Double) {
        var layer = drawing
        layer.addFilter(.blur(radius: 34))
        for i in 0..<7 {
            let width = size.width * (0.45 + spot(i, 5) * 0.4)
            let lane = size.width + width
            let x = (spot(i, 6) * lane + time * (3 + spot(i, 7) * 5)).truncatingRemainder(dividingBy: lane) - width
            let at = CGRect(x: x, y: size.height * (spot(i, 8) * 0.34 - 0.06), width: width, height: 70 + spot(i, 9) * 70)
            layer.fill(Path(ellipseIn: at), with: .color(.white.opacity(isNight ? 0.08 : 0.2)))
        }
    }

    private func rain(_ drawing: inout GraphicsContext, _ size: CGSize, _ time: Double) {
        var path = Path()
        for i in 0..<110 {
            let length = 14 + spot(i, 10) * 14
            let y = (spot(i, 11) + time * (0.9 + spot(i, 12) * 0.5)).truncatingRemainder(dividingBy: 1) * (size.height + 40) - 40
            let x = spot(i, 13) * (size.width + 60) - y * 0.08
            path.move(to: CGPoint(x: x, y: y))
            path.addLine(to: CGPoint(x: x - length * 0.12, y: y + length))
        }
        drawing.stroke(path, with: .color(.white.opacity(0.28)), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
    }

    private func snow(_ drawing: inout GraphicsContext, _ size: CGSize, _ time: Double) {
        for i in 0..<90 {
            let r = 1.4 + spot(i, 14) * 2.4
            let y = (spot(i, 15) + time * (0.05 + spot(i, 16) * 0.06)).truncatingRemainder(dividingBy: 1) * (size.height + 20) - 10
            let x = spot(i, 17) * size.width + sin(time * 0.7 + Double(i)) * 14
            drawing.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)), with: .color(.white.opacity(0.35 + spot(i, 18) * 0.5)))
        }
    }
}

/// The sky of the city Weather shows, behind its window and title bar.
@available(iOS 26.0, *)
struct KWeatherBackdrop: View {
    @AppStorage("app.weather.city") private var cityIndex = 0

    var body: some View {
        let city = WeatherData.cities[max(0, min(cityIndex, WeatherData.cities.count - 1))]
        KSky(symbol: WeatherData.current(for: city).symbol, hour: Calendar.current.component(.hour, from: Date()))
            .id(cityIndex)
            .transition(.opacity)
            .animation(.smooth(duration: 0.6), value: cityIndex)
    }
}
