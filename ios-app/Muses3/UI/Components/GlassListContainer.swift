import SwiftUI
import UIKit

struct GlassListContainer<Content: View>: View {

    let width: CGFloat?
    let showsIndicators: Bool
    let indicatorStyle: UIScrollView.IndicatorStyle
    let indicatorColorScheme: ColorScheme?
    let content: Content

    init(
        width: CGFloat? = nil,
        showsIndicators: Bool = true,
        indicatorStyle: UIScrollView.IndicatorStyle = .default,
        indicatorColorScheme: ColorScheme? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.width = width
        self.showsIndicators = showsIndicators
        self.indicatorStyle = indicatorStyle
        self.indicatorColorScheme = indicatorColorScheme
        self.content = content()
    }

    var body: some View {
        IndicatorStyledScrollView(
            showsIndicators: showsIndicators,
            indicatorStyle: indicatorStyle
        ) {
            content
                .padding(.vertical, 20)
                .padding(.horizontal, 16)
        }
        .modifier(OptionalColorSchemeOverride(colorScheme: indicatorColorScheme))
        .frame(width: width)
        .modifier(GlassListContainerBackground())
    }
}

private struct OptionalColorSchemeOverride: ViewModifier {
    let colorScheme: ColorScheme?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let colorScheme {
            content.environment(\.colorScheme, colorScheme)
        } else {
            content
        }
    }
}

struct IndicatorStyledScrollView<Content: View>: UIViewRepresentable {
    let showsIndicators: Bool
    let indicatorStyle: UIScrollView.IndicatorStyle
    let content: Content

    init(
        showsIndicators: Bool = true,
        indicatorStyle: UIScrollView.IndicatorStyle = .default,
        @ViewBuilder content: () -> Content
    ) {
        self.showsIndicators = showsIndicators
        self.indicatorStyle = indicatorStyle
        self.content = content()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(content: content)
    }

    func makeUIView(context: Context) -> UIScrollView {
        let scrollView = UIScrollView()
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.indicatorStyle = indicatorStyle
        scrollView.backgroundColor = .clear
        scrollView.delegate = context.coordinator

        let hostedView = context.coordinator.hostingController.view!
        hostedView.translatesAutoresizingMaskIntoConstraints = false
        hostedView.backgroundColor = .clear
        scrollView.addSubview(hostedView)

        NSLayoutConstraint.activate([
            hostedView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            hostedView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            hostedView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            hostedView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            hostedView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor)
        ])

        let customIndicator = UIView(frame: .zero)
        customIndicator.backgroundColor = .black
        customIndicator.layer.cornerRadius = 1.5
        customIndicator.isUserInteractionEnabled = false
        customIndicator.tag = 9_041
        scrollView.addSubview(customIndicator)
        context.coordinator.indicatorView = customIndicator

        return scrollView
    }

    func updateUIView(_ uiView: UIScrollView, context: Context) {
        uiView.showsVerticalScrollIndicator = false
        uiView.indicatorStyle = indicatorStyle
        context.coordinator.showsIndicators = showsIndicators
        context.coordinator.hostingController.rootView = content
        DispatchQueue.main.async {
            context.coordinator.updateIndicatorFrame(in: uiView)
        }
    }

    final class Coordinator: NSObject, UIScrollViewDelegate {
        let hostingController: UIHostingController<Content>
        weak var indicatorView: UIView?
        var showsIndicators: Bool = true

        init(content: Content) {
            hostingController = UIHostingController(rootView: content)
            hostingController.view.backgroundColor = .clear
        }

        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            updateIndicatorFrame(in: scrollView)
        }

        func scrollViewDidLayoutSubviews(_ scrollView: UIScrollView) {
            updateIndicatorFrame(in: scrollView)
        }

        func updateIndicatorFrame(in scrollView: UIScrollView) {
            guard let indicatorView else { return }
            guard showsIndicators else {
                indicatorView.isHidden = true
                return
            }

            let boundsHeight = scrollView.bounds.height
            let contentHeight = scrollView.contentSize.height
            guard contentHeight > 0, boundsHeight > 0 else {
                indicatorView.isHidden = true
                return
            }

            let maxOffset = max(contentHeight - boundsHeight, 0)
            let isScrollable = maxOffset > 1
            guard isScrollable else {
                indicatorView.isHidden = true
                return
            }

            let visibleRatio = min(max(boundsHeight / contentHeight, 0), 1)
            let thumbHeight = max(28, boundsHeight * visibleRatio)
            let progress = min(max(scrollView.contentOffset.y / maxOffset, 0), 1)
            let availableTrack = max(boundsHeight - thumbHeight, 0)
            let y = scrollView.contentOffset.y + (availableTrack * progress)
            let x = scrollView.contentOffset.x + scrollView.bounds.width - 4
            indicatorView.frame = CGRect(x: x, y: y, width: 3, height: thumbHeight)
            indicatorView.layer.cornerRadius = 1.5
            indicatorView.isHidden = false
        }
    }
}

private struct GlassListContainerBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.white.opacity(0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color.white.opacity(0.18), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.35), radius: 18, y: 10)
    }
}
