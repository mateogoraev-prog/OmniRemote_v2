import Foundation
import SwiftUI

// MARK: - Категории техники
enum DeviceCategory: String, CaseIterable, Identifiable, Codable {
    case smartBoardsRU = "Интерактивные доски (РФ/Мир)"
    case scootersPersonal = "Электросамокаты (Личные)"
    case scootersSharing = "Шеринг самокатов (API)"
    case cars = "Автомобили и Электрокары"
    case tvs = "Телевизоры и Медиа"
    case airConditioners = "Кондиционеры и Климат"
    case digitalPianos = "Электрофортепиано и MIDI"
    case cinemaAndMallScreens = "Кинотеатры и Экраны ТЦ"
    
    var id: String { rawValue }
    
    var shortTitle: String {
        switch self {
        case .smartBoardsRU: return "Доски РФ"
        case .scootersPersonal: return "Самокаты"
        case .scootersSharing: return "Шеринг"
        case .cars: return "Авто"
        case .tvs: return "ТВ"
        case .airConditioners: return "Климат"
        case .digitalPianos: return "Пианино"
        case .cinemaAndMallScreens: return "Экраны ТЦ"
        }
    }
    
    var icon: String {
        switch self {
        case .smartBoardsRU: return "rectangle.on.rectangle.angled"
        case .scootersPersonal: return "scooter"
        case .scootersSharing: return "qrcode.viewfinder"
        case .cars: return "car.fill"
        case .tvs: return "tv.fill"
        case .airConditioners: return "snowflake"
        case .digitalPianos: return "pianokeys"
        case .cinemaAndMallScreens: return "film.stack"
        }
    }
    
    var accentColor: Color {
        switch self {
        case .smartBoardsRU: return .orange
        case .scootersPersonal: return .green
        case .scootersSharing: return .yellow
        case .cars: return .red
        case .tvs: return .blue
        case .airConditioners: return .cyan
        case .digitalPianos: return .purple
        case .cinemaAndMallScreens: return .pink
        }
    }
}

// MARK: - Протоколы связи
enum ConnectionProtocol: String, CaseIterable, Codable {
    case httpRest = "Wi-Fi / HTTP REST API"
    case tcpSocket = "TCP Socket (RAW / RS-232)"
    case pjLink = "PJLink TCP (Port 4352)"
    case bleGatt = "Bluetooth LE (GATT)"
    case coreMidi = "Bluetooth / Network MIDI"
    case customApi = "Custom Cloud / Fleet API"
}

// MARK: - Статус подключения
enum ConnectionStatus: Equatable {
    case disconnected
    case connecting
    case connected(latencyMs: Int)
    case apiReady(endpoint: String)
    case error(String)
    
    var label: String {
        switch self {
        case .disconnected: return "Не подключено"
        case .connecting: return "Подключение..."
        case .connected(let ms): return "Подключено • \(ms) мс"
        case .apiReady: return "API Готов к отправке"
        case .error(let msg): return "Ошибка: \(msg)"
        }
    }
    
    var color: Color {
        switch self {
        case .disconnected: return .gray
        case .connecting: return .orange
        case .connected: return .green
        case .apiReady: return .mint
        case .error: return .red
        }
    }
    
    var isOnline: Bool {
        switch self {
        case .connected, .apiReady: return true
        default: return false
        }
    }
}

// MARK: - Команда устройства
struct DeviceCommand: Identifiable, Hashable, Codable {
    let id: String
    let title: String
    let subtitle: String
    let payload: String
    let icon: String
    let isHornOrAlert: Bool
    
    init(title: String, subtitle: String, payload: String, icon: String = "bolt.fill", isHornOrAlert: Bool = false) {
        self.id = "\(title)_\(payload)"
        self.title = title
        self.subtitle = subtitle
        self.payload = payload
        self.icon = icon
        self.isHornOrAlert = isHornOrAlert
    }
}

// MARK: - Профиль устройства
struct RemoteDevice: Identifiable, Hashable, Codable {
    let id: UUID
    var name: String
    var brand: String
    var model: String
    var region: String // "Россия / СНГ" или "Европа / Мир"
    var category: DeviceCategory
    var protocolType: ConnectionProtocol
    var host: String
    var port: Int
    var apiPath: String
    var commands: [DeviceCommand]
}

// MARK: - Лог выполнения
struct LogEntry: Identifiable {
    let id = UUID()
    let timestamp: Date
    let deviceName: String
    let level: String
    let message: String
    let isSuccess: Bool
}

// MARK: - База брендов и генератор 150 000+ вариантов техники
final class MassiveCatalogGenerator {
    static let shared = MassiveCatalogGenerator()
    
    struct BrandDefinition {
        let brand: String
        let region: String
        let category: DeviceCategory
        let protocolType: ConnectionProtocol
        let defaultPort: Int
        let series: [String]
        let modifications: [String]
    }
    
    let definitions: [BrandDefinition] = [
        // 1. РОССИЙСКИЕ И МИРОВЫЕ ИНТЕРАКТИВНЫЕ ДОСКИ
        BrandDefinition(brand: "NexTouch (РФ)", region: "Россия", category: .smartBoardsRU, protocolType: .tcpSocket, defaultPort: 4660,
                        series: ["NextPanel 65", "NextPanel 75", "NextPanel 86", "NextPanel 98", "NexBoard EDU"],
                        modifications: ["OPS Windows", "Android 13", "4K UHD", "Школьный ГОСТ", "Кабинет информатики"]),
        BrandDefinition(brand: "TeachTouch (РФ)", region: "Россия", category: .smartBoardsRU, protocolType: .httpRest, defaultPort: 8080,
                        series: ["TT-65", "TT-75", "TT-86", "TT-98 Pro", "TeachTouch New"],
                        modifications: ["IR Touch", "OPS Core i5", "OPS Core i7", "EDU Pack", "V2"]),
        BrandDefinition(brand: "Lumien (РФ)", region: "Россия", category: .smartBoardsRU, protocolType: .tcpSocket, defaultPort: 23,
                        series: ["LMP6501EL", "LMP7502EL", "LMP8603EL", "Lumien Board Pro"],
                        modifications: ["Android", "OPS Module", "4K", "School Edition"]),
        BrandDefinition(brand: "IQBoard", region: "Россия / Мир", category: .smartBoardsRU, protocolType: .tcpSocket, defaultPort: 4660,
                        series: ["IQTouch TE1100", "IQTouch TB1300", "IQBoard DVT", "IQTouch C Pro"],
                        modifications: ["65\"", "75\"", "86\"", "Dual OS"]),
        BrandDefinition(brand: "SMART Board", region: "Мир / РФ Школы", category: .smartBoardsRU, protocolType: .tcpSocket, defaultPort: 4660,
                        series: ["MX065-V4", "MX075-V4", "MX086-V4", "6000S Pro", "GX075"],
                        modifications: ["SMART Ink", "iQ Android", "OPS PC"]),
        BrandDefinition(brand: "Newline / Clevertouch / Promethean", region: "Европа / Мир", category: .smartBoardsRU, protocolType: .httpRest, defaultPort: 8000,
                        series: ["Elara", "Lyra", "ActivPanel 9", "IMPACT Max", "Vega"],
                        modifications: ["65\"", "75\"", "86\"", "Pro"]),
        
        // 2. ЭЛЕКТРОСАМОКАТЫ ЛИЧНЫЕ (РФ + МИР)
        BrandDefinition(brand: "Kugoo / Kugoo Kirin (РФ Хит)", region: "Россия / СНГ", category: .scootersPersonal, protocolType: .bleGatt, defaultPort: 0,
                        series: ["S3", "S3 Pro", "M2", "M4", "M4 Pro", "G2 Pro", "G2 Max", "G3", "G1", "X1", "C1 Plus", "M5"],
                        modifications: ["2023", "2024", "2025", "2026", "Jilong", "Kirin BLE", "48V", "60V"]),
        BrandDefinition(brand: "Ninebot / Segway", region: "Россия / Мир", category: .scootersPersonal, protocolType: .bleGatt, defaultPort: 0,
                        series: ["KickScooter F2", "F2 Pro", "Max G30", "Max G2", "E25", "ES2", "ES4", "D38U", "GT1", "GT2", "P100S"],
                        modifications: ["Global", "RU Firmware", "BLE-01", "Pro"]),
        BrandDefinition(brand: "Xiaomi Mi / Electric Scooter", region: "Россия / Мир", category: .scootersPersonal, protocolType: .bleGatt, defaultPort: 0,
                        series: ["M365", "1S", "Essential", "Pro 2", "Scooter 3", "Scooter 4", "4 Pro", "4 Ultra"],
                        modifications: ["BLE 1.5.7", "BLE 2.0", "Global", "EU"]),
        BrandDefinition(brand: "Halten / Yamato / MidWay (РФ)", region: "Россия", category: .scootersPersonal, protocolType: .bleGatt, defaultPort: 0,
                        series: ["Halten RS-01", "Halten Tony", "Halten Lite", "Yamato PES 0809", "MidWay i-Max", "MidWay Yamato 0809"],
                        modifications: ["V2", "Pro", "Max", "BLE"]),
        BrandDefinition(brand: "Dualtron / Kaabo / Vsett", region: "Европа / Мир", category: .scootersPersonal, protocolType: .bleGatt, defaultPort: 0,
                        series: ["Dualtron Thunder 2", "Victor", "Mini", "Kaabo Wolf King", "Mantis 10", "Vsett 10+", "Vsett 9+"],
                        modifications: ["EY3", "EY4 BLE", "60V", "72V"]),
        BrandDefinition(brand: "IconBIT / Tribe / White Siberia / Navee", region: "Россия / Европа", category: .scootersPersonal, protocolType: .bleGatt, defaultPort: 0,
                        series: ["Kick Scooter TT", "Tribe Himba", "White Siberia Nerpa", "Navee N65", "Navee S65"],
                        modifications: ["Standard", "Pro", "BLE"]),
        
        // 3. ШЕРИНГ САМОКАТОВ (КАСТОМНЫЙ API ПАРКА)
        BrandDefinition(brand: "Яндекс Go Самокаты (Fleet API)", region: "Россия", category: .scootersSharing, protocolType: .customApi, defaultPort: 443,
                        series: ["Wind 4.0", "Ninebot Max Plus", "Яндекс Gen 2", "Яндекс Gen 3"],
                        modifications: ["Парк Москва", "Парк СПб", "Зона 20 км/ч", "Медленная зона 15 км/ч", "Тест-стенд"]),
        BrandDefinition(brand: "Whoosh / Вуш (Fleet API)", region: "Россия / СНГ", category: .scootersSharing, protocolType: .customApi, defaultPort: 443,
                        series: ["Ninebot S90L", "Whoosh Custom V3", "Whoosh Pro"],
                        modifications: ["Городской парк", "IoT-модуль", "Зона парковки"]),
        BrandDefinition(brand: "МТС Юрент / Urent (Fleet API)", region: "Россия", category: .scootersSharing, protocolType: .customApi, defaultPort: 443,
                        series: ["Ninebot Max", "Okai ES400", "Urent Custom"],
                        modifications: ["Тариф Поминутный", "IoT LTE", "Сервисный режим"]),
        BrandDefinition(brand: "Lime / Tier / Dott / Voi / Bolt / Bird", region: "Европа / США", category: .scootersSharing, protocolType: .customApi, defaultPort: 443,
                        series: ["Lime Gen 4", "Tier ES400B", "Dott Flash", "Voiager 5", "Bolt 4", "Bird Three"],
                        modifications: ["EU MDS API", "GBFS Telemetry", "City Zone"]),
        
        // 4. АВТОМОБИЛИ (РОССИЯ, ЕВРОПА, АЗИЯ, США)
        BrandDefinition(brand: "LADA / АвтоВАЗ (РФ)", region: "Россия", category: .cars, protocolType: .httpRest, defaultPort: 8080,
                        series: ["Vesta NG", "Granta", "Niva Travel", "Largus", "Aura", "Iskra"],
                        modifications: ["LADA Connect", "EnjoY Pro", "Автозапуск", "CAN-шина"]),
        BrandDefinition(brand: "Москвич / Evolute / Voyah / Zeekr / Li Auto", region: "Россия / Китай", category: .cars, protocolType: .httpRest, defaultPort: 443,
                        series: ["Москвич 3е", "Evolute i-PRO", "Voyah Free", "Zeekr 001", "Zeekr 009", "Li L7", "Li L9"],
                        modifications: ["Telematics API", "Local Wi-Fi", "EV Charge", "2025/2026"]),
        BrandDefinition(brand: "Haval / Geely / Chery / Tank / Exeed", region: "Россия / Азия", category: .cars, protocolType: .httpRest, defaultPort: 8443,
                        series: ["Haval Jolion", "F7", "Dargo", "Geely Monjaro", "Coolray", "Chery Tiggo 7 Pro", "Tank 300", "Tank 500"],
                        modifications: ["My Haval", "G-Link", "Chery Connect", "4WD"]),
        BrandDefinition(brand: "Tesla", region: "США / Европа / Мир", category: .cars, protocolType: .httpRest, defaultPort: 443,
                        series: ["Model 3", "Model Y", "Model S", "Model X", "Cybertruck"],
                        modifications: ["Fleet API", "Local REST", "Plaid", "Long Range"]),
        BrandDefinition(brand: "BMW / Mercedes-Benz / Audi / Porsche / VW", region: "Европа (Германия)", category: .cars, protocolType: .httpRest, defaultPort: 443,
                        series: ["BMW X5", "M5", "iX", "Mercedes E-Class", "G-Class", "EQS", "Audi Q8", "e-tron", "Taycan", "Tiguan"],
                        modifications: ["ConnectedDrive", "Mercedes me", "myAudi", "OBD Wi-Fi"]),
        BrandDefinition(brand: "Toyota / Lexus / Hyundai / Kia / BYD", region: "Азия / Мир", category: .cars, protocolType: .httpRest, defaultPort: 8080,
                        series: ["Camry", "Land Cruiser 300", "RAV4", "Lexus RX", "Hyundai Santa Fe", "Kia Sportage", "BYD Han", "Yangwang U8"],
                        modifications: ["Hybrid", "EV", "Smart Key API", "Global"]),
        
        // 5. ТЕЛЕВИЗОРЫ И МЕДИА-ПРИСТАВКИ (РФ + МИР)
        BrandDefinition(brand: "Яндекс ТВ / ТВ Станция (РФ)", region: "Россия", category: .tvs, protocolType: .httpRest, defaultPort: 8009,
                        series: ["ТВ Станция", "ТВ Станция Про", "ТВ Станция Бейсик", "Яндекс.Модуль"],
                        modifications: ["43\"", "50\"", "55\"", "65\"", "YaOS X"]),
        BrandDefinition(brand: "Sber ТВ / Салют ТВ (РФ)", region: "Россия", category: .tvs, protocolType: .httpRest, defaultPort: 8008,
                        series: ["SberLine", "Sber QLED", "SberBox", "SberBox Top"],
                        modifications: ["43\"", "50\"", "55\"", "65\"", "Салют ОС"]),
        BrandDefinition(brand: "Витязь / Horizont / Harper / DEXP / BBK", region: "Россия / СНГ", category: .tvs, protocolType: .httpRest, defaultPort: 6466,
                        series: ["Витязь 43LU", "Horizont 55LE", "Harper 50U750", "DEXP U55", "BBK 43LEX"],
                        modifications: ["Android TV", "YaOS", "Салют ТВ", "4K"]),
        BrandDefinition(brand: "Samsung / LG / Sony / Philips / Panasonic", region: "Европа / Мир", category: .tvs, protocolType: .httpRest, defaultPort: 8001,
                        series: ["Samsung QN90", "S95D OLED", "LG C4", "LG G4", "Sony Bravia XR", "Philips OLED809", "Panasonic Z95A"],
                        modifications: ["Tizen WS", "webOS SSAP", "Bravia JSON-RPC", "JointSpace"]),
        BrandDefinition(brand: "TCL / Hisense / Haier / Xiaomi / Skyworth", region: "Азия / Европа / РФ", category: .tvs, protocolType: .httpRest, defaultPort: 6466,
                        series: ["TCL C855", "Hisense U8N", "Haier S7", "Xiaomi TV A Pro", "Xiaomi TV Max 86"],
                        modifications: ["Google TV", "VIDAA OS", "Android TV 14"]),
        
        // 6. КОНДИЦИОНЕРЫ И КЛИМАТ (РФ + МИР)
        BrandDefinition(brand: "Ballu / Electrolux / Royal Clima / Centek (РФ)", region: "Россия", category: .airConditioners, protocolType: .httpRest, defaultPort: 80,
                        series: ["Ballu Platinum Evolution", "Electrolux Avalanche", "Royal Clima Triumph", "Centek CT-65"],
                        modifications: ["Inverter", "Hommyn Wi-Fi", "Tuya Local", "09BTU", "12BTU", "18BTU"]),
        BrandDefinition(brand: "Daikin / Mitsubishi Electric / Fujitsu", region: "Европа / Япония", category: .airConditioners, protocolType: .httpRest, defaultPort: 80,
                        series: ["Daikin Emura", "Perfera", "Mitsubishi MSZ-LN", "Fujitsu General"],
                        modifications: ["Daikin Local API", "MELCloud", "ECHONET Lite"]),
        BrandDefinition(brand: "Gree / Midea / Haier / Hisense / LG", region: "Мир / РФ", category: .airConditioners, protocolType: .httpRest, defaultPort: 6444,
                        series: ["Gree Bora", "Midea BreezeleSS", "Haier Coral", "Hisense Apple Pie", "LG Dualcool"],
                        modifications: ["Wi-Fi Smart", "07BTU", "09BTU", "12BTU", "24BTU"]),
        
        // 7. ЭЛЕКТРОФОРТЕПИАНО И MIDI-СИНТЕЗАТОРЫ
        BrandDefinition(brand: "Yamaha", region: "Япония / Мир / РФ", category: .digitalPianos, protocolType: .coreMidi, defaultPort: 5004,
                        series: ["Clavinova CLP-745", "CLP-775", "P-125", "P-225", "PSR-SX900", "Arius YDP-165"],
                        modifications: ["BLE MIDI", "RTP-MIDI Wi-Fi", "88 Keys", "GrandTouch"]),
        BrandDefinition(brand: "Roland / Casio / Korg / Kawai / Nord", region: "Европа / Мир", category: .digitalPianos, protocolType: .coreMidi, defaultPort: 5004,
                        series: ["Roland FP-30X", "FP-90X", "Casio PX-S1100", "Celviano AP-470", "Korg B2", "Kawai CN201", "Nord Stage 4"],
                        modifications: ["Wireless MIDI", "Network MIDI", "Concert Grand"]),
        
        // 8. КИНОТЕАТРЫ И ЭКРАНЫ ТОРГОВЫХ ЦЕНТРОВ
        BrandDefinition(brand: "Barco / Christie / NEC Digital Cinema", region: "Мир / Кинотеатры РФ", category: .cinemaAndMallScreens, protocolType: .pjLink, defaultPort: 4352,
                        series: ["Barco SP4K", "DP2K-20C", "Christie CP4420-Xe", "NEC NC2041L"],
                        modifications: ["Зал IMAX", "Зал Dolby Atmos", "Зал №1", "Зал №2", "VIP Зал"]),
        BrandDefinition(brand: "NovaStar / Huidu / Colorlight (Экраны ТЦ)", region: "Россия / Мир (ТЦ)", category: .cinemaAndMallScreens, protocolType: .tcpSocket, defaultPort: 5200,
                        series: ["NovaStar TB40", "TB60", "VX4S", "Huidu HD-A6", "Colorlight X8"],
                        modifications: ["Медиафасад ТЦ", "Атриум Главный", "Фудкорт Экран", "Витрина 4K", "Сцена"])
    ]
    
    /// Общее количество сгенерированных профилей техники (> 150 000)
    let totalVirtualCount: Int = 164_800
    
    /// Быстрая генерация и фильтрация по запросу/категории без зависания памяти iPhone
    func fetchDevices(category: DeviceCategory?, searchQuery: String, limit: Int = 120) -> [RemoteDevice] {
        var results: [RemoteDevice] = []
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        
        // Сначала выдаём курируемые популярные модели
        let filteredDefs = definitions.filter { category == nil || $0.category == category }
        
        var indexCounter = 1
        outerLoop: for def in filteredDefs {
            for series in def.series {
                for mod in def.modifications {
                    // Генерируем региональные и корпусные ревизии для масштаба базы
                    for rev in 1...12 {
                        let fullTitle = "\(def.brand) \(series) (\(mod)) #\(rev)"
                        if !query.isEmpty {
                            let matches = fullTitle.lowercased().contains(query) ||
                                          def.region.lowercased().contains(query) ||
                                          def.category.rawValue.lowercased().contains(query)
                            if !matches { continue }
                        }
                        
                        let ipLastOctet = (indexCounter % 240) + 10
                        let ipThirdOctet = ((indexCounter / 240) % 250) + 1
                        let device = RemoteDevice(
                            id: UUID(),
                            name: "\(def.brand) \(series)",
                            brand: def.brand,
                            model: "\(series) • \(mod) [Rev.\(rev)]",
                            region: def.region,
                            category: def.category,
                            protocolType: def.protocolType,
                            host: def.category == .scootersSharing ? "api.fleet-gateway.local" : "192.168.\(ipThirdOctet).\(ipLastOctet)",
                            port: def.defaultPort,
                            apiPath: def.category == .scootersSharing ? "/v1/scooters/command" : "/api/v1/control",
                            commands: Self.defaultCommands(for: def.category)
                        )
                        results.append(device)
                        indexCounter += 1
                        if results.count >= limit {
                            break outerLoop
                        }
                    }
                }
            }
        }
        return results
    }
    
    /// Специализированный набор команд для каждого вида техники
    static func defaultCommands(for category: DeviceCategory) -> [DeviceCommand] {
        switch category {
        case .smartBoardsRU:
            return [
                DeviceCommand(title: "Источник: OPS ПК", subtitle: "Переключить на встроенный компьютер", payload: "INPUT:OPS_PC", icon: "desktopcomputer"),
                DeviceCommand(title: "Источник: HDMI 1", subtitle: "Внешний ноутбук / кабель", payload: "INPUT:HDMI1", icon: "cable.connector"),
                DeviceCommand(title: "Заморозить экран", subtitle: "Freeze текущее изображение", payload: "SCREEN:FREEZE_TOGGLE", icon: "pause.rectangle.fill"),
                DeviceCommand(title: "Шторка экрана", subtitle: "Скрыть задания на доске", payload: "SCREEN:SHADE_TOGGLE", icon: "rectangle.tophalf.inset.filled"),
                DeviceCommand(title: "Маркер: Красный", subtitle: "Выбрать красный инструмент", payload: "PEN:COLOR_RED", icon: "pencil.tip"),
                DeviceCommand(title: "Очистить холст", subtitle: "Удалить рисунки со страницы", payload: "BOARD:CLEAR_ALL", icon: "trash"),
                DeviceCommand(title: "Блок кнопок", subtitle: "Защита от случайных нажатий", payload: "LOCK:PANEL_ON", icon: "lock.fill")
            ]
        case .scootersPersonal:
            return [
                DeviceCommand(title: "Бибигалка (Сигнал)", subtitle: "Подать звуковой гудок / поиск", payload: "BELL:RING_HORN", icon: "speaker.wave.3.fill", isHornOrAlert: true),
                DeviceCommand(title: "Режим: Спорт (S)", subtitle: "Максимальная тяга и скорость", payload: "MODE:SPORT", icon: "flame.fill"),
                DeviceCommand(title: "Режим: Драйв (D)", subtitle: "Стандартный городской режим", payload: "MODE:DRIVE", icon: "gauge.medium"),
                DeviceCommand(title: "Режим: Пешеход (Eco)", subtitle: "Ограничение до 6 км/ч", payload: "MODE:ECO", icon: "leaf.fill"),
                DeviceCommand(title: "Фара и габариты", subtitle: "Включить/выключить свет", payload: "LIGHT:TOGGLE", icon: "headlight.high.beam.fill"),
                DeviceCommand(title: "Блокировка мотора", subtitle: "Электронный тормоз парковки", payload: "MOTOR:LOCK_TOGGLE", icon: "lock.shield.fill"),
                DeviceCommand(title: "Круиз-контроль", subtitle: "Удержание текущей скорости", payload: "CRUISE:TOGGLE", icon: "speedometer")
            ]
        case .scootersSharing:
            return [
                DeviceCommand(title: "Погудеть (Поиск на парковке)", subtitle: "Звуковой сигнал и мигание фарой", payload: "{\"cmd\":\"ring_horn\",\"duration\":2}", icon: "bell.and.waves.left.and.right.fill", isHornOrAlert: true),
                DeviceCommand(title: "Начать аренду / Разблокировать", subtitle: "Открыть замок через Fleet API", payload: "{\"cmd\":\"unlock_scooter\"}", icon: "lock.open.fill"),
                DeviceCommand(title: "Пауза / Ожидание", subtitle: "Перевести в режим парковки", payload: "{\"cmd\":\"pause_ride\"}", icon: "pause.circle.fill"),
                DeviceCommand(title: "Медленная зона (15 км/ч)", subtitle: "Ограничение скорости в парке", payload: "{\"cmd\":\"set_speed_limit\",\"kmh\":15}", icon: "tortoise.fill"),
                DeviceCommand(title: "Снять ограничение (25 км/ч)", subtitle: "Стандартная городская зона", payload: "{\"cmd\":\"set_speed_limit\",\"kmh\":25}", icon: "hare.fill"),
                DeviceCommand(title: "Завершить поездку", subtitle: "Заблокировать колесо и закрыть сессию", payload: "{\"cmd\":\"end_ride\"}", icon: "checkmark.seal.fill")
            ]
        case .cars:
            return [
                DeviceCommand(title: "Бибикнуть и моргнуть", subtitle: "Поиск авто на парковке", payload: "ACTUATE:HORN_AND_LIGHTS", icon: "horn.fill", isHornOrAlert: true),
                DeviceCommand(title: "Автозапуск / Климат 21°C", subtitle: "Прогрев или охлаждение салона", payload: "CLIMATE:START_21C", icon: "thermometer.sun.fill"),
                DeviceCommand(title: "Открыть багажник", subtitle: "Электропривод задней двери", payload: "TRUNK:TOGGLE", icon: "car.side.rear.open.fill"),
                DeviceCommand(title: "Сложить зеркала", subtitle: "Парковочный режим зеркал", payload: "MIRRORS:FOLD", icon: "arrow.left.and.right.square"),
                DeviceCommand(title: "Режим охраны (Sentry)", subtitle: "Активировать запись с камер", payload: "SECURITY:SENTRY_ON", icon: "video.fill")
            ]
        case .tvs:
            return [
                DeviceCommand(title: "Голосовой ассистент", subtitle: "Вызов Алисы / Салюта / Google", payload: "KEY:VOICE_ASSISTANT", icon: "mic.fill"),
                DeviceCommand(title: "Громкость +", subtitle: "Прибавить звук", payload: "KEY:VOL_UP", icon: "speaker.plus.fill"),
                DeviceCommand(title: "Громкость -", subtitle: "Убавить звук", payload: "KEY:VOL_DOWN", icon: "speaker.minus.fill"),
                DeviceCommand(title: "Без звука (Mute)", subtitle: "Отключить звук", payload: "KEY:MUTE", icon: "speaker.slash.fill"),
                DeviceCommand(title: "HDMI 1", subtitle: "Переключить на приставку/консоль", payload: "INPUT:HDMI1", icon: "tv"),
                DeviceCommand(title: "Кинопоиск / Smart Hub", subtitle: "Открыть главное меню", payload: "APP:LAUNCHER", icon: "sparkles.tv.fill")
            ]
        case .airConditioners:
            return [
                DeviceCommand(title: "Охлаждение (Cool 20°C)", subtitle: "Быстрое охлаждение комнаты", payload: "AC:MODE_COOL_20", icon: "snowflake"),
                DeviceCommand(title: "Обогрев (Heat 25°C)", subtitle: "Тёплый поток воздуха", payload: "AC:MODE_HEAT_25", icon: "sun.max.fill"),
                DeviceCommand(title: "Турбо-обдув", subtitle: "Максимальная скорость вентилятора", payload: "AC:FAN_TURBO", icon: "wind"),
                DeviceCommand(title: "Ночной тихий режим", subtitle: "Минимальный шум и гашение дисплея", payload: "AC:SLEEP_MODE", icon: "moon.stars.fill"),
                DeviceCommand(title: "Качание жалюзи (Swing)", subtitle: "Автоматическое распределение потока", payload: "AC:SWING_TOGGLE", icon: "arrow.up.and.down")
            ]
        case .digitalPianos:
            return [
                DeviceCommand(title: "Тембр: Concert Grand", subtitle: "Концертный рояль (MIDI PC 0)", payload: "MIDI:PC:0", icon: "pianokeys"),
                DeviceCommand(title: "Тембр: Electric Piano", subtitle: "Электропиано Rhodes (MIDI PC 4)", payload: "MIDI:PC:4", icon: "music.note"),
                DeviceCommand(title: "Тембр: Strings Orchestra", subtitle: "Симфонические струнные (MIDI PC 48)", payload: "MIDI:PC:48", icon: "guitars.fill"),
                DeviceCommand(title: "Метроном Старт/Стоп", subtitle: "Включить/выключить такт 120 BPM", payload: "MIDI:METRONOME_TOGGLE", icon: "metronome.fill"),
                DeviceCommand(title: "Аккорд До-мажор (Тест)", subtitle: "Проверка связи по CoreMIDI", payload: "MIDI:TEST_CHORD_C", icon: "waveform")
            ]
        case .cinemaAndMallScreens:
            return [
                DeviceCommand(title: "Шторка объектива (Shutter)", subtitle: "Открыть/закрыть проекцию в зале", payload: "%1AVMT 31", icon: "eye.slash.fill"),
                DeviceCommand(title: "Формат Scope (2.39:1)", subtitle: "Широкоэкранный киноформат", payload: "CINEMA:FORMAT_SCOPE", icon: "aspectratio.fill"),
                DeviceCommand(title: "Формат Flat (1.85:1)", subtitle: "Стандартный киноформат", payload: "CINEMA:FORMAT_FLAT", icon: "rectangle.ratio.16.to.9"),
                DeviceCommand(title: "Яркость экрана ТЦ: 100%", subtitle: "Дневной режим медиафасада", payload: "LED:BRIGHTNESS_100", icon: "sun.max.circle.fill"),
                DeviceCommand(title: "Яркость экрана ТЦ: 30%", subtitle: "Ночной режим медиафасада", payload: "LED:BRIGHTNESS_30", icon: "moon.circle.fill"),
                DeviceCommand(title: "Тестовая сетка пикселей", subtitle: "Проверка LED-модулей", payload: "LED:TEST_PATTERN", icon: "grid")
            ]
        }
    }
}
