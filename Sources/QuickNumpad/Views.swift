import AppKit
import CoreGraphics
import NumpadCore
import SwiftUI

// Select the SwiftUI property wrapper on SDKs that also declare a State macro.
typealias ViewState<Value> = SwiftUI.State<Value>

struct PadView: View {
  @ObservedObject var model: AppModel
  var select: ((Output) -> Void)?
  var selected: Output?
  private let rows: [[Output]] = [
    [.seven, .eight, .nine], [.four, .five, .six], [.one, .two, .three], [.zero, .decimal, .enter],
  ]
  var body: some View {
    VStack(spacing: 4) {
      ForEach(rows, id: \.self) { row in
        HStack(spacing: 4) {
          ForEach(row) { output in
            let lit = model.flash == output || selected == output
            let cap = HStack(alignment: .firstTextBaseline, spacing: 2) {
              Text(output.rawValue).font(.system(size: 19, weight: .semibold, design: .rounded))
              Spacer(minLength: 0)
              Text(model.profile.keyLabel(output)).font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
            }.padding(.horizontal, 8).frame(width: 71, height: 34)
              .background(
                lit ? Color.accentColor.opacity(0.35) : Color.primary.opacity(0.06),
                in: RoundedRectangle(cornerRadius: 6))
            if let select {
              Button {
                select(output)
              } label: {
                cap
              }.buttonStyle(.plain).accessibilityLabel(
                "设置 \(output.rawValue)，当前为\(model.profile.keyLabel(output))")
            } else {
              cap
            }
          }
        }
      }
    }
  }
}
struct LockBanner: View {
  @ObservedObject var model: AppModel
  var body: some View {
    Label(model.blocked ? "该键未绑定 · 按 Esc 恢复打字" : "数字模式已锁定 · 按 Esc 退出", systemImage: "lock.fill")
      .padding(12)
  }
}
struct MenuView: View {
  @ObservedObject var model: AppModel
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text("QuickNumpad").font(.headline)
        Spacer()
        Toggle("启用", isOn: $model.profile.enabled).toggleStyle(.switch).labelsHidden()
          .accessibilityLabel("启用数字层")
      }
      Text(model.status).font(.callout).foregroundStyle(.secondary)
      if !model.trusted || (model.profile.enabled && !model.listening) {
        Button("打开权限设置…", action: model.permissions)
      }
      Divider()
      PadView(model: model).frame(maxWidth: .infinity)
      Divider()
      Button(model.mode == .locked ? "退出锁定" : "锁定数字模式", action: model.toggleLock).disabled(
        !model.profile.lockEnabled || !model.pauseReason.isEmpty)
      HStack {
        Button("设置…") { model.showSettings?() }.keyboardShortcut(",")
        Button("使用引导") { model.showGuide?() }
        Spacer()
        Button("退出") { NSApp.terminate(nil) }.keyboardShortcut("q")
      }
    }.padding(16).frame(width: 272)
  }
}

struct GuideView: View {
  @ObservedObject var model: AppModel
  let done: () -> Void
  @ViewState private var step = 0
  @ViewState private var sample = ""
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack {
        Label("QuickNumpad", systemImage: "square.grid.3x3.fill").foregroundStyle(.secondary)
        Spacer()
        Text("\(step + 1) / 3").foregroundStyle(.secondary)
      }
      Text(["按住一个键，输入一串数字", "允许 QuickNumpad 使用键盘", "选好中心键，试打一组数字"][step]).font(.title.bold())
      switch step {
      case 0:
        Text("按住\(model.profile.trigger.rawValue) 时，键帽左侧的数字会代替右侧的字母。松开就能继续打字。")
        PadView(model: model).frame(maxWidth: .infinity)
      case 1:
        Text("在「系统设置 → 隐私与安全性 → 辅助功能」中允许 QuickNumpad，以便在其他应用中输入数字。按键仅在本机处理。")
        Label(
          model.listening ? "键盘服务已就绪" : model.status,
          systemImage: model.listening ? "checkmark.circle.fill" : "keyboard")
        Button("打开系统设置…", action: model.permissions)
      default:
        Presets(model: model)
        Text(
          "按住\(model.profile.trigger.rawValue)，依次按 \([Output.four,.five,.six].map { model.profile.keyLabel($0) }.joined(separator: "、")) 输入 456，再松开试打字母。"
        )
        TextField("在这里试打", text: $sample).textFieldStyle(.roundedBorder)
        if !model.pauseReason.isEmpty { Text(model.status).foregroundStyle(.secondary) }
      }
      Spacer()
      Divider()
      HStack {
        if step > 0 { Button("上一步") { step -= 1 } }
        Spacer()
        Button(step == 2 ? "开始使用" : "下一步") { if step == 2 { done() } else { step += 1 } }
          .buttonStyle(.borderedProminent).disabled(step == 1 && !model.listening)
      }
    }.padding(24).frame(width: 465, height: 370)
  }
}
struct Presets: View {
  @ObservedObject var model: AppModel
  var body: some View {
    HStack {
      Text("中心键")
      ForEach(Preset.allCases, id: \.self) { preset in
        Button(preset == .d ? "D · 左手" : preset.rawValue) { model.profile.select(preset) }
          .buttonStyle(.bordered).tint(model.profile.preset == preset ? .accentColor : .secondary)
          .accessibilityAddTraits(model.profile.preset == preset ? .isSelected : [])
      }
      if model.profile.preset == nil { Text("自定义").foregroundStyle(.secondary) }
    }
  }
}
