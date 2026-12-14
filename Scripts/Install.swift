// Installs the tested bundle on the same volume as its destination and swaps it into place.
import AppKit
import Darwin

let files = FileManager.default
let source = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let applications = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
let destination = applications.appendingPathComponent("Window Drag.app", isDirectory: true)
let identifier = "com.spiros.ChatWindowDrag"
let launch = ProcessInfo.processInfo.environment["WINDOW_DRAG_NO_OPEN"] != "1"

func fail(_ reason: String) -> Never {
  FileHandle.standardError.write(Data("Window Drag: \(reason)\n".utf8))
  exit(1)
}

func install() throws {
  guard Bundle(url: source)?.bundleIdentifier == identifier else {
    fail("Unexpected build. Nothing was installed.")
  }
  try files.createDirectory(at: applications, withIntermediateDirectories: true)

  var info = stat()
  let replacing = lstat(destination.path, &info) == 0
  if replacing {
    guard (info.st_mode & S_IFMT) == S_IFDIR,
      Bundle(url: destination)?.bundleIdentifier == identifier
    else {
      fail("Another item already exists at \(destination.path). Move it aside and try again.")
    }
  } else if errno != ENOENT {
    throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
  }

  let running = NSRunningApplication.runningApplications(withBundleIdentifier: identifier)
  let here = running.filter {
    $0.bundleURL?.resolvingSymlinksInPath().path == destination.resolvingSymlinksInPath().path
  }
  if launch && running.count != here.count {
    fail("Quit the copy of Window Drag running from another folder, then try again.")
  }
  if !launch && !here.isEmpty {
    fail("Quit the installed copy before a no-launch installation.")
  }

  let stage = applications.appendingPathComponent(
    ".window-drag-\(UUID().uuidString)", isDirectory: true)
  try files.createDirectory(at: stage, withIntermediateDirectories: false)
  defer { try? files.removeItem(at: stage) }
  let candidate = stage.appendingPathComponent("Window Drag.app", isDirectory: true)
  try files.copyItem(at: source, to: candidate)

  for app in here {
    if !app.isTerminated { _ = app.terminate() }
    let deadline = Date().addingTimeInterval(5)
    while !app.isTerminated && Date() < deadline {
      RunLoop.current.run(until: Date().addingTimeInterval(0.1))
    }
    if !app.isTerminated { throw InstallError.busy }
  }

  // Swap atomically on updates. Never replace a file that appeared during a first install.
  let flags = UInt32(replacing ? RENAME_SWAP : RENAME_EXCL)
  if renamex_np(candidate.path, destination.path, flags) != 0 {
    throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
  }
  print("Installed \(destination.path)")
}

enum InstallError: Error { case busy }

do {
  try install()
} catch InstallError.busy {
  fail("Quit Window Drag from its menu bar icon and try again.")
} catch {
  fail(error.localizedDescription)
}
if launch {
  let open = Process()
  open.executableURL = URL(fileURLWithPath: "/usr/bin/open")
  open.arguments = [destination.path, "--args", "--request-accessibility"]
  try open.run()
  open.waitUntilExit()
  guard open.terminationStatus == 0 else {
    fail("Installed, but could not launch. Open the app from \(applications.path).")
  }
  print("Allow Window Drag in Privacy & Security → Accessibility if prompted.")
}
