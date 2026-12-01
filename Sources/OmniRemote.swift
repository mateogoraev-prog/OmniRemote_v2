import SwiftUI

// MARK: - Models

enum TransportChannel: String, Codable, CaseIterable, Identifiable {
    case irDongle = "ИК-адаптер / IR"
    case tcpSocket = "Wi-Fi / TCP"
    case udpSocket = "Wi-Fi / UDP"
    case httpWebhook = "HTTP / API"
    case bleBridge = "Bluetooth / BLE"
    case customBus = "Кастомный канал"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .irDongle: return "sensor.tag.radiowaves.forward"
        case .tcpSocket: return "network"
        case .udpSocket: return "antenna.radiowaves.left.and.right"
        case .httpWebhook: return "globe"
        case .bleBridge: return "wave.3.right"
        case .customBus: return "cable.connector"
        }
    }
}

enum CodeFormat: String, Codable, CaseIterable, Identifiable {
    case hex = "HEX"
    case base64 = "Base64"
    case rawTimings = "RAW / Pronto"
    case asciiText = "TEXT / ASCII"
    case jsonPayload = "JSON"
    case customExt = "CUSTOM / EXT"

    var id: String { rawValue }
}

struct ConnectionProfile: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var channel: TransportChannel
    var host: String
    var port: Int
    var pathOrTopic: String
    var customExtensionTag: String
    var simulateWhenOffline: Bool = true
}

struct RemoteCommandItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var address: String
    var code: String
    var protocolName: String
    var format: CodeFormat
    var fileExtensionHint: String
    var notes: String
}

struct RemoteDeviceItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var category: String
    var icon: String
    var connectionId: UUID?
    var commands: [RemoteCommandItem]
}

struct LibraryTemplate: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let category: String
    let subtitle: String
    let icon: String
    let defaultProtocol: String
    let commands: [RemoteCommandItem]
}

struct TrafficEntry: Identifiable, Codable {
    let id: UUID
    let timestamp: Date
    let deviceName: String
    let commandName: String
    let protocolName: String
    let format: String
    let payload: String
    let channel: String
    let status: String
}

// MARK: - App State & Built-in Library

@MainActor
final class OmniRemoteStore: ObservableObject {
    @Published var connections: [ConnectionProfile] = [] {
        didSet { save() }
    }
    @Published var devices: [RemoteDeviceItem] = [] {
        didSet { save() }
    }
    @Published var trafficLog: [TrafficEntry] = [] {
        didSet { save() }
    }

    let libraryTemplates: [LibraryTemplate]

    private let storageKey = "OmniRemote.Store.v2"

    init() {
        self.libraryTemplates = Self.buildLibraryTemplates()
        load()
        if connections.isEmpty {
            connections = [
                ConnectionProfile(
                    name: "Внешний ИК-модуль / Хаб",
                    channel: .irDongle,
                    host: "192.168.1.50",
                    port: 8080,
                    pathOrTopic: "/ir/send",
                    customExtensionTag: ".ir",
                    simulateWhenOffline: true
                ),
                ConnectionProfile(
                    name: "Сетевой контроллер / Экран",
                    channel: .tcpSocket,
                    host: "192.168.1.101",
                    port: 9000,
                    pathOrTopic: "/api/cmd",
                    customExtensionTag: ".bin",
                    simulateWhenOffline: true
                ),
                ConnectionProfile(
                    name: "UDP-шлюз устройств",
                    channel: .udpSocket,
                    host: "192.168.1.255",
                    port: 5555,
                    pathOrTopic: "broadcast",
                    customExtensionTag: ".raw",
                    simulateWhenOffline: true
                )
            ]
        }
        if devices.isEmpty {
            if let firstTemplate = libraryTemplates.first {
                devices = [firstTemplate.asDevice(connectionId: connections.first?.id)]
            }
        }
    }

    func sendCommand(_ command: RemoteCommandItem, deviceName: String, connection: ConnectionProfile?) {
        let connName = connection?.name ?? "Виртуальный / Локальный канал"
        let channelName = connection?.channel.rawValue ?? TransportChannel.irDongle.rawValue
        let extLabel = command.fileExtensionHint.isEmpty ? "" : " [\(command.fileExtensionHint)]"
        let formattedPayload = "ADDR=\(command.address) | CODE=\(command.code)\(extLabel)"

        let entry = TrafficEntry(
            id: UUID(),
            timestamp: Date(),
            deviceName: deviceName,
            commandName: command.name,
            protocolName: command.protocolName,
            format: command.format.rawValue,
            payload: formattedPayload,
            channel: "\(connName) (\(channelName))",
            status: "Отправлено"
        )
        trafficLog.insert(entry, at: 0)
        if trafficLog.count > 250 {
            trafficLog.removeLast(trafficLog.count - 250)
        }
    }

    func importFromLibrary(_ template: LibraryTemplate) {
        let newDevice = template.asDevice(connectionId: connections.first?.id)
        devices.insert(newDevice, at: 0)
    }

    func exportJSONString() -> String {
        struct BundleExport: Codable {
            let connections: [ConnectionProfile]
            let devices: [RemoteDeviceItem]
            let trafficLog: [TrafficEntry]
        }
        let bundle = BundleExport(connections: connections, devices: devices, trafficLog: trafficLog)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(bundle),
              let str = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return str
    }

    func importJSONString(_ raw: String) -> Bool {
        struct BundleExport: Codable {
            let connections: [ConnectionProfile]?
            let devices: [RemoteDeviceItem]?
            let trafficLog: [TrafficEntry]?
        }
        guard let data = raw.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(BundleExport.self, from: data) else {
            return false
        }
        if let conns = decoded.connections, !conns.isEmpty {
            connections = conns
        }
        if let devs = decoded.devices, !devs.isEmpty {
            devices = devs
        }
        if let logs = decoded.trafficLog {
            trafficLog = logs
        }
        return true
    }

    private func save() {
        struct SavedState: Codable {
            let connections: [ConnectionProfile]
            let devices: [RemoteDeviceItem]
            let trafficLog: [TrafficEntry]
        }
        let state = SavedState(connections: connections, devices: devices, trafficLog: trafficLog)
        if let data = try? JSONEncoder().encode(state) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let state = try? JSONDecoder().decode(SavedState.self, from: data) else {
            return
        }
        connections = state.connections
        devices = state.devices
        trafficLog = state.trafficLog
    }

    private struct SavedState: Codable {
        let connections: [ConnectionProfile]
        let devices: [RemoteDeviceItem]
        let trafficLog: [TrafficEntry]
    }

    static func buildLibraryTemplates() -> [LibraryTemplate] {
        let necTableCommands: [RemoteCommandItem] = [
            .init(name: "on/off", address: "0x00FF", code: "807F18E7", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Питание / вкл-выкл"),
            .init(name: "↑ Вверх", address: "0x00FF", code: "807F629D", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Навигация вверх"),
            .init(name: "← Влево", address: "0x00FF", code: "807FE21D", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Навигация влево"),
            .init(name: "выбрать", address: "0x00FF", code: "807FAA55", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Подтвердить / OK"),
            .init(name: "→ Вправо", address: "0x00FF", code: "807FA857", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Навигация вправо"),
            .init(name: "↓ Вниз", address: "0x00FF", code: "807F6897", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Навигация вниз"),
            .init(name: "- Громкость / Значение", address: "0x00FF", code: "807F08F7", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Уменьшить"),
            .init(name: "меню", address: "0x00FF", code: "807F02FD", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Открыть меню"),
            .init(name: "+ Громкость / Значение", address: "0x00FF", code: "807F28D7", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Увеличить"),
            .init(name: "пустой экран", address: "0x00FF", code: "807F20DF", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Гашение / пустой экран"),
            .init(name: "выбор экрана", address: "0x00FF", code: "807FB04F", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Переключение источника / экрана"),
            .init(name: "❄️ Режим / Охлаждение", address: "0x00FF", code: "807F48B7", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Спец-команда из таблицы")
        ]

        return [
            // Базовый набор из таблицы / видео
            LibraryTemplate(
                title: "Пресет из таблицы NEC (IrCode)",
                category: "Универсальные / Таблицы",
                subtitle: "12 кодов NEC (807F18E7, навигация, меню, экраны, ❄️)",
                icon: "list.bullet.rectangle.portrait",
                defaultProtocol: "NEC",
                commands: necTableCommands
            ),
            // Экраны кинотеатров, проекторы, LED-стены
            LibraryTemplate(
                title: "Экран кинотеатра / Моторизованный экран",
                category: "Экраны и кинотеатры",
                subtitle: "Подъём/опускание полотна, стоп, маскирование кадра",
                icon: "rectangle.on.rectangle",
                defaultProtocol: "NEC",
                commands: [
                    .init(name: "Опустить экран (DOWN)", address: "0x10EF", code: "20DF8877", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Развернуть полотно"),
                    .init(name: "Поднять экран (UP)", address: "0x10EF", code: "20DF48B7", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Свернуть полотно"),
                    .init(name: "Стоп экрана", address: "0x10EF", code: "20DFC837", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Остановить движение"),
                    .init(name: "Формат 16:9 / Cinema", address: "0x10EF", code: "20DFA857", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Маска экрана")
                ]
            ),
            LibraryTemplate(
                title: "Кинопроектор (4K / Laser Cinema)",
                category: "Экраны и кинотеатры",
                subtitle: "Питание, шторка объектива, HDMI/DP, фокус, 3D",
                icon: "projector",
                defaultProtocol: "NEC",
                commands: [
                    .init(name: "Вкл / Выкл проектор", address: "0x807F", code: "807F18E7", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Питание лампы/лазера"),
                    .init(name: "Shutter / Пустой экран", address: "0x807F", code: "807F20DF", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Затемнить экран"),
                    .init(name: "Вход / Экран", address: "0x807F", code: "807FB04F", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Выбор сигнала"),
                    .init(name: "Меню настроек", address: "0x807F", code: "807F02FD", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Сервисное/пользовательское меню")
                ]
            ),
            LibraryTemplate(
                title: "LED-панель / Видеостена зала",
                category: "Экраны и кинотеатры",
                subtitle: "Яркость, чёрный экран, пресет сцены, TCP-команды",
                icon: "tv.and.mediabox",
                defaultProtocol: "TCP-ASCII",
                commands: [
                    .init(name: "Blackout (Чёрный экран)", address: "WALL-01", code: "{\"cmd\":\"blackout\",\"on\":true}", protocolName: "TCP-JSON", format: .jsonPayload, fileExtensionHint: ".json", notes: "Мгновенное гашение экрана"),
                    .init(name: "Яркость 100%", address: "WALL-01", code: "SET BRIGHTNESS 100", protocolName: "TCP-ASCII", format: .asciiText, fileExtensionHint: ".txt", notes: "Дневной режим"),
                    .init(name: "Яркость 40% (Кинозал)", address: "WALL-01", code: "SET BRIGHTNESS 40", protocolName: "TCP-ASCII", format: .asciiText, fileExtensionHint: ".txt", notes: "Режим затемнения")
                ]
            ),
            // Торговые автоматы (вендинг)
            LibraryTemplate(
                title: "Торговый автомат (Снеки и напитки)",
                category: "Торговые автоматы",
                subtitle: "Сервис-меню, тест спиралей, сброс ошибки, статус",
                icon: "shippingbox.and.arrow.backward",
                defaultProtocol: "MDB-RAW",
                commands: [
                    .init(name: "Сервисное меню", address: "VEND-01", code: "A5 5A 01 10 11", protocolName: "MDB-RAW", format: .hex, fileExtensionHint: ".bin", notes: "Вход в меню оператора"),
                    .init(name: "Тест выдачи ячейки A1", address: "VEND-01", code: "A5 5A 02 21 A1", protocolName: "MDB-RAW", format: .hex, fileExtensionHint: ".bin", notes: "Проверка мотора спирали"),
                    .init(name: "Сброс ошибки купюроприёмника", address: "VEND-01", code: "A5 5A 03 30 00", protocolName: "MDB-RAW", format: .hex, fileExtensionHint: ".bin", notes: "Перезапуск платёжного модуля")
                ]
            ),
            LibraryTemplate(
                title: "Кофейный автомат / Вендинг напитков",
                category: "Торговые автоматы",
                subtitle: "Промывка, подача стакана, тест помпы, счётчик порций",
                icon: "cup.and.saucer",
                defaultProtocol: "UART-HEX",
                commands: [
                    .init(name: "Автопромывка тракта", address: "COFF-01", code: "7E 01 05 0A 84", protocolName: "UART-HEX", format: .hex, fileExtensionHint: ".hex", notes: "Очистка заварочного блока"),
                    .init(name: "Выдать стакан", address: "COFF-01", code: "7E 01 06 01 80", protocolName: "UART-HEX", format: .hex, fileExtensionHint: ".hex", notes: "Диспенсер стаканов")
                ]
            ),
            LibraryTemplate(
                title: "Постамат / Автомат выдачи заказов",
                category: "Торговые автоматы",
                subtitle: "Открытие ячейки, подсветка, статус замка",
                icon: "archivebox",
                defaultProtocol: "RS485-HEX",
                commands: [
                    .init(name: "Открыть ячейку #01", address: "LOCK-01", code: "01 05 00 01 FF 00 DD FA", protocolName: "Modbus-RTU", format: .hex, fileExtensionHint: ".bin", notes: "Импульс на электрозамок"),
                    .init(name: "Подсветка ниши ВКЛ", address: "LOCK-01", code: "01 05 00 02 FF 00 2D FA", protocolName: "Modbus-RTU", format: .hex, fileExtensionHint: ".bin", notes: "LED-индикация выдачи")
                ]
            ),
            // Электросамокаты и электротранспорт
            LibraryTemplate(
                title: "Электросамокат (Контроллер / Скутер)",
                category: "Электросамокаты",
                subtitle: "Режим Eco/Drive/Sport, фара, круиз, блокировка",
                icon: "scooter",
                defaultProtocol: "BLE-HEX",
                commands: [
                    .init(name: "Режим ECO (Эконом)", address: "SCOOT-01", code: "55 AA 03 20 01 00 DC", protocolName: "Scooter-BLE", format: .hex, fileExtensionHint: ".bin", notes: "Ограничение скорости"),
                    .init(name: "Режим SPORT", address: "SCOOT-01", code: "55 AA 03 20 02 00 DB", protocolName: "Scooter-BLE", format: .hex, fileExtensionHint: ".bin", notes: "Максимальная тяга"),
                    .init(name: "Фара ВКЛ / ВЫКЛ", address: "SCOOT-01", code: "55 AA 03 21 01 00 DD", protocolName: "Scooter-BLE", format: .hex, fileExtensionHint: ".bin", notes: "Передний свет"),
                    .init(name: "Блокировка колеса", address: "SCOOT-01", code: "55 AA 03 22 01 00 DE", protocolName: "Scooter-BLE", format: .hex, fileExtensionHint: ".bin", notes: "Парковочный режим")
                ]
            ),
            LibraryTemplate(
                title: "Кикшеринг / Станция зарядки самокатов",
                category: "Электросамокаты",
                subtitle: "Пинг телеметрии, разблокировка слота, звуковой сигнал",
                icon: "bolt.car",
                defaultProtocol: "UDP-JSON",
                commands: [
                    .init(name: "Звуковой сигнал (Beep)", address: "SCOOT-02", code: "{\"action\":\"beep\",\"count\":2}", protocolName: "JSON-RPC", format: .jsonPayload, fileExtensionHint: ".json", notes: "Поиск самоката на парковке"),
                    .init(name: "Запрос статуса BMS / АКБ", address: "SCOOT-02", code: "{\"action\":\"telemetry\",\"sensor\":\"bms\"}", protocolName: "JSON-RPC", format: .jsonPayload, fileExtensionHint: ".json", notes: "Вольтаж и заряд батареи")
                ]
            ),
            // Телевизоры, кондиционеры, свет, климат, аудио
            LibraryTemplate(
                title: "Smart TV / Телевизор (Универсальный)",
                category: "ТВ и мультимедиа",
                subtitle: "Питание, громкость +/-, каналы, Mute, Source",
                icon: "tv",
                defaultProtocol: "NEC",
                commands: [
                    .init(name: "Питание (Power)", address: "0x20DF", code: "20DF10EF", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Включение/выключение ТВ"),
                    .init(name: "Громкость +", address: "0x20DF", code: "20DF40BF", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Повысить громкость"),
                    .init(name: "Громкость -", address: "0x20DF", code: "20DFC03F", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Понизить громкость"),
                    .init(name: "Без звука (Mute)", address: "0x20DF", code: "20DF906F", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Отключить звук")
                ]
            ),
            LibraryTemplate(
                title: "Кондиционер / Сплит-система",
                category: "Климат",
                subtitle: "Охлаждение 22°C, авто, турбо, выключение",
                icon: "snowflake",
                defaultProtocol: "Pronto-IR",
                commands: [
                    .init(name: "Cool 22°C Auto", address: "AC-01", code: "0000 006D 0022 0002 0157 00AC", protocolName: "Pronto", format: .rawTimings, fileExtensionHint: ".ir", notes: "Комфортное охлаждение"),
                    .init(name: "Turbo / Быстро", address: "AC-01", code: "0000 006D 0022 0002 0157 0056", protocolName: "Pronto", format: .rawTimings, fileExtensionHint: ".ir", notes: "Ускоренный обдув"),
                    .init(name: "Выключить кондиционер", address: "AC-01", code: "0000 006D 0022 0002 0157 002B", protocolName: "Pronto", format: .rawTimings, fileExtensionHint: ".ir", notes: "Отключение блока")
                ]
            ),
            LibraryTemplate(
                title: "RGB-лента и умный свет",
                category: "Освещение",
                subtitle: "Вкл/выкл, неон красный/синий, яркость, строб",
                icon: "lightbulb.max",
                defaultProtocol: "NEC",
                commands: [
                    .init(name: "Свет ВКЛ", address: "0x00FF", code: "00FFA25D", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Включить подсветку"),
                    .init(name: "Свет ВЫКЛ", address: "0x00FF", code: "00FFE21D", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Выключить подсветку"),
                    .init(name: "Неон Синий", address: "0x00FF", code: "00FF906F", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Холодный синий оттенок"),
                    .init(name: "Неон Красный", address: "0x00FF", code: "00FF30CF", protocolName: "NEC", format: .hex, fileExtensionHint: ".ir", notes: "Красный акцент")
                ]
            ),
            LibraryTemplate(
                title: "Саундбар / Ресивер / Усилитель",
                category: "Аудио",
                subtitle: "Питание, бас +/-, вход HDMI ARC / Optical",
                icon: "hifispeaker.2",
                defaultProtocol: "Sony-SIRC",
                commands: [
                    .init(name: "Power Toggle", address: "0x10", code: "A90", protocolName: "Sony-SIRC", format: .hex, fileExtensionHint: ".lirc", notes: "Питание аудиосистемы"),
                    .init(name: "Bass Boost", address: "0x10", code: "B90", protocolName: "Sony-SIRC", format: .hex, fileExtensionHint: ".lirc", notes: "Усиление низких частот")
                ]
            )
        ]
    }
}

private extension LibraryTemplate {
    func asDevice(connectionId: UUID?) -> RemoteDeviceItem {
        RemoteDeviceItem(
            name: title,
            category: category,
            icon: icon,
            connectionId: connectionId,
            commands: commands
        )
    }
}

// MARK: - Main UI

@main
struct OmniRemoteApp: App {
    @StateObject private var store = OmniRemoteStore()

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(store)
        }
    }
}

struct MainTabView: View {
    @EnvironmentObject private var store: OmniRemoteStore

    var body: some View {
        TabView {
            DevicesHomeView()
                .tabItem {
                    Label("Устройства", systemImage: "square.grid.2x2")
                }

            LibraryCatalogView()
                .tabItem {
                    Label("Библиотека", systemImage: "books.vertical")
                }

            ConnectionsView()
                .tabItem {
                    Label("Подключения", systemImage: "antenna.radiowaves.left.and.right")
                }

            ImportExportAndLogView()
                .tabItem {
                    Label("Импорт/Лог", systemImage: "arrow.up.arrow.down.circle")
                }
        }
    }
}

// MARK: - Devices Tab

struct DevicesHomeView: View {
    @EnvironmentObject private var store: OmniRemoteStore
    @State private var showingNewDeviceSheet = false

    var body: some View {
        NavigationStack {
            List {
                if store.devices.isEmpty {
                    ContentUnavailableView(
                        "Нет устройств",
                        systemImage: "remote",
                        description: Text("Добавь устройство вручную или выбери готовый пресет в разделе «Библиотека».")
                    )
                } else {
                    ForEach(store.devices) { device in
                        NavigationLink {
                            DeviceDetailView(deviceId: device.id)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: device.icon)
                                    .font(.title3)
                                    .frame(width: 36, height: 36)
                                    .background(Color.accentColor.opacity(0.14))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(device.name)
                                        .font(.headline)
                                    Text("\(device.category) • \(device.commands.count) команд")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .onDelete { offsets in
                        store.devices.remove(atOffsets: offsets)
                    }
                }
            }
            .navigationTitle("Устройства")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingNewDeviceSheet = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingNewDeviceSheet) {
                EditDeviceSheet(device: nil) { created in
                    store.devices.insert(created, at: 0)
                }
            }
        }
    }
}

struct DeviceDetailView: View {
    @EnvironmentObject private var store: OmniRemoteStore
    let deviceId: UUID

    @State private var showingEditSheet = false
    @State private var showingAutoTestSheet = false
    @State private var lastActionMessage: String?

    private var device: RemoteDeviceItem? {
        store.devices.first(where: { $0.id == deviceId })
    }

    private var connection: ConnectionProfile? {
        guard let cid = device?.connectionId else { return store.connections.first }
        return store.connections.first(where: { $0.id == cid }) ?? store.connections.first
    }

    var body: some View {
        Group {
            if let device {
                List {
                    Section("Подключение и параметры") {
                        LabeledContent("Категория", value: device.category)
                        LabeledContent("Канал", value: connection?.name ?? "Не задан")
                        LabeledContent("Команд", value: "\(device.commands.count)")
                        if let lastActionMessage {
                            Text(lastActionMessage)
                                .font(.footnote)
                                .foregroundStyle(.green)
                        }
                    }

                    Section("Инструменты") {
                        Button {
                            showingAutoTestSheet = true
                        } label: {
                            Label("Автотест / перебор кодов (IrCode)", systemImage: "play.circle")
                        }
                    }

                    Section("Команды") {
                        if device.commands.isEmpty {
                            Text("Команд пока нет. Нажми «Изменить», чтобы добавить команды или вставить списком.")
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(device.commands) { cmd in
                                Button {
                                    store.sendCommand(cmd, deviceName: device.name, connection: connection)
                                    lastActionMessage = "Отправлено: \(cmd.name) (\(cmd.protocolName) • \(cmd.code))"
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(cmd.name)
                                                .font(.body.weight(.medium))
                                                .foregroundStyle(.primary)
                                            Text("\(cmd.protocolName) • \(cmd.format.rawValue) • \(cmd.code)")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Image(systemName: "paperplane.fill")
                                            .foregroundStyle(Color.accentColor)
                                    }
                                }
                            }
                        }
                    }
                }
                .navigationTitle(device.name)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Изменить") {
                            showingEditSheet = true
                        }
                    }
                }
                .sheet(isPresented: $showingEditSheet) {
                    EditDeviceSheet(device: device) { updated in
                        if let idx = store.devices.firstIndex(where: { $0.id == deviceId }) {
                            store.devices[idx] = updated
                        }
                    }
                }
                .sheet(isPresented: $showingAutoTestSheet) {
                    AutoTestSweepView(deviceName: device.name, connection: connection) { foundCmd in
                        if let idx = store.devices.firstIndex(where: { $0.id == deviceId }) {
                            store.devices[idx].commands.append(foundCmd)
                        }
                    }
                }
            } else {
                Text("Устройство удалено")
            }
        }
    }
}

struct EditDeviceSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: OmniRemoteStore

    let existingDevice: RemoteDeviceItem?
    let onSave: (RemoteDeviceItem) -> Void

    @State private var name: String
    @State private var category: String
    @State private var icon: String
    @State private var connectionId: UUID?
    @State private var commands: [RemoteCommandItem]

    // Single command builder
    @State private var cmdName = ""
    @State private var cmdAddress = "0x00FF"
    @State private var cmdCode = ""
    @State private var cmdProtocol = "NEC"
    @State private var cmdFormat: CodeFormat = .hex
    @State private var cmdExtension = ".ir"
    @State private var cmdNotes = ""

    // Bulk paste
    @State private var bulkText = ""

    private let availableIcons = [
        "tv", "projector", "rectangle.on.rectangle", "scooter",
        "shippingbox.and.arrow.backward", "snowflake", "lightbulb.max",
        "hifispeaker.2", "cpu", "antenna.radiowaves.left.and.right", "power"
    ]

    init(device: RemoteDeviceItem?, onSave: @escaping (RemoteDeviceItem) -> Void) {
        self.existingDevice = device
        self.onSave = onSave
        _name = State(initialValue: device?.name ?? "Новое устройство")
        _category = State(initialValue: device?.category ?? "Пользовательское")
        _icon = State(initialValue: device?.icon ?? "tv")
        _connectionId = State(initialValue: device?.connectionId)
        _commands = State(initialValue: device?.commands ?? [])
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Устройство") {
                    TextField("Название", text: $name)
                    TextField("Категория (напр. Экраны, Вендинг, Самокат)", text: $category)

                    Picker("Иконка", selection: $icon) {
                        ForEach(availableIcons, id: \.self) { ic in
                            Label(ic, systemImage: ic).tag(ic)
                        }
                    }

                    Picker("Подключение", selection: $connectionId) {
                        Text("По умолчанию").tag(UUID?.none)
                        ForEach(store.connections) { conn in
                            Text(conn.name).tag(UUID?.some(conn.id))
                        }
                    }
                }

                Section("Добавить команду") {
                    TextField("Название команды (напр. on/off)", text: $cmdName)
                    TextField("Адрес / Устройство (напр. 0x00FF или ID)", text: $cmdAddress)
                    TextField("Код / Данные (HEX, Base64, RAW, JSON, текст)", text: $cmdCode)
                    TextField("Протокол (NEC, Samsung, Sony, Modbus, BLE, Custom...)", text: $cmdProtocol)

                    Picker("Формат данных", selection: $cmdFormat) {
                        ForEach(CodeFormat.allCases) { fmt in
                            Text(fmt.rawValue).tag(fmt)
                        }
                    }

                    TextField("Расширение / тип файла (напр. .ir, .bin, .json, .lirc)", text: $cmdExtension)
                    TextField("Примечание", text: $cmdNotes)

                    Button("Добавить команду в список") {
                        let trimmedCode = cmdCode.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmedCode.isEmpty else { return }
                        let finalName = cmdName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ? "Команда \(commands.count + 1)"
                            : cmdName.trimmingCharacters(in: .whitespacesAndNewlines)
                        let item = RemoteCommandItem(
                            name: finalName,
                            address: cmdAddress.trimmingCharacters(in: .whitespacesAndNewlines),
                            code: trimmedCode,
                            protocolName: cmdProtocol.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "CUSTOM" : cmdProtocol,
                            format: cmdFormat,
                            fileExtensionHint: cmdExtension.trimmingCharacters(in: .whitespacesAndNewlines),
                            notes: cmdNotes.trimmingCharacters(in: .whitespacesAndNewlines)
                        )
                        commands.append(item)
                        cmdName = ""
                        cmdCode = ""
                        cmdNotes = ""
                    }
                }

                Section("Пакетное добавление (строки вида: Имя = Код или Имя | Код | Протокол)") {
                    TextEditor(text: $bulkText)
                        .frame(minHeight: 90)
                    Button("Разобрать и добавить строки") {
                        let parsed = parseBulkLines(bulkText)
                        commands.append(contentsOf: parsed)
                        bulkText = ""
                    }
                }

                Section("Текущие команды (\(commands.count))") {
                    ForEach(commands) { c in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(c.name).font(.body.weight(.medium))
                            Text("\(c.protocolName) • \(c.code)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .onDelete { offsets in
                        commands.remove(atOffsets: offsets)
                    }
                }
            }
            .navigationTitle(existingDevice == nil ? "Новое устройство" : "Редактирование")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") {
                        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Устройство" : name
                        let result = RemoteDeviceItem(
                            id: existingDevice?.id ?? UUID(),
                            name: cleanName,
                            category: category.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Устройство" : category,
                            icon: icon,
                            connectionId: connectionId,
                            commands: commands
                        )
                        onSave(result)
                        dismiss()
                    }
                }
            }
        }
    }

    private func parseBulkLines(_ text: String) -> [RemoteCommandItem] {
        text.split(whereSeparator: \.isNewline).compactMap { rawLine in
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { return nil }

            if line.contains("|") {
                let parts = line.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
                guard parts.count >= 2 else { return nil }
                let proto = parts.count >= 3 && !parts[2].isEmpty ? parts[2] : cmdProtocol
                return RemoteCommandItem(
                    name: parts[0],
                    address: cmdAddress,
                    code: parts[1],
                    protocolName: proto,
                    format: cmdFormat,
                    fileExtensionHint: cmdExtension,
                    notes: ""
                )
            } else if line.contains("=") {
                let parts = line.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                guard parts.count == 2, !parts[1].isEmpty else { return nil }
                return RemoteCommandItem(
                    name: parts[0],
                    address: cmdAddress,
                    code: parts[1],
                    protocolName: cmdProtocol,
                    format: cmdFormat,
                    fileExtensionHint: cmdExtension,
                    notes: ""
                )
            } else {
                return RemoteCommandItem(
                    name: "Код \(line.prefix(12))",
                    address: cmdAddress,
                    code: line,
                    protocolName: cmdProtocol,
                    format: cmdFormat,
                    fileExtensionHint: cmdExtension,
                    notes: ""
                )
            }
        }
    }
}

// MARK: - AutoTest / Sweep (IrCode Finder style)

struct AutoTestSweepView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: OmniRemoteStore

    let deviceName: String
    let connection: ConnectionProfile?
    let onSaveCommand: (RemoteCommandItem) -> Void

    @State private var addressHex = "00FF"
    @State private var protocolName = "NEC"
    @State private var startByte = 0
    @State private var endByte = 31
    @State private var currentIndex = 0
    @State private var savedCount = 0

    private var candidateCode: String {
        let cmdByte = max(0, min(255, startByte + currentIndex))
        let invByte = 0xFF - cmdByte
        let addrClean = addressHex.uppercased().replacingOccurrences(of: "0X", with: "")
        return String(format: "%@%02X%02X", addrClean, cmdByte, invByte)
    }

    private var totalSteps: Int {
        max(1, endByte - startByte + 1)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Параметры перебора") {
                    TextField("Адрес устройства (HEX, напр. 00FF)", text: $addressHex)
                    TextField("Протокол (NEC, Samsung, Sony...)", text: $protocolName)
                    Stepper("Начальный байт: 0x\(String(format: "%02X", startByte))", value: $startByte, in: 0...255)
                    Stepper("Конечный байт: 0x\(String(format: "%02X", endByte))", value: $endByte, in: startByte...255)
                }

                Section("Текущий шаг (\(min(currentIndex + 1, totalSteps)) из \(totalSteps))") {
                    LabeledContent("Сформированный код", value: candidateCode)
                    LabeledContent("Сохранено в устройство", value: "\(savedCount)")

                    HStack {
                        Button("Предыдущий") {
                            currentIndex = max(0, currentIndex - 1)
                        }
                        Spacer()
                        Button("ТЕСТ / ОТПРАВИТЬ") {
                            let item = RemoteCommandItem(
                                name: "Тест 0x\(String(format: "%02X", startByte + currentIndex))",
                                address: "0x\(addressHex)",
                                code: candidateCode,
                                protocolName: protocolName,
                                format: .hex,
                                fileExtensionHint: ".ir",
                                notes: "Найдено автотестом"
                            )
                            store.sendCommand(item, deviceName: deviceName, connection: connection)
                            if currentIndex + 1 < totalSteps {
                                currentIndex += 1
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        Spacer()
                        Button("Следующий") {
                            currentIndex = min(totalSteps - 1, currentIndex + 1)
                        }
                    }

                    Button("СОХРАНИТЬ ТЕКУЩИЙ КОД В УСТРОЙСТВО") {
                        let item = RemoteCommandItem(
                            name: "Сработал \(candidateCode)",
                            address: "0x\(addressHex)",
                            code: candidateCode,
                            protocolName: protocolName,
                            format: .hex,
                            fileExtensionHint: ".ir",
                            notes: "Сохранено из автотеста"
                        )
                        onSaveCommand(item)
                        savedCount += 1
                    }
                }
            }
            .navigationTitle("Автотест кодов")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Library Tab (Ocrustar style)

struct LibraryCatalogView: View {
    @EnvironmentObject private var store: OmniRemoteStore
    @State private var searchText = ""
    @State private var selectedCategory = "Все"
    @State private var addedToast: String?

    private var categories: [String] {
        let cats = Set(store.libraryTemplates.map(\.category))
        return ["Все"] + cats.sorted()
    }

    private var filteredTemplates: [LibraryTemplate] {
        store.libraryTemplates.filter { tpl in
            let matchesCat = selectedCategory == "Все" || tpl.category == selectedCategory
            let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let matchesQuery = q.isEmpty
                || tpl.title.lowercased().contains(q)
                || tpl.subtitle.lowercased().contains(q)
                || tpl.category.lowercased().contains(q)
                || tpl.commands.contains(where: { $0.name.lowercased().contains(q) || $0.code.lowercased().contains(q) })
            return matchesCat && matchesQuery
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if let addedToast {
                    Section {
                        Text(addedToast)
                            .foregroundStyle(.green)
                            .font(.subheadline.weight(.medium))
                    }
                }

                Section("Категории") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(categories, id: \.self) { cat in
                                Button {
                                    selectedCategory = cat
                                } label: {
                                    Text(cat)
                                        .font(.subheadline.weight(.medium))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(selectedCategory == cat ? Color.accentColor : Color.secondary.opacity(0.15))
                                        .foregroundStyle(selectedCategory == cat ? Color.white : Color.primary)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("Готовые пресеты (\(filteredTemplates.count))") {
                    ForEach(filteredTemplates) { tpl in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: tpl.icon)
                                    .font(.title3)
                                    .frame(width: 38, height: 38)
                                    .background(Color.accentColor.opacity(0.14))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(tpl.title)
                                        .font(.headline)
                                    Text(tpl.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Text("Протокол по умолчанию: \(tpl.defaultProtocol) • \(tpl.commands.count) команд")
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                }
                            }

                            Button {
                                store.importFromLibrary(tpl)
                                addedToast = "Добавлено в «Устройства»: \(tpl.title)"
                            } label: {
                                Label("Добавить в мои устройства", systemImage: "plus.circle.fill")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .buttonStyle(.bordered)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("Библиотека")
            .searchable(text: $searchText, prompt: "Поиск пресета, экрана, самоката, кода...")
        }
    }
}

// MARK: - Connections Tab

struct ConnectionsView: View {
    @EnvironmentObject private var store: OmniRemoteStore
    @State private var showingNewConnection = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.connections) { conn in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Image(systemName: conn.channel.icon)
                            Text(conn.name)
                                .font(.headline)
                        }
                        Text("\(conn.channel.rawValue) • \(conn.host):\(conn.port)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text("Путь/топик: \(conn.pathOrTopic) • Расширение: \(conn.customExtensionTag)")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 3)
                }
                .onDelete { offsets in
                    store.connections.remove(atOffsets: offsets)
                }
            }
            .navigationTitle("Подключения")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingNewConnection = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingNewConnection) {
                NewConnectionSheet { newConn in
                    store.connections.insert(newConn, at: 0)
                }
            }
        }
    }
}

struct NewConnectionSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onAdd: (ConnectionProfile) -> Void

    @State private var name = "Новое подключение"
    @State private var channel: TransportChannel = .irDongle
    @State private var host = "192.168.1.10"
    @State private var port = 8080
    @State private var pathOrTopic = "/send"
    @State private var extTag = ".ir"

    var body: some View {
        NavigationStack {
            Form {
                TextField("Название подключения", text: $name)
                Picker("Тип канала / трафика", selection: $channel) {
                    ForEach(TransportChannel.allCases) { ch in
                        Text(ch.rawValue).tag(ch)
                    }
                }
                TextField("IP-адрес / Хост", text: $host)
                TextField("Порт", value: $port, format: .number)
                    .keyboardType(.numberPad)
                TextField("Путь / Топик / Параметр", text: $pathOrTopic)
                TextField("Расширение (напр. .ir, .bin, .json)", text: $extTag)
            }
            .navigationTitle("Новое подключение")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        onAdd(
                            ConnectionProfile(
                                name: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Подключение" : name,
                                channel: channel,
                                host: host,
                                port: port,
                                pathOrTopic: pathOrTopic,
                                customExtensionTag: extTag
                            )
                        )
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Import / Export & Traffic Log Tab

struct ImportExportAndLogView: View {
    @EnvironmentObject private var store: OmniRemoteStore
    @State private var jsonBuffer = ""
    @State private var importStatus: String?

    var body: some View {
        NavigationStack {
            List {
                Section("Экспорт / Импорт JSON") {
                    Button("Сформировать JSON всех устройств и команд") {
                        jsonBuffer = store.exportJSONString()
                        importStatus = "JSON обновлён (\(jsonBuffer.count) символов)"
                    }

                    TextEditor(text: $jsonBuffer)
                        .frame(minHeight: 120)
                        .font(.caption.monospaced())

                    Button("Импортировать из JSON выше") {
                        if store.importJSONString(jsonBuffer) {
                            importStatus = "Импорт выполнен успешно"
                        } else {
                            importStatus = "Ошибка формата JSON"
                        }
                    }

                    if let importStatus {
                        Text(importStatus)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Лог отправленного трафика (\(store.trafficLog.count))") {
                    if store.trafficLog.isEmpty {
                        Text("Отправленных пакетов пока нет.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(store.trafficLog) { entry in
                            VStack(alignment: .leading, spacing: 3) {
                                HStack {
                                    Text("\(entry.deviceName) — \(entry.commandName)")
                                        .font(.subheadline.weight(.semibold))
                                    Spacer()
                                    Text(entry.status)
                                        .font(.caption2)
                                        .foregroundStyle(.green)
                                }
                                Text("\(entry.protocolName) • \(entry.format) • \(entry.payload)")
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                                Text("\(entry.channel) • \(entry.timestamp.formatted(date: .omitted, time: .standard))")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.vertical, 2)
                        }

                        Button("Очистить лог", role: .destructive) {
                            store.trafficLog.removeAll()
                        }
                    }
                }
            }
            .navigationTitle("Импорт и трафик")
        }
    }
}
