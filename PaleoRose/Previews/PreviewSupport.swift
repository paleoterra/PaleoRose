//
//  PreviewSupport.swift
//  PaleoRose
//
// MIT License
//
// Copyright (c) 2006 to present Thomas L. Moore.
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

#if compiler(>=6.4)

    import AppKit

    // MARK: - Preview Sample Data

    /// Example data shared by the AppKit and xib previews.
    ///
    /// Nothing here touches disk except `delimitedSampleFileURL()`, which writes a small
    /// text file to the temporary directory.
    @MainActor
    enum PreviewSampleData {

        /// Names of the user tables shown in table pop-ups.
        static let tableNames = ["Orientations", "Measurements", "Samples"]

        /// Names of the columns shown in column pop-ups.
        static let columnNames = ["angle", "strike", "dip", "azimuth"]

        /// Names of the data layers shown in layer pop-ups.
        static let layerNames = ["Joint Strikes", "Fault Strikes", "Dike Azimuths"]

        /// A deterministic bimodal set of azimuths (degrees): one cluster near 40° and one near 130°.
        static let azimuths: [Float] = (0 ..< 120).map { index in
            let center: Double = index.isMultiple(of: 3) ? 130 : 40
            let spread = 22 * sin(Double(index) * 1.7) * cos(Double(index) * 0.35)
            return Float(center + spread)
        }

        /// The azimuths packed as raw `Float` bytes, the format `XRDataSet` stores.
        static var azimuthData: Data {
            azimuths.withUnsafeBufferPointer { Data(buffer: $0) }
        }

        /// Creates an example data set.
        /// - Parameter name: Display name of the data set.
        /// - Returns: A populated data set, or `nil` if the Objective-C initializer fails.
        static func dataSet(named name: String = "Joint Strikes") -> XRDataSet? {
            XRDataSet(
                id: 1,
                name: name,
                tableName: tableNames[0],
                column: columnNames[0],
                predicate: "",
                comments: NSAttributedString(string: "Example data for previews"),
                data: azimuthData
            )
        }

        /// Creates a geometry controller configured with 10° sectors inside a 300 pt square.
        static func geometryController() -> XRGeometryController {
            let controller = XRGeometryController()
            controller.configureIsEqualArea(
                false,
                isPercent: false,
                maxCount: 40,
                maxPercent: 25,
                hollowCore: 0,
                sectorSize: 10,
                startingAngle: 0,
                sectorCount: 36,
                relativeSize: 0.9
            )
            controller.resetGeometry(withBoundsRect: NSRect(x: -150, y: -150, width: 300, height: 300))
            return controller
        }

        /// Everything needed to inspect or draw example layers.
        struct LayerFixture {
            let geometry: XRGeometryController
            let dataSet: XRDataSet?
            let core: XRLayerCore?
            let grid: XRLayerGrid?
            let data: XRLayerData?
            let vector: XRLayerLineArrow?

            /// Layers in drawing order, back to front.
            var drawOrder: [XRLayer] {
                [core, grid, data, vector].compactMap { $0 }
            }
        }

        /// Creates example layers backed by one geometry controller and one data set.
        static func layerFixture() -> LayerFixture {
            let geometry = geometryController()
            let set = dataSet()
            let core = XRLayerCore(geometryController: geometry)
            let grid = XRLayerGrid(geometryController: geometry)
            let data = XRLayerData(geometryController: geometry, with: set)
            let vector = XRLayerLineArrow(geometryController: geometry, with: set)

            // Layers default to black fills, which would hide everything behind them.
            core?.setFill(.textBackgroundColor)
            core?.setStroke(.labelColor)
            grid?.setStroke(.secondaryLabelColor)
            data?.setFill(NSColor.systemBlue.withAlphaComponent(0.45))
            data?.setStroke(.systemBlue)
            vector?.setStroke(.systemRed)

            return LayerFixture(geometry: geometry, dataSet: set, core: core, grid: grid, data: data, vector: vector)
        }

        /// Writes a small comma-delimited file and returns its location.
        static func delimitedSampleFileURL() -> URL {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("PreviewJoints.csv")
            let text = "angle,dip\n" + azimuths.prefix(8).map { "\($0),45" }.joined(separator: "\n")
            try? text.write(to: url, atomically: true, encoding: .utf8)
            return url
        }
    }

    // MARK: - Hosting

    /// A view that keeps non-view owners (window controllers, inspectors) alive for the
    /// lifetime of a preview and displays one of their views at its natural size.
    ///
    /// AppKit objects loaded from a xib often hold their views only weakly. Previews return a bare
    /// `NSView`, so this host retains the owners.
    final class PreviewHostView: NSView {

        private let retainedObjects: [Any]
        private let naturalSize: NSSize

        /// Keeps content anchored at the top-left, like a window's content area.
        override var isFlipped: Bool { true }

        override var intrinsicContentSize: NSSize { naturalSize }

        /// - Parameters:
        ///   - content: The view to display. It is removed from its current superview.
        ///   - retaining: Objects that must stay alive while the preview is visible.
        init(content: NSView, retaining: [Any]) {
            retainedObjects = retaining
            var size = content.frame.size
            if size.width < 1 || size.height < 1 {
                size = content.fittingSize
            }
            if size.width < 1 || size.height < 1 {
                size = NSSize(width: 320, height: 240)
            }
            naturalSize = size
            super.init(frame: NSRect(origin: .zero, size: size))
            content.removeFromSuperview()
            // Fixed size: the canvas may stretch the host, but the content keeps its natural layout.
            content.autoresizingMask = []
            content.frame = NSRect(origin: .zero, size: size)
            addSubview(content)
        }

        @available(*, unavailable)
        required init?(coder _: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }
    }

    @MainActor
    enum PreviewHosting {

        /// Hosts the content view of a window controller's window.
        ///
        /// The content view is detached from the window so it can be displayed in the canvas.
        /// - Parameters:
        ///   - controller: A controller whose window should be shown.
        ///   - retaining: Additional objects to keep alive, such as a document model.
        static func contentView(of controller: NSWindowController, retaining: [Any] = []) -> NSView {
            guard let window = controller.window else {
                return failure("No window for \(type(of: controller))")
            }
            return contentView(of: window, retaining: [controller] + retaining)
        }

        /// Hosts the content view of a window.
        static func contentView(of window: NSWindow, retaining: [Any] = []) -> NSView {
            guard let content = window.contentView else {
                return failure("Window has no content view")
            }
            window.contentView = NSView()
            reloadTables(in: content)
            return PreviewHostView(content: content, retaining: [window] + retaining)
        }

        /// Hosts the content view of a window that is owned by a non-`NSWindowController` object.
        /// - Parameters:
        ///   - window: The window, or `nil` if the owner failed to load it.
        ///   - owner: The object owning the window and its outlets.
        static func contentView(of window: NSWindow?, owner: Any?) -> NSView {
            guard let window else {
                return failure("Owner returned no window")
            }
            return contentView(of: window, retaining: [owner as Any])
        }

        /// Hosts a view owned by a non-window object such as an inspector.
        static func host(_ view: NSView?, retaining: [Any]) -> NSView {
            guard let view else {
                return failure("Owner returned no view")
            }
            reloadTables(in: view)
            return PreviewHostView(content: view, retaining: retaining)
        }

        /// Reloads every table view so data set after the xib loaded becomes visible.
        static func reloadTables(in view: NSView) {
            if let table = view as? NSTableView {
                table.reloadData()
            }
            for subview in view.subviews {
                reloadTables(in: subview)
            }
        }

        private static func failure(_ message: String) -> NSView {
            let label = NSTextField(wrappingLabelWithString: message)
            label.frame = NSRect(x: 0, y: 0, width: 320, height: 60)
            return label
        }
    }

    // MARK: - Rose View Drawing

    /// Stands in for `LayersTableController` as the `roseTableController` of an `XRoseView`,
    /// drawing a fixed list of layers.
    final class PreviewLayerDrawer: NSObject {

        private let layers: [XRLayer]

        init(layers: [XRLayer]) {
            self.layers = layers
        }

        /// Called by `XRoseView.drawRect(_:)`.
        @objc func drawRect(_ rect: NSRect) {
            for layer in layers {
                layer.draw(rect)
            }
        }
    }

    /// An `XRoseView` that also owns the objects it only references weakly.
    final class PreviewRoseView: XRoseView {
        var retainedObjects: [Any] = []
    }

#endif
