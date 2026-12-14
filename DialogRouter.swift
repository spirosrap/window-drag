import ApplicationServices
import Cocoa

// Keep display and window geometry in Accessibility's top-left coordinate system.
struct DialogScreen {
  let bounds: CGRect
  let visible: CGRect
  let remote: Bool

  static func current() -> [DialogScreen] {
    let screens = NSScreen.screens
    guard let top = screens.first?.frame.maxY else { return [] }
    func convert(_ rect: CGRect) -> CGRect {
      CGRect(x: rect.minX, y: top - rect.maxY, width: rect.width, height: rect.height)
    }
    return screens.map {
      DialogScreen(
        bounds: convert($0.frame), visible: convert($0.visibleFrame),
        remote: $0.localizedName.localizedCaseInsensitiveContains("Remote Display"))
    }
  }
}

func confirmationOrigin(
  window: CGRect, screens: [DialogScreen], pointer: CGPoint, mainWindow: CGRect?,
  newlyCreated: Bool
) -> CGPoint? {
  let center = CGPoint(x: window.midX, y: window.midY)
  let local = screens.filter { !$0.remote }
  guard screens.count > 1, !window.isEmpty, let primary = local.first else { return nil }
  // Recheck stranded remote dialogs on activation, but leave a dialog the user
  // already placed on a local screen alone when switching between apps.
  if !newlyCreated && local.contains(where: { $0.bounds.contains(center) }) { return nil }
  let owner = mainWindow.map { CGPoint(x: $0.midX, y: $0.midY) }
  let target =
    local.first { $0.bounds.contains(pointer) }
    ?? owner.flatMap { point in local.first { $0.bounds.contains(point) } }
    ?? primary
  guard !target.bounds.contains(center), !target.visible.isEmpty else { return nil }
  let area = target.visible
  return CGPoint(
    x: (area.minX + max(0, (area.width - window.width) / 2)).rounded(),
    y: (area.minY + max(0, (area.height - window.height) / 2)).rounded())
}

// Only reposition standalone app confirmations. Sheets stay attached to their
// owners. This never reads dialog text, changes focus or presses a button.
final class DialogRouter: NSObject {
  private var observers: [pid_t: AXObserver] = [:]
  private var enabled = false

  func setEnabled(_ on: Bool) {
    guard on != enabled else { return }
    enabled = on
    let workspace = NSWorkspace.shared
    let center = workspace.notificationCenter
    if on {
      for name in [
        NSWorkspace.didLaunchApplicationNotification,
        NSWorkspace.didActivateApplicationNotification,
        NSWorkspace.didTerminateApplicationNotification,
      ] {
        center.addObserver(
          self, selector: #selector(applicationChanged(_:)), name: name, object: nil)
      }
      for app in workspace.runningApplications { watch(app) }
    } else {
      center.removeObserver(self)
      for observer in observers.values {
        CFRunLoopRemoveSource(
          CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
      }
      observers.removeAll()
    }
  }

  @objc private func applicationChanged(_ note: Notification) {
    guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
    else { return }
    if note.name == NSWorkspace.didTerminateApplicationNotification {
      if let observer = observers.removeValue(forKey: app.processIdentifier) {
        CFRunLoopRemoveSource(
          CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
      }
    } else {
      watch(app)
    }
  }

  private func watch(_ app: NSRunningApplication) {
    let pid = app.processIdentifier
    guard enabled, pid > 0, pid != getpid(), app.activationPolicy == .regular, !app.isTerminated
    else { return }
    // Once subscribed, rely on events. Finder can leave the underlying
    // standard window focused while its modal alert is on a different display.
    if observers[pid] != nil && app.bundleIdentifier != "com.apple.finder" { return }
    let owner = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(owner, 0.1)
    if observers[pid] == nil {
      var newObserver: AXObserver?
      let result = AXObserverCreate(
        pid,
        { _, window, notification, context in
          guard let context else { return }
          let router = Unmanaged<DialogRouter>.fromOpaque(context).takeUnretainedValue()
          router.schedule(window, created: notification as String == kAXWindowCreatedNotification)
        }, &newObserver)
      if result == .success, let observer = newObserver {
        let ref = Unmanaged.passUnretained(self).toOpaque()
        let created = AXObserverAddNotification(
          observer, owner, kAXWindowCreatedNotification as CFString, ref)
        let focused = AXObserverAddNotification(
          observer, owner, kAXFocusedWindowChangedNotification as CFString, ref)
        if created == .success || focused == .success {
          observers[pid] = observer
          CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        }
      }
    }
    // Also cover a confirmation that opened before the observer was registered.
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
      guard let self, self.enabled, !app.isTerminated,
        let windows = attribute(owner, kAXWindowsAttribute) as? [AXUIElement]
      else { return }
      for window in windows
      where attribute(window, kAXSubroleAttribute) as? String == kAXDialogSubrole {
        self.schedule(window, created: false)
      }
    }
  }

  private func schedule(_ window: AXUIElement, created: Bool) {
    guard let pointer = CGEvent(source: nil)?.location else { return }
    // AppKit can still be positioning the alert when the notification arrives.
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) { [weak self] in
      self?.move(window, pointer: pointer, created: created)
    }
  }

  private func move(_ window: AXUIElement, pointer: CGPoint, created: Bool, retries: Int = 10) {
    guard enabled else { return }
    // Never slide a confirmation under a mouse button that is already down.
    if NSEvent.pressedMouseButtons != 0 {
      if retries > 0 {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
          self?.move(window, pointer: pointer, created: created, retries: retries - 1)
        }
      }
      return
    }
    guard attribute(window, kAXSubroleAttribute) as? String == kAXDialogSubrole,
      attribute(window, kAXRoleAttribute) as? String == kAXWindowRole,
      attribute(window, kAXModalAttribute) as? Bool == true,
      attribute(window, kAXMinimizedAttribute) as? Bool != true,
      attribute(window, kAXDefaultButtonAttribute) != nil
        || attribute(window, kAXCancelButtonAttribute) != nil,
      let rect = frame(window)
    else { return }
    let screens = DialogScreen.current()
    var main: CGRect?
    if !screens.contains(where: { !$0.remote && $0.bounds.contains(pointer) }) {
      var pid: pid_t = 0
      if AXUIElementGetPid(window, &pid) == .success,
        let raw = attribute(AXUIElementCreateApplication(pid), kAXMainWindowAttribute),
        CFGetTypeID(raw) == AXUIElementGetTypeID()
      {
        main = frame(raw as! AXUIElement)
      }
    }
    var writable: DarwinBoolean = false
    guard
      var origin = confirmationOrigin(
        window: rect, screens: screens, pointer: pointer, mainWindow: main, newlyCreated: created),
      AXUIElementIsAttributeSettable(window, kAXPositionAttribute as CFString, &writable)
        == .success,
      writable.boolValue, let position = AXValueCreate(.cgPoint, &origin)
    else { return }
    _ = AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, position)
  }
}
