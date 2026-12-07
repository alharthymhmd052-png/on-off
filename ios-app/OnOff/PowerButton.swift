import SwiftUI

struct PowerButton: View {
    let isOn: Bool
    let busy: Bool
    let action: () -> Void

    @State private var pulse = false
    @State private var pressed = false

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: isOn
                                ? [Color.cyan.opacity(0.35), .clear]
                                : [Color.red.opacity(0.25), .clear],
                            center: .center, startRadius: 80, endRadius: 220
                        )
                    )
                    .frame(width: 440, height: 440)
                    .scaleEffect(pulse ? 1.1 : 1.0)
                    .opacity(pulse ? 0.7 : 1.0)
                    .animation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true), value: pulse)

                Circle()
                    .stroke(
                        AngularGradient(
                            colors: isOn
                                ? [.cyan, .blue, .cyan.opacity(0.4), .cyan]
                                : [.red, .orange, .red.opacity(0.4), .red],
                            center: .center
                        ),
                        lineWidth: 4
                    )
                    .frame(width: 240, height: 240)
                    .blur(radius: 1)

                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(white: 0.14),
                                Color(white: 0.06)
                            ],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 220, height: 220)
                    .overlay(
                        Circle()
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )
                    .shadow(color: isOn ? .cyan.opacity(0.6) : .red.opacity(0.5), radius: 30)

                if busy {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .scaleEffect(1.8)
                        .tint(isOn ? .cyan : .red)
                } else {
                    Image(systemName: "power")
                        .font(.system(size: 92, weight: .light))
                        .foregroundStyle(
                            LinearGradient(
                                colors: isOn
                                    ? [.white, .cyan]
                                    : [.white, .red.opacity(0.8)],
                                startPoint: .top, endPoint: .bottom
                            )
                        )
                        .shadow(color: isOn ? .cyan : .red, radius: 12)
                }
            }
            .scaleEffect(pressed ? 0.95 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: pressed)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in pressed = true }
                .onEnded { _ in pressed = false }
        )
        .onAppear { pulse = true }
    }
}
