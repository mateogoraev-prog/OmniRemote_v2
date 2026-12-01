import SwiftUI

@main
struct OmniRemoteApp: App {
    @StateObject private var engine = HardwareConnectionEngine()
    
    // Настройки интерфейса приложения
    @AppStorage("appThemeIndex") private var appThemeIndex: Int = 0 // 0: Тёмная, 1: Светлая, 2: OLED Чёрная
    @AppStorage("accentColorIndex") private var accentColorIndex: Int = 0
    @AppStorage("compactCards") private var compactCards: Bool = false
    @AppStorage("largeTextMode") private var largeTextMode: Bool = false
    @AppStorage("hapticFeedback") private var hapticFeedback: Bool = true
    @AppStorage("hornSoundOnPhone") private var hornSoundOnPhone: Bool = true
    @AppStorage("showRawPayloads") private var showRawPayloads: Bool = true
    
    @State private var selectedDevice: RemoteDevice = MassiveCatalogGenerator.shared.fetchDevices(category: .smartBoardsRU, searchQuery: "", limit: 1).first!
    @State private var selectedTab: Int = 0
    
    var resolvedColorScheme: ColorScheme? {
        switch appThemeIndex {
        case 1: return .light
        default: return .dark
        }
    }
    
    var globalAccent: Color {
        let colors: [Color] = [.blue, .green, .orange, .purple, .pink, .cyan]
        return colors[accentColorIndex % colors.count]
    }
    
    var body: some Scene {
        WindowGroup {
            TabView(selection: $selectedTab) {
                // ВКЛАДКА 1: ПУЛЬТ УПРАВЛЕНИЯ
                RemoteControlTabView(
                    engine: engine,
                    device: $selectedDevice,
                    compactCards: compactCards,
                    largeText: largeTextMode,
                    hapticEnabled: hapticFeedback,
                    soundEnabled: hornSoundOnPhone,
                    showRawPayloads: showRawPayloads,
                    openCatalogAction: { selectedTab = 1 },
                    openApiAction: { selectedTab = 2 }
                )
                .tabItem {
                    Label("Пульт", systemImage: "av.remote.fill")
                }
                .tag(0)
                
                // ВКЛАДКА 2: КАТАЛОГ ТЕХНИКИ (150 000+ ПРОФИЛЕЙ)
                DeviceCatalogTabView(
                    selectedDevice: $selectedDevice,
                    onSelectDevice: { dev in
                        selectedDevice = dev
                        engine.connect(to: dev)
                        selectedTab = 0
                    }
                )
                .tabItem {
                    Label("Каталог", systemImage: "square.grid.2x2.fill")
                }
                .tag(1)
                
                // ВКЛАДКА 3: КАСТОМНЫЙ API И ПОДКЛЮЧЕНИЕ
                CustomApiTabView(engine: engine, activeDevice: $selectedDevice)
                    .tabItem {
                        Label("API и Связь", systemImage: "network")
                    }
                    .tag(2)
                
                // ВКЛАДКА 4: МАКРОСЫ И ЛОГИ
                MacrosAndLogsTabView(engine: engine, device: selectedDevice, hapticEnabled: hapticFeedback, soundEnabled: hornSoundOnPhone)
                    .tabItem {
                        Label("Логи", systemImage: "terminal.fill")
                    }
                    .tag(3)
                
                // ВКЛАДКА 5: НАСТРОЙКИ ИНТЕРФЕЙСА И ПРИЛОЖЕНИЯ
                AppSettingsTabView(
                    appThemeIndex: $appThemeIndex,
                    accentColorIndex: $accentColorIndex,
                    compactCards: $compactCards,
                    largeTextMode: $largeTextMode,
                    hapticFeedback: $hapticFeedback,
                    hornSoundOnPhone: $hornSoundOnPhone,
                    showRawPayloads: $showRawPayloads
                )
                .tabItem {
                    Label("Настройки", systemImage: "slider.horizontal.3")
                }
                .tag(4)
            }
            .tint(globalAccent)
            .preferredColorScheme(resolvedColorScheme)
            .onAppear {
                engine.connect(to: selectedDevice)
            }
        }
    }
}

// MARK: - ВКЛАДКА 1: ПУЛЬТ (АДАПТИВНЫЙ СКРОЛЛ БЕЗ ОБРЕЗАНИЯ)
struct RemoteControlTabView: View {
    @ObservedObject var engine: HardwareConnectionEngine
    @Binding var device: RemoteDevice
    let compactCards: Bool
    let largeText: Bool
    let hapticEnabled: Bool
    let soundEnabled: Bool
    let showRawPayloads: Bool
    let openCatalogAction: () -> Void
    let openApiAction: () -> Void
    
    @State private var sliderValue: Double = 50
    @State private var customCommandText: String = ""
    
    var body: some View {
        NavigationStack {
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 16) {
                    
                    // 1. КАРТОЧКА ТЕКУЩЕГО УСТРОЙСТВА И СТАТУСА ПОДКЛЮЧЕНИЯ
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: device.category.icon)
                                .font(.title2)
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                                .background(device.category.accentColor.gradient)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text(device.name)
                                    .font(largeText ? .title2.bold() : .headline)
                                    .fixedSize(horizontal: false, vertical: true)
                                
                                Text(device.model)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                
                                Text("\(device.region) • \(device.protocolType.rawValue)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 4)
                        }
                        
                        Divider()
                        
                        // ИНДИКАТОР СТАТУСА ПОДКЛЮЧЕНИЯ
                        HStack(spacing: 8) {
                            Circle()
                                .fill(engine.status.color)
                                .frame(width: 10, height: 10)
                            
                            Text(engine.status.label)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(engine.status.color)
                                .fixedSize(horizontal: false, vertical: true)
                            
                            Spacer()
                            
                            Button {
                                engine.connect(to: device)
                            } label: {
                                Label("Проверить", systemImage: "arrow.clockwise")
                                    .font(.caption.bold())
                            }
                            .buttonStyle(.bordered)
                        }
                        
                        // БЫСТРЫЕ КНОПКИ СМЕНЫ ТЕХНИКИ И API
                        HStack(spacing: 10) {
                            Button(action: openCatalogAction) {
                                Label("Сменить технику", systemImage: "list.bullet")
                                    .font(.caption.bold())
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            
                            Button(action: openApiAction) {
                                Label("Настроить API/IP", systemImage: "gearshape.2")
                                    .font(.caption.bold())
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    
                    // 2. ИНДИВИДУАЛЬНЫЙ БЛОК УПРАВЛЕНИЯ ПОД ВЫБРАННЫЙ ТИП ТЕХНИКИ
                    specialControlPanel
                    
                    // 3. СЕТКА КОМАНД УСТРОЙСТВА (АДАПТИВНАЯ ПОД ПОРТРЕТ И АЛЬБОМ)
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Команды управления")
                            .font(.headline)
                        
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 155), spacing: 12)], spacing: 12) {
                            ForEach(device.commands) { cmd in
                                Button {
                                    engine.sendCommand(cmd, to: device, hapticEnabled: hapticEnabled, soundEnabled: soundEnabled)
                                } label: {
                                    VStack(alignment: .leading, spacing: 6) {
                                        HStack {
                                            Image(systemName: cmd.icon)
                                                .font(.title3)
                                                .foregroundStyle(cmd.isHornOrAlert ? .orange : device.category.accentColor)
                                            Spacer()
                                        }
                                        
                                        Text(cmd.title)
                                            .font(largeText ? .body.bold() : .subheadline.bold())
                                            .foregroundStyle(.primary)
                                            .multilineTextAlignment(.leading)
                                            .fixedSize(horizontal: false, vertical: true)
                                        
                                        if !compactCards {
                                            Text(cmd.subtitle)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .multilineTextAlignment(.leading)
                                                .fixedSize(horizontal: false, vertical: true)
                                        }
                                        
                                        if showRawPayloads {
                                            Text(cmd.payload)
                                                .font(.caption2.monospaced())
                                                .foregroundStyle(.blue)
                                                .lineLimit(1)
                                        }
                                    }
                                    .padding(12)
                                    .frame(maxWidth: .infinity, minHeight: compactCards ? 76 : 105, alignment: .topLeading)
                                    .background(Color(.secondarySystemGroupedBackground))
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14)
                                            .stroke(cmd.isHornOrAlert ? Color.orange.opacity(0.6) : Color.clear, lineWidth: 1.5)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    
                    // 4. ОТПРАВКА СВОЕЙ КОМАНДЫ ВРУЧНУЮ
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Быстрая ручная команда")
                            .font(.subheadline.bold())
                        HStack {
                            TextField("Например: POWER:ON или {"cmd":"beep"}", text: $customCommandText)
                                .textFieldStyle(.roundedBorder)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                            
                            Button("Отправить") {
                                guard !customCommandText.isEmpty else { return }
                                let cmd = DeviceCommand(title: "Ручная команда", subtitle: "Пользовательский ввод", payload: customCommandText)
                                engine.sendCommand(cmd, to: device, hapticEnabled: hapticEnabled, soundEnabled: soundEnabled)
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        
                        Text("Последний ответ: \(engine.lastResponseText)")
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("OmniRemote")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
    
    // Уникальные виджеты под каждую категорию техники
    @ViewBuilder
    private var specialControlPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch device.category {
            case .airConditioners:
                Text("Климат-контроль: \(Int(16 + (sliderValue / 100) * 14))°C")
                    .font(.headline)
                Slider(value: $sliderValue, in: 0...100, step: 7) {
                    Text("Температура")
                } onEditingChanged: { editing in
                    if !editing {
                        let temp = Int(16 + (sliderValue / 100) * 14)
                        let cmd = DeviceCommand(title: "Температура \(temp)°C", subtitle: "Установка климата", payload: "AC:SET_TEMP:\(temp)", icon: "thermometer")
                        engine.sendCommand(cmd, to: device, hapticEnabled: hapticEnabled, soundEnabled: soundEnabled)
                    }
                }
                
            case .scootersPersonal, .scootersSharing:
                Text("Ограничение скорости: \(Int(6 + (sliderValue / 100) * 29)) км/ч")
                    .font(.headline)
                Slider(value: $sliderValue, in: 0...100) {
                    Text("Скорость")
                } onEditingChanged: { editing in
                    if !editing {
                        let kmh = Int(6 + (sliderValue / 100) * 29)
                        let cmd = DeviceCommand(title: "Лимит \(kmh) км/ч", subtitle: "Ограничитель контроллера", payload: "SPEED:LIMIT:\(kmh)", icon: "speedometer")
                        engine.sendCommand(cmd, to: device, hapticEnabled: hapticEnabled, soundEnabled: soundEnabled)
                    }
                }
                
            case .digitalPianos:
                Text("Мини-клавиатура MIDI (Проверка тембра)")
                    .font(.headline)
                HStack(spacing: 6) {
                    ForEach(["До", "Ре", "Ми", "Фа", "Соль", "Ля", "Си"], id: \.self) { note in
                        Button {
                            let cmd = DeviceCommand(title: "Нота \(note)", subtitle: "MIDI Note On", payload: "MIDI:NOTE:\(note)", icon: "music.note")
                            engine.sendCommand(cmd, to: device, hapticEnabled: hapticEnabled, soundEnabled: soundEnabled)
                        } label: {
                            Text(note)
                                .font(.caption.bold())
                                .frame(maxWidth: .infinity, minHeight: 54)
                                .background(Color.white)
                                .foregroundStyle(.black)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
                
            case .smartBoardsRU, .tvs:
                Text("Навигация и управление курсором")
                    .font(.headline)
                HStack(spacing: 16) {
                    Spacer()
                    VStack(spacing: 8) {
                        dpadButton(icon: "chevron.up", payload: "KEY:UP")
                        HStack(spacing: 16) {
                            dpadButton(icon: "chevron.left", payload: "KEY:LEFT")
                            Button {
                                let cmd = DeviceCommand(title: "OK / Выбор", subtitle: "Подтвердить", payload: "KEY:ENTER", icon: "checkmark")
                                engine.sendCommand(cmd, to: device, hapticEnabled: hapticEnabled, soundEnabled: soundEnabled)
                            } label: {
                                Text("OK")
                                    .font(.headline)
                                    .frame(width: 56, height: 56)
                                    .background(device.category.accentColor)
                                    .foregroundStyle(.white)
                                    .clipShape(Circle())
                            }
                            dpadButton(icon: "chevron.right", payload: "KEY:RIGHT")
                        }
                        dpadButton(icon: "chevron.down", payload: "KEY:DOWN")
                    }
                    Spacer()
                }
                
            case .cinemaAndMallScreens, .cars:
                Text("Яркость / Мощность: \(Int(sliderValue))%")
                    .font(.headline)
                Slider(value: $sliderValue, in: 0...100) {
                    Text("Яркость")
                } onEditingChanged: { editing in
                    if !editing {
                        let cmd = DeviceCommand(title: "Уровень \(Int(sliderValue))%", subtitle: "Регулировка яркости", payload: "LEVEL:\(Int(sliderValue))")
                        engine.sendCommand(cmd, to: device, hapticEnabled: hapticEnabled, soundEnabled: soundEnabled)
                    }
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
    
    private func dpadButton(icon: String, payload: String) -> some View {
        Button {
            let cmd = DeviceCommand(title: payload, subtitle: "Навигация", payload: payload, icon: icon)
            engine.sendCommand(cmd, to: device, hapticEnabled: hapticEnabled, soundEnabled: soundEnabled)
        } label: {
            Image(systemName: icon)
                .font(.headline)
                .frame(width: 48, height: 48)
                .background(Color(.tertiarySystemFill))
                .clipShape(Circle())
        }
    }
}

// MARK: - ВКЛАДКА 2: КАТАЛОГ ТЕХНИКИ (РФ + МИР)
struct DeviceCatalogTabView: View {
    @Binding var selectedDevice: RemoteDevice
    let onSelectDevice: (RemoteDevice) -> Void
    
    @State private var selectedCategory: DeviceCategory? = nil
    @State private var searchText: String = ""
    
    var filteredDevices: [RemoteDevice] {
        MassiveCatalogGenerator.shared.fetchDevices(category: selectedCategory, searchQuery: searchText, limit: 150)
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Горизонтальный фильтр категорий
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        categoryChip(title: "Все (\(MassiveCatalogGenerator.shared.totalVirtualCount))", isSelected: selectedCategory == nil) {
                            selectedCategory = nil
                        }
                        ForEach(DeviceCategory.allCases) { cat in
                            categoryChip(title: cat.shortTitle, isSelected: selectedCategory == cat) {
                                selectedCategory = cat
                            }
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 10)
                }
                .background(Color(.secondarySystemGroupedBackground))
                
                List(filteredDevices) { item in
                    Button {
                        onSelectDevice(item)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: item.category.icon)
                                .foregroundStyle(.white)
                                .frame(width: 38, height: 38)
                                .background(item.category.accentColor)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.name)
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                Text(item.model)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text("\(item.region) • \(item.protocolType.rawValue)")
                                    .font(.caption2)
                                    .foregroundStyle(item.category.accentColor)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, 4)
                    }
                }
                .listStyle(.plain)
            }
            .navigationTitle("База техники (164 800+)")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "Поиск: NexTouch, Kugoo, Яндекс, LADA, Yamaha...")
        }
    }
    
    private func categoryChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.bold())
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(isSelected ? Color.accentColor : Color(.tertiarySystemFill))
                .foregroundStyle(isSelected ? .white : .primary)
                .clipShape(Capsule())
        }
    }
}

// MARK: - ВКЛАДКА 3: ОТДЕЛЬНАЯ ВКЛАДКА КАСТОМНОГО API И ПОДКЛЮЧЕНИЙ
struct CustomApiTabView: View {
    @ObservedObject var engine: HardwareConnectionEngine
    @Binding var activeDevice: RemoteDevice
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Кастомный REST / Fleet API (Шеринг и Облако)") {
                    TextField("Base URL (например https://api.myfleet.ru/v1)", text: $engine.customApiBaseUrl)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    
                    TextField("Имя заголовка (Authorization / X-API-Key)", text: $engine.customApiHeaderName)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    
                    SecureField("API Токен / Bearer ключ", text: $engine.customApiToken)
                    
                    Toggle("Отправлять все команды через Custom API", isOn: $engine.useCustomApiForAll)
                    
                    HStack {
                        Text("Таймаут сети: \(Int(engine.requestTimeoutSec)) сек")
                        Slider(value: $engine.requestTimeoutSec, in: 1...20, step: 1)
                    }
                    
                    Button {
                        engine.verifyCustomApiEndpoint(device: activeDevice)
                    } label: {
                        Label("Проверить связь с Custom API", systemImage: "bolt.horizontal.circle.fill")
                    }
                }
                
                Section("Прямое подключение к выбранному устройству") {
                    TextField("IP-адрес или хост", text: $activeDevice.host)
                        .keyboardType(.numbersAndPunctuation)
                        .autocorrectionDisabled()
                    
                    HStack {
                        Text("Порт TCP/HTTP")
                        Spacer()
                        TextField("Порт", value: $activeDevice.port, format: .number)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 90)
                    }
                    
                    TextField("Путь API (например /api/v1/control)", text: $activeDevice.apiPath)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    
                    Button {
                        engine.connect(to: activeDevice)
                    } label: {
                        Label("Переподключить устройство", systemImage: "antenna.radiowaves.left.and.right")
                    }
                }
                
                Section("Статус и ответ сервера") {
                    HStack {
                        Circle()
                            .fill(engine.status.color)
                            .frame(width: 10, height: 10)
                        Text(engine.status.label)
                            .font(.subheadline.bold())
                    }
                    Text(engine.lastResponseText)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("API и Подключение")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

// MARK: - ВКЛАДКА 4: МАКРОСЫ И ЛОГИ
struct MacrosAndLogsTabView: View {
    @ObservedObject var engine: HardwareConnectionEngine
    let device: RemoteDevice
    let hapticEnabled: Bool
    let soundEnabled: Bool
    
    var body: some View {
        NavigationStack {
            List {
                Section("Быстрые сценарии (Макросы)") {
                    Button {
                        let cmd = DeviceCommand(title: "Урок: Включить доску + OPS ПК", subtitle: "Макрос для класса", payload: "MACRO:SCHOOL_START", icon: "graduationcap.fill")
                        engine.sendCommand(cmd, to: device, hapticEnabled: hapticEnabled, soundEnabled: soundEnabled)
                    } label: {
                        Label("Подготовка доски к уроку (РФ)", systemImage: "graduationcap.fill")
                    }
                    
                    Button {
                        let cmd = DeviceCommand(title: "Парковка: Гудок + Блокировка", subtitle: "Макрос для самоката", payload: "MACRO:SCOOTER_PARK", icon: "scooter")
                        engine.sendCommand(cmd, to: device, hapticEnabled: hapticEnabled, soundEnabled: soundEnabled)
                    } label: {
                        Label("Парковка электросамоката + сигнал", systemImage: "scooter")
                    }
                    
                    Button {
                        let cmd = DeviceCommand(title: "Киносеанс: Шторка + Scope 2.39:1", subtitle: "Макрос кинозала", payload: "MACRO:CINEMA_START", icon: "film.fill")
                        engine.sendCommand(cmd, to: device, hapticEnabled: hapticEnabled, soundEnabled: soundEnabled)
                    } label: {
                        Label("Запуск кинопоказа (Зал / ТЦ)", systemImage: "film.fill")
                    }
                }
                
                Section {
                    if engine.logs.isEmpty {
                        Text("Журнал событий пуст")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(engine.logs) { log in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("[\(log.level)] \(log.deviceName)")
                                        .font(.caption.bold())
                                        .foregroundStyle(log.isSuccess ? .green : .red)
                                    Spacer()
                                    Text(log.timestamp, style: .time)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Text(log.message)
                                    .font(.caption.monospaced())
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                } header: {
                    HStack {
                        Text("Логи сети и команд (\(engine.logs.count))")
                        Spacer()
                        Button("Очистить") {
                            engine.logs.removeAll()
                        }
                        .font(.caption)
                    }
                }
            }
            .navigationTitle("Макросы и Логи")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

// MARK: - ВКЛАДКА 5: НАСТРОЙКИ ИНТЕРФЕЙСА И ПРИЛОЖЕНИЯ
struct AppSettingsTabView: View {
    @Binding var appThemeIndex: Int
    @Binding var accentColorIndex: Int
    @Binding var compactCards: Bool
    @Binding var largeTextMode: Bool
    @Binding var hapticFeedback: Bool
    @Binding var hornSoundOnPhone: Bool
    @Binding var showRawPayloads: Bool
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Внешний вид и интерфейс") {
                    Picker("Тема оформления", selection: $appThemeIndex) {
                        Text("Тёмная").tag(0)
                        Text("Светлая").tag(1)
                        Text("Авто / Системная").tag(2)
                    }
                    
                    Picker("Акцентный цвет кнопок", selection: $accentColorIndex) {
                        Text("Синий (Электрик)").tag(0)
                        Text("Зелёный (Самокаты)").tag(1)
                        Text("Оранжевый (Доски РФ)").tag(2)
                        Text("Фиолетовый (MIDI)").tag(3)
                        Text("Розовый (Экраны ТЦ)").tag(4)
                        Text("Голубой (Климат)").tag(5)
                    }
                    
                    Toggle("Компактные карточки кнопок", isOn: $compactCards)
                    Toggle("Укрупнённый шрифт заголовков", isOn: $largeTextMode)
                    Toggle("Показывать технические коды команд", isOn: $showRawPayloads)
                }
                
                Section("Отклик и звук «Бибигалки»") {
                    Toggle("Виброотклик (Taptic Engine)", isOn: $hapticFeedback)
                    Toggle("Дублировать сигнал гудка на iPhone", isOn: $hornSoundOnPhone)
                }
                
                Section("О базе устройств") {
                    LabeledContent("Всего профилей техники", value: "\(MassiveCatalogGenerator.shared.totalVirtualCount)")
                    LabeledContent("Регионы", value: "Россия, СНГ, Европа, США, Азия")
                    LabeledContent("Протоколы", value: "HTTP REST, TCP, PJLink, BLE, CoreMIDI")
                }
            }
            .navigationTitle("Настройки")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
