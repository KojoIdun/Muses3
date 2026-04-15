//
//  ProfileView3.swift
//  UIMockups
//
//  Created by Kojo  on 4/3/26.
//

import SwiftUI // Required for UI rendering and state-driven updates

// MARK: - Namespace (prevents collisions with previous versions)
enum ProfileBorderless {}


// MARK: - Theme (Borderless Minimal System)
// This defines ONLY typography + color. No surfaces, no borders.

extension ProfileBorderless {
    
    struct Theme {
        
        // Background → pure white canvas
        static let bg = Color.white
        
        // Typography-driven contrast system
        static let textPrimary = Color.black
        static let textSecondary = Color.black.opacity(0.6)
        static let textMuted = Color.black.opacity(0.4)
        
        // Spacing system (this replaces visual containers)
        static let sectionSpacing: CGFloat = 20
        static let contentSpacing: CGFloat = 12
    }
}


// MARK: - Tabs

extension ProfileBorderless {
    
    enum Tab: String, CaseIterable {
        case showcase, collections, creatorshop, moodboard, posts, reposts, likes
        
        var title: String {
            switch self {
            case .showcase: return "Showcase"
            case .collections: return "Collections"
            case .creatorshop: return "Creator Shop"
            case .moodboard: return "Moodboard"
            case .posts: return "Posts"
            case .reposts: return "Reposts"
            case .likes: return "Likes"
            }
        }
    }
}


// MARK: - Root View

extension ProfileBorderless {
    
    struct View: SwiftUI.View {
        
        // State drives tab switching (replaces JS logic completely)
        @State private var selectedTab: Tab = .showcase
        
        var body: some SwiftUI.View {
            
            ZStack {
                Theme.bg
                    .ignoresSafeArea() // full-bleed white
                
                ScrollView {
                    
                    VStack(alignment: .leading, spacing: Theme.sectionSpacing) {
                        
                        HeaderView()
                        
                        TabsView(selectedTab: $selectedTab)
                        
                        TabContentView(tab: selectedTab)
                    }
                    .padding(.horizontal, 20) // consistent screen padding
                    .padding(.top, 12)
                    .padding(.bottom, 40)
                }
            }
        }
    }
}


// MARK: - Header (NO containers, purely layout-based)

extension ProfileBorderless {
    
    struct HeaderView: SwiftUI.View {
        
        var body: some SwiftUI.View {
            
            VStack(alignment: .leading, spacing: Theme.contentSpacing) {
                
                // Name + Edit
                HStack(alignment: .center) {
                    
                    Text("Kojo Idun")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundColor(Theme.textPrimary)
                    
                    Spacer()
                    
                    Button {
                        // Router handles this in VIPER
                    } label: {
                        Image(systemName: "pencil")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(Theme.textSecondary)
                    }
                }
                // Avatar + identity (FIXED TYPOGRAPHY + SPACING)
                HStack(alignment: .top, spacing: 14) {
                    
                    // LEFT SIDE (avatar + identity)
                    HStack(alignment: .top, spacing: 14) {
                        
                        Circle()
                            .fill(Color.black.opacity(0.06))
                            .frame(width: 72, height: 72)
                        
                        VStack(alignment: .leading, spacing: 6) {
                            
                            Text("@kojoidun")
                                .font(.system(size: 17, weight: .medium))
                                .foregroundColor(Theme.textPrimary.opacity(0.9))
                            
                            Text("Creator")
                                .font(.system(size: 15))
                                .foregroundColor(Theme.textSecondary)
                            
                            Text("Joined Mar 2026")
                                .font(.system(size: 13))
                                .foregroundColor(Theme.textMuted)
                        }
                    }
                    
                    Spacer()
                    
                    // RIGHT SIDE (Score Gauge)
                    ScoreGauge(
                        score: 2480,
                        progress: 0.42 // example → replace with real logic
                    )
                }
                
                // Bio
                Text("Building Muses — where creativity meets community.")
                    .font(.system(size: 16))
                    .foregroundColor(Theme.textPrimary.opacity(0.85))
                
                // Stats
                HStack(spacing: 18) {
                    StatView(number: "1.2K", label: "Followers")
                    StatView(number: "528", label: "Following")
                    StatView(number: "89", label: "Friends")
                }
            }
        }
    }
}


// MARK: - Stat (pure typography, no boxes)

extension ProfileBorderless {
    
    struct StatView: SwiftUI.View {
        
        let number: String
        let label: String
        
        var body: some SwiftUI.View {
            
            VStack(alignment: .center, spacing: 2) {
                
                Text(number)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(Theme.textPrimary)
                
                Text(label)
                    .font(.system(size: 12))
                    .foregroundColor(Theme.textMuted)
            }
        }
    }
}


// MARK: - Tabs (NO pills, NO capsules, just text system)

extension ProfileBorderless {
    
    struct TabsView: SwiftUI.View {
        
        @Binding var selectedTab: Tab
        
        var body: some SwiftUI.View {
            
            ScrollView(.horizontal, showsIndicators: false) {
                
                HStack(spacing: 16) {
                    
                    ForEach(Tab.allCases, id: \.self) { tab in
                        
                        Button {
                            selectedTab = tab
                        } label: {
                            
                            VStack(spacing: 4) {
                                
                                Text(tab.title)
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundColor(
                                        selectedTab == tab
                                        ? Theme.textPrimary
                                        : Theme.textSecondary
                                    )
                                
                                // Subtle active indicator (NOT a border, just a line)
                                Rectangle()
                                    .fill(
                                        selectedTab == tab
                                        ? Theme.textPrimary
                                        : Color.clear
                                    )
                                    .frame(height: 1)
                            }
                        }
                    }
                }
            }
        }
    }
}


// MARK: - Tab Content (completely borderless)

extension ProfileBorderless {
    
    struct TabContentView: SwiftUI.View {
        
        let tab: Tab
        
        var body: some SwiftUI.View {
            
            VStack(alignment: .leading, spacing: 8) {
                
                Text(tab.title)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(Theme.textPrimary)
                
                Text(contentText)
                    .font(.system(size: 15))
                    .foregroundColor(Theme.textSecondary)
            }
        }
        
        private var contentText: String {
            switch tab {
            case .showcase: return "Your featured works and highlights will appear here."
            case .collections: return "Curated collections of saved content."
            case .creatorshop: return "Your digital storefront."
            case .moodboard: return "Visual inspiration boards."
            case .posts: return "All of your posts."
            case .reposts: return "Content you've shared."
            case .likes: return "Posts you've liked."
            }
        }
    }
}

extension Int {
    
    /// Converts large numbers into abbreviated format (e.g., 1200 → 1.2K)
    func abbreviated() -> String {
        
        let number = Double(self)
        
        switch number {
        case 1_000_000...:
            return String(format: "%.1fM", number / 1_000_000)
        case 1_000...:
            return String(format: "%.1fK", number / 1_000)
        default:
            return "\(self)"
        }
    }
}

extension ProfileBorderless {
    
    struct ScoreGauge: SwiftUI.View {
        
        let score: Int
        let progress: CGFloat // 0 → 1
        
        var body: some SwiftUI.View {
            
            VStack(spacing: 6) {
                
                // Title
                Text("Score")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Theme.textMuted)
                
                ZStack {
                    
                    // Background track
                    Circle()
                        .stroke(Color.black.opacity(0.08), lineWidth: 6)
                    
                    // Progress ring
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(
                            Color.black,
                            style: StrokeStyle(
                                lineWidth: 6,
                                lineCap: .round
                            )
                        )
                        .rotationEffect(.degrees(-90)) // start from top
                        .animation(.easeOut(duration: 0.6), value: progress)
                    
                    // Center text
                    Text(score.abbreviated())
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Theme.textPrimary)
                }
                .frame(width: 64, height: 64)
            }
        }
    }
}
