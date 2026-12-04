import Cocoa

private let appDelegate = AppDelegate()
let app = NSApplication.shared
app.delegate = appDelegate
app.mainMenu = ApplicationMenu.make()
_ = NSApplicationMain(CommandLine.argc, CommandLine.unsafeArgv)
