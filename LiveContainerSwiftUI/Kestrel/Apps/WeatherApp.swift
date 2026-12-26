import SwiftUI

/// Made-up weather. Each city's numbers come from its own seed and the date,
/// so they stay steady through the day and change from day to day.
@available(iOS 26.0, *)
enum WeatherData {
    struct City {
        let name: String
        let baseTemp: Int
        let seed: Int
    }

    struct Reading {
        let temp: Int
        let high: Int
        let low: Int
        let condition: String
        let symbol: String
    }

    static let cities: [City] = [
        City(name: "Skyhaven", baseTemp: 72, seed: 3),
        City(name: "Frostpeak", baseTemp: 28, seed: 11),
        City(name: "Dunewater", baseTemp: 95, seed: 7),
        City(name: "Rainmoor", baseTemp: 55, seed: 19),
        City(name: "Coral Bay", baseTemp: 82, seed: 23)
    ]

    private static let conditions: [(String, String)] = [
        ("Sunny", "sun.max.fill"),
        ("Partly Cloudy", "cloud.sun.fill"),
        ("Cloudy", "cloud.fill"),
        ("Rain", "cloud.rain.fill"),
        ("Thunderstorms", "cloud.bolt.rain.fill"),
        ("Snow", "cloud.snow.fill"),
        ("Windy", "wind")
    ]

    private static func noise(_ a: Int, _ b: Int) -> Int {
        var h = UInt64(truncatingIfNeeded: a &* 73856093 ^ b &* 19349663)
        h = (h ^ (h >> 13)) &* 1274126177
        return Int(h % 1000)
    }

    private static func dayNumber(_ date: Date) -> Int {
        Int(date.timeIntervalSince1970 / 86400)
    }

    private static func condition(city: City, day: Int, hour: Int = 12) -> (String, String) {
        var index = noise(city.seed, day * 31 + hour / 6) % conditions.count
        if city.baseTemp > 45 && index == 5 { index = 1 }
        if city.baseTemp < 35 && index == 3 { index = 5 }
        return conditions[index]
    }

    static func current(for city: City, at date: Date = Date()) -> Reading {
        let day = dayNumber(date)
        let hour = Calendar.current.component(.hour, from: date)
        return hourly(for: city, day: day, hour: hour)
    }

    static func hourly(for city: City, day: Int, hour: Int) -> Reading {
        let swing = Int(8 * sin(Double(hour - 9) / 24 * 2 * .pi))
        let dayShift = noise(city.seed, day) % 11 - 5
        let temp = city.baseTemp + swing + dayShift
        let c = condition(city: city, day: day, hour: hour)
        return Reading(temp: temp, high: city.baseTemp + dayShift + 8, low: city.baseTemp + dayShift - 8, condition: c.0, symbol: c.1)
    }

    static func daily(for city: City, from date: Date = Date()) -> [(Date, Reading)] {
        let start = dayNumber(date)
        return (0..<7).map { offset in
            let d = date.addingTimeInterval(Double(offset) * 86400)
            return (d, hourly(for: city, day: start + offset, hour: 14))
        }
    }
}

@available(iOS 26.0, *)
struct WeatherApp: View {
    @AppStorage("app.weather.city") private var cityIndex = 0
    @AppStorage(SettingsKey.use24h) private var use24h = false
    @State private var isWide = false

    private struct Day: Identifiable {
        let id: Int
        let date: Date
        let reading: WeatherData.Reading
    }

    var body: some View {
        let city = WeatherData.cities[max(0, min(cityIndex, WeatherData.cities.count - 1))]
        let now = WeatherData.current(for: city)
        let hour = Calendar.current.component(.hour, from: Date())

        ScrollView {
            VStack(spacing: 18) {
                cities
                VStack(spacing: 2) {
                    Text(city.name).font(.title.weight(.medium))
                    Text("\(now.temp)°")
                        .font(.system(size: 104, weight: .thin))
                        .contentTransition(.numericText(value: Double(now.temp)))
                        // The degree sign shouldn't push the number off center.
                        .padding(.leading, 26)
                    Text(now.condition).font(.title3.weight(.medium))
                    Text("High \(now.high)°, low \(now.low)°").font(.headline.weight(.regular)).opacity(0.85)
                }
                .padding(.vertical, 12)
                .accessibilityElement(children: .combine)

                hourly(city, hour)
                let layout = isWide ? AnyLayout(HStackLayout(alignment: .top, spacing: 18)) : AnyLayout(VStackLayout(spacing: 18))
                layout {
                    daily(city, now)
                    details(city, now)
                }
                Text("Demo weather. These cities are made up.").font(.footnote).opacity(0.75)
            }
            .foregroundStyle(.white)
            .padding(20)
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .onGeometryChange(for: Bool.self) { $0.size.width > 680 } action: { isWide = $0 }
        .background {
            KSky(symbol: now.symbol, hour: hour)
                .id(cityIndex)
                .transition(.opacity)
        }
        .animation(.smooth(duration: 0.6), value: cityIndex)
        .environment(\.colorScheme, .dark)
    }

    private var cities: some View {
        ScrollView(.horizontal) {
            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(WeatherData.cities.indices, id: \.self) { i in
                        let reading = WeatherData.current(for: WeatherData.cities[i])
                        Button { cityIndex = i } label: {
                            HStack(spacing: 6) {
                                Image(systemName: reading.symbol).symbolRenderingMode(.multicolor)
                                Text(WeatherData.cities[i].name)
                                Text("\(reading.temp)°").opacity(0.75)
                            }
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 14)
                            .frame(height: 44)
                            .contentShape(.capsule)
                        }
                        .buttonStyle(.plain)
                        .kestrelGlass(tint: i == cityIndex ? .white.opacity(0.28) : nil, interactive: true)
                        .accessibilityAddTraits(i == cityIndex ? .isSelected : [])
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }

    private func hourly(_ city: WeatherData.City, _ hour: Int) -> some View {
        let day = Int(Date().timeIntervalSince1970 / 86400)
        return panel("Next 24 Hours", "clock") {
            ScrollView(.horizontal) {
                HStack(spacing: 24) {
                    ForEach(0..<24, id: \.self) { i in
                        let h = (hour + i) % 24
                        let reading = WeatherData.hourly(for: city, day: day + (hour + i) / 24, hour: h)
                        VStack(spacing: 10) {
                            Text(i == 0 ? "Now" : label(h)).font(.subheadline.weight(i == 0 ? .bold : .medium)).opacity(i == 0 ? 1 : 0.8)
                            Image(systemName: night(reading.symbol, h)).symbolRenderingMode(.multicolor).font(.title2).frame(height: 28)
                            Text("\(reading.temp)°").font(.headline).monospacedDigit()
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private func label(_ hour: Int) -> String {
        if use24h { return String(format: "%02d", hour) }
        return "\(hour % 12 == 0 ? 12 : hour % 12)\(hour < 12 ? "AM" : "PM")"
    }

    /// The moon instead of the sun at night.
    private func night(_ symbol: String, _ hour: Int) -> String {
        guard hour < 6 || hour >= 20 else { return symbol }
        return symbol == "sun.max.fill" ? "moon.stars.fill" : symbol == "cloud.sun.fill" ? "cloud.moon.fill" : symbol
    }

    private func daily(_ city: WeatherData.City, _ now: WeatherData.Reading) -> some View {
        let days = WeatherData.daily(for: city).enumerated().map { Day(id: $0.offset, date: $0.element.0, reading: $0.element.1) }
        let coldest = days.map(\.reading.low).min() ?? 0, warmest = days.map(\.reading.high).max() ?? 1
        return panel("7 Days", "calendar") {
            VStack(spacing: 0) {
                ForEach(days) { day in
                    if day.id > 0 { Divider().overlay(.white.opacity(0.2)) }
                    HStack(spacing: 12) {
                        Text(day.id == 0 ? "Today" : day.date.formatted(.dateTime.weekday(.abbreviated))).frame(width: 54, alignment: .leading)
                        Image(systemName: day.reading.symbol).symbolRenderingMode(.multicolor).frame(width: 30)
                        Text("\(day.reading.low)°").opacity(0.7).frame(width: 40, alignment: .trailing)
                        KRangeBar(low: day.reading.low, high: day.reading.high, coldest: coldest, warmest: warmest, now: day.id == 0 ? now.temp : nil)
                        Text("\(day.reading.high)°").frame(width: 40, alignment: .trailing)
                    }
                    .font(.headline)
                    .monospacedDigit()
                    .frame(minHeight: 44)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    /// More made-up numbers, from the same steady seeds.
    private func details(_ city: WeatherData.City, _ now: WeatherData.Reading) -> some View {
        let wet = now.symbol.contains("rain") || now.symbol.contains("snow")
        let wind = now.symbol == "wind" ? 27 : 4 + city.seed % 9
        let humidity = min(98, (wet ? 78 : 38) + city.seed)
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 18), GridItem(.flexible())], spacing: 18) {
            detail("Feels Like", "thermometer.medium", "\(now.temp - wind / 6)°", wind > 12 ? "The wind makes it feel colder." : "Close to the real temperature.")
            detail("Wind", "wind", "\(wind) mph", wind > 20 ? "Hold on to your hat." : "A light breeze.")
            detail("Humidity", "humidity.fill", "\(humidity)%", humidity > 70 ? "The air is damp." : "Comfortable.")
            detail("Chance of Rain", "drop.fill", wet ? "\(70 + city.seed)%" : "\(city.seed / 2)%", wet ? "Take an umbrella." : "You can leave the umbrella.")
        }
    }

    private func detail(_ title: String, _ symbol: String, _ value: String, _ text: String) -> some View {
        panel(title, symbol) {
            VStack(alignment: .leading, spacing: 8) {
                Text(value).font(.title.weight(.medium)).contentTransition(.numericText())
                Text(text).font(.footnote).opacity(0.85).frame(maxWidth: .infinity, minHeight: 36, alignment: .topLeading)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func panel(_ title: String, _ symbol: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(title, systemImage: symbol).font(.subheadline.weight(.semibold)).opacity(0.75)
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.black.opacity(0.18), in: .rect(cornerRadius: 26))
        .overlay { RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(.white.opacity(0.12), lineWidth: 0.5) }
    }
}

/// A day's low to high, placed on the whole week's range.
@available(iOS 26.0, *)
private struct KRangeBar: View {
    let low: Int
    let high: Int
    let coldest: Int
    let warmest: Int
    let now: Int?

    var body: some View {
        GeometryReader { geo in
            let span = Double(max(1, warmest - coldest))
            let start = Double(low - coldest) / span * geo.size.width
            let width = max(8, Double(high - low) / span * geo.size.width)
            ZStack(alignment: .leading) {
                Capsule().fill(.black.opacity(0.22))
                // The colors belong to the whole range; each day shows its part.
                LinearGradient(colors: [.cyan, .green, .yellow, .orange], startPoint: .leading, endPoint: .trailing)
                    .mask(alignment: .leading) { Capsule().frame(width: width).offset(x: start) }
                if let now {
                    Circle().fill(.white).frame(width: 10, height: 10)
                        .overlay { Circle().stroke(.black.opacity(0.35), lineWidth: 2) }
                        .offset(x: min(geo.size.width - 10, max(0, Double(now - coldest) / span * geo.size.width - 5)))
                }
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}
