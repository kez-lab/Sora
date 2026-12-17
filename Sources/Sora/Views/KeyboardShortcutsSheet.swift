import SwiftUI

/// Compact macOS keyboard shortcut cheatsheet opened with `⌘/`.
struct KeyboardShortcutsSheet: View {
    @Environment(\.dismiss) private var dismiss

    private let sections: [(title: String, items: [(keys: String, desc: String)])] = [
        ("녹음 및 파일", [
            ("⌘ R", "새 회의 녹음 시작 / 종료 및 전사"),
            ("⌘ M", "녹음 중 중요 시점 북마크 추가"),
            ("⌘ I", "오디오 파일 불러오기 (.wav, .m4a, .mp3)")
        ]),
        ("재생 및 탐색", [
            ("⌥ ← / ⌥ →", "오디오 10초 뒤로 / 앞으로 이동"),
            ("⌥ ↑ / ⌥ ↓", "이전 / 다음 발화로 즉시 점프"),
            ("발화 더블클릭", "해당 발화 시작 시점부터 즉시 재생")
        ]),
        ("문서 및 보기", [
            ("⌘ F", "현재 회의록 내 키워드 검색"),
            ("⌘ + / ⌘ - / ⌘ 0", "전사 글자 크기 확대 / 축소 / 초기화"),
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
