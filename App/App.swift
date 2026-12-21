import SwiftUI
import ActivityKit
import LocalAuthentication

@main struct RecuerdosApp: App {
    var body: some Scene { WindowGroup { Root().preferredColorScheme(.dark) } }
}

struct Root: View {
    @Environment(\.scenePhase) private var phase
    @StateObject private var cam = Camera()
    @AppStorage("faceID") private var faceID = true
    @AppStorage("island") private var island = true
    @AppStorage("flash") private var flash = false
    @AppStorage("day") private var day = ""
    @AppStorage("count") private var count = 0
    @State private var unlocked = false
    @State private var zoom = 1.0
    @State private var text = ""
    @State private var settings = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if unlocked || !faceID { camera } else {
                Button("Desbloquear", systemImage: "faceid", action: unlock).buttonStyle(.glassProminent).controlSize(.large)
            }
            if phase != .active { Rectangle().fill(.ultraThickMaterial).ignoresSafeArea() }
        }
        .onAppear { cam.onSaved = { refreshDay(); count += 1; activity() }; if faceID { unlock() } }
        .onChange(of: phase) { _, p in
            if p == .background { unlocked = false; cam.stop() }
            if p == .active { refreshDay(); activity(); if unlocked || !faceID { cam.start() } }
        }
        .onChange(of: island) { activity() }
    }

    var camera: some View {
        ZStack {
            Preview(session: cam.session).ignoresSafeArea()
            VStack(spacing: 16) {
                HStack {
                    icon(flash ? "bolt.fill" : "bolt.slash") { flash.toggle() }
                    Spacer()
                    icon("gearshape") { settings = true }
                }
                Spacer()
                if !cam.message.isEmpty { Text(cam.message).padding(12).glassEffect() }
                TextField("Añade un texto…", text: $text)
                    .multilineTextAlignment(.center).submitLabel(.done).padding(14).glassEffect(.regular.interactive())
                Slider(value: $zoom, in: 1...6) { Text("Zoom") }
                    .onChange(of: zoom) { _, z in cam.zoom(z) }
                    .padding(.horizontal, 18).padding(.vertical, 8).glassEffect()
                HStack {
                    icon("photo.on.rectangle") { UIApplication.shared.open(URL(string: "photos-redirect://")!) }
                    Spacer()
                    Button { cam.shoot(flash: flash, text: text); text = ""; UIImpactFeedbackGenerator(style: .heavy).impactOccurred() } label: {
                        Circle().fill(.white).frame(width: 66, height: 66)
                    }.buttonStyle(.glass).buttonBorderShape(.circle)
                    Spacer()
                    icon("arrow.triangle.2.circlepath.camera") { zoom = 1; cam.flip() }
                }
            }.padding(20)
        }
        .onAppear { cam.start() }
        .sheet(isPresented: $settings) {
            Form {
                Toggle("Bloquear con Face ID", isOn: $faceID)
                Toggle("Isla Dinámica", isOn: $island)
                Toggle("Flash", isOn: $flash)
            }.presentationDetents([.medium])
        }
    }

    func icon(_ name: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: name).font(.title2).frame(width: 36, height: 36) }
            .buttonStyle(.glass).buttonBorderShape(.circle)
    }
    func unlock() {
        LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Abrir tus recuerdos") { ok, _ in
            DispatchQueue.main.async { unlocked = ok }
        }
    }
    func refreshDay() {
        let today = Date.now.formatted(date: .numeric, time: .omitted)
        if day != today { day = today; count = 0 }
    }
    func activity() {
        let content = ActivityContent(state: MemoryAttributes.ContentState(count: count), staleDate: nil)
        Task {
            if !island {
                for a in Activity<MemoryAttributes>.activities { await a.end(nil, dismissalPolicy: .immediate) }
            } else if let a = Activity<MemoryAttributes>.activities.first(where: { $0.activityState == .active }) {
                await a.update(content)
            } else {
                _ = try? Activity.request(attributes: MemoryAttributes(), content: content)
            }
        }
    }
}
