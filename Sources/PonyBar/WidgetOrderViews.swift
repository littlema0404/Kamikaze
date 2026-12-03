import SwiftUI

/// 設定視窗裡 Touch Bar 項目清單的一列：拖動把手、圖示、名稱與開關。
struct WidgetRow: View {
    static let height: CGFloat = 36
    /// List 每列實際占的高度（列高加上系統的上下間距），用來讓清單剛好顯示全部項目、不需捲動。
    static let listRowPitch: CGFloat = 44

    let widget: TouchBarWidget
    @ObservedObject var settings: AppSettings

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "line.3.horizontal")
                .foregroundStyle(.tertiary)
            Image(systemName: widget.symbolName)
                .frame(width: 20)
                .foregroundStyle(isEnabled ? .primary : .tertiary)
            VStack(alignment: .leading, spacing: 1) {
                Text(widget.title)
                    .foregroundStyle(isEnabled ? .primary : .secondary)
                if let note {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if widget == .dock {
                Text("Always on")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                Toggle(widget.title, isOn: enabledBinding)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .labelsHidden()
                    .disabled(!isAvailable)
            }
        }
        .frame(height: Self.height)
        .contentShape(Rectangle())
    }

    private var isAvailable: Bool {
        widget != .brightness || DisplayBrightness.isAvailable
    }

    private var isEnabled: Bool {
        isAvailable && settings.isEnabled(widget)
    }

    private var note: String? {
        isAvailable ? nil : String(localized: "No built-in display with adjustable brightness")
    }

    private var enabledBinding: Binding<Bool> {
        Binding(
            get: { settings.isEnabled(widget) },
            set: { settings.setEnabled($0, for: widget) }
        )
    }
}

/// 照目前順序與開關畫出的迷你 Touch Bar，排版規則和實際 Touch Bar 相同：Dock 後面的項目靠右。
struct TouchBarPreview: View {
    @ObservedObject var settings: AppSettings

    private static let appColors: [Color] = [.blue, .red, .green, .orange, .purple]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(displayedWidgets) { widget in
                switch widget {
                case .dock:
                    HStack(spacing: 4) {
                        ForEach(Self.appColors.indices, id: \.self) { index in
                            RoundedRectangle(cornerRadius: 3)
                                .fill(Self.appColors[index])
                                .frame(width: 14, height: 14)
                        }
                    }
                    Spacer(minLength: 8)
                case .clock:
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        Text(AppSettings.makeClockFormatter(format: settings.clockFormat).string(from: context.date))
                            .font(.system(size: 11).monospacedDigit())
                            .foregroundStyle(.white)
                            .lineLimit(1)
                    }
                default:
                    Image(systemName: widget.symbolName)
                        .font(.system(size: 10))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 18)
                        .background(RoundedRectangle(cornerRadius: 4).fill(Color(white: 0.25)))
                }
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 28)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 6).fill(.black))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Touch Bar Preview")
    }

    private var displayedWidgets: [TouchBarWidget] {
        settings.widgetOrder.filter { widget in
            widget == .brightness ? settings.isEnabled(widget) && DisplayBrightness.isAvailable : settings.isEnabled(widget)
        }
    }
}
