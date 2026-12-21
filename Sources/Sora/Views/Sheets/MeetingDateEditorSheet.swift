import SwiftUI
import SoraCore

/// Reusable native macOS date & time picker for updating a meeting's recorded date (`createdAt`).
struct MeetingDatePickerContent: View {
    let meetingTitle: String
    let initialDate: Date
    let onSave: (Date) -> Void
    let onCancel: () -> Void

    @State private var draftDate: Date

    init(
        meetingTitle: String,
        initialDate: Date,
        onSave: @escaping (Date) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.meetingTitle = meetingTitle
        self.initialDate = initialDate
        self.onSave = onSave
        self.onCancel = onCancel
        _draftDate = State(initialValue: initialDate)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("회의 날짜 및 시간 변경")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(SoraTheme.inkPrimary)
                Text(meetingTitle.isEmpty ? "제목 없는 회의" : meetingTitle)
                    .font(.system(size: 12))
                    .foregroundStyle(SoraTheme.inkSecondary)
                    .lineLimit(1)
            }

            DatePicker(
                "날짜",
                selection: $draftDate,
                displayedComponents: [.date]
            )
            .datePickerStyle(.graphical)
            .labelsHidden()
            .environment(\.locale, Locale(identifier: "ko_KR"))
            .tint(SoraTheme.accent)

            Divider().overlay(SoraTheme.hairline)

            HStack(spacing: 8) {
                Text("시간")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(SoraTheme.inkSecondary)

                DatePicker(
                    "시간",
                    selection: $draftDate,
                    displayedComponents: [.hourAndMinute]
                )
                .labelsHidden()
                .datePickerStyle(.stepperField)
                .environment(\.locale, Locale(identifier: "ko_KR"))

                Spacer(minLength: 4)

                Button("오늘") {
                    draftDate = preservingTime(from: draftDate, onDay: Date())
                }
                .buttonStyle(.plain)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(SoraTheme.accent)
                .padding(.horizontal, 7)
                .frame(height: 24)
                .soraHoverBackground(cornerRadius: 6)

                Button("어제") {
                    if let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date()) {
                        draftDate = preservingTime(from: draftDate, onDay: yesterday)
                    }
                }
                .buttonStyle(.plain)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(SoraTheme.inkSecondary)
                .padding(.horizontal, 7)
                .frame(height: 24)
                .soraHoverBackground(cornerRadius: 6)
            }

            Divider().overlay(SoraTheme.hairline)

            HStack {
                Spacer()
                Button("취소") {
                    onCancel()
                }
                .keyboardShortcut(.cancelAction)

                Button("날짜 저장") {
                    onSave(draftDate)
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .tint(SoraTheme.accent)
            }
        }
        .padding(16)
        .frame(width: 288)
        .background(SoraTheme.overSurface)
    }

    private func preservingTime(from source: Date, onDay targetDay: Date) -> Date {
        let cal = Calendar.current
        let time = cal.dateComponents([.hour, .minute, .second], from: source)
        var day = cal.dateComponents([.year, .month, .day], from: targetDay)
        day.hour = time.hour
        day.minute = time.minute
        day.second = time.second
        return cal.date(from: day) ?? targetDay
    }
}

/// Modal sheet wrapper presented when changing a meeting's date from the sidebar, calendar, or menu bar.
struct MeetingDateEditorSheet: View {
    let meeting: Meeting
    let onSave: (Date) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        MeetingDatePickerContent(
            meetingTitle: meeting.title,
            initialDate: meeting.createdAt,
            onSave: { newDate in
                onSave(newDate)
                dismiss()
            },
            onCancel: {
                dismiss()
            }
        )
    }
}
