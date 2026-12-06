import SwiftUI

// MARK: Buttons

struct PrimaryButtonStyle: ButtonStyle {
    var fullWidth = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.gym(14, .semibold))
            .foregroundStyle(Color(hex: 0x171717))
            .padding(.horizontal, 18).padding(.vertical, 11)
            .frame(minHeight: 40)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(configuration.isPressed ? Color(hex: 0xffe45c) : Color(hex: 0xffd60a)))
            .opacity(enabled ? 1 : 0.5)
            .contentShape(Rectangle())
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.palette) private var p
    var compact = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.gym(compact ? 13 : 14))
            .foregroundStyle(p.text.opacity(0.9))
            .padding(.horizontal, compact ? 11 : 14).padding(.vertical, compact ? 6 : 9)
            .frame(minHeight: compact ? 32 : 38)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(configuration.isPressed ? p.raised : .clear))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(p.inputLine))
            .contentShape(Rectangle())
    }
}

struct TextButtonStyle: ButtonStyle {
    @Environment(\.palette) private var p
    var size: CGFloat = 13
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.gym(size))
            .foregroundStyle(configuration.isPressed ? p.text : p.secondary)
            .contentShape(Rectangle())
    }
}

struct IconButton: View {
    @Environment(\.palette) private var p
    var symbol = "xmark"
    var label: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(p.secondary)
                .frame(width: 34, height: 34)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(p.soft))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .keyboardShortcut(symbol == "xmark" ? .cancelAction : nil)
    }
}

// MARK: Surfaces

struct Panel: ViewModifier {
    @Environment(\.palette) private var p
    var padding: CGFloat = 20
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(p.panel))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(p.line))
    }
}

extension View {
    func panel(padding: CGFloat = 20) -> some View { modifier(Panel(padding: padding)) }
}

struct PanelTitle<Trailing: View>: View {
    @Environment(\.palette) private var p
    var title: String
    var subtitle: String? = nil
    @ViewBuilder var trailing: Trailing
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.gym(Metrics.isCompact ? 20 : 21, .bold)).foregroundStyle(p.text)
                if let subtitle { Text(subtitle).font(.gym(12)).foregroundStyle(p.secondary) }
            }
            Spacer(minLength: 8)
            trailing
        }
        .padding(.bottom, 14)
    }
}

extension PanelTitle where Trailing == EmptyView {
    init(_ title: String, subtitle: String? = nil) { self.init(title: title, subtitle: subtitle) { EmptyView() } }
}

struct Pill: View {
    var part: BodyPart?
    var text: String
    var size: CGFloat = 10
    init(_ part: BodyPart, size: CGFloat = 10) { self.part = part; self.text = part.name; self.size = size }
    init(text: String, size: CGFloat = 10) { self.part = nil; self.text = text; self.size = size }
    var body: some View {
        let c = part?.colors ?? (Color(hex: 0x48402a), Color(hex: 0xffd60a))
        Text(text)
            .font(.gym(size, .semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .foregroundStyle(c.1)
            .padding(.horizontal, size * 0.6).padding(.vertical, size * 0.35)
            .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(c.0))
    }
}

struct StatCard: View {
    @Environment(\.palette) private var p
    var label: String
    var value: String
    var unit: String
    var caption: String? = nil
    var accent: Color
    var body: some View {
        let compact = Metrics.isCompact
        VStack(alignment: .leading, spacing: 0) {
            Capsule().fill(accent.opacity(0.9)).frame(width: compact ? 17 : 22, height: 3).padding(.bottom, compact ? 10 : 13)
            Text(label)
                .font(.gym(compact ? 9 : 11, .medium))
                .tracking(compact ? 0.8 : 1.4)
                .foregroundStyle(p.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 6) { valueText; unitText }
                VStack(alignment: .leading, spacing: 2) { valueText; unitText }
            }
            .padding(.top, compact ? 10 : 13)
            if let caption, !caption.isEmpty {
                Text(caption).font(.gym(compact ? 11 : 12)).foregroundStyle(p.secondary).padding(.top, 8)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, compact ? 11 : 21).padding(.vertical, compact ? 13 : 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(LinearGradient(colors: [p.statTop, p.statBottom], startPoint: .topLeading, endPoint: .bottomTrailing)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(p.line))
        .accessibilityElement(children: .combine)
    }
    private var valueText: some View {
        Text(value).font(.gym(Metrics.isCompact ? (Double(value) == nil ? 22 : 30) : 34, .semibold)).monospacedDigit()
            .foregroundStyle(p.text).lineLimit(1).minimumScaleFactor(0.6)
    }
    private var unitText: some View {
        Text(unit).font(.gym(Metrics.isCompact ? 11 : 12)).foregroundStyle(p.secondary).lineLimit(1)
    }
}

struct StatRow: View {
    var items: [StatCard]
    var body: some View {
        HStack(alignment: .top, spacing: Metrics.isCompact ? 7 : 14) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, card in card }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

let statAccents = [Color(hex: 0xffd60a), Color(hex: 0xd8be86), Color(hex: 0xa8cbb9)]

// MARK: Fields

struct FieldLabel: View {
    @Environment(\.palette) private var p
    var title: String
    var hint: String? = nil
    var body: some View {
        HStack(spacing: 6) {
            Text(title).foregroundStyle(p.secondary)
            if let hint { Text(hint).font(.gym(11)).foregroundStyle(p.secondary.opacity(0.8)) }
        }
        .font(.gym(13))
    }
}

struct FieldBox: ViewModifier {
    @Environment(\.palette) private var p
    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .font(.gym(15))
            .foregroundStyle(p.text)
            .padding(.horizontal, 12).padding(.vertical, 10)
            .frame(minHeight: 42)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(p.input))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(p.inputLine))
    }
}

extension View {
    func fieldBox() -> some View { modifier(FieldBox()) }

    @ViewBuilder func decimalKeyboard() -> some View {
        #if os(iOS)
        self.keyboardType(.decimalPad)
        #else
        self
        #endif
    }

    @ViewBuilder func numberKeyboard() -> some View {
        #if os(iOS)
        self.keyboardType(.numberPad)
        #else
        self
        #endif
    }
}

struct LabeledField<Content: View>: View {
    var title: String
    var hint: String? = nil
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            FieldLabel(title: title, hint: hint)
            content
        }
    }
}

struct MultilineField: View {
    var placeholder = ""
    @Binding var text: String
    var lines = 2
    var body: some View {
        TextField(placeholder, text: $text, axis: .vertical)
            .lineLimit(lines...max(lines, 8))
            .fieldBox()
    }
}

/// A number field that saves as you type. Values outside `range` (or non-integers when `integer`) are not saved and
/// the field is outlined in red; an empty field saves nil.
struct NumberField: View {
    @Environment(\.palette) private var p
    var placeholder: String
    @Binding var value: Double?
    var range: ClosedRange<Double>
    var integer = false
    @State private var text = ""
    @State private var invalid = false

    var body: some View {
        TextField(placeholder, text: $text)
            .modifier(KeyboardKind(integer: integer))
            .fieldBox()
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Color(hex: 0xff8a7a), lineWidth: invalid ? 1.5 : 0))
            .onAppear { text = Self.text(value) }
            .onChange(of: value) { _, v in if parse(text) != v { text = Self.text(v) } }
            .onChange(of: text) { _, t in
                let trimmed = t.trimmingCharacters(in: .whitespaces)
                if trimmed.isEmpty { invalid = false; if value != nil { value = nil }; return }
                if let v = parse(trimmed), range.contains(v), !integer || v == v.rounded() {
                    invalid = false
                    if value != v { value = v }
                } else {
                    invalid = true
                }
            }
    }

    private func parse(_ t: String) -> Double? {
        let s = t.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        return s.isEmpty ? nil : Double(s)
    }

    static func text(_ v: Double?) -> String { v.map(Core.format) ?? "" }
}

private struct KeyboardKind: ViewModifier {
    var integer: Bool
    func body(content: Content) -> some View {
        if integer { content.numberKeyboard() } else { content.decimalKeyboard() }
    }
}

extension Binding where Value == Int? {
    /// Bridges an optional Int to NumberField's optional Double.
    var asDouble: Binding<Double?> {
        Binding<Double?>(get: { wrappedValue.map(Double.init) }, set: { wrappedValue = $0.map { Int($0) } })
    }
}

/// A menu-style picker that looks like the web app's custom select.
struct SelectMenu<T: Hashable>: View {
    @Environment(\.palette) private var p
    var options: [T]
    @Binding var selection: T
    var label: (T) -> String
    var body: some View {
        Menu {
            Picker("", selection: $selection) {
                ForEach(options, id: \.self) { Text(label($0)).tag($0) }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            HStack {
                Text(label(selection)).foregroundStyle(p.text).lineLimit(1)
                Spacer(minLength: 8)
                Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(p.secondary)
            }
            .font(.gym(14))
            .padding(.horizontal, 12)
            .frame(minHeight: 42)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(p.input))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(p.inputLine))
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
    }
}

// MARK: Toast

struct ToastView: View {
    var text: String
    var body: some View {
        Text(text)
            .font(.gym(13, .medium))
            .foregroundStyle(Color(hex: 0x1c1c1e))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16).padding(.vertical, 11)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(hex: 0xf5f5f7)))
            .shadow(color: .black.opacity(0.35), radius: 18, y: 8)
            .padding(.horizontal, 20)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .accessibilityAddTraits(.updatesFrequently)
    }
}

// MARK: Brand

struct BrandMark: View {
    @Environment(\.palette) private var p
    var size: CGFloat = 32
    var body: some View {
        HStack(spacing: size * 0.25) {
            Image(systemName: "dumbbell.fill")
                .font(.system(size: size * 0.5, weight: .bold))
                .rotationEffect(.degrees(-45))
                .foregroundStyle(Color(hex: 0x191919))
                .frame(width: size, height: size)
                .background(RoundedRectangle(cornerRadius: size * 0.31, style: .continuous).fill(Color(hex: 0xffd60a)))
            Text("Gym").font(.gym(size * 0.75, .bold)).foregroundStyle(p.text)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Gym")
    }
}

// MARK: Confirmation

struct PendingConfirm: Identifiable {
    let id = UUID()
    var title: String
    var message: String
    var actionLabel: String
    var action: () -> Void
}

extension View {
    func confirm(_ pending: Binding<PendingConfirm?>) -> some View {
        alert(pending.wrappedValue?.title ?? "", isPresented: Binding(get: { pending.wrappedValue != nil }, set: { if !$0 { pending.wrappedValue = nil } }), presenting: pending.wrappedValue) { item in
            Button("Cancel", role: .cancel) {}
            Button(item.actionLabel, role: .destructive) { item.action() }
        } message: { item in
            Text(item.message)
        }
    }
}

func plural(_ n: Int, _ one: String, _ many: String? = nil) -> String { "\(n) \(n == 1 ? one : (many ?? one + "s"))" }

extension View {
    /// Number pads have no return key; give them a Done button that dismisses the keyboard.
    @ViewBuilder func keyboardDoneButton() -> some View {
        #if os(iOS)
        self.toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
                .fontWeight(.semibold)
            }
        }
        #else
        self
        #endif
    }
}

extension View {
    /// Reports whether the software keyboard is on screen (always false on macOS).
    @ViewBuilder func trackKeyboard(_ shown: Binding<Bool>) -> some View {
        #if os(iOS)
        self
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in shown.wrappedValue = true }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in shown.wrappedValue = false }
        #else
        self
        #endif
    }
}
