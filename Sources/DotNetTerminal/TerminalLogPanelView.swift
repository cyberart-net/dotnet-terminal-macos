import SwiftUI
import AppKit

public struct TerminalLogPanelView: View {
    @ObservedObject public var store: TerminalLogStore
    public let isVisible: Bool
    public let minTrackedWidth: CGFloat
    public let showsDataFlow: Bool
    @Binding public var width: CGFloat

    @State private var selectedTab: Tab = .logs

    public init(store: TerminalLogStore, isVisible: Bool, minTrackedWidth: CGFloat, width: Binding<CGFloat>, showsDataFlow: Bool = true) {
        self.store = store
        self.isVisible = isVisible
        self.minTrackedWidth = minTrackedWidth
        self.showsDataFlow = showsDataFlow
        self._width = width
    }

    private enum Tab: String, CaseIterable, Identifiable {
        case logs = "Logs"
        case dataFlow = "Data Flow"

        var id: String { rawValue }

        var iconName: String {
            switch self {
            case .logs:
                return "terminal.fill"
            case .dataFlow:
                return "rectangle.stack.fill"
            }
        }
    }

    private var availableTabs: [Tab] {
        showsDataFlow ? Tab.allCases : [.logs]
    }

    public var body: some View {
        GeometryReader { geo in
            if isVisible {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: selectedTab.iconName)
                        Text(selectedTab.rawValue)
                            .font(.headline)
                        Spacer()

                        if showsDataFlow {
                            Picker("", selection: $selectedTab) {
                                ForEach(availableTabs) { tab in
                                    Text(tab.rawValue).tag(tab)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(maxWidth: 220)
                        }
                    }

                    logWindow {
                        switch selectedTab {
                        case .logs:
                            SelectableLogTextView(entries: store.logEntries)
                        case .dataFlow:
                            if showsDataFlow {
                                DataFlowView(entries: store.dataFlowEntries)
                            } else {
                                SelectableLogTextView(entries: store.logEntries)
                            }
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(panelBackground)
                .onChange(of: geo.size.width) { newWidth in
                    guard newWidth.isFinite, newWidth >= minTrackedWidth else { return }
                    width = newWidth
                }
            } else {
                Color.clear
            }
        }
    }

    private var panelBackground: some View {
        Color(nsColor: .windowBackgroundColor)
            .overlay(Color.black.opacity(0.04))
    }

    private var logWindowBackground: Color {
        Color(.sRGB, red: 0.10, green: 0.11, blue: 0.12, opacity: 1)
    }

    @ViewBuilder
    private func logWindow<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(10)
            .background(logWindowBackground)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
            }
            .shadow(color: Color.black.opacity(0.18), radius: 6, x: 0, y: 2)
            .environment(\.colorScheme, .dark)
    }
}

private struct DataFlowView: View {
    let entries: [TerminalLogStore.DataFlowEntry]

    private static let bottomID: String = "DataFlowBottom"

    var body: some View {
        if entries.isEmpty {
            Text("No data yet.")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(entries) { entry in
                            DataFlowCardView(entry: entry)
                                .id(entry.id)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 4)

                    Color.clear
                        .frame(height: 1)
                        .id(Self.bottomID)
                }
                .onChange(of: entries.count) { _ in
                    DispatchQueue.main.async {
                        withAnimation(.easeOut(duration: 0.15)) {
                            proxy.scrollTo(Self.bottomID, anchor: .bottom)
                        }
                    }
                }
                .onAppear {
                    DispatchQueue.main.async {
                        proxy.scrollTo(Self.bottomID, anchor: .bottom)
                    }
                }
            }
        }
    }
}

private struct DataFlowCardView: View {
    let entry: TerminalLogStore.DataFlowEntry

    private var timestampText: String {
        DateFormatter.localizedString(from: entry.timestamp, dateStyle: .none, timeStyle: .medium)
    }

    private var directionText: String {
        switch entry.direction {
        case .hostToTool:
            return "host → tool"
        case .toolToHost:
            return "tool → host"
        }
    }

    private var accentColor: Color {
        switch entry.direction {
        case .hostToTool:
            return .blue
        case .toolToHost:
            return .green
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            RoundedRectangle(cornerRadius: 2)
                .fill(accentColor)
                .frame(width: 4)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text(entry.type)
                        .font(.headline)
                        .foregroundStyle(.primary)

                    Text(directionText)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Spacer()

                    Text(timestampText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text(entry.yaml)
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(.primary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(12)
        .background(Color(.sRGB, red: 0.14, green: 0.15, blue: 0.17, opacity: 1))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay {
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(accentColor.opacity(0.25), lineWidth: 1)
        }
    }
}

private struct SelectableLogTextView: NSViewRepresentable {
    let entries: [AttributedString]

    func makeNSView(context: Context) -> NSScrollView {
        let textView = NSTextView()
        textView.isEditable = false
        textView.isSelectable = true
        textView.drawsBackground = false
        textView.textContainerInset = NSSize(width: 0, height: 4)
        textView.textContainer?.lineFragmentPadding = 0
        textView.allowsUndo = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false

        let scrollView = NSScrollView()
        scrollView.borderType = .noBorder
        scrollView.hasVerticalScroller = true
        scrollView.drawsBackground = false
        scrollView.documentView = textView

        return scrollView
    }

    func updateNSView(_ nsView: NSScrollView, context: Context) {
        guard let textView = nsView.documentView as? NSTextView else { return }

        let visibleRect = nsView.contentView.documentVisibleRect
        let documentRect = nsView.documentView?.bounds ?? .zero
        let wasAtBottom = visibleRect.maxY >= documentRect.maxY - 20

        textView.textStorage?.setAttributedString(makeStyledText())

        if wasAtBottom {
            DispatchQueue.main.async {
                textView.scrollToEndOfDocument(nil)
            }
        }
    }

    private func makeStyledText() -> NSAttributedString {
        let baseFont = NSFont.monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        let baseColor = NSColor.white.withAlphaComponent(0.92)

        let combined = NSMutableAttributedString()
        for (index, entry) in entries.enumerated() {
            if index > 0 {
                combined.append(NSAttributedString(string: "\n", attributes: [.font: baseFont, .foregroundColor: baseColor]))
            }

            for run in entry.runs {
                let slice = entry[run.range]
                let chunk = String(slice.characters)

                var attributes: [NSAttributedString.Key: Any] = [
                    .font: baseFont,
                    .foregroundColor: baseColor,
                ]

                if let color = run.foregroundColor {
                    attributes[.foregroundColor] = NSColor(color)
                }

                combined.append(NSAttributedString(string: chunk, attributes: attributes))
            }
        }

        return combined
    }
}
