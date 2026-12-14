import Cocoa

let r = CGRect(x: 420, y: 120, width: 1057, height: 851)
func accepts(_ role: String, _ x: CGFloat, _ y: CGFloat, _ rect: CGRect? = nil) -> Bool {
  isBackground(role, element: rect, window: r, at: CGPoint(x: r.minX + x, y: r.minY + y))
}
let toolbar = CGRect(x: 420, y: 120, width: 1057, height: 52)
precondition(accepts("AXToolbar", 360, 18, toolbar))
precondition(accepts("AXSplitGroup", 370, 22, r))
precondition(!accepts("AXToolbar", 360, 18, toolbar.offsetBy(dx: 0, dy: 24)))
precondition(!accepts("AXToolbar", 360, 18, CGRect(x: 420, y: 120, width: 80, height: 52)))
precondition(
  isBackground(
    "AXStaticText", element: toolbar, window: r, at: CGPoint(x: 600, y: 140), isWindowTitle: true))
for bounds in [
  CGRect(x: 300, y: 100, width: 1400, height: 900),
  CGRect(x: -1900, y: 100, width: 1600, height: 1000),
] {
  let point = CGPoint(x: bounds.midX, y: bounds.minY + 20)
  precondition(isBackground("AXGroup", element: bounds, window: bounds, at: point))
  precondition(!isBackground("AXButton", element: bounds, window: bounds, at: point))
}
precondition(accepts("AXWindow", 150, 22))
precondition(accepts("AXGroup", 165, 22, r))
precondition(!accepts("AXGroup", 165, 22, CGRect(x: 420, y: 120, width: 400, height: 48)))
for role in [
  "AXButton", "AXMenuButton", "AXPopUpButton", "AXStaticText", "AXTextField", "AXSplitter",
  "AXHeading", "AXLink", "AXTab", "AXRadioButton", "AXScrollArea", "AXTextArea", "AXWebArea",
] {
  precondition(!accepts(role, 180, 20, r))
}
for (x, y) in [(160, 0), (160, 6), (160, 45), (1055, 22), (69, 22), (22, 22), (500, 150)] {
  precondition(!accepts("AXWindow", CGFloat(x), CGFloat(y)))
  precondition(!accepts("AXGroup", CGFloat(x), CGFloat(y), r))
}
// Test a click with a little movement. The synthetic target has no writable position.
var state = Drag(window: AXUIElementCreateSystemWide(), original: r, start: CGPoint(x: 600, y: 140))
precondition(state.move(CGPoint(x: 603, y: 141), time: 100, final: false) && state.last == nil)
precondition(state.crossedThreshold == nil)
precondition(state.move(CGPoint(x: 615, y: 155), time: 200, final: false))
precondition(state.crossedThreshold == 200 && state.last == nil)
precondition(state.move(CGPoint(x: 620, y: 155), time: 10_000_200, final: false))
precondition(state.last == nil)
let h = Helper()
h.drag = state
let up = CGEvent(
  mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: CGPoint(x: 601, y: 140),
  mouseButton: .left)!
h.receive(.leftMouseUp, up)
precondition(h.drag == nil)
print("Passed target, title bar, resize edge, button, text, divider, click and release checks.")

// Dialogs use AX coordinates, including screens above and to the left of the main display.
let primary = DialogScreen(
  bounds: CGRect(x: 0, y: 0, width: 2560, height: 1440),
  visible: CGRect(x: 0, y: 30, width: 2560, height: 1345), remote: false)
let leftFrame = CGRect(x: -2560, y: 0, width: 2560, height: 1440)
let leftDisplay = DialogScreen(bounds: leftFrame, visible: leftFrame, remote: false)
let topFrame = CGRect(x: 0, y: -1080, width: 1920, height: 1080)
let topDisplay = DialogScreen(bounds: topFrame, visible: topFrame, remote: false)
let remoteFrame = CGRect(x: 5120, y: 0, width: 2560, height: 1440)
let remote = DialogScreen(bounds: remoteFrame, visible: remoteFrame, remote: true)
let layout = [primary, leftDisplay, topDisplay, remote]
let alert = CGRect(x: 6270, y: 324, width: 260, height: 234)
let localAlert = CGRect(x: 1200, y: 200, width: 260, height: 234)
let remotePoint = CGPoint(x: 6100, y: 400)
let leftPoint = CGPoint(x: -1000, y: 1000)

func destination(
  _ mouse: CGPoint, _ window: CGRect = alert, main: CGRect? = nil, new: Bool = true,
  screens: [DialogScreen] = layout
) -> CGPoint? {
  confirmationOrigin(
    window: window, screens: screens, pointer: mouse, mainWindow: main, newlyCreated: new)
}

precondition(destination(.zero) == CGPoint(x: 1150, y: 586))
precondition(destination(leftPoint, main: localAlert) == CGPoint(x: -1410, y: 603))
precondition(destination(CGPoint(x: 60, y: -200)) == CGPoint(x: 830, y: -657))
precondition(destination(remotePoint, main: leftFrame) == destination(leftPoint))
precondition(destination(remotePoint, main: remoteFrame) == destination(.zero))
precondition(destination(leftPoint, new: false) == destination(leftPoint))
precondition(destination(.zero, localAlert) == nil)
precondition(destination(leftPoint, localAlert, new: false) == nil)
precondition(destination(leftPoint, localAlert) == destination(leftPoint))
precondition(destination(.zero, screens: [primary]) == nil)
precondition(destination(.zero, screens: [remote, remote]) == nil)
precondition(destination(.zero, .zero) == nil)
print("Passed local, remote, multi-display and existing dialog placement checks.")
