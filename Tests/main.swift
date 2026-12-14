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
