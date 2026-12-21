import WidgetKit
import SwiftUI
import ActivityKit

@main struct RecuerdosWidgets: WidgetBundle {
    var body: some Widget { Island() }
}
struct Island: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: MemoryAttributes.self) { c in
            Label("Recuerdos de hoy: \(c.state.count)", systemImage: "camera.fill").padding()
        } dynamicIsland: { c in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Image(systemName: "camera.aperture").font(.largeTitle) }
                DynamicIslandExpandedRegion(.trailing) { Text("\(c.state.count)").font(.largeTitle.bold()) }
                DynamicIslandExpandedRegion(.bottom) { Text("Toca para capturar un recuerdo") }
            } compactLeading: { Image(systemName: "camera.fill").foregroundStyle(.yellow) }
              compactTrailing: { Text("\(c.state.count)") }
              minimal: { Image(systemName: "camera.fill") }
        }
    }
}
