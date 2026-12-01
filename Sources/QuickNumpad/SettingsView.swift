import AppKit
import NumpadCore
import SwiftUI

private struct Conflict: Identifiable {
  let id = UUID()
  let old: Output
  let new: Output
  let code: UInt16
}
struct SettingsView: View {
  @ObservedObject var model: AppModel
  @ViewState private var tab = 0
  @ViewState private var target: Output? = nil
  @ViewState private var hint = ""
  @ViewState private var conflict: Conflict? = nil
  @ViewState private var exclusion: String? = nil
  var body: some View {
    TabView(selection: $tab) {
      layout.tabItem { Label("键位", systemImage: "keyboard") }.tag(0)
      controls.tabItem { Label("触发方式", systemImage: "option") }.tag(1)
      general.tabItem { Label("通用", systemImage: "gearshape") }.tag(2)
    }.padding(14).frame(width: 600, height: 540)
      .onChange(of: tab) { _ in
        model.endRecording()
        hint = ""
      }
      .onChange(of: model.recording) { recording in
        if !recording {
          target = nil
          hint = ""
        }
      }
      .alert(
        "QuickNumpad",
        isPresented: Binding(
          get: { !model.message.isEmpty }, set: { if !$0 { model.message = "" } })
      ) {
        Button("好") { model.message = "" }
      } message: {
        Text(model.message)
      }
  }
  private var keyboard: some View {
    VStack(spacing: 4) {
      ForEach(Array(KeyTable.rows.enumerated()), id: \.offset) { index, row in
        HStack(spacing: 3) {
          ForEach(row, id: \.self) { code in
            keycap(code, width: 31)
          }
          if index == 2 { keycap(36, width: 62) }
        }.padding(.leading, CGFloat(index * 13)).frame(maxWidth: .infinity, alignment: .leading)
      }
      keycap(49, width: 154).padding(.leading, 112).frame(maxWidth: .infinity, alignment: .leading)
    }
  }
  private func keycap(_ code: UInt16, width: CGFloat) -> some View {
    let output = Output.allCases.first {
      model.profile.mapping[$0.rawValue] == code
        && (model.profile.operatorsEnabled || !Output.operators.contains($0))
    }
    return VStack(spacing: 0) {
      Text(output?.rawValue ?? " ").font(.system(size: 14, weight: .bold))
      Text(KeyTable.labels[code] ?? "").font(.caption2)
    }.frame(width: width, height: 27).background(
      output == nil ? Color.secondary.opacity(0.09) : Color.accentColor.opacity(0.23),
      in: RoundedRectangle(cornerRadius: 4))
  }
  private var layout: some View {
    VStack(alignment: .leading, spacing: 12) {
      Presets(model: model)
      keyboard
      Divider()
      HStack(alignment: .top, spacing: 24) {
        PadView(model: model, select: startBinding, selected: target)
        VStack(alignment: .leading, spacing: 10) {
          Text("点击数字，再按要绑定的键").font(.headline)
          Text(model.recording ? hint : "键帽右侧是物理键位。").font(.callout).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
          Toggle("启用运算符", isOn: $model.profile.operatorsEnabled)
          if model.profile.operatorsEnabled {
            HStack {
              ForEach(Output.operators) { output in
                Button("\(output.rawValue) \(model.profile.keyLabel(output))") {
                  startBinding(output)
                }.controlSize(.small)
              }
            }
          }
          if model.recording { Button("取消录制", action: model.endRecording) }
        }
      }
      Divider()
      Picker("输出为", selection: $model.profile.mainDigits) {
        Text("小键盘按键").tag(false)
        Text("主键盘数字键").tag(true)
      }.pickerStyle(.radioGroup).horizontalRadioGroupLayout()
      Spacer()
    }.padding(16)
      .alert(item: $conflict) { item in
        Alert(
          title: Text("将 \(KeyTable.labels[item.code] ?? "") 改用于 \(item.new.rawValue)？"),
          message: Text("原来的 \(item.old.rawValue) 将变成未绑定。"),
          primaryButton: .default(Text("改绑")) { model.profile.bind(item.new, to: item.code) },
          secondaryButton: .cancel(Text("取消")))
      }
  }
  private var controls: some View {
    Form {
      Section {
        Picker("按住触发键输入数字", selection: $model.profile.trigger) {
          ForEach(Trigger.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        if model.profile.trigger == .fn { Text("请在系统键盘设置中将「按下地球仪键」设为「无操作」。").font(.caption) }
        if model.profile.trigger == .rightControl { Text("右 Control 需要有此键的外接键盘。").font(.caption) }
        Picker("键位浮层延迟", selection: $model.profile.hudDelayMs) {
          ForEach([0, 150, 300, 500, 800], id: \.self) { Text("\($0) 毫秒").tag($0) }
        }
      }
      Section {
        Toggle("启用锁定模式", isOn: $model.profile.lockEnabled)
        Group {
          Toggle("双击触发键锁定", isOn: $model.profile.doubleTap)
          LabeledContent("锁定快捷键") {
            Button(model.recording ? "按下组合键…" : model.profile.shortcut.label, action: startShortcut)
          }
          if model.recording {
            Text(hint).font(.caption)
            Button("取消录制", action: model.endRecording)
          }
          Picker("无操作后退出", selection: $model.profile.idleSeconds) {
            ForEach([15, 30, 60, 0], id: \.self) { Text($0 == 0 ? "永不" : "\($0) 秒").tag($0) }
          }
          Picker("未映射的键", selection: $model.profile.unmapped) {
            ForEach(UnmappedPolicy.allCases, id: \.self) { Text($0.rawValue).tag($0) }
          }
        }.disabled(!model.profile.lockEnabled)
      }
    }.formStyle(.grouped)
  }
  private var general: some View {
    Form {
      Section {
        Toggle(
          "登录时启动",
          isOn: Binding(
            get: { model.login == .enabled || model.login == .requiresApproval },
            set: model.setLogin))
        if model.login == .requiresApproval { Text("请在系统设置的登录项中允许 QuickNumpad。").font(.caption) }
        Toggle("按住时显示键位浮层", isOn: $model.profile.showHUD)
        LabeledContent("键盘服务") {
          Text(model.status)
          Button("权限设置…", action: model.permissions)
        }
      }
      Section("在这些应用中暂停") {
        List(model.profile.exclusions, id: \.self, selection: $exclusion) { id in
          let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
          Text(url?.deletingPathExtension().lastPathComponent ?? id).help(id)
        }.frame(height: 74)
        HStack {
          Button("添加应用…", action: model.addExclusion)
          Button("移除") {
            model.profile.exclusions.removeAll { $0 == exclusion }
            exclusion = nil
          }.disabled(exclusion == nil)
        }
      }
      Text("QuickNumpad 1.0.0 · 按键仅在本机处理。").font(.caption).foregroundStyle(.secondary)
    }.formStyle(.grouped)
  }
  private func startBinding(_ output: Output) {
    target = output
    hint = "请按下要用作 \(output.rawValue) 的键，按 Esc 取消。"
    model.beginRecording { event in
      if event.keyCode == 53 {
        model.endRecording()
        return
      }
      guard event.type == .keyDown, KeyTable.labels[event.keyCode] != nil,
        event.modifierFlags.intersection([.command, .option, .control, .shift, .function]).isEmpty
      else {
        hint = "请单独按字母、数字、符号、空格或 Return。"
        return
      }
      model.endRecording()
      if let old = Output.allCases.first(where: {
        $0 != output && model.profile.mapping[$0.rawValue] == event.keyCode
      }) {
        conflict = Conflict(old: old, new: output, code: event.keyCode)
      } else {
        model.profile.bind(output, to: event.keyCode)
      }
    }
  }
  private func startShortcut() {
    hint = "按住 Control、Option 或 Command，再按一个字母或符号。Esc 取消。"
    model.beginRecording { event in
      guard event.type == .keyDown else { return }
      if event.keyCode == 53 {
        model.endRecording()
        return
      }
      guard let flags = event.cgEvent?.flags,
        !flags.intersection([.maskControl, .maskAlternate, .maskCommand]).isEmpty,
        KeyTable.labels[event.keyCode] != nil
      else { return }
      model.endRecording()
      model.profile.shortcut = Shortcut(code: event.keyCode, modifiers: flags)
    }
  }
}
