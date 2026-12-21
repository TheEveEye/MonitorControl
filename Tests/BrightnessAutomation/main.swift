import Cocoa

enum Command { case brightness }
enum PrefKey: String { case brightnessAutomations, friendlyName, unavailableDDC }

let suiteName = "MonitorControl.BrightnessAutomation.Tests.\(UUID().uuidString)"
let prefs = UserDefaults(suiteName: suiteName)!

final class App {
  var sleepID = 0
  var reconfigureID = 0
}

let app = App()

final class SliderHandler {
  func setValue(_ value: Float, displayID: UInt32) {}
}

class Display {
  let prefsId: String
  let identifier: UInt32
  let name: String
  var isDummy = false
  var sliderHandler: [Command: SliderHandler] = [:]
  var values: [Float] = []

  init(_ id: String, _ identifier: UInt32) {
    self.prefsId = id
    self.identifier = identifier
    self.name = id
  }

  func readPrefAsString(key: PrefKey) -> String { "" }
  func readPrefAsBool(key: PrefKey, for command: Command) -> Bool { false }
  func setBrightness(_ value: Float) -> Bool {
    self.values.append(value)
    return true
  }
}

final class OtherDisplay: Display {
  func isSw() -> Bool { false }
}

final class DisplayManager {
  static let shared = DisplayManager()
  var displays: [Display] = []
  func getAllDisplays() -> [Display] { self.displays }
}

func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
  guard condition() else {
    print("FAIL: \(message)")
    exit(1)
  }
}

let first = Display("first", 1)
let second = Display("second", 2)
let later = Display("later", 3)
let disabled = Display("disabled", 4)
DisplayManager.shared.displays = [first, second, later, disabled]

let calendar = Calendar.current
let now = Date()
let nextTime = calendar.date(byAdding: .minute, value: 10, to: now)!
let laterTime = calendar.date(byAdding: .minute, value: 20, to: now)!

func rule(_ id: String, _ date: Date, _ value: Float, enabled: Bool = true) -> BrightnessAutomation {
  let time = calendar.dateComponents([.hour, .minute], from: date)
  return BrightnessAutomation(id: id, isEnabled: enabled, hour: time.hour!, minute: time.minute!, brightness: value, targetMode: .specific, targetDisplayPrefsIds: [id], targetDisplayLabels: [id], lastRunDate: nil)
}

let manager = BrightnessAutomationManager()
manager.upsert(rule("first", nextTime, 0.3))
manager.upsert(rule("second", nextTime, 0.8))
manager.upsert(rule("later", laterTime, 0.5))
manager.upsert(rule("disabled", nextTime, 0.6, enabled: false))

let timer = Mirror(reflecting: manager).children.first { $0.label == "timer" }!.value as! Timer
timer.fire()

expect(first.values == [0.3], "first display did not receive its scheduled brightness")
expect(second.values == [0.8], "second display did not receive its scheduled brightness")
expect(later.values.isEmpty, "later rule ran early")
expect(disabled.values.isEmpty, "disabled rule ran")
expect(manager.automations.filter { $0.id == "first" || $0.id == "second" }.allSatisfy { $0.lastRunDate != nil }, "executed rules were not recorded")
print("PASS: simultaneous rules run independently; later and disabled rules do not")
prefs.removePersistentDomain(forName: suiteName)