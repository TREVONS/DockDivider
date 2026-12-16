import AppKit

/// A single clickable style cell in the palette. Clicking it inserts the
/// matching native spacer into the Dock. No drag session, no pasteboard app —
/// so the Dock can never add a bordered icon tile.
final class StyleCell: NSView {
    let style: SeparatorStyle
    private let imageView = NSImageView()
    private let label = NSTextField()
    private let widthLabel = NSTextField()

    init(style: SeparatorStyle) {
        self.style = style
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 10
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.separatorColor.cgColor

        imageView.image = Self.styleImage(style)
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(imageView)

        label.stringValue = style.displayName
        label.isBezeled = false
        label.drawsBackground = false
        label.isEditable = false
        label.alignment = .center
        label.font = .systemFont(ofSize: 11, weight: .medium)
        label.textColor = .labelColor
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)

        widthLabel.stringValue = style.widthHint
        widthLabel.isBezeled = false
        widthLabel.drawsBackground = false
        widthLabel.isEditable = false
        widthLabel.alignment = .center
        widthLabel.font = .systemFont(ofSize: 9)
        widthLabel.textColor = .secondaryLabelColor
        widthLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(widthLabel)

        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            imageView.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 8),
            imageView.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -8),
            imageView.centerXAnchor.constraint(equalTo: centerXAnchor),
            imageView.widthAnchor.constraint(equalToConstant: 40),
            imageView.heightAnchor.constraint(equalToConstant: 40),

            label.topAnchor.constraint(equalTo: imageView.bottomAnchor, constant: 6),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),

            widthLabel.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 1),
            widthLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
            widthLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
            widthLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    /// Load a style icon from the bundled `Separators/` resource directory.
    static func styleImage(_ style: SeparatorStyle) -> NSImage? {
        if let url = Bundle.main.url(forResource: style.iconName, withExtension: "icns", subdirectory: "Separators") {
            return NSImage(contentsOf: url)
        }
        return NSImage(named: NSImage.Name(style.iconName))
    }

    /// Append a diagnostic line to a well-known temp log for verification.
    static func debugLog(_ msg: String) {
        let line = "\(ISO8601DateFormatter().string(from: Date())) \(msg)\n"
        let path = "/tmp/dockdivider_drag.log"
        if let h = FileHandle(forWritingAtPath: path) {
            h.seekToEndOfFile(); h.write(line.data(using: .utf8)!); h.closeFile()
        } else {
            try? line.write(toFile: path, atomically: true, encoding: .utf8)
        }
    }

    /// Clicking a cell inserts the matching native spacer into the Dock.
    private func addToDock() {
        Self.debugLog("click style=\(style.rawValue)")
        DockSpacer.addToDock(style: style,
                             count: Settings.segmentCount,
                             disableIndicator: true)
        Self.debugLog("added separator style=\(style.rawValue) count=\(Settings.segmentCount)")
    }

    override func mouseDown(with event: NSEvent) {
        addToDock()
    }

    override func mouseUp(with event: NSEvent) {
        // Provide simple press feedback: flash the border briefly.
        wantsLayer = true
        layer?.borderColor = NSColor.controlAccentColor.cgColor
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            self?.layer?.borderColor = NSColor.separatorColor.cgColor
        }
    }

    override var acceptsFirstResponder: Bool { true }
}

/// The main palette view: a labelled header, the style grid, and a settings bar.
final class PaletteView: NSView {
    private let gridHost = NSView()
    private let segmentPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let restartButton: NSButton = {
        let b = NSButton(title: "重启 Dock", target: nil, action: nil)
        b.bezelStyle = .rounded
        b.setButtonType(.momentaryPushIn)
        return b
    }()

    private let cells: [StyleCell] = SeparatorStyle.allCases.map { StyleCell(style: $0) }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        buildUI()
    }
    required init?(coder: NSCoder) { fatalError() }

    private func buildUI() {
        // Header
        let title = NSTextField(labelWithString: "Dock 分隔符")
        title.font = .systemFont(ofSize: 18, weight: .semibold)
        let subtitle = NSTextField(labelWithString: "单击样式即可加入 Dock · 6 种原生真缝，宽度从左到右递增")
        subtitle.font = .systemFont(ofSize: 11)
        subtitle.textColor = .secondaryLabelColor

        let header = NSStackView(views: [title, subtitle])
        header.orientation = .vertical
        header.alignment = .leading
        header.spacing = 3
        header.translatesAutoresizingMaskIntoConstraints = false
        addSubview(header)

        // Grid
        gridHost.translatesAutoresizingMaskIntoConstraints = false
        addSubview(gridHost)
        layoutGrid()

        // Settings bar
        segmentPopup.addItems(withTitles: ["1 段", "2 段", "3 段"])
        segmentPopup.selectItem(at: Settings.segmentCount - 1)
        segmentPopup.target = self
        segmentPopup.action = #selector(segmentChanged(_:))

        restartButton.target = self
        restartButton.action = #selector(restartDockTapped(_:))

        let sizeLabel = NSTextField(labelWithString: "大小:")
        let settings = NSStackView(views: [sizeLabel, segmentPopup, restartButton])
        settings.orientation = .horizontal
        settings.spacing = 10
        settings.alignment = .centerY
        settings.translatesAutoresizingMaskIntoConstraints = false
        addSubview(settings)

        let hint = NSTextField(labelWithString: "宽度为「1 段」时估算，调大「大小」会成倍变宽 · 原生空白缝无图标")
        hint.font = .systemFont(ofSize: 10)
        hint.textColor = .tertiaryLabelColor
        hint.translatesAutoresizingMaskIntoConstraints = false
        addSubview(hint)

        // How-to box: move / remove a gap.
        let createLabel = NSTextField(labelWithString: "拖动空隙：在 Dock 拖动空隙到任意位置")
        let deleteLabel = NSTextField(labelWithString: "删除空隙：在 Dock 拖动空隙到桌面移除")
        for l in [createLabel, deleteLabel] {
            l.font = .systemFont(ofSize: 11)
            l.textColor = .labelColor
            l.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        }

        let helpBox = NSStackView(views: [createLabel, deleteLabel])
        helpBox.orientation = .vertical
        helpBox.alignment = .leading
        helpBox.spacing = 5
        helpBox.translatesAutoresizingMaskIntoConstraints = false
        addSubview(helpBox)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: topAnchor, constant: 20),
            header.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            header.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),

            gridHost.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 12),
            gridHost.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            gridHost.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            gridHost.heightAnchor.constraint(equalToConstant: 210),

            settings.topAnchor.constraint(equalTo: gridHost.bottomAnchor, constant: 10),
            settings.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            settings.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),

            hint.topAnchor.constraint(equalTo: settings.bottomAnchor, constant: 8),
            hint.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),

            helpBox.topAnchor.constraint(equalTo: hint.bottomAnchor, constant: 10),
            helpBox.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            helpBox.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            helpBox.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -18),
        ])
    }

    private func layoutGrid() {
        for v in gridHost.subviews { v.removeFromSuperview() }
        let cols = 3
        let rows = (cells.count + cols - 1) / cols
        let cellW = 96, cellH = 98, gap: CGFloat = 14
        for (i, cell) in cells.enumerated() {
            let r = i / cols, c = i % cols
            cell.frame = NSRect(x: CGFloat(c) * (CGFloat(cellW) + gap),
                                y: CGFloat(rows - 1 - r) * (CGFloat(cellH) + gap),
                                width: CGFloat(cellW), height: CGFloat(cellH))
            gridHost.addSubview(cell)
        }
    }

    @objc private func segmentChanged(_ sender: NSPopUpButton) {
        Settings.segmentCount = sender.indexOfSelectedItem + 1
    }

    @objc private func restartDockTapped(_ sender: NSButton) {
        sender.isEnabled = false
        let oldTitle = sender.title
        sender.title = "重启中…"
        // Restart off the main thread so the button can repaint before Dock blinks.
        DispatchQueue.global(qos: .userInitiated).async {
            DockSpacer.restartDock()
            DispatchQueue.main.async {
                sender.title = oldTitle
                sender.isEnabled = true
            }
        }
    }
}
