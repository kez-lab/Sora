import SwiftUI

/// Compact macOS keyboard shortcut cheatsheet opened with `⌘/`.
struct KeyboardShortcutsSheet: View {
    @Environment(\.dismiss) private var dismiss

    private let sections: [(title: String, items: [(keys: String, desc: String)])] = [
        ("녹음 및 파일", [
            ("⌘ R", "새 회의 녹음 시작 / 종료 및 전사"),
            ("⌘ M", "녹음 중 시점 표시 / 현재 발화 표시 토글"),
            ("⌘ J", "현재 재생 시각에 메모 남기기"),
            ("⌘ I", "오디오 파일 불러오기 (.wav, .m4a, .mp3)")
        ]),
        ("재생 및 탐색", [
            ("⌥ ← / ⌥ →", "오디오 10초 뒤로 / 앞으로 이동"),
            ("⌥ ↑ / ⌥ ↓", "이전 / 다음 발화로 즉시 점프"),
            ("⌘ L", "재생 위치 따라가기 켜기 / 끄기"),
            ("발화 클릭", "해당 발화 시작 시점부터 즉시 재생")
        ]),
        ("문서 및 보기", [
            ("⇧ ⌘ R", "현재 회의 제목 변경"),
            ("⌥ ⌘ D", "현재 회의 날짜 및 시간 변경"),
            ("⇧ ⌘ S", "화자 구분 없이 보기 전환"),
            ("⌥ ⌘ C", "사이드바 날짜별 캘린더 열기 / 닫기"),
            ("⇧ ⌘ A", "전체 회의 기록 모아보기 열기 / 닫기"),
            ("⇧ ⌘ C", "월간 캘린더 보기 열기 / 닫기"),
            ("⌘ F", "현재 회의록 내 화자·전사문 검색"),
            ("⌥ ⌘ I", "표시와 메모 인스펙터 열기 / 닫기"),
            ("⌘ + / ⌘ - / ⌘ 0", "전사 글자 크기 확대 / 축소 / 초기화"),
            ("⌘ ,", "Sora 설정 열기"),
            ("⇧ ⌘ M", "온디바이스 모델 매니저 열기"),
            ("⌘ /", "단축키 안내 열기")
        ])
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("키보드 단축키")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(SoraTheme.inkPrimary)
                Spacer()
                Button("닫기") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
            .padding(18)

            Divider().overlay(SoraTheme.hairline)

            VStack(alignment: .leading, spacing: 18) {
                ForEach(sections, id: \.title) { section in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(section.title)
                            .font(SoraTheme.Typography.micro)
                            .foregroundStyle(SoraTheme.inkTertiary)

                        ForEach(section.items, id: \.desc) { item in
                            HStack {
                                Text(item.desc)
                                    .font(SoraTheme.Typography.caption)
                                    .foregroundStyle(SoraTheme.inkPrimary)
                                Spacer()
                                Text(item.keys)
                                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                                    .foregroundStyle(SoraTheme.inkSecondary)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(SoraTheme.subtleSurface, in: RoundedRectangle(cornerRadius: 5))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 5)
                                            .strokeBorder(SoraTheme.hairline, lineWidth: 1)
                                    )
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .frame(width: 420)
        .background(SoraTheme.canvas)
    }
}
