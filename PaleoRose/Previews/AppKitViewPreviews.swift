//
//  AppKitViewPreviews.swift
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

    // MARK: - XRoseView

    /// Builds a rose view that draws example layers (grid, core, petals and a mean vector).
    @MainActor
    private func makeRoseView(includeData: Bool) -> NSView {
        let fixture = PreviewSampleData.layerFixture()
        let layers = includeData ? fixture.drawOrder : [fixture.core, fixture.grid].compactMap { $0 }
        let drawer = PreviewLayerDrawer(layers: layers)

        let view = PreviewRoseView(frame: NSRect(x: 0, y: 0, width: 360, height: 360))
        // XRoseView holds both controllers weakly, so the view keeps them alive.
        view.retainedObjects = [fixture.geometry, drawer] + layers
        view.rosePlotController = fixture.geometry
        view.roseTableController = drawer
        // Centers the coordinate system (origin at the view center) and sizes the geometry.
        view.computeDrawingFrames()
        return PreviewHostView(content: view, retaining: [view])
    }

    @available(macOS 14.0, *)
    #Preview("Rose View - Grid and Core", traits: .sizeThatFitsLayout) {
        makeRoseView(includeData: false)
    }

    @available(macOS 14.0, *)
    #Preview("Rose View - With Data", traits: .sizeThatFitsLayout) {
        makeRoseView(includeData: true)
    }

    // MARK: - Dataset Creation Sheet

    @MainActor
    private func makeDatasetCreationSheetView(populated: Bool) -> NSView {
        let view = DatasetCreationSheetView(frame: NSRect(x: 0, y: 0, width: 460, height: 180))
        view.setLayerNamePlaceholder("Joint Strikes")
        if populated {
            view.setAvailableTables(PreviewSampleData.tableNames)
            view.setAvailableColumns(PreviewSampleData.columnNames)
        }
        return view
    }

    @available(macOS 14.0, *)
    #Preview("Dataset Creation Sheet View (AppKit)", traits: .sizeThatFitsLayout) {
        makeDatasetCreationSheetView(populated: true)
    }

    @available(macOS 14.0, *)
    #Preview("Dataset Creation Sheet View (AppKit) - Empty", traits: .sizeThatFitsLayout) {
        makeDatasetCreationSheetView(populated: false)
    }

    // MARK: - Save Panel Accessories

    @available(macOS 14.0, *)
    #Preview("Export Graphic Accessory", traits: .sizeThatFitsLayout) {
        let accessory = XRExportGraphicAccessory.exportGraphicAccessoryView() as? NSView
        return accessory ?? NSView()
    }

    @available(macOS 14.0, *)
    #Preview("Encoding Accessory", traits: .sizeThatFitsLayout) {
        let accessory = XREncodingAccessoryView(frame: NSRect(x: 0, y: 0, width: 300, height: 40))
        accessory.setEncodingList()
        return accessory
    }

#endif
