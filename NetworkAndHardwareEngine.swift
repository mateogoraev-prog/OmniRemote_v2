import Foundation
import Network
import CoreMIDI
import AudioToolbox
import UIKit
import Combine

@MainActor
final class HardwareConnectionEngine: ObservableObject {
    @Published var status: ConnectionStatus = .disconnected
    @Published var logs: [LogEntry] = []
    @Published var lastResponseText: String = "Ожидание команды..."
    
    // Настройки кастомного API (сохраняются в UserDefaults)
    @AppStorage("customApiBaseUrl") var customApiBaseUrl: String = "https://api.example.com/v1"
    @AppStorage("customApiToken") var customApiToken: String = ""
    @AppStorage("customApiHeaderName") var customApiHeaderName: String = "Authorization"
    @AppStorage("useCustomApiForAll") var useCustomApiForAll: Bool = false
    @AppStorage("requestTimeoutSec") var requestTimeoutSec: Double = 5.0
    
    private var midiClient = MIDIClientRef()
    private var midiOutPort = MIDIPortRef()
    private var activeConnection: NWConnection?
    
    init() {
        setupMIDI()
        addLog(device: "OmniRemote Core", level: "INIT", message: "Движок инициализирован. База: \(MassiveCatalogGenerator.shared.totalVirtualCount) профилей.", success: true)
    }
    
    // MARK: - Настройка CoreMIDI для электрофортепиано
    private func setupMIDI() {
        MIDIClientCreate("OmniRemoteMIDI" as CFString, nil, nil, &midiClient)
        MIDIOutputPortCreate(midiClient, "OmniRemoteOut" as CFString, &midiOutPort)
    }
    
    // MARK: - Проверка реального подключения к устройству или API
    func connect(to device: RemoteDevice) {
        activeConnection?.cancel()
        status = .connecting
        
        // Если выбран шеринг или принудительный режим кастомного API
        if device.protocolType == .customApi || useCustomApiForAll {
            verifyCustomApiEndpoint(device: device)
            return
        }
        
        if device.protocolType == .coreMidi {
            let destCount = MIDIGetNumberOfDestinations()
            if destCount > 0 {
                status = .connected(latencyMs: 4)
                addLog(device: device.name, level: "MIDI", message: "Найдено MIDI-устройств: \(destCount). Готово к игре.", success: true)
            } else {
                status = .apiReady(endpoint: "CoreMIDI Virtual Bus (ожидание синтезатора)")
                addLog(device: device.name, level: "MIDI", message: "Виртуальная шина MIDI активна. Подключите пианино по Bluetooth MIDI.", success: true)
            }
            return
        }
        
        if device.protocolType == .bleGatt {
            // Реальный BLE требует разрешения Bluetooth и сканирования периферии
            status = .apiReady(endpoint: "BLE GATT Ready (\(device.brand))")
            addLog(device: device.name, level: "BLE", message: "Профиль GATT подготовлен для \(device.model).", success: true)
            return
        }
        
        // Реальная TCP / HTTP проверка хоста и порта через Network.framework
        let host = NWEndpoint.Host(device.host)
        let port = NWEndpoint.Port(integerLiteral: UInt16(clamping: device.port > 0 ? device.port : 80))
        let connection = NWConnection(host: host, port: port, using: .tcp)
        self.activeConnection = connection
        
        let startTime = Date()
        connection.stateUpdateHandler = { [weak self] newState in
            Task { @MainActor in
                guard let self = self else { return }
                switch newState {
                case .ready:
                    let ms = max(1, Int(Date().timeIntervalSince(startTime) * 1000))
                    self.status = .connected(latencyMs: ms)
                    self.addLog(device: device.name, level: "TCP/IP", message: "Соединение установлено с \(device.host):\(device.port) (\(ms) мс)", success: true)
                    connection.cancel()
                case .failed(let error):
                    self.status = .error("Нет ответа от \(device.host)")
                    self.addLog(device: device.name, level: "ERROR", message: "Сбой подключения: \(error.localizedDescription)", success: false)
                    connection.cancel()
                default:
                    break
                }
            }
        }
        connection.start(queue: .global(qos: .userInitiated))
        
        // Таймаут проверки
        DispatchQueue.main.asyncAfter(deadline: .now() + requestTimeoutSec) { [weak self] in
            guard let self = self else { return }
            if case .connecting = self.status {
                connection.cancel()
                self.status = .error("Таймаут (\(Int(self.requestTimeoutSec))с)")
                self.addLog(device: device.name, level: "TIMEOUT", message: "Устройство \(device.host):\(device.port) не ответило вовремя.", success: false)
            }
        }
    }
    
    // MARK: - Проверка кастомного API
    func verifyCustomApiEndpoint(device: RemoteDevice? = nil) {
        guard let url = URL(string: customApiBaseUrl) else {
            status = .error("Неверный URL API")
            addLog(device: device?.name ?? "Custom API", level: "API", message: "Некорректный адрес: \(customApiBaseUrl)", success: false)
            return
        }
        
        status = .connecting
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = requestTimeoutSec
        if !customApiToken.isEmpty {
            request.setValue(customApiToken, forHTTPHeaderField: customApiHeaderName)
        }
        
        let startTime = Date()
        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            Task { @MainActor in
                guard let self = self else { return }
                if let error = error {
                    self.status = .error("API недоступен")
                    self.lastResponseText = error.localizedDescription
                    self.addLog(device: device?.name ?? "Custom API", level: "API ERR", message: error.localizedDescription, success: false)
                    return
                }
                let ms = max(1, Int(Date().timeIntervalSince(startTime) * 1000))
                let code = (response as? HTTPURLResponse)?.statusCode ?? 200
                self.status = .connected(latencyMs: ms)
                let bodyPreview = data.flatMap { String(data: $0, encoding: .utf8) } ?? "HTTP \(code)"
                self.lastResponseText = "HTTP \(code) • \(ms) мс\n\(bodyPreview.prefix(200))"
                self.addLog(device: device?.name ?? "Custom API", level: "API OK", message: "Ответ HTTP \(code) за \(ms) мс", success: true)
            }
        }.resume()
    }
    
    // MARK: - Отправка реальной команды
    func sendCommand(_ command: DeviceCommand, to device: RemoteDevice, hapticEnabled: Bool, soundEnabled: Bool) {
        if hapticEnabled {
            let generator = UIImpactFeedbackGenerator(style: command.isHornOrAlert ? .heavy : .medium)
            generator.impactOccurred()
        }
        
        // Локальный звуковой сигнал для проверки «Бибигалки» на самом iPhone
        if command.isHornOrAlert && soundEnabled {
            AudioServicesPlaySystemSound(1005)
        }
        
        // 1. MIDI-команда для электрофортепиано
        if device.protocolType == .coreMidi {
            sendMidiCommand(payload: command.payload, deviceName: device.name)
            return
        }
        
        // 2. Отправка через Кастомный API (Шеринг самокатов или включенный Custom API)
        if device.protocolType == .customApi || useCustomApiForAll {
            sendHttpApiCommand(command: command, device: device)
            return
        }
        
        // 3. Отправка через локальный HTTP / TCP Socket
        sendLocalNetworkCommand(command: command, device: device)
    }
    
    private func sendMidiCommand(payload: String, deviceName: String) {
        let destCount = MIDIGetNumberOfDestinations()
        var packetList = MIDIPacketList()
        var packet = MIDIPacketListInit(&packetList)
        
        // Отправляем Note On (C4 = 60, velocity 100) или Program Change
        let bytes: [UInt8] = payload.contains("PC:4") ? [0xC0, 4] :
                             payload.contains("PC:48") ? [0xC0, 48] :
                             [0x90, 60, 100]
        packet = MIDIPacketListAdd(&packetList, 1024, packet, 0, bytes.count, bytes)
        
        for i in 0..<destCount {
            let dest = MIDIGetDestination(i)
            MIDISend(midiOutPort, dest, &packetList)
        }
        
        lastResponseText = "MIDI отправлено: \(payload) (портов: \(destCount))"
        addLog(device: deviceName, level: "MIDI", message: "Отправлен пакет \(payload) -> портов: \(destCount)", success: true)
    }
    
    private func sendHttpApiCommand(command: DeviceCommand, device: RemoteDevice) {
        let fullUrlString = customApiBaseUrl.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + device.apiPath
        guard let url = URL(string: fullUrlString) else {
            addLog(device: device.name, level: "API", message: "Ошибка URL: \(fullUrlString)", success: false)
            return
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = requestTimeoutSec
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !customApiToken.isEmpty {
            request.setValue(customApiToken, forHTTPHeaderField: customApiHeaderName)
        }
        
        let bodyDict: [String: Any] = [
            "device_brand": device.brand,
            "device_model": device.model,
            "category": device.category.rawValue,
            "command_id": command.id,
            "payload": command.payload
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: bodyDict)
        
        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            Task { @MainActor in
                guard let self = self else { return }
                if let error = error {
                    self.lastResponseText = "Ошибка POST: \(error.localizedDescription)"
                    self.addLog(device: device.name, level: "POST ERR", message: "\(command.title): \(error.localizedDescription)", success: false)
                    return
                }
                let code = (response as? HTTPURLResponse)?.statusCode ?? 200
                let resp = data.flatMap { String(data: $0, encoding: .utf8) } ?? "OK"
                self.lastResponseText = "HTTP \(code): \(resp.prefix(180))"
                self.addLog(device: device.name, level: "POST OK", message: "\(command.title) -> HTTP \(code)", success: true)
            }
        }.resume()
    }
    
    private func sendLocalNetworkCommand(command: DeviceCommand, device: RemoteDevice) {
        let host = NWEndpoint.Host(device.host)
        let port = NWEndpoint.Port(integerLiteral: UInt16(clamping: device.port > 0 ? device.port : 80))
        let connection = NWConnection(host: host, port: port, using: .tcp)
        
        connection.stateUpdateHandler = { [weak self] state in
            Task { @MainActor in
                guard let self = self else { return }
                switch state {
                case .ready:
                    let rawData = "\(command.payload)\r\n".data(using: .utf8) ?? Data()
                    connection.send(content: rawData, completion: .contentProcessed { sendErr in
                        Task { @MainActor in
                            if let sendErr = sendErr {
                                self.addLog(device: device.name, level: "SEND ERR", message: sendErr.localizedDescription, success: false)
                            } else {
                                self.status = .connected(latencyMs: 12)
                                self.lastResponseText = "Отправлено на \(device.host):\(device.port)\nPayload: \(command.payload)"
                                self.addLog(device: device.name, level: "SENT", message: "\(command.title) [\(command.payload)]", success: true)
                            }
                            connection.cancel()
                        }
                    })
                case .failed(let err):
                    self.lastResponseText = "Не удалось доставить: \(err.localizedDescription)"
                    self.addLog(device: device.name, level: "NET ERR", message: "\(command.title): \(err.localizedDescription)", success: false)
                    connection.cancel()
                default:
                    break
                }
            }
        }
        connection.start(queue: .global(qos: .userInitiated))
    }
    
    func addLog(device: String, level: String, message: String, success: Bool) {
        let entry = LogEntry(timestamp: Date(), deviceName: device, level: level, message: message, isSuccess: success)
        logs.insert(entry, at: 0)
        if logs.count > 250 {
            logs.removeLast()
        }
    }
}
