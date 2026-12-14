import ApplicationServices
import Cocoa
import ServiceManagement

let systemUI = AXUIElementCreateSystemWide()

func attribute(_ object: AXUIElement, _ key: String) -> CFTypeRef? {
  var value: CFTypeRef?
  guard AXUIElementCopyAttributeValue(object, key as CFString, &value) == .success else {
    return nil
  }
  return value
}

func frame(_ element: AXUIElement) -> CGRect? {
  guard let p = attribute(element, kAXPositionAttribute),
    let s = attribute(element, kAXSizeAttribute),
    CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID()
  else { return nil }
  var point = CGPoint.zero
  var size = CGSize.zero
  guard AXValueGetValue(p as! AXValue, .cgPoint, &point),
    AXValueGetValue(s as! AXValue, .cgSize, &size)
  else { return nil }
  return CGRect(origin: point, size: size)
}

// Limit fallback movement to background surfaces across standard app windows.
// Never walk through a child (button, tab, search field etc.) to its draggable parent.
func isBackground(
  _ role: String, element: CGRect?, window: CGRect, at point: CGPoint,
  isWindowTitle: Bool = false
) -> Bool {
  let dx = point.x - window.minX
  let dy = point.y - window.minY
  guard window.contains(point), dx >= 82, dx < window.width - 8,
    dy >= 7, dy < 44
  else { return false }
  switch role {
  case kAXWindowRole: return true
  case kAXStaticTextRole: return isWindowTitle
  case kAXToolbarRole:
    guard let element else { return false }
    return element.contains(point) && abs(element.minY - window.minY) < 10
      && element.height <= 90 && element.width >= min(window.width * 0.5, 240)
  case kAXGroupRole, kAXSplitGroupRole:
    guard let element else { return false }
    return abs(element.minY - window.minY) <= 1 && abs(element.minX - window.minX) <= 1
      && abs(element.width - window.width) <= 2 && abs(element.height - window.height) <= 2
  default: return false
  }
}

func target(at point: CGPoint, eventPID: pid_t) -> (AXUIElement, CGRect)? {
  guard eventPID != getpid() else { return nil }
  var raw: AXUIElement?
  guard
    AXUIElementCopyElementAtPosition(systemUI, Float(point.x), Float(point.y), &raw) == .success,
    let hit = raw
  else { return nil }
  var owner: pid_t = 0
  guard AXUIElementGetPid(hit, &owner) == .success, owner > 0, owner != getpid(),
    eventPID <= 0 || owner == eventPID,
    let role = attribute(hit, kAXRoleAttribute) as? String,
    [kAXWindowRole, kAXGroupRole, kAXSplitGroupRole, kAXToolbarRole, kAXStaticTextRole].contains(
      role)
  else { return nil }
  let window: AXUIElement
  if role == kAXWindowRole {
    window = hit
  } else {
    guard let parent = attribute(hit, kAXWindowAttribute),
      CFGetTypeID(parent) == AXUIElementGetTypeID()
    else { return nil }
    window = parent as! AXUIElement
  }
  guard let rect = frame(window), point.y < rect.minY + 44 else { return nil }
  let isTitle =
    role == kAXStaticTextRole
    && (attribute(window, kAXTitleUIElementAttribute).map { CFEqual($0, hit) } ?? false)
  var movable: DarwinBoolean = false
  guard
    isBackground(
      role, element: role == kAXWindowRole ? nil : frame(hit),
      window: rect, at: point, isWindowTitle: isTitle),
    attribute(window, kAXSubroleAttribute) as? String == kAXStandardWindowSubrole,
    attribute(window, "AXFullScreen") as? Bool != true,
    attribute(window, kAXModalAttribute) as? Bool != true,
    attribute(window, kAXMinimizedAttribute) as? Bool != true,
    AXUIElementIsAttributeSettable(window, kAXPositionAttribute as CFString, &movable) == .success,
    movable.boolValue
  else { return nil }
  return (window, rect)
}

// AX coordinates have their origin at the top left of the primary screen.
func accessibleOrigin(_ origin: CGPoint, cursor: CGPoint, width: CGFloat) -> CGPoint {
  let screens = NSScreen.screens
  guard let primary = screens.first else { return origin }
  let top = primary.frame.maxY
  let mouse = CGPoint(x: cursor.x, y: top - cursor.y)
  guard let active = screens.first(where: { $0.frame.contains(mouse) }) else { return origin }
  let desktop = active.visibleFrame
  let y = min(max(origin.y, top - desktop.maxY), top - desktop.minY - 42)
  let left = screens.map { $0.frame.minX }.min() ?? desktop.minX
  let right = screens.map { $0.frame.maxX }.max() ?? desktop.maxX
  return CGPoint(x: min(max(origin.x, left - width + 120), right - 160), y: y)
}

struct Drag {
  let window: AXUIElement
  let original: CGRect
  let start: CGPoint
  var last: CGPoint?
  var lastTime: UInt64 = 0
  var crossedThreshold: UInt64?
  mutating func move(_ point: CGPoint, time: UInt64, final: Bool) -> Bool {
    let dx = point.x - start.x
    let dy = point.y - start.y
    if last == nil {
      guard dx * dx + dy * dy >= 16 else { return true }
      // Give a working native title bar a frame to start moving before taking over.
      if crossedThreshold == nil { crossedThreshold = time }
      if !final, let first = crossedThreshold, time >= first, time - first < 22_000_000 {
        return true
      }
      guard frame(window) == original else { return false }
    } else if !final && time > lastTime && time - lastTime < 8_000_000 {
      return true
    }
    let desired = CGPoint(x: (original.minX + dx).rounded(), y: (original.minY + dy).rounded())
    var next = accessibleOrigin(desired, cursor: point, width: original.width)
    if next == last { return true }
    guard let value = AXValueCreate(.cgPoint, &next),
      AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, value) == .success
    else { return false }
    last = next
    lastTime = time
    return true
  }
}

func loginStatus() -> String {
  switch SMAppService.mainApp.status {
  case .enabled: return "Enabled"
  case .requiresApproval: return "Needs approval"
  case .notRegistered: return "Off"
  case .notFound: return "Not found"
  @unknown default: return "Unknown"
  }
}

final class Helper: NSObject, NSApplicationDelegate, NSMenuDelegate {
  var status: NSStatusItem!
  var tap: CFMachPort?
  var source: CFRunLoopSource?
  var drag: Drag?
  var paused = false
  var loginError: String?
  var loginItem: NSMenuItem?
  var permissionTimer: Timer?
  let dialogs = DialogRouter()
  private let dialogKey = "MoveConfirmations"

  private var moveConfirmations: Bool {
    UserDefaults.standard.bool(forKey: dialogKey)
  }

  func applicationDidFinishLaunching(_ notification: Notification) {
    status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    if let image = NSImage(
      systemSymbolName: "arrow.up.and.down.and.arrow.left.and.right",
      accessibilityDescription: "Window Drag")
    {
      image.isTemplate = true
      status.button?.image = image
    } else {
      status.button?.title = "↔"
    }
    AXUIElementSetMessagingTimeout(systemUI, 0.10)
    if CommandLine.arguments.contains("--enable-login") {
      let status = SMAppService.mainApp.status
      if status == .notRegistered || status == .notFound { setLogin(true) }
    }
    if (CommandLine.arguments.contains("--request-accessibility")
      || CommandLine.arguments.contains("--enable-login")) && !AXIsProcessTrusted()
    {
      let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
      _ = AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
    }
    start()
    if tap == nil {
      permissionTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
        self?.start()
      }
    }
  }

  func start() {
    guard tap == nil else { return }
    defer { if tap != nil || status.menu == nil { refresh() } }
    guard AXIsProcessTrusted() else { return }
    dialogs.setEnabled(moveConfirmations)
    let mask = [CGEventType.leftMouseDown, .leftMouseDragged, .leftMouseUp].reduce(CGEventMask(0)) {
      $0 | (1 << $1.rawValue)
    }
    // Passive mouse notifications only. No input events are altered or suppressed.
    tap = CGEvent.tapCreate(
      tap: .cgAnnotatedSessionEventTap, place: .tailAppendEventTap,
      options: .listenOnly, eventsOfInterest: mask,
      callback: { _, type, event, context in
        if let context {
          Unmanaged<Helper>.fromOpaque(context).takeUnretainedValue().receive(type, event)
        }
        return Unmanaged.passUnretained(event)
      }, userInfo: Unmanaged.passUnretained(self).toOpaque())
    guard let tap else { return }
    source = CFMachPortCreateRunLoopSource(nil, tap, 0)
    CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    CGEvent.tapEnable(tap: tap, enable: true)
    permissionTimer?.invalidate()
    permissionTimer = nil
  }

  func receive(_ type: CGEventType, _ event: CGEvent) {
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
      drag = nil
      if let tap, !paused { CGEvent.tapEnable(tap: tap, enable: true) }
      return
    }
    guard !paused else { return }
    switch type {
    case .leftMouseDown:
      drag = nil
      guard
        event.flags.intersection([.maskCommand, .maskControl, .maskAlternate, .maskShift]).isEmpty,
        event.getIntegerValueField(.mouseEventClickState) <= 1
      else { return }
      let pid = pid_t(truncatingIfNeeded: event.getIntegerValueField(.eventTargetUnixProcessID))
      if let (window, rect) = target(at: event.location, eventPID: pid) {
        drag = Drag(window: window, original: rect, start: event.location)
      }
    case .leftMouseDragged:
      if drag?.move(event.location, time: event.timestamp, final: false) == false { drag = nil }
    case .leftMouseUp:
      // Never move a window for a simple click.
      if drag?.crossedThreshold != nil {
        _ = drag?.move(event.location, time: event.timestamp, final: true)
      }
      drag = nil
    default: break
    }
  }

  func menuNeedsUpdate(_ menu: NSMenu) {
    loginItem?.state = SMAppService.mainApp.status == .enabled ? .on : .off
    loginItem?.title =
      SMAppService.mainApp.status == .requiresApproval
      ? "Allow in Login Items…" : "Start at Login"
  }

  func setLogin(_ enabled: Bool) {
    loginError = nil
    do {
      if enabled {
        try SMAppService.mainApp.register()
      } else {
        try SMAppService.mainApp.unregister()
      }
    } catch { loginError = error.localizedDescription }
  }

  @objc func toggleLogin() {
    if SMAppService.mainApp.status == .requiresApproval {
      SMAppService.openSystemSettingsLoginItems()
    } else {
      setLogin(SMAppService.mainApp.status != .enabled)
    }
    refresh()
  }

  func refresh() {
    let menu = NSMenu()
    let label = tap == nil ? "Needs permission" : (paused ? "Dragging paused" : "Active")
    status.button?.toolTip = "Window Drag · " + label + " · Start at Login " + loginStatus()
    menu.addItem(withTitle: "Window Drag · " + label, action: nil, keyEquivalent: "")
    menu.addItem(withTitle: "All apps · Standard windows", action: nil, keyEquivalent: "")
    menu.addItem(.separator())
    if tap == nil {
      menu.addItem(
        withTitle: "Open Privacy Settings…", action: #selector(permissions), keyEquivalent: ""
      ).target = self
    } else {
      menu.addItem(
        withTitle: paused ? "Resume Dragging" : "Pause Dragging", action: #selector(toggle),
        keyEquivalent: ""
      ).target = self
    }
    if AXIsProcessTrusted() {
      let confirmations = menu.addItem(
        withTitle: "Move Confirmations to Working Display",
        action: #selector(toggleConfirmations), keyEquivalent: "")
      confirmations.target = self
      confirmations.state = moveConfirmations ? .on : .off
      confirmations.toolTip =
        "Move new confirmation dialogs to the local display under the pointer."
    }
    menu.delegate = self
    loginItem = menu.addItem(
      withTitle: "Start at Login", action: #selector(toggleLogin), keyEquivalent: "")
    loginItem?.target = self
    menuNeedsUpdate(menu)
    if let loginError { menu.addItem(withTitle: loginError, action: nil, keyEquivalent: "") }
    menu.addItem(.separator())
    menu.addItem(
      withTitle: "Quit Window Drag", action: #selector(NSApplication.terminate(_:)),
      keyEquivalent: "q"
    ).target = NSApp
    status.menu = menu
  }

  @objc func permissions() {
    let page = AXIsProcessTrusted() ? "Privacy_ListenEvent" : "Privacy_Accessibility"
    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?" + page) {
      NSWorkspace.shared.open(url)
    }
  }

  @objc func toggleConfirmations() {
    let enabled = !moveConfirmations
    UserDefaults.standard.set(enabled, forKey: dialogKey)
    dialogs.setEnabled(enabled)
    refresh()
  }

  @objc func toggle() {
    paused.toggle()
    drag = nil
    if let tap { CGEvent.tapEnable(tap: tap, enable: !paused) }
    refresh()
  }
}
