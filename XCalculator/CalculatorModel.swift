import Foundation
import SwiftUI
import UIKit

struct CalculationRecord: Codable, Identifiable, Equatable {
    var id = UUID()
    let expression: String
    let result: String
    let date: Date
}

@MainActor
final class CalculatorModel: ObservableObject {
    @Published var expression = ""
    @Published private(set) var result: Double?
    @Published private(set) var errorMessage: String?
    @Published private(set) var history: [CalculationRecord] = []
    @Published private(set) var memory: Double = 0
    @Published var usesRadians = false
    @Published var hapticsEnabled = true

    private var justEvaluated = false
    private let historyKey = "xcalculator.history.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: historyKey),
           let saved = try? JSONDecoder().decode([CalculationRecord].self, from: data) {
            history = saved
        }
    }

    var resultText: String {
        guard let result else { return expression.isEmpty ? "0" : "—" }
        return Self.format(result)
    }

    var expressionText: String {
        expression
            .replacingOccurrences(of: "*", with: "×")
            .replacingOccurrences(of: "/", with: "÷")
            .replacingOccurrences(of: "-", with: "−")
    }

    func press(_ key: String) {
        haptic()
        errorMessage = nil

        switch key {
        case "AC":
            expression = ""
            result = nil
            justEvaluated = false
        case "⌫":
            if !expression.isEmpty { expression.removeLast() }
            justEvaluated = false
            updatePreview()
        case "=": evaluateAndSave()
        case "±":
            if expression.isEmpty { expression = "-" }
            else { expression = "-(\(expression))" }
            justEvaluated = false
            updatePreview()
        case "()":
            let opens = expression.filter { $0 == "(" }.count
            let closes = expression.filter { $0 == ")" }.count
            append(opens > closes ? ")" : "(", startsNewEntry: false)
        case "M+": memory += result ?? 0
        case "M−": memory -= result ?? 0
        case "MR": append(Self.machineNumber(memory), startsNewEntry: true)
        case "MC": memory = 0
        case "rad": usesRadians.toggle()
        default:
            let isOperator = ["+", "-", "*", "/", "^"].contains(key)
            append(key, startsNewEntry: !isOperator)
        }
    }

    func append(_ token: String, startsNewEntry: Bool) {
        if justEvaluated {
            if startsNewEntry { expression = "" }
            else if let result { expression = Self.machineNumber(result) }
            justEvaluated = false
        }

        if ["+", "-", "*", "/", "^"].contains(token),
           let last = expression.last, ["+", "-", "*", "/", "^"].contains(String(last)) {
            expression.removeLast()
        }
        expression += token
        updatePreview()
    }

    func deleteHistory(at offsets: IndexSet) {
        history.remove(atOffsets: offsets)
        persistHistory()
    }

    func clearHistory() {
        history.removeAll()
        persistHistory()
    }

    func restore(_ item: CalculationRecord) {
        expression = item.expression
        errorMessage = nil
        justEvaluated = false
        updatePreview()
    }

    func copyResult() {
        guard let result else { return }
        UIPasteboard.general.string = Self.machineNumber(result)
        if hapticsEnabled { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    }

    func formattedHistoryResult(_ value: Double) -> String { Self.format(value) }

    private func evaluateAndSave() {
        guard !expression.isEmpty else { return }
        do {
            var parser = ExpressionParser(expression: expression, usesRadians: usesRadians)
            let value = try parser.parse()
            guard value.isFinite else { throw CalculatorError.outOfRange }
            result = value
            let item = CalculationRecord(expression: expression, result: Self.format(value), date: Date())
            history.insert(item, at: 0)
            history = Array(history.prefix(150))
            persistHistory()
            justEvaluated = true
        } catch {
            errorMessage = error.localizedDescription
            result = nil
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
    }

    private func updatePreview() {
        guard !expression.isEmpty else { result = nil; errorMessage = nil; return }
        do {
            var parser = ExpressionParser(expression: expression, usesRadians: usesRadians)
            let value = try parser.parse()
            result = value.isFinite ? value : nil
        } catch {
            result = nil
        }
    }

    private func haptic() {
        guard hapticsEnabled else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.62)
    }

    private func persistHistory() {
        guard let data = try? JSONEncoder().encode(history) else { return }
        UserDefaults.standard.set(data, forKey: historyKey)
    }

    static func machineNumber(_ value: Double) -> String {
        if value == 0 { return "0" }
        return String(format: "%.15g", locale: Locale(identifier: "en_US_POSIX"), value)
    }

    static func format(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = .current
        formatter.maximumFractionDigits = 10
        formatter.minimumFractionDigits = 0
        formatter.usesGroupingSeparator = true
        if abs(value) >= 1e12 || (abs(value) < 1e-8 && value != 0) {
            formatter.numberStyle = .scientific
            formatter.maximumFractionDigits = 6
        }
        return formatter.string(from: NSNumber(value: value)) ?? machineNumber(value)
    }
}

enum CalculatorError: LocalizedError {
    case invalidExpression
    case divisionByZero
    case outOfRange
    case domain

    var errorDescription: String? {
        switch self {
        case .invalidExpression: "Expression incomplète"
        case .divisionByZero: "Division par zéro"
        case .outOfRange: "Résultat hors limites"
        case .domain: "Valeur impossible pour cette opération"
        }
    }
}

private struct ExpressionParser {
    private let characters: [Character]
    private let usesRadians: Bool
    private var index = 0

    init(expression: String, usesRadians: Bool) {
        characters = Array(expression.replacingOccurrences(of: " ", with: ""))
        self.usesRadians = usesRadians
    }

    mutating func parse() throws -> Double {
        guard !characters.isEmpty else { throw CalculatorError.invalidExpression }
        let value = try parseAddition()
        guard index == characters.count else { throw CalculatorError.invalidExpression }
        return value
    }

    private mutating func parseAddition() throws -> Double {
        var value = try parseMultiplication()
        while take("+") || take("-") {
            let operation = characters[index - 1]
            let rhs = try parseMultiplication()
            value = operation == "+" ? value + rhs : value - rhs
            try checkFinite(value)
        }
        return value
    }

    private mutating func parseMultiplication() throws -> Double {
        var value = try parseUnary()
        while take("*") || take("/") {
            let operation = characters[index - 1]
            let rhs = try parseUnary()
            if operation == "/" && rhs == 0 { throw CalculatorError.divisionByZero }
            value = operation == "*" ? value * rhs : value / rhs
            try checkFinite(value)
        }
        return value
    }

    private mutating func parsePower() throws -> Double {
        let lhs = try parsePostfix()
        if take("^") {
            let rhs = try parseUnary()
            let value = pow(lhs, rhs)
            try checkFinite(value)
            return value
        }
        return lhs
    }

    private mutating func parseUnary() throws -> Double {
        if take("+") { return try parseUnary() }
        if take("-") { return -(try parseUnary()) }
        return try parsePower()
    }

    private mutating func parsePostfix() throws -> Double {
        var value = try parsePrimary()
        while true {
            if take("%") { value /= 100 }
            else if take("!") { value = try factorial(value) }
            else { break }
        }
        return value
    }

    private mutating func parsePrimary() throws -> Double {
        if take("(") {
            let value = try parseAddition()
            guard take(")") else { throw CalculatorError.invalidExpression }
            return value
        }
        if index < characters.count, characters[index].isNumber || characters[index] == "." {
            return try parseNumber()
        }
        if index < characters.count, characters[index] == "π" { index += 1; return Double.pi }
        if index < characters.count, characters[index].isLetter {
            let name = parseWord()
            if name == "e" { return exp(1) }
            guard take("(") else { throw CalculatorError.invalidExpression }
            let argument = try parseAddition()
            guard take(")") else { throw CalculatorError.invalidExpression }
            return try apply(name, to: argument)
        }
        throw CalculatorError.invalidExpression
    }

    private mutating func parseNumber() throws -> Double {
        let start = index
        var dots = 0
        while index < characters.count, characters[index].isNumber || characters[index] == "." {
            if characters[index] == "." { dots += 1 }
            index += 1
        }
        guard dots <= 1, let value = Double(String(characters[start..<index])) else { throw CalculatorError.invalidExpression }
        return value
    }

    private mutating func parseWord() -> String {
        let start = index
        while index < characters.count, characters[index].isLetter { index += 1 }
        return String(characters[start..<index]).lowercased()
    }

    private mutating func apply(_ name: String, to value: Double) throws -> Double {
        let angle = usesRadians ? value : value * .pi / 180
        let result: Double
        switch name {
        case "sin": result = sin(angle)
        case "cos": result = cos(angle)
        case "tan": result = tan(angle)
        case "asin": result = asin(value) * (usesRadians ? 1 : 180 / .pi)
        case "acos": result = acos(value) * (usesRadians ? 1 : 180 / .pi)
        case "atan": result = atan(value) * (usesRadians ? 1 : 180 / .pi)
        case "ln": guard value > 0 else { throw CalculatorError.domain }; result = log(value)
        case "log": guard value > 0 else { throw CalculatorError.domain }; result = log10(value)
        case "sqrt": guard value >= 0 else { throw CalculatorError.domain }; result = sqrt(value)
        case "abs": result = abs(value)
        default: throw CalculatorError.invalidExpression
        }
        try checkFinite(result)
        return result
    }

    private func factorial(_ value: Double) throws -> Double {
        guard value >= 0, value.rounded() == value, value <= 170 else { throw CalculatorError.domain }
        if value < 2 { return 1 }
        return (2...Int(value)).reduce(1.0) { $0 * Double($1) }
    }

    private mutating func take(_ character: Character) -> Bool {
        guard index < characters.count, characters[index] == character else { return false }
        index += 1
        return true
    }

    private func checkFinite(_ value: Double) throws {
        guard value.isFinite else { throw CalculatorError.outOfRange }
    }
}
