import SwiftUI
import SoraCore

/// Compact Option A month calendar embedded in the sidebar for browsing meetings by date.
struct SoraSidebarCalendarView: View {
    @ObservedObject var viewModel: SoraViewModel
    @State private var displayedMonth: Date

    private let calendar = Calendar.current
    private let weekdaySymbols = ["일", "월", "화", "수", "목", "금", "토"]
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)

    init(viewModel: SoraViewModel) {
        self.viewModel = viewModel
        let anchor = viewModel.selectedCalendarDate ?? Date()
        let cal = Calendar.current
        let comps = cal.dateComponents([.year, .month], from: anchor)
        _displayedMonth = State(initialValue: cal.date(from: comps) ?? anchor)
    }

    var body: some View {
        let dayCounts = viewModel.meetingCountsByDay(calendar: calendar)
        let monthMeetingTotal = totalMeetings(in: displayedMonth, counts: dayCounts)
        let days = calendarCells(for: displayedMonth)

        VStack(alignment: .leading, spacing: 8) {
            // Month navigation header
            HStack(spacing: 4) {
                Text(monthTitle(displayedMonth))
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(SoraTheme.inkPrimary)

                if monthMeetingTotal > 0 {
                    Text("\(monthMeetingTotal)")
                        .font(.system(size: 10.5, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(SoraTheme.accent)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(SoraTheme.accentSoft, in: Capsule())
                }

                Spacer(minLength: 4)

                if !calendar.isDate(displayedMonth, equalTo: Date(), toGranularity: .month) || viewModel.selectedCalendarDate != nil {
                    Button("오늘") {
                        jumpToToday()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(SoraTheme.accent)
                    .padding(.horizontal, 6)
                    .frame(height: 22)
                    .soraHoverBackground(cornerRadius: 5)
                    .help("오늘 날짜로 이동")
                }

                Button {
                    shiftMonth(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(SoraTheme.inkSecondary)
                        .frame(width: 22, height: 22)
                }
                .buttonStyle(.plain)
                .soraHoverBackground(cornerRadius: 5)
                .help("이전 달")

                Button {
                    shiftMonth(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(SoraTheme.inkSecondary)
                        .frame(width: 22, height: 22)
                }
                .buttonStyle(.plain)
                .soraHoverBackground(cornerRadius: 5)
                .help("다음 달")
            }

            // Weekday header
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(SoraTheme.inkTertiary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 16)
                }
            }

            // Day grid
            LazyVGrid(columns: columns, spacing: 3) {
                ForEach(days) { cell in
                    if let date = cell.date {
                        let count = dayCounts[calendar.startOfDay(for: date)] ?? 0
                        let isSelected = viewModel.selectedCalendarDate.map { calendar.isDate($0, inSameDayAs: date) } ?? false
                        let isToday = calendar.isDateInToday(date)

                        Button {
                            viewModel.toggleCalendarDate(date)
                        } label: {
                            VStack(spacing: 2.5) {
                                Text("\(calendar.component(.day, from: date))")
                                    .font(.system(size: 11.5, weight: (isSelected || isToday || count > 0) ? .semibold : .regular))
                                    .monospacedDigit()
                                    .foregroundStyle(dayForeground(isSelected: isSelected, isToday: isToday, hasMeetings: count > 0))
                                    .frame(width: 22, height: 22)
                                    .background {
                                        if isSelected {
                                            Circle()
                                                .fill(SoraTheme.accent)
                                                .frame(width: 22, height: 22)
                                        } else if isToday {
                                            Circle()
                                                .strokeBorder(SoraTheme.accent.opacity(0.65), lineWidth: 1.2)
                                                .frame(width: 22, height: 22)
                                        }
                                    }

                                Circle()
                                    .fill(count > 0 ? SoraTheme.accent.opacity(0.85) : Color.clear)
                                    .frame(width: 3.5, height: 3.5)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 31)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .soraHoverBackground(cornerRadius: 6)
                        .help(dayTooltip(date: date, count: count))
                    } else {
                        Color.clear
                            .frame(height: 30)
                    }
                }
            }
        }
        .padding(10)
        .background(SoraTheme.elevatedSurface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(SoraTheme.hairline, lineWidth: 1)
        )
        .onChange(of: viewModel.selectedCalendarDate) { _, newDate in
            guard let newDate else { return }
            if !calendar.isDate(newDate, equalTo: displayedMonth, toGranularity: .month) {
                let comps = calendar.dateComponents([.year, .month], from: newDate)
                if let monthStart = calendar.date(from: comps) {
                    displayedMonth = monthStart
                }
            }
        }
    }

    private func dayForeground(isSelected: Bool, isToday: Bool, hasMeetings: Bool) -> Color {
        if isSelected { return SoraTheme.primaryButtonInk }
        if isToday { return SoraTheme.accent }
        return hasMeetings ? SoraTheme.inkPrimary : SoraTheme.inkSecondary
    }

    private func shiftMonth(by delta: Int) {
        if let next = calendar.date(byAdding: .month, value: delta, to: displayedMonth) {
            displayedMonth = next
        }
    }

    private func jumpToToday() {
        let now = Date()
        let comps = calendar.dateComponents([.year, .month], from: now)
        displayedMonth = calendar.date(from: comps) ?? now
        if viewModel.selectedCalendarDate != nil {
            viewModel.selectedCalendarDate = calendar.startOfDay(for: now)
        }
    }

    private func monthTitle(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        f.dateFormat = "yyyy년 M월"
        return f.string(from: date)
    }

    private func dayTooltip(date: Date, count: Int) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        f.dateFormat = "M월 d일 (E)"
        let label = f.string(from: date)
        return count > 0 ? "\(label) · 회의 \(count)건" : "\(label) · 기록 없음"
    }

    private func totalMeetings(in month: Date, counts: [Date: Int]) -> Int {
        counts.reduce(0) { sum, entry in
            calendar.isDate(entry.key, equalTo: month, toGranularity: .month) ? sum + entry.value : sum
        }
    }

    private func calendarCells(for month: Date) -> [CalendarDayCell] {
        guard let monthInterval = calendar.dateInterval(of: .month, for: month),
              let dayRange = calendar.range(of: .day, in: .month, for: month) else {
            return []
        }

        let firstDay = monthInterval.start
        let firstWeekday = calendar.component(.weekday, from: firstDay) // 1 = Sun ... 7 = Sat
        let leadingBlanks = max(0, firstWeekday - 1)

        var cells: [CalendarDayCell] = (0..<leadingBlanks).map { idx in
            CalendarDayCell(id: "blank-\(idx)", date: nil)
        }

        for day in dayRange {
            if let date = calendar.date(byAdding: .day, value: day - 1, to: firstDay) {
                cells.append(CalendarDayCell(id: "day-\(day)", date: date))
            }
        }
        return cells
    }
}

private struct CalendarDayCell: Identifiable {
    let id: String
    let date: Date?
}
