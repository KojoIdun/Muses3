//
//  FeedWithPostMockupView11.swift
//  UIMockups
//
//  Created by Kojo  on 4/7/26.
import SwiftUI

// MARK: - Root with Header Tabs
struct FeedWithPostMockupView13: View {
    private let horizontalPadding: CGFloat = 7
    
    @State private var selectedTab: FeedTab = .global
    @State private var sidebarOpen: Bool = false
    @State private var dragOffset: CGFloat = 0
    @State private var selectedNavTab: NavTab = .home
    
    private let sidebarWidth: CGFloat = 270
    private let navBarHeight: CGFloat = 56
    private let gradientHeight: CGFloat = 40
    
    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                let safeTop = proxy.safeAreaInsets.top
                let safeBottom = proxy.safeAreaInsets.bottom
                let screenHeight = proxy.size.height
                let available = screenHeight - safeTop - safeBottom
                
                // Height reduced by 30px explicitly
                let cardHeight = min(max(available * 0.72, 520), 660) - 30
                
                let currentOffset = sidebarOpen ? sidebarWidth + dragOffset : dragOffset
                let clampedOffset = min(max(currentOffset, 0), sidebarWidth)
                
                ZStack(alignment: .leading) {
                    Color.white.ignoresSafeArea()
                    
                    // Sidebar
                    SidebarView(sidebarOpen: $sidebarOpen)
                        .frame(width: sidebarWidth)
                        .offset(x: clampedOffset - sidebarWidth)
                    
                    // Main feed content
                    ZStack(alignment: .bottom) {
                        VStack(spacing: 0) {
                            header
                            
                            ScrollView(.vertical, showsIndicators: false) {
                                LazyVStack(spacing: 18) {
                                    ForEach(postsForTab) { post in
                                        FeedPostCardView(
                                            post: post,
                                            cardHeight: cardHeight,
                                            // Width reduced by total 30px (15 each side)
                                            horizontalPadding: horizontalPadding + 15
                                        )
                                    }
                                }
                                .padding(.vertical, 16)
                                // Extra bottom padding so content scrolls above the nav bar
                                .padding(.bottom, navBarHeight + gradientHeight)
                            }
                        }
                        
                        // Fading gradient + nav bar pinned to bottom
                        VStack(spacing: 0) {
                            // Gradient fade from transparent to white
                            LinearGradient(
                                gradient: Gradient(colors: [
                                    Color.white.opacity(0),
                                    Color.white.opacity(0.85),
                                    Color.white
                                ]),
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(height: gradientHeight)
                            .allowsHitTesting(false)
                            
                            // Bottom navigation bar
                            BottomNavBar(selectedTab: $selectedNavTab)
                                .frame(height: navBarHeight)
                                .background(Color.white)
                        }
                    }
                    .offset(x: clampedOffset)
                }
                // FIX 1: Gesture moved to ZStack so swiping on the sidebar also closes it
                .gesture(
                    DragGesture(minimumDistance: 15)
                        .onChanged { value in
                            let startX = value.startLocation.x
                            if sidebarOpen {
                                if value.translation.width < 0 {
                                    dragOffset = value.translation.width
                                }
                            } else {
                                if startX < 40 && value.translation.width > 0 {
                                    dragOffset = value.translation.width
                                }
                            }
                        }
                        .onEnded { value in
                            let threshold: CGFloat = sidebarWidth * 0.4
                            if sidebarOpen {
                                if -value.translation.width > threshold || value.predictedEndTranslation.width < -threshold {
                                    sidebarOpen = false
                                }
                            } else {
                                if value.translation.width > threshold || value.predictedEndTranslation.width > threshold {
                                    sidebarOpen = true
                                }
                            }
                            dragOffset = 0
                        }
                )
                .animation(.easeOut(duration: 0.25), value: sidebarOpen)
                .animation(.easeOut(duration: 0.05), value: dragOffset)
            }
            .navigationBarHidden(true)
        }
    }
    
    private var header: some View {
        VStack(spacing: 10) {
            HStack {
                Text("MUSES")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.black)
                Spacer()
            }
            .padding(.horizontal, 18)
            
            HStack(spacing: 30) {
                tabItem(.global)
                tabItem(.following)
                tabItem(.friends)
            }
        }
        .padding(.top, 10)
        .padding(.bottom, 10)
    }
    
    private func tabItem(_ tab: FeedTab) -> some View {
        VStack(spacing: 4) {
            Button {
                selectedTab = tab
            } label: {
                Text(tab.title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.black)
            }
            
            Rectangle()
                .fill(selectedTab == tab ? Color.black : Color.clear)
                .frame(height: 1.5)
        }
    }
    
    private var postsForTab: [FeedPostMock] {
        switch selectedTab {
        case .global: return FeedPostMock.global
        case .following: return FeedPostMock.following
        case .friends: return FeedPostMock.friends
        }
    }
}

// MARK: - Nav Tab
private enum NavTab {
    case home, explore, notifications, dms
}

// MARK: - Bottom Navigation Bar
private struct BottomNavBar: View {
    @Binding var selectedTab: NavTab
    
    var body: some View {
        HStack {
            // Home
            navButton(icon: "house", tab: .home)
            
            Spacer()
            
            // Explore
            navButton(icon: "magnifyingglass", tab: .explore)
            
            Spacer()
            
            // Notifications
            navButton(icon: "bell", tab: .notifications)
            
            Spacer()
            
            // DMs
            navButton(icon: "envelope", tab: .dms)
            
            Spacer()
            
            // Create new post button
            Button {
                // Create post action
            } label: {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.black)
                    .frame(width: 42, height: 42)
                    .overlay(
                        Image(systemName: "plus")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundColor(.white)
                    )
            }
        }
        .padding(.horizontal, 22)
        .frame(maxHeight: .infinity)
    }
    
    private func navButton(icon: String, tab: NavTab) -> some View {
        Button {
            selectedTab = tab
        } label: {
            Image(systemName: icon)
                .font(.system(size: 22))
                .foregroundColor(.black)
        }
    }
}

// MARK: - Sidebar
private struct SidebarView: View {
    @Binding var sidebarOpen: Bool
    
    private let navItems = ["Profile", "Bookmarks", "Global Shop", "Leaderboards", "Groups", "Near You", "Analytics","Settings", "Account Center","Help and Learn"]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer()
                .frame(height: 80)
            
            ForEach(navItems, id: \.self) { item in
                Button {
                    // Navigation action
                } label: {
                    Text(item)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 14)
                }
            }
            
            Spacer()
            
            Button {
                // Logout action
            } label: {
                Text("Logout")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Color.gray)
            }
            .padding(.bottom, 40)
        }
        .padding(.horizontal, 24)
        .frame(maxHeight: .infinity)
        .background(Color.white)
    }
}

// MARK: - Tabs
private enum FeedTab {
    case global, following, friends
    
    var title: String {
        switch self {
        case .global: return "Global"
        case .following: return "Following"
        case .friends: return "Friends"
        }
    }
}

// MARK: - Card
private struct FeedPostCardView: View {
    let post: FeedPostMock
    let cardHeight: CGFloat
    let horizontalPadding: CGFloat
    
    @State private var showRating = false
    
    var body: some View {
        ZStack {
            if showRating {
                RatingView(isPresented: $showRating)
                    .transition(.opacity)
            } else {
                content
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: showRating)
        .frame(height: cardHeight)
        .frame(maxWidth: .infinity)
        .overlay(
            RoundedRectangle(cornerRadius: 30)
                .stroke(Color.black, lineWidth: 0.8)
        )
        .clipShape(RoundedRectangle(cornerRadius: 30))
        .padding(.horizontal, horizontalPadding)
    }
    
    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            cardHeader
            bodyText
                .padding(.top, 10)
            Spacer(minLength: 0)
            footer
        }
        .padding(18)
    }
    
    private var cardHeader: some View {
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(Color.black.opacity(0.08))
                .frame(width: 40, height: 40)
            
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(post.displayName)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.black)
                    
                    Text("@\(post.username)")
                        .font(.system(size: 12))
                        .foregroundColor(.gray)
                    
                    Spacer()
                    
                    Text(post.timeAgo)
                        .font(.system(size: 12))
                        .foregroundColor(.gray)
                }
                
                HStack(spacing: 6) {
                    Pill(text: post.accountType)
                    Pill(text: post.mode)
                    Pill(text: post.fashionTag)
                }
            }
            
            Menu {
                Button("Option") {}
            } label: {
                Image(systemName: "ellipsis")
                    .foregroundColor(.black)
            }
        }
    }
    
    private var bodyText: some View {
        Text(post.text)
            .font(.system(size: 13))
            .foregroundColor(.black)
            .lineSpacing(4)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    private var footer: some View {
        HStack {
            // Comment icon — navigates to comment section
            NavigationLink(destination: CommentSectionView(post: post)) {
                Image(systemName: "bubble.left")
                    .foregroundColor(.black)
            }
            .frame(maxWidth: .infinity)
            
            icon("arrow.2.squarepath")
            icon("heart")
            Button { showRating = true } label: {
                Image(systemName: "dial.medium")
            }
            .frame(maxWidth: .infinity)
            icon("bookmark")
            icon("square.and.arrow.up")
        }
        .foregroundColor(.black)
        .padding(.top, 16)
    }
    
    private func icon(_ name: String) -> some View {
        Image(systemName: name)
            .frame(maxWidth: .infinity)
    }
}

// MARK: - Comment Section View
struct CommentSectionView: View {
    fileprivate let post: FeedPostMock
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Comments")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(.black)
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                
                ForEach(CommentMock.samplesForPost) { comment in
                    NavigationLink(destination: CommentThreadView(comment: comment)) {
                        CommentCellView(comment: comment)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 18)
                }
            }
            .padding(.bottom, 30)
        }
        .background(Color.white)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(false)
        .toolbarColorScheme(.light, for: .navigationBar)
    }
}

// MARK: - Comment Thread View (Recursive)
struct CommentThreadView: View {
    let comment: CommentMock
    
    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                // Parent comment at full size
                CommentCellView(comment: comment, isCompact: false)
                    .padding(.horizontal, 18)
                
                // Divider
                Rectangle()
                    .fill(Color.black.opacity(0.08))
                    .frame(height: 1)
                    .padding(.horizontal, 18)
                
                // Replies (smaller)
                if !comment.replies.isEmpty {
                    ForEach(comment.replies) { reply in
                        NavigationLink(destination: CommentThreadView(comment: reply)) {
                            CommentCellView(comment: reply, isCompact: true)
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 24)
                    }
                } else {
                    Text("No replies yet")
                        .font(.system(size: 13))
                        .foregroundColor(.gray)
                        .padding(.horizontal, 24)
                        .padding(.top, 4)
                }
            }
            .padding(.bottom, 30)
            .padding(.top, 8)
        }
        .background(Color.white)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Comment Cell View
struct CommentCellView: View {
    let comment: CommentMock
    var isCompact: Bool = false
    
    @State private var liked: Bool = false
    
    private var profileSize: CGFloat { isCompact ? 30 : 36 }
    private var nameFont: CGFloat { isCompact ? 12 : 14 }
    private var usernameFont: CGFloat { isCompact ? 10 : 12 }
    private var bodyFont: CGFloat { isCompact ? 12 : 13 }
    private var metaFont: CGFloat { isCompact ? 10 : 11 }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Header row
            HStack(alignment: .top, spacing: 10) {
                Circle()
                    .fill(Color.black.opacity(0.08))
                    .frame(width: profileSize, height: profileSize)
                
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text(comment.displayName)
                            .font(.system(size: nameFont, weight: .bold))
                            .foregroundColor(.black)
                        
                        Text("@\(comment.username)")
                            .font(.system(size: usernameFont))
                            .foregroundColor(.gray)
                        
                        Pill(text: comment.creatorType)
                        
                        Spacer()
                        
                        Text(comment.timeAgo)
                            .font(.system(size: usernameFont))
                            .foregroundColor(.gray)
                    }
                }
                
                Menu {
                    Button("Report") {}
                    Button("Block") {}
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 12))
                        .foregroundColor(.black)
                }
            }
            
            // Comment body text
            Text(comment.text)
                .font(.system(size: bodyFont))
                .foregroundColor(.black)
                .lineSpacing(3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, profileSize + 10)
            
            // Bottom actions
            HStack(spacing: 16) {
                // Reply count + icon
                HStack(spacing: 4) {
                    Text("\(comment.replyCount)")
                        .font(.system(size: metaFont))
                        .foregroundColor(.gray)
                    Image(systemName: "bubble.left")
                        .font(.system(size: 12))
                        .foregroundColor(.black)
                }
                
                // Like button
                Button {
                    liked.toggle()
                } label: {
                    Image(systemName: liked ? "heart.fill" : "heart")
                        .font(.system(size: 12))
                        .foregroundColor(liked ? .red : .black)
                }
                
                Spacer()
            }
            .padding(.leading, profileSize + 10)
        }
        .padding(14)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.black, lineWidth: 0.6)
        )
    }
}

// MARK: - Rating View
private struct RatingView: View {
    @Binding var isPresented: Bool
    let categories = RatingCategory.allCases
    
    var body: some View {
        VStack {
            HStack {
                Spacer()
                Button {
                    isPresented = false
                } label: {
                    Image(systemName: "xmark")
                        .foregroundColor(.black)
                }
            }
            .padding()
            
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 20) {
                ForEach(categories) { category in
                    RatingCell(category: category)
                }
            }
            .padding(.horizontal, 20)
            
            Spacer()
        }
    }
}

// MARK: - Rating Cell
private struct RatingCell: View {
    let category: RatingCategory
    @State private var value: Int = 5
    
    var body: some View {
        VStack(spacing: 6) {
            Text(category.title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.black)
                .multilineTextAlignment(.center)
            
            ClearIndicatorWheelPicker(selection: $value, range: 1...20)
                .frame(height: 80)
                .clipped()
        }
        // FIX 2: Restrict hit-testing to this cell's visible bounds
        .contentShape(Rectangle())
        .clipped()
    }
}

// MARK: - Custom UIPickerView wrapper that removes the gray selection indicator
private struct ClearIndicatorWheelPicker: UIViewRepresentable {
    @Binding var selection: Int
    let range: ClosedRange<Int>
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        container.clipsToBounds = true
        
        let picker = UIPickerView()
        picker.dataSource = context.coordinator
        picker.delegate = context.coordinator
        picker.backgroundColor = .clear
        picker.translatesAutoresizingMaskIntoConstraints = false
        
        container.addSubview(picker)
        
        NSLayoutConstraint.activate([
            picker.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            picker.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            picker.topAnchor.constraint(equalTo: container.topAnchor),
            picker.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
        
        let initialRow = selection - range.lowerBound
        picker.selectRow(initialRow, inComponent: 0, animated: false)
        
        context.coordinator.observeAndClearIndicator(in: picker)
        
        return container
    }
    
    func updateUIView(_ uiView: UIView, context: Context) {
        guard let picker = uiView.subviews.first as? UIPickerView else { return }
        let targetRow = selection - range.lowerBound
        if picker.selectedRow(inComponent: 0) != targetRow {
            picker.selectRow(targetRow, inComponent: 0, animated: false)
        }
        clearSelectionIndicator(in: picker)
    }
    
    private func clearSelectionIndicator(in picker: UIPickerView) {
        for subview in picker.subviews {
            if subview.bounds.height <= 50 {
                subview.backgroundColor = .clear
            }
        }
    }
    
    class Coordinator: NSObject, UIPickerViewDataSource, UIPickerViewDelegate {
        var parent: ClearIndicatorWheelPicker
        
        init(_ parent: ClearIndicatorWheelPicker) {
            self.parent = parent
        }
        
        func numberOfComponents(in pickerView: UIPickerView) -> Int { 1 }
        
        func pickerView(_ pickerView: UIPickerView, numberOfRowsInComponent component: Int) -> Int {
            parent.range.count
        }
        
        func pickerView(_ pickerView: UIPickerView, viewForRow row: Int, forComponent component: Int, reusing view: UIView?) -> UIView {
            for subview in pickerView.subviews {
                if subview.bounds.height <= 50 {
                    subview.backgroundColor = .clear
                }
            }
            
            let label = (view as? UILabel) ?? UILabel()
            label.text = "\(parent.range.lowerBound + row)"
            label.textAlignment = .center
            label.font = .systemFont(ofSize: 20)
            label.textColor = .black
            label.backgroundColor = .clear
            return label
        }
        
        func pickerView(_ pickerView: UIPickerView, didSelectRow row: Int, inComponent component: Int) {
            parent.selection = parent.range.lowerBound + row
        }
        
        func pickerView(_ pickerView: UIPickerView, rowHeightForComponent component: Int) -> CGFloat {
            34
        }
        
        func observeAndClearIndicator(in picker: UIPickerView) {
            for delay in [0.0, 0.05, 0.1, 0.3, 0.5] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    for subview in picker.subviews {
                        if subview.bounds.height <= 50 {
                            subview.backgroundColor = .clear
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Pill
private struct Pill: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 11))
            .foregroundColor(.black)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .overlay(
                Capsule().stroke(Color.black.opacity(0.25), lineWidth: 0.5)
            )
    }
}

// MARK: - Post Model
private struct FeedPostMock: Identifiable {
    let id = UUID()
    let displayName: String
    let username: String
    let accountType: String
    let mode: String
    let fashionTag: String
    let timeAgo: String
    let text: String
    
    static let global = [
        FeedPostMock(displayName: "KashSan", username: "KashSan", accountType: "brand", mode: "showcase", fashionTag: "high fashion", timeAgo: "2h", text: "Structure defines presence."),
        FeedPostMock(displayName: "KashSan", username: "KashSan", accountType: "brand", mode: "showcase", fashionTag: "high fashion", timeAgo: "5h", text: "Material contrast creates depth."),
    ]
    
    static let following = [
        FeedPostMock(displayName: "KashSan", username: "KashSan", accountType: "brand", mode: "showcase", fashionTag: "high fashion", timeAgo: "1h", text: "Minimal layering changes perception."),
    ]
    
    static let friends = [
        FeedPostMock(displayName: "KashSan", username: "KashSan", accountType: "brand", mode: "showcase", fashionTag: "high fashion", timeAgo: "3h", text: "Texture becomes the message."),
    ]
    
    static var samples: [FeedPostMock] { global }
}

// MARK: - Comment Model
struct CommentMock: Identifiable {
    let id = UUID()
    let displayName: String
    let username: String
    let creatorType: String
    let timeAgo: String
    let text: String
    let replyCount: Int
    let replies: [CommentMock]
    
    static let samplesForPost: [CommentMock] = [
        CommentMock(
            displayName: "Amara Olu",
            username: "amaraolu",
            creatorType: "designer",
            timeAgo: "45m",
            text: "The silhouette work here is incredible. That shoulder line completely redefines the proportions.",
            replyCount: 3,
            replies: [
                CommentMock(
                    displayName: "Lena V",
                    username: "lenav_studio",
                    creatorType: "stylist",
                    timeAgo: "30m",
                    text: "Agreed — the proportions feel almost architectural. Would love to see this in a heavier fabric.",
                    replyCount: 1,
                    replies: [
                        CommentMock(
                            displayName: "Amara Olu",
                            username: "amaraolu",
                            creatorType: "designer",
                            timeAgo: "20m",
                            text: "Wool crepe would be stunning for this cut.",
                            replyCount: 0,
                            replies: []
                        )
                    ]
                ),
                CommentMock(
                    displayName: "Nico Trent",
                    username: "nicotrent",
                    creatorType: "model",
                    timeAgo: "25m",
                    text: "Shot this last week — the movement in person is unmatched.",
                    replyCount: 0,
                    replies: []
                ),
                CommentMock(
                    displayName: "Jun Sato",
                    username: "junsato",
                    creatorType: "illustrator",
                    timeAgo: "15m",
                    text: "The lines remind me of Balenciaga's early draping experiments.",
                    replyCount: 0,
                    replies: []
                )
            ]
        ),
        CommentMock(
            displayName: "Riya Patel",
            username: "riyapdesigns",
            creatorType: "designer",
            timeAgo: "1h",
            text: "Color blocking with that muted palette is so hard to pull off. This nails it.",
            replyCount: 1,
            replies: [
                CommentMock(
                    displayName: "Tobias Engel",
                    username: "tobiasengel",
                    creatorType: "writer",
                    timeAgo: "50m",
                    text: "The restraint is what makes it. Every choice feels intentional.",
                    replyCount: 0,
                    replies: []
                )
            ]
        ),
        CommentMock(
            displayName: "Milo Chen",
            username: "milochen",
            creatorType: "brand",
            timeAgo: "2h",
            text: "We need to talk collaboration. This is exactly the direction we're moving for FW26.",
            replyCount: 2,
            replies: [
                CommentMock(
                    displayName: "KashSan",
                    username: "KashSan",
                    creatorType: "brand",
                    timeAgo: "1h",
                    text: "DMs are open. Let's build.",
                    replyCount: 0,
                    replies: []
                ),
                CommentMock(
                    displayName: "Sera Kim",
                    username: "serakim",
                    creatorType: "stylist",
                    timeAgo: "55m",
                    text: "This collab would break the internet honestly.",
                    replyCount: 0,
                    replies: []
                )
            ]
        ),
        CommentMock(
            displayName: "Dani Moreau",
            username: "danimoreau",
            creatorType: "model",
            timeAgo: "3h",
            text: "The way the fabric catches light in motion — you can't get that from a flat image. This needs video.",
            replyCount: 0,
            replies: []
        ),
        CommentMock(
            displayName: "Ellis Ward",
            username: "ellisward",
            creatorType: "writer",
            timeAgo: "4h",
            text: "Structure defines presence — that line alone could anchor an entire editorial. The visual backs it up completely.",
            replyCount: 1,
            replies: [
                CommentMock(
                    displayName: "Yuki Tanabe",
                    username: "yukitanabe",
                    creatorType: "illustrator",
                    timeAgo: "3h",
                    text: "Would love to sketch an interpretation of this. The geometry is so clean.",
                    replyCount: 0,
                    replies: []
                )
            ]
        ),
    ]
}

// MARK: - Categories
private enum RatingCategory: String, CaseIterable, Identifiable {
    case originality = "Originality / Creativity"
    case cohesion = "Cohesion / Styling Harmony"
    case tailoring = "Fit & Tailoring"
    case color = "Color & Material Use"
    case presentation = "Presentation & Confidence"
    case impact = "Overall Impact"
    
    var id: String { rawValue }
    var title: String { rawValue }
}

#Preview {
    FeedWithPostMockupView13()
}
