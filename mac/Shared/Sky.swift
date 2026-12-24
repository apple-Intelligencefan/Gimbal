import Foundation

/// Sun and moon, worked out on this Mac from the date and a place on Earth.
enum Sky {
    private static let rad = Double.pi / 180
    private static func day(_ date: Date) -> Double { date.timeIntervalSince1970 / 86400 + 2440587.5 - 2451545 }

    /// Sunrise and sunset on the day of `date`. nil when the sun stays up or down all day.
    static func sun(_ date: Date, latitude: Double, longitude: Double, calendar: Calendar = .current) -> (rise: Date, set: Date)? {
        let noon = calendar.startOfDay(for: date).addingTimeInterval(43200)
        let n = (day(noon) - 0.0009 + longitude / 360).rounded()
        let mean = n + 0.0009 - longitude / 360
        let m = (357.5291 + 0.98560028 * mean).truncatingRemainder(dividingBy: 360) * rad
        let center = 1.9148 * sin(m) + 0.02 * sin(2 * m) + 0.0003 * sin(3 * m)
        let l = (m / rad + center + 180 + 102.9372).truncatingRemainder(dividingBy: 360) * rad
        let transit = mean + 0.0053 * sin(m) - 0.0069 * sin(2 * l)
        let tilt = asin(sin(l) * sin(23.4397 * rad))
        let c = (sin(-0.833 * rad) - sin(latitude * rad) * sin(tilt)) / (cos(latitude * rad) * cos(tilt))
        guard abs(c) <= 1 else { return nil }
        let half = acos(c) / rad / 360
        func moment(_ d: Double) -> Date { Date(timeIntervalSince1970: (d + 2451545 - 2440587.5) * 86400) }
        return (moment(transit - half), moment(transit + half))
    }

    /// 0 is new, 0.5 is full, 1 is new again. `lit` is the part you can see.
    static func moon(_ date: Date) -> (phase: Double, lit: Double) {
        let d = day(date)
        let sunM = (357.5291 + 0.98560028 * d) * rad
        let sunL = sunM + (1.9148 * sin(sunM) + 0.02 * sin(2 * sunM)) * rad + (102.9372 + 180) * rad
        let moonM = (134.963 + 13.064993 * d) * rad
        let moonL = (218.316 + 13.176396 * d) * rad + 6.289 * rad * sin(moonM)
            + 1.274 * rad * sin(2 * (moonL0(d) - sunL) - moonM) + 0.658 * rad * sin(2 * (moonL0(d) - sunL))
        var angle = (moonL - sunL).truncatingRemainder(dividingBy: 2 * Double.pi)
        if angle < 0 { angle += 2 * Double.pi }
        return (angle / (2 * Double.pi), (1 - cos(angle)) / 2)
    }

    private static func moonL0(_ d: Double) -> Double { (218.316 + 13.176396 * d) * rad }

    static func moonName(_ phase: Double) -> String {
        switch phase {
        case ..<0.03, 0.97...: return "New Moon"
        case ..<0.22: return "Waxing Crescent"
        case ..<0.28: return "First Quarter"
        case ..<0.47: return "Waxing Gibbous"
        case ..<0.53: return "Full Moon"
        case ..<0.72: return "Waning Gibbous"
        case ..<0.78: return "Last Quarter"
        default: return "Waning Crescent"
        }
    }

    /// Whole days until the next full moon.
    static func daysToFull(_ date: Date) -> Int {
        for hours in stride(from: 0.0, through: 31 * 24, by: 6) {
            let phase = moon(date.addingTimeInterval(hours * 3600)).phase
            if abs(phase - 0.5) < 0.012 { return Int((hours / 24).rounded()) }
        }
        return 0
    }
}
