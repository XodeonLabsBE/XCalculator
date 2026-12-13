import SwiftUI

private struct KeypadLayout {
    let wide: Bool
    let gap: CGFloat
    let keyHeight: CGFloat
    let lcdHeight: CGFloat
    let width: CGFloat
    let readoutWidth: CGFloat

    init(size: CGSize, scientific: Bool) {
        wide = size.width >= 630 && size.width > size.height
        width = min(wide ? 1020 : 540, max(0, size.width - (scientific ? 26 : 34)))
        readoutWidth = wide ? width * 0.43 : width
        gap = size.height < 670 ? 5 : (scientific ? 7 : 10)
        let available = size.height - 16
        if wide {
            keyHeight = min(scientific ? 62 : 76, max(44, floor((available - 5 * gap) / 6)))
            let reserved = 88 + gap + (scientific ? 3 * (keyHeight + gap) : 0)
            lcdHeight = min(scientific ? 110 : 160, max(76, available - reserved))
        } else {
            lcdHeight = min(scientific ? 110 : 180, max(78, readoutWidth * (scientific ? 0.25 : 0.38)))
            let rows: CGFloat = scientific ? 9 : 6
            let room = available - 88 - lcdHeight - (rows + 1) * gap
            keyHeight = min(scientific ? 60 : 78, max(44, floor(room / rows)))
        }
    }

    var keyboardWidth: CGFloat { wide ? width - readoutWidth - 22 : width }

    func column(in available: CGFloat) -> CGFloat {
        max(0, (available - 4 * gap) / 5)
    }
}

struct CalculatorView: View {
    @EnvironmentObject private var calculator: CalculatorModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("xcalculator.theme") private var theme = "system"
    @State private var showsHistory = false
    @State private var showsSettings = false
    @State private var showsScientific = false

    private var preferredScheme: ColorScheme? {
        switch theme {
        case "light": .light
        case "dark": .dark
        default: nil
        }
    }

    var body: some View {
        GeometryReader { geometry in
            let layout = KeypadLayout(size: geometry.size, scientific: showsScientific)
            ScrollView(showsIndicators: false) {
                Group {
                    if layout.wide {
                        HStack(spacing: 22) {
                            VStack(spacing: layout.gap) {
                                header
                                display(layout)
                                if showsScientific { scientificKeys(layout) }
                            }
                            .frame(width: layout.readoutWidth)
                            keypad(layout)
                        }
                    } else {
                        VStack(spacing: layout.gap) {
                            header
                            display(layout)
                            keypad(layout)
                        }
                    }
                }
                .frame(width: layout.width)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background {
                LinearGradient(colors: [Color(.systemBackground), Color(.systemGray5)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                    .ignoresSafeArea()
            }
        }
        .preferredColorScheme(preferredScheme)
        .sheet(isPresented: $showsHistory) { HistorySheet() }
        .sheet(isPresented: $showsSettings) { SettingsSheet(haptics: calculator.haptics) }
    }

    private var header: some View {
        HStack {
            utilityButton("clock.arrow.circlepath", label: "Historique") { showsHistory = true }
            Spacer()
            Text("xCalculator")
                .font(.system(size: 21, weight: .heavy, design: .rounded))
                .tracking(-0.5)
                .foregroundStyle(.primary.opacity(0.8))
            Spacer()
            utilityButton("slider.horizontal.3", label: "Réglages") { showsSettings = true }
        }
        .frame(height: 44)
    }

    private func utilityButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button {
            calculator.haptics.play(.selection)
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .modifier(LiquidGlassCapsule())
    }

    private func display(_ layout: KeypadLayout) -> some View {
        let digits = calculator.lcdText
        let spoken = digits == "Err" ? "Calcul impossible" : "Résultat, " + digits.replacingOccurrences(of: ".", with: ",")
        return VStack(spacing: 0) {
            LCDReadout(value: digits, hasMemory: calculator.memory != 0, hasError: digits == "Err")
                .frame(height: layout.lcdHeight)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(calculator.errorMessage ?? spoken)
                .accessibilityValue(calculator.memory == 0 ? "" : "Mémoire active")
            HStack(spacing: 8) {
                if showsScientific {
                    Text(calculator.usesRadians ? "RAD" : "DEG")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                if let message = calculator.errorMessage {
                    Text(message)
                        .foregroundStyle(.red)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                } else {
                    ScrollViewReader { reader in
                        ScrollView(.horizontal, showsIndicators: false) {
                            Text(calculator.expressionText)
                                .font(.system(size: 17, weight: .medium, design: .monospaced))
                                .lineLimit(1)
                                .fixedSize()
                                .id("expression")
                        }
                        .defaultScrollAnchor(.trailing)
                        .onChange(of: calculator.expressionText) { _, _ in
                            reader.scrollTo("expression", anchor: .trailing)
                        }
                    }
                }
                Button(action: calculator.copyResult) {
                    Image(systemName: "doc.on.doc")
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Copier le résultat")
                .disabled(calculator.result == nil)
            }
            .font(.system(size: 15, weight: .medium))
            .frame(height: 44)
            .padding(.leading, 7)
        }
    }

    private func keypad(_ layout: KeypadLayout) -> some View {
        let column = layout.column(in: layout.keyboardWidth)
        return VStack(spacing: layout.gap) {
            HStack(spacing: layout.gap) {
                modeButton(height: layout.keyHeight)
                    .frame(width: 3 * column + 2 * layout.gap)
                CalculatorKey(input: "sqrt(", height: layout.keyHeight)
                CalculatorKey(input: "⌫", height: layout.keyHeight)
            }
            if showsScientific && !layout.wide { scientificKeys(layout) }
            row(["MC", "MR", "M−", "M+", "/"], layout)
            row(["%", "7", "8", "9", "*"], layout)
            row(["±", "4", "5", "6", "-"], layout)
            HStack(spacing: layout.gap) {
                VStack(spacing: layout.gap) {
                    row(["C", "1", "2", "3"], layout)
                    row(["AC", "0", ".", "="], layout)
                }
                CalculatorKey(input: "+", height: layout.keyHeight * 2 + layout.gap)
                    .frame(width: column)
            }
        }
        .frame(width: layout.keyboardWidth)
    }

    private func modeButton(height: CGFloat) -> some View {
        Button {
            calculator.haptics.play(.mode)
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.24)) {
                showsScientific.toggle()
            }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "function")
                Text("Scientifique")
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Image(systemName: showsScientific ? "chevron.up" : "chevron.down")
                    .font(.system(size: 11, weight: .bold))
            }
            .font(.system(size: 16, weight: .semibold, design: .rounded))
            .foregroundStyle(showsScientific ? Color.accentColor : Color.primary)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .modifier(LiquidGlassCapsule())
        .accessibilityLabel("Mode scientifique")
        .accessibilityValue(showsScientific ? "Activé" : "Désactivé")
    }

    private func scientificKeys(_ layout: KeypadLayout) -> some View {
        VStack(spacing: layout.gap) {
            row(["sin(", "cos(", "tan(", "ln(", "log("], layout)
            row(["asin(", "acos(", "atan(", "^", "rad"], layout)
            row(["π", "e", "!", "()", "abs("], layout)
        }
        .transition(.opacity)
    }

    private func row(_ keys: [String], _ layout: KeypadLayout) -> some View {
        HStack(spacing: layout.gap) {
            ForEach(keys, id: \.self) { key in
                CalculatorKey(input: key, height: layout.keyHeight)
            }
        }
    }
}

private struct CalculatorKey: View {
    @EnvironmentObject private var calculator: CalculatorModel
    let input: String
    let height: CGFloat

    private var title: String {
        switch input {
        case "/": "÷"
        case "*": "×"
        case "-": "−"
        case ".": ","
        case "^": "xʸ"
        case "sqrt(": "√"
        case "asin(": "sin⁻¹"
        case "acos(": "cos⁻¹"
        case "atan(": "tan⁻¹"
        case "rad": calculator.usesRadians ? "RAD" : "DEG"
        default: input.hasSuffix("(") ? String(input.dropLast()) : input
        }
    }

    private var accessibilityTitle: String {
        switch input {
        case "C": "Effacer la dernière entrée"
        case "AC": "Tout effacer"
        case "⌫": "Effacer le dernier caractère"
        case "rad": calculator.usesRadians ? "Passer aux degrés" : "Passer aux radians"
        case "^": "Puissance"
        case "sqrt(": "Racine carrée"
        case "()": "Parenthèses"
        case "±": "Changer de signe"
        case "M+": "Ajouter à la mémoire"
        case "M−": "Soustraire de la mémoire"
        case "MR": "Rappeler la mémoire"
        case "MC": "Effacer la mémoire"
        case "!": "Factorielle"
        case "=": "Calculer"
        default: title
        }
    }

    private var tint: Color {
        switch input {
        case "AC", "C": Color(red: 0.79, green: 0.13, blue: 0.22)
        case "=", "+": Color(red: 0.12, green: 0.23, blue: 0.61)
        case "rad", "sin(", "cos(", "tan(", "asin(", "acos(", "atan(",
             "π", "e", "^", "log(", "ln(", "abs(", "!", "()":
            Color(red: 0.15, green: 0.25, blue: 0.48)
        default: Color(red: 0.16, green: 0.28, blue: 0.67)
        }
    }

    private var fontSize: CGFloat {
        if title.count > 2 { return min(19, height * 0.37) }
        if title.count == 2 { return min(24, height * 0.42) }
        return min(34, height * 0.51)
    }

    var body: some View {
        let disabled = input == "MR" && calculator.memory == 0
        let radius = min(height * 0.24, 16)
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        Button {
            calculator.press(input)
        } label: {
            Group {
                if input == "⌫" {
                    Image(systemName: "delete.left")
                        .font(.system(size: min(25, height * 0.42), weight: .medium))
                } else {
                    Text(title)
                        .font(.system(size: fontSize, weight: .medium, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 3)
            .frame(minWidth: 0, maxWidth: .infinity)
            .frame(height: height)
            .modifier(KeyGlass(tint: tint, shape: shape))
            .contentShape(shape)
        }
        .buttonStyle(KeyPressStyle())
        .accessibilityLabel(accessibilityTitle)
        .disabled(disabled)
        .opacity(disabled ? 0.66 : 1)
    }
}

private struct KeyPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .brightness(configuration.isPressed ? 0.1 : 0)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.95 : 1)
            .offset(y: configuration.isPressed && !reduceMotion ? 2 : 0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.09), value: configuration.isPressed)
    }
}

private struct KeyGlass: ViewModifier {
    let tint: Color
    let shape: RoundedRectangle

    func body(content: Content) -> some View {
        Group {
            if #available(iOS 26.0, *) {
                content.glassEffect(.regular.tint(tint.opacity(0.85)).interactive(), in: shape)
                    .background(tint.opacity(0.55), in: shape)
            } else {
                content
                    .background(tint.gradient, in: shape)
                    .background(.thinMaterial, in: shape)
            }
        }
        .overlay {
            shape.strokeBorder(
                LinearGradient(colors: [.white.opacity(0.50), .white.opacity(0.04), .black.opacity(0.25)],
                               startPoint: .top, endPoint: .bottom),
                lineWidth: 1
            )
            .allowsHitTesting(false)
        }
        .shadow(color: .black.opacity(0.24), radius: 1, x: 0, y: 2)
        .shadow(color: tint.opacity(0.18), radius: 3, x: 0, y: 2)
    }
}

private struct HistorySheet: View {
    @EnvironmentObject private var calculator: CalculatorModel
    @Environment(\.dismiss) private var dismiss
    @State private var asksToClear = false

    var body: some View {
        NavigationStack {
            Group {
                if calculator.history.isEmpty {
                    ContentUnavailableView("Aucun calcul enregistré", systemImage: "clock.arrow.circlepath", description: Text("Tes calculs récents apparaîtront ici."))
                } else {
                    List {
                        ForEach(calculator.history) { item in
                            Button {
                                calculator.restore(item)
                                dismiss()
                            } label: {
                                VStack(alignment: .trailing, spacing: 6) {
                                    Text(CalculatorModel.displayExpression(item.expression))
                                        .font(.system(size: 13, weight: .regular, design: .rounded))
                                        .foregroundStyle(.secondary)
                                        .frame(maxWidth: .infinity, alignment: .trailing)
                                        .lineLimit(1)
                                    Text(item.result)
                                        .font(.system(size: 23, weight: .semibold, design: .rounded))
                                        .foregroundStyle(.primary)
                                    Text(item.date.formatted(date: .abbreviated, time: .shortened))
                                        .font(.system(size: 10))
                                        .foregroundStyle(.tertiary)
                                }
                                .padding(.vertical, 6)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .listRowBackground(Color.clear)
                        }
                        .onDelete(perform: calculator.deleteHistory)
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Historique")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") {
                        calculator.haptics.play(.selection)
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if !calculator.history.isEmpty {
                        Button("Effacer", role: .destructive) {
                            calculator.haptics.play(.selection)
                            asksToClear = true
                        }
                    }
                }
            }
            .confirmationDialog("Effacer tout l’historique ?", isPresented: $asksToClear, titleVisibility: .visible) {
                Button("Tout effacer", role: .destructive) { calculator.clearHistory() }
                Button("Annuler", role: .cancel) { }
            } message: { Text("Cette action ne peut pas être annulée.") }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct SettingsSheet: View {
    @EnvironmentObject private var calculator: CalculatorModel
    @Environment(\.dismiss) private var dismiss
    @AppStorage("xcalculator.theme") private var theme = "system"
    @ObservedObject var haptics: CalculatorHaptics

    var body: some View {
        NavigationStack {
            Form {
                Section("Retours haptiques") {
                    Toggle("Activer les retours", isOn: $haptics.enabled)
                    if haptics.enabled {
                        VStack(alignment: .leading, spacing: 9) {
                            Text("Intensité des touches")
                            Picker("Intensité des touches", selection: $haptics.strength) {
                                ForEach(CalculatorHaptics.Strength.allCases, id: \.self) { strength in
                                    Text(strength.title).tag(strength)
                                }
                            }
                            .pickerStyle(.segmented)
                        }
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Essayer un retour")
                            HStack {
                                sample("Chiffre", .digit)
                                sample("Opération", .operation)
                                sample("Résultat", .result)
                                sample("Erreur", .error)
                            }
                            .buttonStyle(.borderless)
                        }
                        Text("Les touches réagissent à la frappe. iOS utilise ses propres motifs pour confirmer un résultat ou signaler une erreur.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                Section("Calcul") {
                    Toggle("Radians", isOn: $calculator.usesRadians)
                    Text(calculator.usesRadians ? "Les angles sont en radians." : "Les angles sont en degrés.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Apparence") {
                    Picker("Thème", selection: $theme) {
                        Text("Système").tag("system")
                        Text("Clair").tag("light")
                        Text("Sombre").tag("dark")
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: theme) { _, _ in haptics.play(.selection) }
                }
                Section("À propos") {
                    LabeledContent("Application", value: "xCalculator")
                    LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.1")
                    Text("Les calculs et l’historique sont conservés uniquement sur cet appareil.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Réglages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Terminé") {
                        haptics.play(.selection)
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func sample(_ name: String, _ event: CalculatorHaptics.Event) -> some View {
        Button {
            haptics.play(event)
        } label: {
            Text(name)
                .font(.subheadline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Color.accentColor.opacity(0.10), in: RoundedRectangle(cornerRadius: 9))
        }
        .accessibilityLabel("Essayer le retour, \(name)")
    }
}

private struct LiquidGlassCapsule: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular.interactive(), in: Capsule())
        } else {
            content
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 0.8))
        }
    }
}
