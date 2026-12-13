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
    @Published private(set) var expression = ""
    @Published private(set) var result: Double?
    @Published private(set) var errorMessage: String?
    @Published private(set) var history: [CalculationRecord] = []
    @Published private(set) var memory: Double = 0
    @Published var usesRadians: Bool {
        didSet {
            guard usesRadians != oldValue else { return }
            UserDefaults.standard.set(usesRadians, forKey: Self.angleKey)
            errorMessage = nil
            justEvaluated = false
            updatePreview()
            haptics.play(.selection)
        }
    }

    let haptics = CalculatorHaptics()
    private var justEvaluated = false
    private let historyKey = "xcalculator.history.v1"
    private static let angleKey = "xcalculator.radians"
    private static let operators = "+-*/^"

    init() {
        usesRadians = UserDefaults.standard.bool(forKey: Self.angleKey)
        if let data = UserDefaults.standard.data(forKey: historyKey),
           let saved = try? JSONDecoder().decode([CalculationRecord].self, from: data) {
            history = saved
        }
    }

    var lcdText: String {
        if errorMessage != nil { return "Err" }
        if expression.isEmpty { return "0" }
        if expression == "-" { return "-0" }
        // Keep the decimal point and any trailing zeros until the entry is committed.
        if !justEvaluated, expression.count <= 17 {
            let digits = expression.dropFirst(expression.hasPrefix("-") ? 1 : 0)
            if digits.allSatisfy({ $0.isNumber || $0 == "." }) { return expression }
        }
        if let result { return Self.machineNumber(result) }
        // An operator is waiting for its right operand. Keep the left side visible.
        if let last = expression.last, Self.operators.contains(last) {
            if let left = try? evaluate(Self.removingOperators(from: expression)) {
                return Self.machineNumber(left)
            }
            return "0"
        }
        return expression.last == "(" ? "0" : "Err"
    }

    var expressionText: String {
        if !justEvaluated && result != nil && expression == lcdText { return "" }
        return Self.displayExpression(expression) + (justEvaluated ? " =" : "")
    }

    private static func removingOperators(from expression: String) -> String {
        var text = expression
        while let last = text.last, operators.contains(last) { text.removeLast() }
        return text
    }

    static func displayExpression(_ text: String) -> String {
        text.replacingOccurrences(of: "*", with: "×")
            .replacingOccurrences(of: "/", with: "÷")
            .replacingOccurrences(of: "-", with: "−")
            .replacingOccurrences(of: ".", with: ",")
            .replacingOccurrences(of: "sqrt(", with: "√(")
    }

    func press(_ key: String) {
        switch key {
        case "=":
            evaluateAndSave()
        case "rad":
            usesRadians.toggle()
        case "MC":
            memory = 0
            haptics.play(.clear)
        case "M+", "M−":
            guard let result else { haptics.play(.rejected); return }
            let next = memory + (key == "M+" ? result : -result)
            guard next.isFinite else { haptics.play(.error); return }
            memory = next
            haptics.play(.memory)
        default:
            guard let (next, feedback) = edit(key),
                  next.count < expression.count || Self.completed(next).count <= 256 else {
                haptics.play(.rejected)
                return
            }
            expression = next
            justEvaluated = false
            errorMessage = nil
            updatePreview()
            haptics.play(feedback)
        }
    }

    private func edit(_ key: String) -> (String, CalculatorHaptics.Event)? {
        if key == "AC" { return ("", .clear) }
        if key == "⌫" {
            var text = expression
            guard let removed = text.popLast() else { return nil }
            if removed == "(" {
                while let char = text.last, char.isLowercase { text.removeLast() }
            }
            return (text, .backspace)
        }
        if key == "C" {
            guard !justEvaluated, errorMessage == nil else { return ("", .clear) }
            return (String(expression[..<Self.operandStart(in: expression)]), .backspace)
        }

        let isDigit = key.count == 1 && key.first?.isNumber == true
        let isNewValue = isDigit || [".", "π", "e", "MR"].contains(key)
        var text = expression
        if justEvaluated, let result {
            text = isNewValue ? "" : Self.machineNumber(result)
            if result < 0 && ["^", "!"].contains(key) { text = "(" + text + ")" }
        } else if errorMessage != nil && (isNewValue || key.hasSuffix("(")) {
            text = ""
        }

        let last = text.last ?? " "
        let endsNumber = last.isNumber || last == "."
        let endsValue = endsNumber || ")!%πe".contains(last)
        if isDigit || key == "." {
            if endsValue && !endsNumber { text += "*" }
            let literal = text.reversed().prefix { $0.isNumber || $0 == "." }
            if key == "." {
                guard !literal.contains(".") else { return nil }
                return (text + (literal.isEmpty ? "0." : "."), .decimal)
            }
            if literal.count == 1, literal.first == "0" { text.removeLast() }
            return (text + key, .digit)
        }
        if key.count == 1, let symbol = key.first, Self.operators.contains(symbol) {
            if symbol == "-" && "*/^".contains(last) { return (text + key, .operation) }
            text = Self.removingOperators(from: text)
            if text.isEmpty || text.last == "(" {
                guard symbol == "-" else { return nil }
            }
            return (text + key, .operation)
        }
        switch key {
        case "±":
            let start = Self.operandStart(in: text)
            if text[start...].hasPrefix("-") { text.remove(at: start) }
            else { text.insert("-", at: start) }
            return (text, .operation)
        case "!", "%":
            guard endsValue else { return nil }
            return (text + key, .function)
        case "π", "e":
            return (text + (endsValue ? "*" : "") + key, .function)
        case "MR":
            let start = Self.operandStart(in: text)
            return (String(text[..<start]) + Self.machineNumber(memory), .memory)
        case "()":
            if endsValue && Self.openCount(in: text) > 0 { return (text + ")", .function) }
            return (text + (endsValue ? "*(" : "("), .function)
        default:
            guard key.hasSuffix("(") else { return nil }
            if endsValue {
                let start = Self.operandStart(in: text)
                return (String(text[..<start]) + key + String(text[start...]) + ")", .function)
            }
            return (text + key, .function)
        }
    }

    // Find the last operand without splitting a function, unary sign or exponent.
    private static func operandStart(in text: String) -> String.Index {
        var depth = 0
        for index in text.indices.reversed() {
            let char = text[index]
            if char == ")" { depth += 1 }
            if char == "(" {
                if depth == 0 { return text.index(after: index) }
                depth -= 1
            }
            guard depth == 0, operators.contains(char) else { continue }
            if char == "-" || char == "+" {
                if index == text.startIndex { continue }
                let previous = text[text.index(before: index)]
                if previous == "E" || previous == "(" || operators.contains(previous) { continue }
            }
            return text.index(after: index)
        }
        return text.startIndex
    }

    private static func openCount(in text: String) -> Int {
        text.reduce(0) { count, char in
            count + (char == "(" ? 1 : char == ")" ? -1 : 0)
        }
    }

    private static func completed(_ text: String) -> String {
        text + String(repeating: ")", count: max(0, openCount(in: text)))
    }

    func deleteHistory(at offsets: IndexSet) {
        history.remove(atOffsets: offsets)
        persistHistory()
        haptics.play(.backspace)
    }

    func clearHistory() {
        history.removeAll()
        persistHistory()
        haptics.play(.clear)
    }

    func restore(_ item: CalculationRecord) {
        expression = item.expression
        errorMessage = nil
        justEvaluated = false
        updatePreview()
        haptics.play(.restore)
    }

    func copyResult() {
        guard let result else { return }
        UIPasteboard.general.string = Self.machineNumber(result)
        haptics.play(.copied)
    }

    private func evaluate(_ text: String) throws -> Double {
        var parser = ExpressionParser(expression: Self.completed(text), usesRadians: usesRadians)
        let value = try parser.parse()
        guard value.isFinite else { throw CalculatorError.outOfRange }
        return value
    }

    private func evaluateAndSave() {
        guard !expression.isEmpty else { haptics.play(.rejected); return }
        do {
            let value = try evaluate(expression)
            result = value
            errorMessage = nil
            if !justEvaluated {
                expression = Self.completed(expression)
                let item = CalculationRecord(expression: expression, result: Self.format(value), date: Date())
                history.insert(item, at: 0)
                history = Array(history.prefix(150))
                persistHistory()
            }
            justEvaluated = true
            haptics.play(.result)
        } catch {
            justEvaluated = false
            errorMessage = error.localizedDescription
            result = nil
            haptics.play(.error)
        }
    }

    private func updatePreview() {
        result = expression.isEmpty ? nil : (try? evaluate(expression))
    }

    private func persistHistory() {
        guard let data = try? JSONEncoder().encode(history) else { return }
        UserDefaults.standard.set(data, forKey: historyKey)
    }

    static func machineNumber(_ value: Double) -> String {
        if value == 0 { return "0" }
        let number = String(format: "%.15g", value)
        let parts = number.lowercased().split(separator: "e")
        guard parts.count == 2, let exponent = Int(parts[1]) else { return number }
        return String(parts[0]) + "E" + String(exponent)
    }

    private static func format(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = .current
        formatter.numberStyle = abs(value) >= 1e12 || (abs(value) < 1e-8 && value != 0) ? .scientific : .decimal
        formatter.usesSignificantDigits = true
        formatter.maximumSignificantDigits = 15
        formatter.usesGroupingSeparator = true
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
        if take("E") {
            if !take("-") { _ = take("+") }
            let exponentStart = index
            while index < characters.count, characters[index].isNumber { index += 1 }
            guard index > exponentStart else { throw CalculatorError.invalidExpression }
        }
        guard dots <= 1, let value = Double(String(characters[start..<index])) else { throw CalculatorError.invalidExpression }
        try checkFinite(value)
        return value
    }

    private mutating func parseWord() -> String {
        let start = index
        while index < characters.count, characters[index].isLetter { index += 1 }
        return String(characters[start..<index]).lowercased()
    }

    private mutating func apply(_ name: String, to value: Double) throws -> Double {
        let angle = usesRadians ? value : value.truncatingRemainder(dividingBy: 360) * .pi / 180
        let quadrant = angle.truncatingRemainder(dividingBy: .pi)
        let result: Double
        switch name {
        case "sin": result = quadrant == 0 ? 0 : sin(angle)
        case "cos": result = abs(quadrant) == .pi / 2 ? 0 : cos(angle)
        case "tan":
            guard abs(quadrant) != .pi / 2 else { throw CalculatorError.domain }
            result = quadrant == 0 ? 0 : tan(angle)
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
