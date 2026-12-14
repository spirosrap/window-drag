import Cocoa

let app = NSApplication.shared
if CommandLine.arguments.contains("--login-status") {
  print(loginStatus())
  exit(0)
}
if let id = Bundle.main.bundleIdentifier,
  NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: {
    $0.processIdentifier != getpid()
  })
{
  exit(0)
}
let helper = Helper()
app.delegate = helper
app.run()
