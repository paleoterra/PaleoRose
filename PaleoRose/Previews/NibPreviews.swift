//
//  NibPreviews.swift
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
    import CodableSQLiteNonThread

    // MARK: - Document Window (XRoseDocument.xib)

    /// Loads the real document window with an in-memory document model.
    ///
    /// The window creates its own grid layer on load; a core layer is added here.
    @MainActor
    private func makeDocumentWindow() -> NSView {
        guard let model = try? DocumentModel(
            inMemoryStore: InMemoryStore(interface: SQLiteInterface()),
            undoManager: nil
        ) else {
            return PreviewHosting.host(nil, retaining: [])
        }
        let controller = XRoseWindowController(windowNibName: "XRoseDocument")
        // `documentModel` is weak, so the host retains the model.
        controller.documentModel = model
        model.createCoreLayer(name: "Core")
        return PreviewHosting.contentView(of: controller, retaining: [model])
    }

    @available(macOS 14.0, *)
    #Preview("Document Window (XRoseDocument.xib)", traits: .sizeThatFitsLayout) {
        makeDocumentWindow()
    }

    // MARK: - Sheets and Panels

    @MainActor
    private func makeAppendDialog() -> NSView {
        let controller = XRAppendDialogController()
        let sets = PreviewSampleData.layerNames.compactMap { PreviewSampleData.dataSet(named: $0) }
        // Must be set before the window loads; the pop-up is filled in awakeFromNib.
        controller.dataSetArray(sets)
        return PreviewHosting.contentView(of: controller)
    }

    @MainActor
    private func makeFStatisticSheet(layerNames: [String]) -> NSView {
        let controller = FStatisticController()
        controller.setLayerNames(layerNames)
        return PreviewHosting.contentView(of: controller)
    }

    @MainActor
    private func makeVectorStatisticPanel() -> NSView {
        guard let controller = XRVStatCreatePanelController(array: PreviewSampleData.layerNames) else {
            return PreviewHosting.host(nil, retaining: [])
        }
        return PreviewHosting.contentView(of: controller)
    }

    @available(macOS 14.0, *)
    #Preview("Append Dialog (AppendDialog.xib)", traits: .sizeThatFitsLayout) {
        makeAppendDialog()
    }

    @available(macOS 14.0, *)
    #Preview("F Statistic Sheet (FStatisticSheet.xib)", traits: .sizeThatFitsLayout) {
        makeFStatisticSheet(layerNames: PreviewSampleData.layerNames)
    }

    @available(macOS 14.0, *)
    #Preview("F Statistic Sheet - No Data", traits: .sizeThatFitsLayout) {
        makeFStatisticSheet(layerNames: [])
    }

    @available(macOS 14.0, *)
    #Preview("Vector Statistic Panel (XRVStatPanel.xib)", traits: .sizeThatFitsLayout) {
        makeVectorStatisticPanel()
    }

    // MARK: - Table Importing

    @MainActor
    private func makeDelimiterSheet() -> NSView {
        let path = PreviewSampleData.delimitedSampleFileURL().path
        guard let controller = XRTableImporterDelimiterController(path: path) else {
            return PreviewHosting.host(nil, retaining: [])
        }
        return PreviewHosting.contentView(of: controller.window(), owner: controller)
    }

    @MainActor
    private func makeXRoseImporterSheet() -> NSView {
        let controller = XRTableImporterXRose()
        controller.setTableNames(PreviewSampleData.tableNames)
        return PreviewHosting.contentView(of: controller.window(), owner: controller)
    }

    @available(macOS 14.0, *)
    #Preview("Delimiter Sheet (XRTableInitialTextController.xib)", traits: .sizeThatFitsLayout) {
        makeDelimiterSheet()
    }

    @available(macOS 14.0, *)
    #Preview("XRose Importer Sheet (XRTableImporterXRoseSheet.xib)", traits: .sizeThatFitsLayout) {
        makeXRoseImporterSheet()
    }

    // MARK: - Property Inspector

    @MainActor
    private func makePropertyInspectorWindow() -> NSView {
        let fixture = PreviewSampleData.layerFixture()
        let inspector: XRPropertyInspector = XRPropertyInspector()
        inspector.displayInfo(for: fixture.data)
        return PreviewHosting.contentView(of: inspector, retaining: [fixture.geometry])
    }

    @available(macOS 14.0, *)
    #Preview("Property Inspector Window (XRPropertyInspector.xib)", traits: .sizeThatFitsLayout) {
        makePropertyInspectorWindow()
    }

    // MARK: - Inspector Content Views

    @MainActor
    private func makeEmptyInspector() -> NSView {
        let inspector = XREmptyInspectorController()
        return PreviewHosting.host(inspector.contentView(), retaining: [inspector])
    }

    @MainActor
    private func makeGeometryInspector() -> NSView {
        let fixture = PreviewSampleData.layerFixture()
        let inspector = XRGeometryInspector()
        inspector.setInspectedObject(fixture.geometry)
        return PreviewHosting.host(inspector.contentView(), retaining: [inspector, fixture.geometry])
    }

    @MainActor
    private func makeCoreInspector() -> NSView {
        let fixture = PreviewSampleData.layerFixture()
        let inspector = XRCoreInspector()
        inspector.setInspectedObject(fixture.core)
        return PreviewHosting.host(inspector.contentView(), retaining: [inspector, fixture.geometry])
    }

    @MainActor
    private func makeGridInspector() -> NSView {
        let fixture = PreviewSampleData.layerFixture()
        let inspector = XRGridInspector()
        inspector.setInspectedObject(fixture.grid)
        return PreviewHosting.host(inspector.contentView(), retaining: [inspector, fixture.geometry])
    }

    @MainActor
    private func makeDataInspector() -> NSView {
        let fixture = PreviewSampleData.layerFixture()
        let inspector = XRDataInspector()
        inspector.setInspectedObject(fixture.data)
        return PreviewHosting.host(inspector.contentView(), retaining: [inspector, fixture.geometry, fixture])
    }

    @MainActor
    private func makeVectorInspector() -> NSView {
        let fixture = PreviewSampleData.layerFixture()
        let inspector = XRVectorInspector()
        inspector.setInspectedObject(fixture.vector)
        return PreviewHosting.host(inspector.contentView(), retaining: [inspector, fixture.geometry, fixture])
    }

    @available(macOS 14.0, *)
    #Preview("Empty Inspector (XREmptyInspector.xib)", traits: .sizeThatFitsLayout) {
        makeEmptyInspector()
    }

    @available(macOS 14.0, *)
    #Preview("Geometry Inspector (XRGeometryInspector.xib)", traits: .sizeThatFitsLayout) {
        makeGeometryInspector()
    }

    @available(macOS 14.0, *)
    #Preview("Core Inspector (XRLayerCore.xib)", traits: .sizeThatFitsLayout) {
        makeCoreInspector()
    }

    @available(macOS 14.0, *)
    #Preview("Grid Inspector (XRGridInspector.xib)", traits: .sizeThatFitsLayout) {
        makeGridInspector()
    }

    @available(macOS 14.0, *)
    #Preview("Data Inspector (XRDataInspector.xib)", traits: .sizeThatFitsLayout) {
        makeDataInspector()
    }

    @available(macOS 14.0, *)
    #Preview("Vector Inspector (XRVectorInspector.xib)", traits: .sizeThatFitsLayout) {
        makeVectorInspector()
    }

#endif
