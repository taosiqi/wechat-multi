import SwiftUI
import AppKit

private let originalAppPath = "/Applications/WeChat.app"
private let bundleBase = "com.tencent.xinWeChat"

@main
struct WeChatMultiManagerApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 760, minHeight: 520)
        }
        .windowStyle(.titleBar)
    }
}

struct CloneInfo: Identifiable {
    let id: Int
    let appPath: String
    let displayName: String
    let exists: Bool
    let containerExists: Bool
    let locked: Bool
}

struct ContentView: View {
    @State private var selectedIndex = 2
    @State private var customName = ""
    @State private var clones: [CloneInfo] = []
    @State private var logText = "准备就绪。"
    @State private var isRunning = false
    @State private var showDeleteConfirm = false

    var body: some View {
        VStack(spacing: 0) {
            header

            Divider()

            HStack(spacing: 0) {
                sidebar
                    .frame(width: 260)

                Divider()

                mainPanel
            }
        }
        .onAppear(perform: refresh)
        .onChange(of: selectedIndex) { _, newValue in
            loadCustomName(for: newValue)
        }
        .confirmationDialog("确定删除 \(currentDisplayName)？", isPresented: $showDeleteConfirm) {
            Button("删除 App 和容器数据", role: .destructive) {
                runAdmin("remove", selectedIndex)
            }
            Button("打开权限设置") {
                openFullDiskAccessSettings()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("这会删除当前克隆 App 和对应登录数据。删除容器数据可能需要给 WeChatMulti.app 开启“完全磁盘访问权限”。")
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("WeChat Multi")
                    .font(.system(size: 24, weight: .semibold))
                Text("微信克隆管理器 v1.8")
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                refresh()
            } label: {
                Label("刷新", systemImage: "arrow.clockwise")
            }
            .disabled(isRunning)
        }
        .padding(20)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("克隆列表")
                .font(.headline)

            ForEach(clones) { clone in
                Button {
                    selectedIndex = clone.id
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: clone.exists ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(clone.exists ? .green : .secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(clone.displayName)
                                .font(.body.weight(.medium))
                            Text(statusText(for: clone))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if clone.locked {
                            Image(systemName: "lock.fill")
                                .foregroundStyle(.orange)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(10)
                .background(selectedIndex == clone.id ? Color.accentColor.opacity(0.13) : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            Spacer()
        }
        .padding(18)
    }

    private var mainPanel: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text("当前目标")
                        .font(.headline)
                    Text(currentAppPath)
                        .font(.callout.monospaced())
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Stepper("编号 \(selectedIndex)", value: $selectedIndex, in: 2...9)
                    .frame(width: 140)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("显示名称")
                    .font(.headline)
                HStack(spacing: 10) {
                    TextField(defaultDisplayName(for: selectedIndex), text: $customName)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit {
                            saveCustomName(for: selectedIndex)
                        }
                    Button {
                        customName = ""
                        saveCustomName(for: selectedIndex)
                    } label: {
                        Label("默认", systemImage: "arrow.uturn.backward")
                    }
                    .disabled(isRunning || customName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                Text("当前将显示为：\(displayName(for: selectedIndex))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(columns: [
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12)
            ], spacing: 12) {
                actionButton("创建", icon: "plus.app", help: "复制原版微信并生成一个新克隆") {
                    runAdmin("create", selectedIndex)
                }
                actionButton("启动", icon: "play.fill", help: "打开当前克隆版微信") {
                    runNormal("launch", selectedIndex)
                }
                actionButton("重建", icon: "hammer", help: "用当前原版微信重新生成这个克隆") {
                    runAdmin("rebuild", selectedIndex)
                }
                actionButton("锁定", icon: "lock.fill", help: "设置 uchg，防止克隆版被修改") {
                    runAdmin("lock", selectedIndex)
                }
                actionButton("解锁", icon: "lock.open.fill", help: "取消 uchg，允许修改或删除") {
                    runAdmin("unlock", selectedIndex)
                }
                actionButton("修名", icon: "textformat", help: "修正 Finder、Dock 和启动台显示名") {
                    runAdmin("rename", selectedIndex)
                }
                actionButton("权限", icon: "hand.raised.fill", help: "打开完全磁盘访问权限设置，用于删除容器数据") {
                    openFullDiskAccessSettings()
                }
                actionButton("删除", icon: "trash.fill", help: "删除 App，并按原脚本方式清理容器数据", role: .destructive) {
                    showDeleteConfirm = true
                }
            }

            Text("运行日志")
                .font(.headline)
                .padding(.top, 4)

            ScrollView {
                Text(logText)
                    .font(.system(.body, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .padding(12)
            }
            .background(Color(nsColor: .textBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color(nsColor: .separatorColor))
            )
        }
        .padding(22)
    }

    private func actionButton(_ title: String, icon: String, help: String, role: ButtonRole? = nil, action: @escaping () -> Void) -> some View {
        Button(role: role, action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .frame(width: 20)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.body.weight(.medium))
                    Text(help)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
        }
        .controlSize(.large)
        .disabled(isRunning)
        .help(help)
    }

    private func statusText(for clone: CloneInfo) -> String {
        if !clone.exists {
            return "未创建"
        }
        var parts = ["已创建"]
        if clone.containerExists {
            parts.append("有容器")
        }
        if clone.locked {
            parts.append("已锁定")
        }
        return parts.joined(separator: " · ")
    }

    private func refresh() {
        loadCustomName(for: selectedIndex)
        clones = (2...9).map { idx in
            let bid = "com.tencent.xinWeChat.m\(idx)"
            let foundAppPath = findAppPath(bundleID: bid)
            let appPath = foundAppPath ?? defaultAppPath(for: idx)
            return CloneInfo(
                id: idx,
                appPath: appPath,
                displayName: appDisplayName(at: appPath) ?? displayName(for: idx),
                exists: FileManager.default.fileExists(atPath: appPath),
                containerExists: FileManager.default.fileExists(atPath: NSHomeDirectory() + "/Library/Containers/" + bid),
                locked: isLocked(appPath)
            )
        }
    }

    private func isLocked(_ path: String) -> Bool {
        guard FileManager.default.fileExists(atPath: path) else { return false }
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/bin/ls")
        process.arguments = ["-ldO", path]
        process.standardOutput = pipe
        process.standardError = pipe
        do {
            try process.run()
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let output = String(data: data, encoding: .utf8) ?? ""
            return output.contains("uchg")
        } catch {
            return false
        }
    }

    private func runNormal(_ command: String, _ idx: Int) {
        isRunning = true
        logText = "执行：\(command) \(idx)\n"

        DispatchQueue.global(qos: .userInitiated).async {
            let result: String
            if command == "launch" {
                result = runProcess("/usr/bin/open", [currentAppPathFor(idx)])
            } else {
                result = "未知命令：\(command)\n"
            }
            DispatchQueue.main.async {
                logText += result
                isRunning = false
                refresh()
            }
        }
    }

    private func runAdmin(_ command: String, _ idx: Int) {
        saveCustomName(for: idx)
        let name = displayName(for: idx)
        isRunning = true
        logText = "执行：\(command) \(idx)\n显示名称：\(name)\n需要管理员授权时，请输入 macOS 密码。\n"

        DispatchQueue.global(qos: .userInitiated).async {
            let result: String
            if let shellCommand = adminShellCommand(command, idx, displayName: name) {
                var commandResult = runAppleScript("""
                do shell script "\(escapeForAppleScript(shellCommand))" with administrator privileges
                """)
                if command == "remove" {
                    commandResult += cleanupContainerAsUser(idx)
                }
                result = commandResult
            } else {
                result = "未知命令：\(command)\n"
            }

            DispatchQueue.main.async {
                logText += result
                isRunning = false
                refresh()
            }
        }
    }

    private func runProcess(_ executable: String, _ arguments: [String]) -> String {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = pipe

        do {
            try process.run()
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let output = String(data: data, encoding: .utf8) ?? ""
            return output.isEmpty ? "完成。\n" : output
        } catch {
            return "执行失败：\(error.localizedDescription)\n"
        }
    }

    private func runAppleScript(_ source: String) -> String {
        var errorInfo: NSDictionary?
        guard let script = NSAppleScript(source: source) else {
            return "无法创建 AppleScript。\n"
        }

        let result = script.executeAndReturnError(&errorInfo)
        if let errorInfo {
            return "执行失败：\(errorInfo)\n"
        }

        let output = result.stringValue ?? ""
        return output.isEmpty ? "完成。\n" : output + "\n"
    }

    private func cleanupContainerAsUser(_ idx: Int) -> String {
        let containerPath = NSHomeDirectory() + "/Library/Containers/" + bundleID(for: idx)
        guard FileManager.default.fileExists(atPath: containerPath) else {
            return "容器数据已删除。\n"
        }

        let output = runProcess("/bin/rm", ["-rf", containerPath])
        if FileManager.default.fileExists(atPath: containerPath) {
            return """
            \(output)容器目录暂未删除：\(containerPath)
            这一步已按原脚本使用当前用户权限执行；如果仍提示 Operation not permitted，请点“权限”，给 WeChatMulti.app 添加“完全磁盘访问权限”后再点删除。
            """
        }
        return output + "容器数据已删除。\n"
    }

    private func openFullDiskAccessSettings() {
        isRunning = true
        logText = """
        正在打开“完全磁盘访问权限”设置。
        请把 WeChatMulti.app 添加进去并打开开关，然后重启 WeChatMulti 再执行删除。
        """

        DispatchQueue.global(qos: .userInitiated).async {
            let result = runProcess("/usr/bin/open", ["x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles"])
            DispatchQueue.main.async {
                if !result.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    logText += "\n\(result)"
                }
                isRunning = false
            }
        }
    }

    private var currentDisplayName: String {
        clones.first { $0.id == selectedIndex }?.displayName ?? displayName(for: selectedIndex)
    }

    private var currentAppPath: String {
        currentAppPathFor(selectedIndex)
    }

    private func currentAppPathFor(_ idx: Int) -> String {
        clones.first { $0.id == idx }?.appPath ?? findAppPath(bundleID: bundleID(for: idx)) ?? defaultAppPath(for: idx)
    }

    private func defaultAppPath(for idx: Int) -> String {
        "/Applications/WeChat-M\(idx).app"
    }

    private func targetAppPath(for displayName: String) -> String {
        "/Applications/\(safeAppFileName(displayName)).app"
    }

    private func bundleID(for idx: Int) -> String {
        "\(bundleBase).m\(idx)"
    }

    private func defaultDisplayName(for idx: Int) -> String {
        "微信-M\(idx)"
    }

    private func displayName(for idx: Int) -> String {
        let rawName = idx == selectedIndex ? customName : (UserDefaults.standard.string(forKey: customNameKey(for: idx)) ?? "")
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? defaultDisplayName(for: idx) : trimmed
    }

    private func customNameKey(for idx: Int) -> String {
        "customName.\(idx)"
    }

    private func loadCustomName(for idx: Int) {
        customName = UserDefaults.standard.string(forKey: customNameKey(for: idx)) ?? ""
    }

    private func saveCustomName(for idx: Int) {
        let trimmed = customName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            UserDefaults.standard.removeObject(forKey: customNameKey(for: idx))
            customName = ""
        } else {
            UserDefaults.standard.set(trimmed, forKey: customNameKey(for: idx))
            customName = trimmed
        }
    }

    private func adminShellCommand(_ command: String, _ idx: Int, displayName: String) -> String? {
        let existingPath = currentAppPathFor(idx)
        let targetPath = targetAppPath(for: displayName)
        let app = quoted(existingPath)
        let targetApp = quoted(targetPath)
        let legacyApp = quoted(defaultAppPath(for: idx))
        let original = quoted(originalAppPath)
        let bid = bundleID(for: idx)
        let plist = quoted(targetPath + "/Contents/Info.plist")
        let localizedNameCommand = localizedDisplayNameCommand(appPath: targetPath, displayName: displayName)
        let shellDisplayName = quoted(displayName)
        let setBundleName = quoted("Set :CFBundleName \(displayName)")
        let setBundleDisplayName = quoted("Set :CFBundleDisplayName \(displayName)")
        let commonPrefix = "set -e; PATH=/usr/bin:/bin:/usr/sbin:/sbin; "

        switch command {
        case "create", "rebuild":
            return commonPrefix + """
            test -d \(original) || { echo '未找到原版 WeChat: \(originalAppPath)'; exit 1; }; \
            chflags -R nouchg \(app) \(targetApp) \(legacyApp) 2>/dev/null || true; \
            rm -rf \(app); \
            rm -rf \(targetApp); \
            rm -rf \(legacyApp); \
            cp -R \(original) \(targetApp); \
            /usr/libexec/PlistBuddy -c 'Set :CFBundleIdentifier \(bid)' \(plist) || /usr/libexec/PlistBuddy -c 'Add :CFBundleIdentifier string \(bid)' \(plist); \
            /usr/libexec/PlistBuddy -c \(setBundleName) \(plist) || true; \
            /usr/libexec/PlistBuddy -c \(setBundleDisplayName) \(plist) || true; \
            \(localizedNameCommand); \
            xattr -rc \(targetApp); \
            touch \(targetApp); \
            codesign --force --deep --sign - --timestamp=none \(targetApp); \
            echo '完成: '\(targetApp); \
            echo '显示名称: '\(shellDisplayName); \
            echo '容器目录: ~/Library/Containers/\(bid)'
            """
        case "remove":
            return commonPrefix + """
            chflags -R nouchg \(app) \(targetApp) \(legacyApp) 2>/dev/null || true; \
            rm -rf \(app); \
            rm -rf \(targetApp); \
            rm -rf \(legacyApp); \
            echo '已删除 App: '\(shellDisplayName); \
            echo '开始按原脚本方式清理容器数据...'
            """
        case "rename":
            return commonPrefix + """
            test -d \(app) || { echo '未发现当前克隆 App'; exit 1; }; \
            chflags -R nouchg \(app) \(targetApp) 2>/dev/null || true; \
            if [ \(app) != \(targetApp) ]; then rm -rf \(targetApp); mv \(app) \(targetApp); fi; \
            /usr/libexec/PlistBuddy -c \(setBundleName) \(plist) || true; \
            /usr/libexec/PlistBuddy -c \(setBundleDisplayName) \(plist) || true; \
            \(localizedNameCommand); \
            touch \(targetApp); \
            codesign --force --deep --sign - --timestamp=none \(targetApp); \
            echo '已修正显示名: '\(shellDisplayName)
            """
        case "lock":
            return commonPrefix + """
            test -d \(app) || { echo '未发现当前克隆 App'; exit 1; }; \
            chflags -R uchg \(app); \
            echo '已锁定 '\(shellDisplayName)
            """
        case "unlock":
            return commonPrefix + """
            test -d \(app) || { echo '未发现当前克隆 App'; exit 1; }; \
            chflags -R nouchg \(app); \
            echo '已解锁 '\(shellDisplayName)
            """
        default:
            return nil
        }
    }

    private func localizedDisplayNameCommand(appPath: String, displayName: String) -> String {
        let resources = quoted(appPath + "/Contents/Resources")
        let name = quoted(displayName)

        return """
        for lang in zh-Hans zh-Hant en; do \
        strings=\(resources)/$lang.lproj/InfoPlist.strings; \
        if [ -f "$strings" ]; then \
        plutil -convert xml1 "$strings"; \
        plutil -replace CFBundleName -string \(name) "$strings"; \
        plutil -replace CFBundleDisplayName -string \(name) "$strings"; \
        fi; \
        done
        """
    }

    private func safeAppFileName(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let invalid = CharacterSet(charactersIn: "/:")
        let cleaned = trimmed
            .components(separatedBy: invalid)
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "WeChat-M\(selectedIndex)" : cleaned
    }

    private func findAppPath(bundleID: String) -> String? {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: URL(fileURLWithPath: "/Applications"),
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return nil
        }

        for url in urls where url.pathExtension == "app" {
            let plistURL = url.appendingPathComponent("Contents/Info.plist")
            guard let info = NSDictionary(contentsOf: plistURL),
                  info["CFBundleIdentifier"] as? String == bundleID else {
                continue
            }
            return url.path
        }
        return nil
    }

    private func appDisplayName(at path: String) -> String? {
        let plistURL = URL(fileURLWithPath: path).appendingPathComponent("Contents/Info.plist")
        guard let info = NSDictionary(contentsOf: plistURL) else {
            return nil
        }
        return (info["CFBundleDisplayName"] as? String)
            ?? (info["CFBundleName"] as? String)
            ?? URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
    }

    private func quoted(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    private func escapeForAppleScript(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }
}
