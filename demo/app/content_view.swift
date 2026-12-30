import SwiftUI
import UIKit

struct ContentView: View {
    private enum Phase: Int {
        case idle = 0
        case kaslr = 1
        case exploit = 2
        case find = 3
        case remote = 4
        case done = 5
        case failed = 6
        case remote2 = 7
        case remote3 = 8
    }

    @State private var phase: Phase = .idle
    @State private var menuIsVisible = false

    // Independent positions: dragging the button does not move the menu.
    @State private var buttonPosition = CGPoint(x: 70, y: 180)
    @State private var menuPosition = CGPoint(x: 175, y: 290)
    @State private var buttonDragOffset = CGSize.zero
    @State private var menuDragOffset = CGSize.zero

    private var title: String {
        switch phase {
        case .idle: return "do it"
        case .failed: return "failed — reboot and try again"
        case .kaslr: return "defeating kASLR..."
        case .exploit: return "running exploit..."
        case .find: return "finding SpringBoard..."
        case .remote: return "remotecalling... (1/3)"
        case .remote2: return "remotecalling... (2/3)"
        case .remote3: return "remotecalling... (3/3)"
        case .done: return "done!"
        }
    }

    private var isEnabled: Bool {
        phase == .idle || phase == .done || phase == .failed
    }

    private var isBlue: Bool {
        phase == .idle || phase == .done
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .topLeading) {
                Color.clear

                // Floating menu. It has its own drag gesture and position.
                if menuIsVisible {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Demo menu")
                                .font(.headline)
                            Spacer()
                            Button {
                                menuIsVisible = false
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(.secondary)
                                    .padding(6)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }

                        Divider()

                        Button(action: run) {
                            HStack(spacing: 10) {
                                Image(systemName: "play.fill")
                                Text(title)
                                Spacer(minLength: 0)
                            }
                            .foregroundColor(isBlue ? .blue : .primary)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(!isEnabled)
                    }
                    .padding(16)
                    .frame(width: 230)
                    .background(.regularMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .overlay {
                        RoundedRectangle(cornerRadius: 18)
                            .stroke(Color.primary.opacity(0.10), lineWidth: 1)
                    }
                    .shadow(color: .black.opacity(0.18), radius: 14, y: 5)
                    .position(menuPosition)
                    .gesture(
                        DragGesture()
                            .onChanged { value in
                                let dx = value.translation.width - menuDragOffset.width
                                let dy = value.translation.height - menuDragOffset.height
                                menuPosition.x += dx
                                menuPosition.y += dy
                                menuDragOffset = value.translation
                            }
                            .onEnded { _ in
                                menuDragOffset = .zero
                            }
                    )
                }

                // Floating toggle button. Drag it to move; tap to show/hide.
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 58, height: 58)
                    .background(Color.accentColor)
                    .clipShape(Circle())
                    .shadow(color: .black.opacity(0.22), radius: 10, y: 4)
                    .contentShape(Circle())
                    .position(buttonPosition)
                    .onTapGesture {
                        menuIsVisible.toggle()
                    }
                    .gesture(
                        DragGesture()
                            .onChanged { value in
                                let dx = value.translation.width - buttonDragOffset.width
                                let dy = value.translation.height - buttonDragOffset.height
                                buttonPosition.x += dx
                                buttonPosition.y += dy
                                buttonDragOffset = value.translation
                            }
                            .onEnded { _ in
                                buttonDragOffset = .zero
                            }
                    )
            }
            .onAppear {
                // Place the controls in a usable spot on the current screen.
                if buttonPosition == CGPoint(x: 70, y: 180) {
                    buttonPosition = CGPoint(x: 48, y: min(180, geometry.size.height - 70))
                }
                if menuPosition == CGPoint(x: 175, y: 290) {
                    menuPosition = CGPoint(x: geometry.size.width / 2,
                                           y: min(290, geometry.size.height - 130))
                }

                if CommandLine.arguments.contains("--krw-self-test") {
                    phase = .kaslr
                    UIApplication.shared.isIdleTimerDisabled = true
                    KRWSelfTestRun { passed in
                        DispatchQueue.main.async {
                            UIApplication.shared.isIdleTimerDisabled = false
                            phase = passed ? .done : .failed
                            exit(passed ? 0 : 1)
                        }
                    }
                    return
                }
                if CommandLine.arguments.contains("--rc-getpid-only") {
                    phase = .kaslr
                    UIApplication.shared.isIdleTimerDisabled = true
                    RCGetPIDSelfTestRun { passed in
                        DispatchQueue.main.async {
                            UIApplication.shared.isIdleTimerDisabled = false
                            phase = passed ? .done : .failed
                            exit(passed ? 0 : 1)
                        }
                    }
                    return
                }
                if CommandLine.arguments.contains("--auto-run") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        run()
                    }
                }
            }
        }
        .navigationTitle("Demo")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func run() {
        guard isEnabled else { return }
        phase = .kaslr
        UIApplication.shared.isIdleTimerDisabled = true
        RemoteCallRun { newPhase in
            DispatchQueue.main.async {
                if let mapped = Phase(rawValue: Int(newPhase.rawValue)) {
                    phase = mapped
                    if mapped == .failed {
                        UIApplication.shared.isIdleTimerDisabled = false
                    } else if mapped == .done {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                            UIApplication.shared.perform(NSSelectorFromString("suspend"))
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                exit(0)
                            }
                        }
                    }
                }
            }
        }
    }
}
