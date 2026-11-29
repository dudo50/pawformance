import AppKit

let app = NSApplication.shared
if DevTools.run() { exit(0) }
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory) // menu bar only, no Dock icon
app.run()
