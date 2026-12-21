import SwiftUI
import SoraCore

/// Full-canvas monthly calendar showing every recording (today and previous recordings)
/// directly inside each date cell, with instant open and date-change actions.
struct SoraFullCalendarView: View {
    @ObservedObject var viewModel: SoraViewModel
    var embedded: Bool = false
    @State private var displayedMonth: Date

    private let calendar = Calendar.current
    private let weekdaySymbols = ["일", "월", "화", "수", "목", "금", "토"]

    init(viewModel: SoraViewModel, embedded: Bool = false) {
        self.viewModel = viewModel
        self.embedded = embedded
        let anchor = viewModel.selectedCalendarDate ?? viewModel.selectedMeeting?.createdAt ?? Date()
        let cal = Calendar.current
        let comps = cal.dateComponents([.year, .month], from: anchor)
        _displayedMonth = State(initialValue: cal.date(from: comps) ?? anchor)
    }

    var body: some View {
        let groupedByDay = viewModel.meetingsByDay(calendar: calendar)
        let months = viewModel.monthsWithMeetings(calendar: calendar)
        let monthMeetings = viewModel.meetings(inMonth: displayedMonth, calendar: calendar)
        let weeks = monthWeeks(for: displayedMonth)

        VStack(spacing: 0) {
            calendarHeader(monthCount: monthMeetings.count, months: months)
            Rectangle().fill(SoraTheme.hairline).frame(height: 1)

            // Weekday row
            HStack(spacing: 0) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(SoraTheme.inkSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                }
            }
            .background(SoraTheme.sidebarSurface)
            Rectangle().fill(SoraTheme.hairline).frame(height: 1)

            // Full-height month grid
            GeometryReader { geo in
                let rowCount = max(1, weeks.count)
                let rowHeight = max(84, floor(geo.size.height / CGFloat(rowCount)))

                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(weeks.enumerated()), id: \.offset) { rowIdx, week in
                            HStack(spacing: 0) {
                                ForEach(Array(week.enumerated()), id: \.offset) { colIdx, cellDate in
                                    dayCell(
                                        date: cellDate,
                                        meetings: cellDate.map { groupedByDay[calendar.startOfDay(for: $0)] ?? [] } ?? [],
                                        height: rowHeight
                                    )
                                    .overlay(alignment: .trailing) {
                                        if colIdx < 6 {
                                            Rectangle().fill(SoraTheme.hairline).frame(width: 1)
                                        }
                                    }
                                }
                            }
                            .overlay(alignment: .bottom) {
                                if rowIdx < weeks.count - 1 {
                                    Rectangle().fill(SoraTheme.hairline).frame(height: 1)
                                }
                            }
                        }
                    }
                }
                .scrollIndicators(.automatic)
            }
            .background(SoraTheme.canvas)
        }
        .background(SoraTheme.canvas)
        .onChange(of: viewModel.selectedCalendarDate) { _, newDate in
            guard let newDate else { return }
            syncDisplayedMonth(to: newDate)
        }
    }

    private func calendarHeader(monthCount: Int, months: [(monthStart: Date, count: Int)]) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(monthTitle(displayedMonth))
                        .font(.system(size: embedded ? 15.5 : 21, weight: .bold))
                        .tracking(-0.3)
                        .foregroundStyle(SoraTheme.inkPrimary)

                    Text("회의 \(monthCount)건")
                        .font(.system(size: 11.5, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(monthCount > 0 ? SoraTheme.accent : SoraTheme.inkSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2.5)
                        .background(
                            monthCount > 0 ? SoraTheme.accentSoft : SoraTheme.subtleSurface,
                            in: Capsule()
                        )
                }

                if !embedded {
                    Text("날짜별 녹음 항목을 클릭해 바로 열거나 우클릭으로 날짜를 변경할 수 있습니다")
                        .font(.system(size: 12.5))
                        .foregroundStyle(SoraTheme.inkSecondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            // Quick month jump pills when recordings exist across multiple months
            if months.count > 1 {
                HStack(spacing: 4) {
                    ForEach(months.prefix(4), id: \.monthStart) { entry in
                        let isCurrent = calendar.isDate(entry.monthStart, equalTo: displayedMonth, toGranularity: .month)
                        Button {
                            displayedMonth = entry.monthStart
                        } label: {
                            Text("\(shortMonthLabel(entry.monthStart)) · \(entry.count)")
                                .font(.system(size: 11.5, weight: isCurrent ? .semibold : .medium))
                                .monospacedDigit()
                                .foregroundStyle(isCurrent ? SoraTheme.primaryButtonInk : SoraTheme.inkSecondary)
                                .padding(.horizontal, 8)
                                .frame(height: 26)
                                .background(
                                    isCurrent ? SoraTheme.accent : SoraTheme.subtleSurface,
                                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            HStack(spacing: 4) {
                Button {
                    shiftMonth(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(SoraTheme.inkBody)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .soraHoverBackground(cornerRadius: 6)
                .help("이전 달")

                Button("오늘") {
                    syncDisplayedMonth(to: Date())
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(SoraTheme.inkPrimary)
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .help("이번 달로 이동")

                Button {
                    shiftMonth(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(SoraTheme.inkBody)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .soraHoverBackground(cornerRadius: 6)
                .help("다음 달")
            }

            if !embedded {
                Button {
                    viewModel.isArchivePresented = false
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "doc.text")
                            .font(.system(size: 12, weight: .medium))
                        Text("전사문으로")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .foregroundStyle(SoraTheme.inkPrimary)
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(SoraTheme.hairline, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .help("전체 캘린더 닫기 (⇧⌘C)")
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, embedded ? 10 : 14)
        .frame(minHeight: embedded ? 48 : 74)
    }

    @ViewBuilder
    private func dayCell(date: Date?, meetings: [Meeting], height: CGFloat) -> some View {
        if let date {
            let isInMonth = calendar.isDate(date, equalTo: displayedMonth, toGranularity: .month)
            let isToday = calendar.isDateInToday(date)
            let isSelectedDay = viewModel.selectedCalendarDate.map { calendar.isDate($0, inSameDayAs: date) } ?? false
            let maxVisible = height >= 120 ? 4 : 3

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Text("\(calendar.component(.day, from: date))")
                        .font(.system(size: 12, weight: (isToday || !meetings.isEmpty) ? .semibold : .regular))
                        .monospacedDigit()
                        .foregroundStyle(
                            isToday
                                ? SoraTheme.primaryButtonInk
                                : (isInMonth ? SoraTheme.inkPrimary : SoraTheme.inkTertiary)
                        )
                        .frame(width: 22, height: 22)
                        .background {
                            if isToday {
                                Circle().fill(SoraTheme.accent)
                            }
                        }

                    if !meetings.isEmpty {
                        Text("\(meetings.count)")
                            .font(.system(size: 10.5, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(SoraTheme.accent)
                    }

                    Spacer(minLength: 0)
                }

                VStack(alignment: .leading, spacing: 3) {
                    ForEach(meetings.prefix(maxVisible)) { meeting in
                        calendarMeetingChip(meeting)
                    }

                    if meetings.count > maxVisible {
                        Button {
                            viewModel.selectedCalendarDate = calendar.startOfDay(for: date)
                            viewModel.isCalendarVisible = true
                            viewModel.isArchivePresented = false
                        } label: {
                            Text("+\(meetings.count - maxVisible)건 더보기")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(SoraTheme.accent)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(7)
            .frame(maxWidth: .infinity, minHeight: height, maxHeight: height, alignment: .topLeading)
            .background(
                isSelectedDay
                    ? SoraTheme.accentSoft.opacity(0.45)
                    : (isInMonth ? SoraTheme.canvas : SoraTheme.sidebarSurface.opacity(0.45))
            )
            .contentShape(Rectangle())
            .onTapGesture {
                viewModel.toggleCalendarDate(date)
            }
        } else {
            Color.clear
                .frame(maxWidth: .infinity, minHeight: height, maxHeight: height)
        }
    }

    private func calendarMeetingChip(_ meeting: Meeting) -> some View {
        let isSelected = viewModel.selectedMeetingID == meeting.id
        return Button {
            viewModel.openMeetingFromCalendar(meeting.id)
        } label: {
            HStack(spacing: 4) {
                Circle()
                    .fill(meeting.isPinned ? SoraTheme.warningAmber : SoraTheme.accent)
                    .frame(width: 5, height: 5)
                Text(shortClock(meeting.createdAt))
                    .font(.system(size: 10, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? SoraTheme.sidebarSelectedMeta : SoraTheme.inkTertiary)
                Text(meeting.title.isEmpty ? "제목 없는 회의" : meeting.title)
                    .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? SoraTheme.sidebarSelectedTitle : SoraTheme.inkPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 3.5)
            .background(
                isSelected ? SoraTheme.sidebarSelectedCard : SoraTheme.elevatedSurface,
                in: RoundedRectangle(cornerRadius: 5, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(isSelected ? SoraTheme.accent.opacity(0.35) : SoraTheme.hairline, lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
        .help("\(meeting.title) · \(TimeFormatter.mmss(meeting.duration))")
        .contextMenu {
            Button("회의 열기") {
                viewModel.openMeetingFromCalendar(meeting.id)
            }
            Button("날짜 변경...") {
                viewModel.requestDateEdit(for: meeting.id)
            }
            Button("제목 변경...") {
                viewModel.isArchivePresented = false
                viewModel.requestTitleRename(for: meeting.id)
            }
            Button(meeting.isPinned ? "상단 고정 해제" : "상단에 고정") {
                viewModel.togglePinMeeting(meeting.id)
            }
            Divider()
            Button("삭제", role: .destructive) {
                viewModel.deleteMeeting(meeting.id)
            }
        }
    }

    private func syncDisplayedMonth(to date: Date) {
        let comps = calendar.dateComponents([.year, .month], from: date)
        if let monthStart = calendar.date(from: comps) {
            displayedMonth = monthStart
        }
    }

    private func shiftMonth(by delta: Int) {
        if let next = calendar.date(byAdding: .month, value: delta, to: displayedMonth) {
            displayedMonth = next
        }
    }

    private func monthTitle(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        f.dateFormat = "yyyy년 M월"
        return f.string(from: date)
    }

    private func shortMonthLabel(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: Date())
        f.dateFormat = sameYear ? "M월" : "yy.M월"
        return f.string(from: date)
    }

    private func shortClock(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }

    /// Generates full 7-column weeks covering the month (including adjacent-month boundary dates).
    private func monthWeeks(for month: Date) -> [[Date?]] {
        guard let monthInterval = calendar.dateInterval(of: .month, for: month),
              let dayRange = calendar.range(of: .day, in: .month, for: month) else {
            return []
        }

        let firstDay = monthInterval.start
        let firstWeekday = calendar.component(.weekday, from: firstDay) // 1 = Sun ... 7 = Sat
        let leadingCount = max(0, firstWeekday - 1)

        var flat: [Date] = []
        if leadingCount > 0 {
            for offset in stride(from: -leadingCount, to: 0, by: 1) {
                if let d = calendar.date(byAdding: .day, value: offset, to: firstDay) {
                    flat.append(d)
                }
            }
        }
        for day in dayRange {
            if let d = calendar.date(byAdding: .day, value: day - 1, to: firstDay) {
                flat.append(d)
            }
        }
        while flat.count % 7 != 0 {
            if let last = flat.last, let next = calendar.date(byAdding: .day, value: 1, to: last) {
                flat.append(next)
            } else {
                break
            }
        }

        var weeks: [[Date?]] = []
        var idx = 0
        while idx < flat.count {
            weeks.append(Array(flat[idx..<min(idx + 7, flat.count)]))
            idx += 7
        }
        return weeks
    }
}
