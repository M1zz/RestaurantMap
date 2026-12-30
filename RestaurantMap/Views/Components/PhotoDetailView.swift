import SwiftUI
import LeeoKit

/// 전체화면 사진 뷰어 (스와이프로 이동, 핀치 줌 지원)
struct PhotoDetailView: View {
    let photos: [VisitPhoto]
    let initialIndex: Int

    @State private var currentIndex: Int
    @Environment(\.dismiss) private var dismiss

    init(photos: [VisitPhoto], initialIndex: Int) {
        self.photos = photos
        self.initialIndex = initialIndex
        self._currentIndex = State(initialValue: initialIndex)
    }

    var body: some View {
        ZStack {
            Color.black
                .ignoresSafeArea()

            #if os(macOS)
            // 맥에는 옆으로 넘기는 탭이 없다 — 화살표 단추 · 화살표 키로 넘긴다.
            if photos.indices.contains(currentIndex) {
                ZoomableImageView(data: photos[currentIndex].data)
                    .id(currentIndex)
            }
            HStack {
                pageButton("chevron.left", by: -1)
                Spacer()
                pageButton("chevron.right", by: 1)
            }
            .padding()
            #else
            TabView(selection: $currentIndex) {
                ForEach(Array(photos.enumerated()), id: \.element.id) { index, photo in
                    ZoomableImageView(data: photo.data)
                        .tag(index)
                }
            }
            .pagedTabs(showsIndex: false)
            #endif

            // 닫기 버튼
            VStack {
                HStack {
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 30))
                            .foregroundStyle(.white.opacity(0.8), .black.opacity(0.5))
                    }
                    .accessibilityLabel(Text("닫기"))
                    .padding()
                }
                Spacer()
            }

            // 페이지 인디케이터 (하단)
            VStack {
                Spacer()
                Text("\(currentIndex + 1) / \(photos.count)")
                    .leeoRolling(currentIndex)
                    .font(.caption)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.black.opacity(0.5))
                    .cornerRadius(12)
                    .padding(.bottom, 50)
            }
        }
    }
}

#if os(macOS)
private extension PhotoDetailView {
    func pageButton(_ symbol: String, by step: Int) -> some View {
        let target = currentIndex + step
        return Button {
            currentIndex = target
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(.white.opacity(0.85))
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .keyboardShortcut(step < 0 ? .leftArrow : .rightArrow, modifiers: [])
        .opacity(photos.indices.contains(target) ? 1 : 0)
        .disabled(!photos.indices.contains(target))
    }
}
#endif

// MARK: - Zoomable Image View
struct ZoomableImageView: View {
    let data: Data?

    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        GeometryReader { geometry in
            PhotoDataImage(data: data) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .scaleEffect(scale)
                        .offset(offset)
                        .gesture(magnificationGesture)
                        .gesture(dragGesture)
                        .onTapGesture(count: 2) {
                            // 더블 탭으로 줌 리셋
                            withAnimation {
                                scale = 1.0
                                offset = .zero
                                lastScale = 1.0
                                lastOffset = .zero
                            }
                        }
                        .accessibilityLabel(Text("사진"))
                        // VoiceOver 에서는 핀치 대신 확대/축소 동작으로
                        .accessibilityZoomAction { action in
                            switch action.direction {
                            case .zoomIn: scale = min(scale * 1.5, 5)
                            case .zoomOut:
                                scale = max(scale / 1.5, 1)
                                if scale == 1 { offset = .zero; lastOffset = .zero }
                            }
                            lastScale = scale
                        }
            } loading: {
                loadingPlaceholder
            } failure: {
                failurePlaceholder
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }

    private var magnificationGesture: some Gesture {
        MagnificationGesture()
            .onChanged { value in
                let delta = value / lastScale
                lastScale = value
                scale = min(max(scale * delta, 1.0), 5.0) // 1x ~ 5x 줌
            }
            .onEnded { _ in
                lastScale = 1.0
                if scale < 1.0 {
                    withAnimation {
                        scale = 1.0
                        offset = .zero
                        lastOffset = .zero
                    }
                }
            }
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                offset = CGSize(
                    width: lastOffset.width + value.translation.width,
                    height: lastOffset.height + value.translation.height
                )
            }
            .onEnded { _ in
                lastOffset = offset
                // 줌이 1x이면 오프셋 리셋
                if scale == 1.0 {
                    withAnimation {
                        offset = .zero
                        lastOffset = .zero
                    }
                }
            }
    }

    private var loadingPlaceholder: some View {
        Color.black
            .overlay {
                ProgressView()
                    .tint(.white)
            }
    }

    private var failurePlaceholder: some View {
        Color.black
            .overlay {
                VStack(spacing: 12) {
                    Image(systemName: "photo.fill")
                        .font(.system(size: 50))
                        .foregroundStyle(.gray)
                    Text("이미지를 불러올 수 없습니다")
                        .font(.caption)
                        .foregroundStyle(.gray)
                }
            }
    }
}
