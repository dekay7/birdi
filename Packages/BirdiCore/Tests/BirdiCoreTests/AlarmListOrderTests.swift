import Foundation
import Testing
@testable import BirdiCore

// HOME-01: Home lists alarms by hour, minute, label (case-insensitive) and id. The enabled state is not part
// of the key, so switching an alarm on or off never moves its row.

private func id(_ n: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", n))!
}

private struct Row: Equatable {
    var name: String
    var key: AlarmListKey
    var isEnabled = true
}

private func row(_ name: String, _ hour: Int, _ minute: Int, label: String, uuid: Int, enabled: Bool = true) -> Row {
    Row(name: name, key: AlarmListKey(hour: hour, minute: minute, label: label, id: id(uuid)), isEnabled: enabled)
}

private func order(_ rows: [Row]) -> [String] {
    alarmListOrder(rows, key: \.key).map(\.name)
}

@Test func earlierTimesComeFirstAndLabelsBreakTiesIgnoringCase() {
    let rows = [
        row("b", 7, 0, label: "b", uuid: 1),
        row("z", 6, 30, label: "z", uuid: 2),
        row("A", 7, 0, label: "A", uuid: 3),
    ]
    #expect(order(rows) == ["z", "A", "b"])
}

@Test func minutesBreakTiesWithinAnHour() {
    let rows = [
        row("late", 7, 45, label: "", uuid: 1),
        row("early", 7, 5, label: "", uuid: 2),
    ]
    #expect(order(rows) == ["early", "late"])
}

@Test func equalTimeAndLabelFallBackToTheIDString() {
    let rows = [
        row("second", 7, 0, label: "Gym", uuid: 9),
        row("first", 7, 0, label: "Gym", uuid: 2),
        row("middle", 7, 0, label: "gym", uuid: 5),
    ]
    #expect(order(rows) == ["first", "middle", "second"])
}

@Test func twoAlarmsAtTheSameTimeStayAsTwoRows() {
    let rows = [
        row("beta", 8, 0, label: "Beta", uuid: 1),
        row("alpha", 8, 0, label: "Alpha", uuid: 2),
    ]
    let ordered = order(rows)
    #expect(ordered.count == 2)
    #expect(ordered == ["alpha", "beta"])
}

@Test func switchingAnAlarmOnOrOffNeverReordersTheList() {
    var rows = [
        row("a", 6, 0, label: "a", uuid: 1),
        row("b", 7, 0, label: "b", uuid: 2),
        row("c", 9, 0, label: "c", uuid: 3),
    ]
    let before = order(rows)
    rows[0].isEnabled = false
    rows[2].isEnabled = false
    #expect(order(rows) == before)
    rows[0].isEnabled = true
    #expect(order(rows) == before)
}

@Test func anEmptyInputGivesAnEmptyList() {
    #expect(order([]).isEmpty)
}

@Test func theInputOrderDoesNotChangeTheResult() {
    let rows = [
        row("a", 6, 0, label: "x", uuid: 1),
        row("b", 6, 0, label: "x", uuid: 2),
        row("c", 7, 0, label: "a", uuid: 3),
        row("d", 7, 0, label: "B", uuid: 4),
    ]
    #expect(order(rows) == order(rows.reversed()))
    #expect(order(rows) == ["a", "b", "c", "d"])
}
