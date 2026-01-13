import Foundation

struct Holiday: Equatable {
    let name: String
    let date: Date
    let isNational: Bool
}

class HolidayManager {
    static let shared = HolidayManager()
    
    private init() {}
    
    // MARK: - Public API
    
    func isHoliday(date: Date, region: String) -> Bool {
        let calendar = Calendar.current
        let year = calendar.component(.year, from: date)
        let holidays = getHolidays(for: year, region: region)
        
        return holidays.contains { calendar.isDate($0.date, inSameDayAs: date) }
    }
    
    func getHolidays(for year: Int, region: String) -> [Holiday] {
        var holidays: [Holiday] = []
        
        // National German holidays
        holidays.append(contentsOf: getNationalHolidays(year: year))
        
        // Regional holidays based on state
        holidays.append(contentsOf: getRegionalHolidays(year: year, region: region))
        
        return holidays.sorted { $0.date < $1.date }
    }
    
    // MARK: - National Holidays (All of Germany)
    
    private func getNationalHolidays(year: Int) -> [Holiday] {
        var holidays: [Holiday] = []
        let calendar = Calendar.current
        
        // Neujahr - New Year's Day (Jan 1)
        if let date = calendar.date(from: DateComponents(year: year, month: 1, day: 1)) {
            holidays.append(Holiday(name: "Neujahr", date: date, isNational: true))
        }
        
        // Karfreitag - Good Friday (Easter - 2 days)
        if let easter = calculateEaster(year: year) {
            if let goodFriday = calendar.date(byAdding: .day, value: -2, to: easter) {
                holidays.append(Holiday(name: "Karfreitag", date: goodFriday, isNational: true))
            }
            
            // Ostermontag - Easter Monday (Easter + 1 day)
            if let easterMonday = calendar.date(byAdding: .day, value: 1, to: easter) {
                holidays.append(Holiday(name: "Ostermontag", date: easterMonday, isNational: true))
            }
            
            // Christi Himmelfahrt - Ascension Day (Easter + 39 days)
            if let ascension = calendar.date(byAdding: .day, value: 39, to: easter) {
                holidays.append(Holiday(name: "Christi Himmelfahrt", date: ascension, isNational: true))
            }
            
            // Pfingstmontag - Whit Monday (Easter + 50 days)
            if let whitMonday = calendar.date(byAdding: .day, value: 50, to: easter) {
                holidays.append(Holiday(name: "Pfingstmontag", date: whitMonday, isNational: true))
            }
        }
        
        // Tag der Arbeit - Labour Day (May 1)
        if let date = calendar.date(from: DateComponents(year: year, month: 5, day: 1)) {
            holidays.append(Holiday(name: "Tag der Arbeit", date: date, isNational: true))
        }
        
        // Tag der Deutschen Einheit - German Unity Day (Oct 3)
        if let date = calendar.date(from: DateComponents(year: year, month: 10, day: 3)) {
            holidays.append(Holiday(name: "Tag der Deutschen Einheit", date: date, isNational: true))
        }
        
        // 1. Weihnachtstag - Christmas Day (Dec 25)
        if let date = calendar.date(from: DateComponents(year: year, month: 12, day: 25)) {
            holidays.append(Holiday(name: "1. Weihnachtstag", date: date, isNational: true))
        }
        
        // 2. Weihnachtstag - Boxing Day (Dec 26)
        if let date = calendar.date(from: DateComponents(year: year, month: 12, day: 26)) {
            holidays.append(Holiday(name: "2. Weihnachtstag", date: date, isNational: true))
        }
        
        return holidays
    }
    
    // MARK: - Regional Holidays
    
    private func getRegionalHolidays(year: Int, region: String) -> [Holiday] {
        var holidays: [Holiday] = []
        let calendar = Calendar.current
        
        // Heilige Drei Könige - Epiphany (Jan 6)
        // Bavaria, Baden-Württemberg, Sachsen-Anhalt
        if ["DE-BY", "DE-BW", "DE-ST"].contains(region) {
            if let date = calendar.date(from: DateComponents(year: year, month: 1, day: 6)) {
                holidays.append(Holiday(name: "Heilige Drei Könige", date: date, isNational: false))
            }
        }
        
        // Fronleichnam - Corpus Christi (Easter + 60 days)
        // Bavaria, Baden-Württemberg, Hessen, NRW, Rheinland-Pfalz, Saarland, Sachsen, Thüringen (parts)
        if ["DE-BY", "DE-BW", "DE-HE", "DE-NW", "DE-RP", "DE-SL", "DE-SN", "DE-TH"].contains(region) {
            if let easter = calculateEaster(year: year),
               let corpusChristi = calendar.date(byAdding: .day, value: 60, to: easter) {
                holidays.append(Holiday(name: "Fronleichnam", date: corpusChristi, isNational: false))
            }
        }
        
        // Mariä Himmelfahrt - Assumption of Mary (Aug 15)
        // Bavaria, Saarland
        if ["DE-BY", "DE-SL"].contains(region) {
            if let date = calendar.date(from: DateComponents(year: year, month: 8, day: 15)) {
                holidays.append(Holiday(name: "Mariä Himmelfahrt", date: date, isNational: false))
            }
        }
        
        // Weltkindertag - World Children's Day (Sep 20)
        // Thüringen
        if region == "DE-TH" {
            if let date = calendar.date(from: DateComponents(year: year, month: 9, day: 20)) {
                holidays.append(Holiday(name: "Weltkindertag", date: date, isNational: false))
            }
        }
        
        // Reformationstag - Reformation Day (Oct 31)
        // Brandenburg, Bremen, Hamburg, Mecklenburg-Vorpommern, Niedersachsen, Sachsen, Sachsen-Anhalt, Schleswig-Holstein, Thüringen
        if ["DE-BB", "DE-HB", "DE-HH", "DE-MV", "DE-NI", "DE-SN", "DE-ST", "DE-SH", "DE-TH"].contains(region) {
            if let date = calendar.date(from: DateComponents(year: year, month: 10, day: 31)) {
                holidays.append(Holiday(name: "Reformationstag", date: date, isNational: false))
            }
        }
        
        // Allerheiligen - All Saints' Day (Nov 1)
        // Bavaria, Baden-Württemberg, NRW, Rheinland-Pfalz, Saarland
        if ["DE-BY", "DE-BW", "DE-NW", "DE-RP", "DE-SL"].contains(region) {
            if let date = calendar.date(from: DateComponents(year: year, month: 11, day: 1)) {
                holidays.append(Holiday(name: "Allerheiligen", date: date, isNational: false))
            }
        }
        
        // Buß- und Bettag - Repentance and Prayer Day (Wednesday before Nov 23)
        // Sachsen only
        if region == "DE-SN" {
            if let nov23 = calendar.date(from: DateComponents(year: year, month: 11, day: 23)) {
                // Find the Wednesday on or before Nov 23
                var components = calendar.dateComponents([.weekday], from: nov23)
                let weekday = components.weekday! // 1 = Sunday, 4 = Wednesday
                let daysToSubtract = (weekday + 7 - 4) % 7
                if let bussUndBettag = calendar.date(byAdding: .day, value: -daysToSubtract, to: nov23) {
                    holidays.append(Holiday(name: "Buß- und Bettag", date: bussUndBettag, isNational: false))
                }
            }
        }
        
        // Internationaler Frauentag - International Women's Day (Mar 8)
        // Berlin, Mecklenburg-Vorpommern
        if ["DE-BE", "DE-MV"].contains(region) {
            if let date = calendar.date(from: DateComponents(year: year, month: 3, day: 8)) {
                holidays.append(Holiday(name: "Internationaler Frauentag", date: date, isNational: false))
            }
        }
        
        return holidays
    }
    
    // MARK: - Easter Calculation (Computus)
    
    /// Calculate Easter Sunday using the Anonymous Gregorian algorithm
    private func calculateEaster(year: Int) -> Date? {
        let a = year % 19
        let b = year / 100
        let c = year % 100
        let d = b / 4
        let e = b % 4
        let f = (b + 8) / 25
        let g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30
        let i = c / 4
        let k = c % 4
        let l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let month = (h + l - 7 * m + 114) / 31
        let day = ((h + l - 7 * m + 114) % 31) + 1
        
        return Calendar.current.date(from: DateComponents(year: year, month: month, day: day))
    }
}
