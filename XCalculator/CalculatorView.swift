import SwiftUI

private enum XCalcPalette {
    static let accent = Color(red: 0.18, green: 0.31, blue: 0.70)
    static let blue = Color(red: 0.16, green: 0.35, blue: 0.78)
    static func background(_ scheme: ColorScheme) -> Color { scheme == .dark ? Color(red: 0.055, green: 0.063, blue: 0.082) : Color(red: 0.945, green: 0.952, blue: 0.971) }
    static func surface(_ scheme: ColorScheme) -> Color { scheme == .dark ? Color(red: 0.105, green: 0.12, blue: 0.15) : .white }
    static func key(_ scheme: ColorScheme) -> Color { scheme == .dark ? Color(red: 0.15, green: 0.168, blue: 0.205) : Color(red: 0.91, green: 0.922, blue: 0.944) }
    static func secondaryText(_ scheme: ColorScheme) -> Color { scheme == .dark ? Color(red: 0.58, green: 0.62, blue: 0.7) : Color(red: 0.40, green: 0.43, blue: 0.5) }
}

private struct KeyDefinition: Identifiable {
    let title: String
    let input: String
    let style: CalculatorKeyStyle
    var id: String { input }
}

private enum CalculatorKeyStyle: Equatable { case number, utility, function, operation, equals, memory }

struct CalculatorView: View {
    @EnvironmentObject private var calculator: CalculatorModel
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("xcalculator.theme") private var theme = "system"
    @AppStorage("xcalculator.radians") private var savedRadians = false
    @AppStorage("xcalculator.haptics") private var savedHaptics = true
    @State private var showsHistory = false
    @State private var showsSettings = false
    @State private var showsScientific = false

    private let basicKeys: [KeyDefinition] = [
        .init(title: "AC", input: "AC", style: .utility), .init(title: "⌫", input: "⌫", style: .utility), .init(title: "%", input: "%", style: .utility), .init(title: "÷", input: "/", style: .operation),
        .init(title: "7", input: "7", style: .number), .init(title: "8", input: "8", style: .number), .init(title: "9", input: "9", style: .number), .init(title: "×", input: "*", style: .operation),
        .init(title: "4", input: "4", style: .number), .init(title: "5", input: "5", style: .number), .init(title: "6", input: "6", style: .number), .init(title: "−", input: "-", style: .operation),
        .init(title: "1", input: "1", style: .number), .init(title: "2", input: "2", style: .number), .init(title: "3", input: "3", style: .number), .init(title: "+", input: "+", style: .operation),
        .init(title: "±", input: "±", style: .utility), .init(title: "0", input: "0", style: .number), .init(title: ",", input: ".", style: .number), .init(title: "=", input: "=", style: .equals)
    ]

    private let scientificKeys: [KeyDefinition] = [
        .init(title: "sin", input: "sin(", style: .function), .init(title: "cos", input: "cos(", style: .function), .init(title: "tan", input: "tan(", style: .function), .init(title: "ln", input: "ln(", style: .function), .init(title: "log", input: "log(", style: .function),
        .init(title: "sin⁻¹", input: "asin(", style: .function), .init(title: "cos⁻¹", input: "acos(", style: .function), .init(title: "tan⁻¹", input: "atan(", style: .function), .init(title: "√", input: "sqrt(", style: .function), .init(title: "xʸ", input: "^", style: .function),
        .init(title: "π", input: "π", style: .function), .init(title: "e", input: "e", style: .function), .init(title: "!", input: "!", style: .function), .init(title: "( )", input: "()", style: .function), .init(title: "abs", input: "abs(", style: .function),
        .init(title: "M+", input: "M+", style: .memory), .init(title: "M−", input: "M−", style: .memory), .init(title: "MR", input: "MR", style: .memory), .init(title: "MC", input: "MC", style: .memory), .init(title: "", input: "rad", style: .memory)
    ]

    private var preferredScheme: ColorScheme? {
        switch theme {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    var body: some View {
        GeometryReader { geometry in
            ScrollView(showsIndicators: false) {
                VStack(spacing: showsScientific ? 11 : 17) {
                    header
                    if geometry.size.width > 760 {
                        HStack(alignment: .center, spacing: 34) {
                            display.frame(maxWidth: 350).frame(maxHeight: .infinity, alignment: .center)
                            controls.frame(maxWidth: 500)
                        }
                    } else {
                        display.frame(height: showsScientific ? 108 : 158)
                        controls
                    }
                    footer
                }
                .padding(.horizontal, geometry.size.width > 760 ? 34 : (showsScientific ? 13 : 21))
                .padding(.top, 14)
                .padding(.bottom, 25)
                .frame(maxWidth: 960)
                .frame(maxWidth: .infinity)
            }
            .background(background.ignoresSafeArea())
        }
        .preferredColorScheme(preferredScheme)
        .tint(XCalcPalette.accent)
        .onAppear {
            calculator.usesRadians = savedRadians
            calculator.hapticsEnabled = savedHaptics
        }
        .onChange(of: savedRadians) { _, value in calculator.usesRadians = value }
        .onChange(of: savedHaptics) { _, value in calculator.hapticsEnabled = value }
        .sheet(isPresented: $showsHistory) { HistorySheet() }
        .sheet(isPresented: $showsSettings) { SettingsSheet() }
    }

    private var background: some View {
        ZStack {
            XCalcPalette.background(colorScheme)
            RadialGradient(colors: [XCalcPalette.blue.opacity(colorScheme == .dark ? 0.13 : 0.08), .clear], center: .topTrailing, startRadius: 12, endRadius: 400)
            RadialGradient(colors: [XCalcPalette.accent.opacity(colorScheme == .dark ? 0.085 : 0.045), .clear], center: .bottomLeading, startRadius: 15, endRadius: 350)
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("xcalculator")
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .tracking(-0.65)
                Text("CALCULATRICE • PERSONNELLE")
                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                    .tracking(1.45)
                    .foregroundStyle(XCalcPalette.secondaryText(colorScheme))
            }
            Spacer()
            HStack(spacing: 9) {
                utilityButton("clock.arrow.circlepath", label: "Historique") { showsHistory = true }
                Button {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) { showsScientific.toggle() }
                } label: {
                    Image(systemName: showsScientific ? "function" : "x.squareroot")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(width: 43, height: 43)
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(showsScientific ? "Masquer les fonctions scientifiques" : "Afficher les fonctions scientifiques")
                .xLiquidGlass()
                utilityButton("slider.horizontal.3", label: "Réglages") { showsSettings = true }
            }
        }
        .padding(.bottom, 3)
    }

    private var display: some View {
        VStack(alignment: .trailing, spacing: 8) {
            HStack {
                Text(showsScientific ? (calculator.usesRadians ? "MODE SCIENTIFIQUE · RAD" : "MODE SCIENTIFIQUE · DEG") : "CALCUL")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(1.5)
                    .foregroundStyle(XCalcPalette.secondaryText(colorScheme))
                Spacer()
                if calculator.memory != 0 {
                    Text("M")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(XCalcPalette.accent)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(XCalcPalette.accent.opacity(0.13), in: Capsule())
                }
            }
            Spacer(minLength: 3)
            ScrollView(.horizontal, showsIndicators: false) {
                Text(calculator.expressionText.isEmpty ? "0" : calculator.expressionText)
                    .font(.system(size: showsScientific ? 15 : 19, weight: .medium, design: .monospaced))
                    .foregroundStyle(XCalcPalette.secondaryText(colorScheme))
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            HStack(alignment: .center, spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(calculator.memory == 0 ? " " : "M")
                    Image(systemName: "minus")
                        .font(.system(size: 7, weight: .black))
                    Text(calculator.errorMessage == nil ? " " : "E")
                }
                .font(.system(size: 9, weight: .black, design: .rounded))
                .foregroundStyle(Color(red: 0.13, green: 0.20, blue: 0.17))
                ScrollView(.horizontal, showsIndicators: false) {
                    LCDReadout(value: calculator.errorMessage ?? calculator.resultText, color: calculator.errorMessage == nil ? Color(red: 0.04, green: 0.07, blue: 0.06) : .red)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            .frame(height: showsScientific ? 40 : 50)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(calculator.errorMessage ?? "Résultat : \(calculator.resultText)")
            .contentTransition(.numericText())
            HStack {
                Text(calculator.errorMessage == nil ? "PRÊT À CALCULER" : "VÉRIFIE TON EXPRESSION")
                    .font(.system(size: 8, weight: .semibold, design: .rounded))
                    .tracking(1.25)
                    .foregroundStyle(XCalcPalette.secondaryText(colorScheme).opacity(0.8))
                Spacer()
                Button(action: calculator.copyResult) {
                    Label("Copier", systemImage: "doc.on.doc")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(XCalcPalette.secondaryText(colorScheme))
                }
                .buttonStyle(.plain)
                .disabled(calculator.result == nil)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .background {
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .fill(LinearGradient(colors: [Color(red: 0.84, green: 0.92, blue: 0.88), Color(red: 0.74, green: 0.84, blue: 0.80)], startPoint: .top, endPoint: .bottom))
                .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous).strokeBorder(Color(red: 0.33, green: 0.40, blue: 0.37).opacity(0.52), lineWidth: 1.2))
                .shadow(color: .black.opacity(0.10), radius: 5, x: 0, y: 3)
        }
        .accessibilityElement(children: .contain)
    }

    private var controls: some View {
        VStack(spacing: showsScientific ? 7 : 10) {
            if showsScientific {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 5), spacing: 5) {
                    ForEach(scientificKeys) { key in
                        CalculatorKeyView(key: KeyDefinition(title: key.input == "rad" ? (calculator.usesRadians ? "RAD" : "DEG") : key.title, input: key.input, style: key.style), compact: true, memory: calculator.memory != 0)
                            .environmentObject(calculator)
                    }
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: showsScientific ? 6 : 9), count: 4), spacing: showsScientific ? 6 : 9) {
                ForEach(basicKeys) { key in
                    CalculatorKeyView(key: key, compact: showsScientific, memory: calculator.memory != 0)
                        .environmentObject(calculator)
                }
            }
        }
        .animation(.spring(response: 0.36, dampingFraction: 0.84), value: showsScientific)
    }

    private var footer: some View {
        HStack(spacing: 6) {
            Image(systemName: "sparkle").foregroundStyle(XCalcPalette.accent)
            Text("Privée par design · tes calculs restent sur cet appareil")
                .foregroundStyle(XCalcPalette.secondaryText(colorScheme))
        }
        .font(.system(size: 9, weight: .medium))
        .frame(maxWidth: .infinity)
        .padding(.top, 2)
    }

    private func utilityButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .frame(width: 43, height: 43)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .xLiquidGlass()
    }
}

private struct CalculatorKeyView: View {
    @EnvironmentObject private var calculator: CalculatorModel
    @Environment(\.colorScheme) private var colorScheme
    let key: KeyDefinition
    let compact: Bool
    let memory: Bool

    private var foreground: Color {
        switch key.style {
        case .operation, .equals, .function, .memory, .utility, .number: .white
        }
    }

    private var fill: Color {
        switch key.style {
        case .operation: XCalcPalette.blue
        case .equals: Color(red: 0.12, green: 0.29, blue: 0.66)
        case .utility: key.title == "AC" ? Color(red: 0.84, green: 0.22, blue: 0.32) : Color(red: 0.76, green: 0.18, blue: 0.28)
        case .function: XCalcPalette.blue.opacity(0.88)
        case .memory: Color(red: 0.13, green: 0.29, blue: 0.62)
        case .number: XCalcPalette.blue
        }
    }

    var body: some View {
        Button {
            calculator.press(key.input)
        } label: {
            Text(key.title)
                .font(.system(size: compact ? 12 : (key.style == .number ? 23 : 19), weight: key.style == .number ? .medium : .semibold, design: .rounded))
                .foregroundStyle(foreground)
                .frame(maxWidth: .infinity)
                .frame(height: compact ? 33 : 56)
                .background(fill.gradient, in: RoundedRectangle(cornerRadius: compact ? 10 : 16, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: compact ? 12 : 20, style: .continuous)
                        .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.055 : 0.72), lineWidth: 0.7)
                }
                .shadow(color: fill.opacity(0.30), radius: 4, x: 0, y: 3)
                .xKeyGlass(fill: fill, compact: compact)
                .contentShape(RoundedRectangle(cornerRadius: compact ? 12 : 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityTitle)
        .accessibilityHint(key.style == .equals ? "Calcule l’expression" : "Ajoute \(accessibilityTitle) à l’expression")
        .disabled(key.input == "M+" || key.input == "M−" || key.input == "MR" ? !memory && key.input == "MR" : false)
        .opacity(key.input == "MR" && !memory ? 0.58 : 1)
    }

    private var accessibilityTitle: String {
        if key.input == "rad" { return calculator.usesRadians ? "Passer aux degrés" : "Passer aux radians" }
        if key.input == "⌫" { return "Effacer le dernier caractère" }
        if key.input == "AC" { return "Tout effacer" }
        if key.input == "π" { return "Pi" }
        if key.input == "^" { return "Puissance" }
        return key.title.isEmpty ? "Mémoire" : key.title
    }
}

private struct LCDReadout: View {
    let value: String
    let color: Color

    var body: some View {
        if value.allSatisfy({ $0.isNumber || $0 == "." || $0 == "-" }) {
            HStack(spacing: 1) {
                ForEach(Array(value.enumerated()), id: \.offset) { item in
                    let character = item.element
                    if character == "." {
                        Circle().fill(color).frame(width: 5, height: 5).frame(width: 7, height: 46, alignment: .bottomTrailing)
                    } else {
                        LCDDigit(character: character, color: color)
                            .frame(width: 25, height: 46)
                    }
                }
            }
            .fixedSize(horizontal: true, vertical: false)
        } else {
            Text(value)
                .font(.system(size: 16, weight: .semibold, design: .monospaced))
                .foregroundStyle(color)
                .lineLimit(1)
        }
    }
}

private struct LCDDigit: View {
    let character: Character
    let color: Color

    private var litSegments: Set<Int> {
        switch character {
        case "0": [0, 1, 2, 3, 4, 5]
        case "1": [1, 2]
        case "2": [0, 1, 3, 4, 6]
        case "3": [0, 1, 2, 3, 6]
        case "4": [1, 2, 5, 6]
        case "5": [0, 2, 3, 5, 6]
        case "6": [0, 2, 3, 4, 5, 6]
        case "7": [0, 1, 2]
        case "8": [0, 1, 2, 3, 4, 5, 6]
        case "9": [0, 1, 2, 3, 5, 6]
        case "-": [6]
        default: []
        }
    }

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            let thickness = min(width, height) * 0.12
            ZStack {
                ForEach(0..<7, id: \.self) { segment in
                    Capsule()
                        .fill(color.opacity(litSegments.contains(segment) ? 0.96 : 0.10))
                        .frame(width: segment.isMultiple(of: 2) ? width * 0.60 : thickness,
                               height: segment.isMultiple(of: 2) ? thickness : height * 0.34)
                        .position(x: segment.isMultiple(of: 2) ? width / 2 : (segment == 1 || segment == 2 ? width - thickness / 2 : thickness / 2),
                                  y: segment == 0 ? thickness / 2 : segment == 6 ? height / 2 : segment == 3 ? height - thickness / 2 : (segment == 1 || segment == 5 ? height * 0.27 : height * 0.73))
                }
            }
        }
        .accessibilityHidden(true)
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
                                    Text(item.expression.replacingOccurrences(of: "*", with: "×").replacingOccurrences(of: "/", with: "÷").replacingOccurrences(of: "-", with: "−"))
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
                ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    if !calculator.history.isEmpty { Button("Effacer", role: .destructive) { asksToClear = true } }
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
    @Environment(\.dismiss) private var dismiss
    @AppStorage("xcalculator.theme") private var theme = "system"
    @AppStorage("xcalculator.radians") private var radians = false
    @AppStorage("xcalculator.haptics") private var haptics = true

    var body: some View {
        NavigationStack {
            Form {
                Section("Apparence") {
                    Picker("Thème", selection: $theme) {
                        Text("Système").tag("system")
                        Text("Clair").tag("light")
                        Text("Sombre").tag("dark")
                    }
                    .pickerStyle(.segmented)
                }
                Section("Calcul") {
                    Toggle("Radians", isOn: $radians)
                    Text(radians ? "Les fonctions trigonométriques utilisent les radians." : "Les fonctions trigonométriques utilisent les degrés.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Retour tactile") {
                    Toggle("Vibrations légères", isOn: $haptics)
                }
                Section("À propos") {
                    LabeledContent("Application", value: "xCalculator")
                    LabeledContent("Version", value: "1.0")
                    Text("Les calculs et l’historique sont conservés uniquement sur cet appareil.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Réglages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Terminé") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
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

private struct LiquidGlassKey: ViewModifier {
    let tint: Color
    let compact: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: compact ? 10 : 16, style: .continuous)
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular.tint(tint.opacity(0.24)).interactive(), in: shape)
        } else {
            content.background(.ultraThinMaterial.opacity(0.32), in: shape)
                .overlay(shape.fill(tint.opacity(0.30)))
                .overlay(shape.strokeBorder(.white.opacity(0.34), lineWidth: 0.8))
        }
    }
}

private extension View {
    func xLiquidGlass() -> some View { modifier(LiquidGlassCapsule()) }
    func xKeyGlass(fill: Color, compact: Bool) -> some View { modifier(LiquidGlassKey(tint: fill, compact: compact)) }
}
