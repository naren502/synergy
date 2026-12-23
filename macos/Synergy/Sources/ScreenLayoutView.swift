import SwiftUI

struct ScreenLayoutView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Screen layout")
                        .font(.title2.weight(.semibold))
                    Text("Drag computers so their edges touch where the pointer should cross. Resize a computer to match how the screens meet.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Toggle("Discoverable", isOn: $model.settings.discoverable)
                    .toggleStyle(.switch)
                    .onChange(of: model.settings.discoverable) { _, _ in model.save() }
            }

            if model.settings.primaryID == nil || model.localComputer?.id != model.settings.primaryID && model.settings.role == .primary {
                EmptyView()
            }

            if model.settings.role != .primary || model.settings.primaryID != model.localComputer?.id {
                HStack {
                    Text("Share this computer's keyboard and mouse with the others?")
                    Spacer()
                    Button("Make this primary") {
                        if let id = model.localComputer?.id {
                            model.makePrimary(id)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(10)
                .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
            }

            ScrollView([.horizontal, .vertical]) {
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(nsColor: .underPageBackgroundColor))
                        .frame(width: canvasSize.width, height: canvasSize.height)
                    ForEach(model.settings.computers) { computer in
                        ComputerCard(model: model, computer: computer)
                            .offset(x: computer.x, y: computer.y)
                    }
                }
                .frame(width: canvasSize.width, height: canvasSize.height, alignment: .topLeading)
            }
            .frame(minHeight: 420)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .padding(20)
    }

    private var canvasSize: CGSize {
        let maxX = model.settings.computers.map { $0.x + $0.width }.max() ?? 640
        let maxY = model.settings.computers.map { $0.y + $0.height }.max() ?? 420
        return CGSize(width: max(720, maxX + 40), height: max(420, maxY + 40))
    }
}

private struct ComputerCard: View {
    @ObservedObject var model: AppModel
    let computer: Computer
    @State private var dragStart: CGPoint?

    var isPrimary: Bool { model.settings.primaryID == computer.id }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(computer.name)
                    .font(.headline)
                Spacer()
                Menu {
                    if !isPrimary {
                        Button("Make this primary") { model.makePrimary(computer.id) }
                    }
                    if !computer.isLocal {
                        Button("Remove computer", role: .destructive) { model.removeComputer(computer.id) }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .menuStyle(.borderlessButton)
                .frame(width: 24)
            }
            Text(computer.isLocal ? "This Mac" : (computer.address.isEmpty ? "No address yet" : computer.address))
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(spacing: 8) {
                Label(isPrimary ? "Controls the keyboard and mouse" : "Follows the primary computer", systemImage: isPrimary ? "computermouse.fill" : "link")
                    .font(.caption)
                Spacer()
            }
            Spacer()
            HStack {
                Spacer()
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .foregroundStyle(.secondary)
                    .gesture(
                        DragGesture()
                            .onChanged { value in
                                model.resizeComputer(
                                    computer.id,
                                    width: computer.width + value.translation.width,
                                    height: computer.height + value.translation.height
                                )
                            }
                            .onEnded { _ in model.save() }
                    )
            }
        }
        .padding(12)
        .frame(width: computer.width, height: computer.height, alignment: .topLeading)
        .background(isPrimary ? Color.accentColor.opacity(0.16) : Color(nsColor: .controlBackgroundColor))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(isPrimary ? Color.accentColor : Color.secondary.opacity(0.35), lineWidth: isPrimary ? 2 : 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .gesture(
            DragGesture()
                .onChanged { value in
                    if dragStart == nil {
                        dragStart = CGPoint(x: computer.x, y: computer.y)
                    }
                    if let start = dragStart {
                        model.moveComputer(
                            computer.id,
                            to: CGPoint(x: start.x + value.translation.width, y: start.y + value.translation.height)
                        )
                    }
                }
                .onEnded { _ in
                    dragStart = nil
                    model.snapComputer(computer.id)
                }
        )
    }
}
