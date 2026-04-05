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
        scrollView.showsVerticalScrollIndicator = showsIndicators
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.indicatorStyle = indicatorStyle
        scrollView.backgroundColor = .clear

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

        return scrollView
    }

    func updateUIView(_ uiView: UIScrollView, context: Context) {
        uiView.showsVerticalScrollIndicator = showsIndicators
        uiView.indicatorStyle = indicatorStyle
        context.coordinator.hostingController.rootView = content
    }

    final class Coordinator {
        let hostingController: UIHostingController<Content>

        init(content: Content) {
            hostingController = UIHostingController(rootView: content)
            hostingController.view.backgroundColor = .clear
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
