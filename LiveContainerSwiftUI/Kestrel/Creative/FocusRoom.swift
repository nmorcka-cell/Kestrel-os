// Modified for Kestrel OS on 2026-12-31. SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// Share one clock with the Toolbox and Kestrel Island. Closing a window
/// should not cancel a running session or create a second countdown.
@available(iOS 26.0, *)
struct KFocusRoom: View {
    @ObservedObject private var timers = KTimers.shared
    @AppStorage("tool.focus.work") private var work = 25
    @AppStorage("tool.focus.break") private var rest = 5
    @AppStorage("tool.focus.done") private var done = 0
    @AppStorage("kestrel.focus.task") private var task = ""
    private var active: Bool { timers.focusEnds != nil }
    private var paused: Bool { timers.focusPaused != nil }
    private var accent: Color { timers.onBreak ? .teal : .orange }

    private func clock(at date: Date, diameter: CGFloat) -> some View {
        let left = max(0, timers.focusLeft(at: date))
        let seconds = Int(ceil(left))
        let progress = min(1, left / max(timers.focusLength, 1))
        return ZStack {
            Circle().stroke(accent.opacity(0.16), lineWidth: 13)
            Circle().trim(from: 0, to: progress)
                .stroke(AngularGradient(colors: [accent.opacity(0.6), accent, accent], center: .center),
                        style: StrokeStyle(lineWidth: 13, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 6) {
                Label(timers.onBreak ? "Break" : "Focus", systemImage: timers.onBreak ? "leaf.fill" : "scope")
                    .font(.headline)
                Text(String(format: "%02d:%02d", seconds / 60, seconds % 60))
                    .font(.system(size: diameter * 0.21, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: true))
                Text(active ? "In progress" : (paused ? "Paused" : "Ready"))
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(width: diameter, height: diameter)
        .padding(9)
        .accessibilityElement(children: .combine)
    }

    private func dial(_ diameter: CGFloat) -> some View {
        VStack(spacing: 20) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                clock(at: context.date, diameter: diameter)
            }
            HStack(spacing: 12) {
                Button { timers.resetFocus() } label: {
                    Image(systemName: "arrow.counterclockwise").frame(width: 24, height: 30)
                }.buttonStyle(.bordered).accessibilityLabel("Reset timer")
                Button { timers.toggleFocus() } label: {
                    Label(active ? "Pause" : (paused ? "Resume" : "Start"),
                          systemImage: active ? "pause.fill" : "play.fill")
                        .fontWeight(.semibold).frame(minWidth: 92, minHeight: 30)
                }.buttonStyle(.borderedProminent)
                Button { timers.skipFocus() } label: {
                    Image(systemName: "forward.end.fill").frame(width: 24, height: 30)
                }.buttonStyle(.bordered).accessibilityLabel("Skip to next phase")
            }.tint(accent)
        }
    }

    private var session: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Session").font(.title3.bold())
            TextField("What are you working on?", text: $task).textFieldStyle(.roundedBorder)
            HStack(spacing: 8) {
                ForEach([15, 25, 45], id: \.self) { minutes in
                    Button {
                        work = minutes
                        rest = minutes == 45 ? 10 : 5
                    } label: {
                        Text("\(minutes) min").font(.subheadline.weight(.medium)).frame(maxWidth: .infinity, minHeight: 26)
                    }.buttonStyle(.bordered)
                }
            }.disabled(active || paused)
            Stepper("Focus · \(work) min", value: $work, in: 5...90, step: 5)
                .disabled(active || paused)
            Stepper("Break · \(rest) min", value: $rest, in: 1...30)
                .disabled(active || paused)
            Divider()
            LabeledContent("Sessions finished", value: String(done))
            Text("Breaks start automatically. Reset to change the times.")
                .foregroundStyle(.secondary).font(.footnote)
        }
        .kCard()
        .frame(maxWidth: 400)
    }

    var body: some View {
        GeometryReader { space in
            ScrollView {
                Group {
                    if space.size.width >= 720 {
                        HStack(spacing: 36) { dial(min(300, space.size.width * 0.37)); session }
                    } else {
                        VStack(spacing: 24) { dial(min(265, space.size.width * 0.65)); session }
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, minHeight: space.size.height)
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }
}
