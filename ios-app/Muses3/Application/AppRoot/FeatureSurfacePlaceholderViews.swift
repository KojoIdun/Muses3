import SwiftUI

struct HomeHubView: View {
    let userID: UserID
    @ObservedObject var router: AppRouter
    let telemetry: InfrastructureTelemetry

    var body: some View {
        let feedTelemetry = FeedFeatureTelemetry(telemetry: telemetry)
        let exploreTelemetry = ExploreFeatureTelemetry(telemetry: telemetry)
        let messagingTelemetry = MessagingFeatureTelemetry(telemetry: telemetry)
        let commerceTelemetry = CommerceFeatureTelemetry(telemetry: telemetry)

        return List {
            Section("Session") {
                Text("Signed in as \(userID.stringValue)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Feature Surfaces") {
                Button("Open Feed") {
                    feedTelemetry.presenterCTATapped(flow: "feed", screen: "home_hub", cta: "open_feed")
                    router.push(.feed(userID: userID))
                }

                Button("Open Explore") {
                    exploreTelemetry.presenterCTATapped(flow: "explore", screen: "home_hub", cta: "open_explore")
                    router.push(.explore(userID: userID))
                }

                Button("Open Messages") {
                    messagingTelemetry.presenterCTATapped(flow: "messaging", screen: "home_hub", cta: "open_messages")
                    router.push(.messages(userID: userID))
                }

                Button("Open Creator Store") {
                    commerceTelemetry.presenterCTATapped(flow: "commerce", screen: "home_hub", cta: "open_creator_store")
                    router.push(.creatorStore(userID: userID))
                }

                Button("Open Profile") {
                    router.push(.profile(userID: userID))
                }
            }
        }
        .navigationTitle("Home")
        .task {
            feedTelemetry.presenterScreenEntered(flow: "feed", screen: "home_hub")
            exploreTelemetry.presenterScreenEntered(flow: "explore", screen: "home_hub")
            messagingTelemetry.presenterScreenEntered(flow: "messaging", screen: "home_hub")
            commerceTelemetry.presenterScreenEntered(flow: "commerce", screen: "home_hub")
        }
    }
}

struct FeedPlaceholderView: View {
    let userID: UserID
    let telemetry: InfrastructureTelemetry

    var body: some View {
        let featureTelemetry = FeedFeatureTelemetry(telemetry: telemetry)

        return VStack(spacing: 16) {
            Text("Feed Placeholder")
                .font(.title2)
            Text("User: \(userID.stringValue)")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button("Simulate Refresh") {
                featureTelemetry.presenterCTATapped(flow: "feed", screen: "feed_placeholder", cta: "refresh")
                featureTelemetry.interactorOperationStarted(flow: "feed", operation: "refresh_feed")
                featureTelemetry.interactorOperationSucceeded(flow: "feed", operation: "refresh_feed", metadata: ["result": "placeholder_success"])
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .navigationTitle("Feed")
        .task {
            featureTelemetry.presenterScreenEntered(flow: "feed", screen: "feed_placeholder")
        }
    }
}

struct ExplorePlaceholderView: View {
    let userID: UserID
    let telemetry: InfrastructureTelemetry

    var body: some View {
        let featureTelemetry = ExploreFeatureTelemetry(telemetry: telemetry)

        return VStack(spacing: 16) {
            Text("Explore Placeholder")
                .font(.title2)
            Text("Personalized for \(userID.stringValue)")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button("Simulate Search Submit") {
                featureTelemetry.presenterCTATapped(flow: "explore", screen: "explore_placeholder", cta: "submit_search")
                featureTelemetry.interactorOperationStarted(flow: "explore", operation: "load_ranked_results")
                featureTelemetry.interactorOperationSucceeded(flow: "explore", operation: "load_ranked_results", metadata: ["source": "placeholder"])
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .navigationTitle("Explore")
        .task {
            featureTelemetry.presenterScreenEntered(flow: "explore", screen: "explore_placeholder")
        }
    }
}

struct MessagingPlaceholderView: View {
    let userID: UserID
    let telemetry: InfrastructureTelemetry

    var body: some View {
        let featureTelemetry = MessagingFeatureTelemetry(telemetry: telemetry)

        return VStack(spacing: 16) {
            Text("Messages Placeholder")
                .font(.title2)
            Text("Inbox for \(userID.stringValue)")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button("Simulate Compose") {
                featureTelemetry.presenterCTATapped(flow: "messaging", screen: "messaging_placeholder", cta: "compose_message")
                featureTelemetry.interactorOperationStarted(flow: "messaging", operation: "open_thread")
                featureTelemetry.interactorOperationSucceeded(flow: "messaging", operation: "open_thread", metadata: ["thread_kind": "placeholder"])
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .navigationTitle("Messages")
        .task {
            featureTelemetry.presenterScreenEntered(flow: "messaging", screen: "messaging_placeholder")
        }
    }
}

struct CreatorStorePlaceholderView: View {
    let userID: UserID
    let telemetry: InfrastructureTelemetry

    var body: some View {
        let featureTelemetry = CommerceFeatureTelemetry(telemetry: telemetry)

        return VStack(spacing: 16) {
            Text("Creator Store Placeholder")
                .font(.title2)
            Text("Store session for \(userID.stringValue)")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button("Simulate Checkout Start") {
                featureTelemetry.presenterCTATapped(flow: "commerce", screen: "creator_store_placeholder", cta: "start_checkout")
                featureTelemetry.interactorOperationStarted(flow: "commerce", operation: "start_checkout")
                featureTelemetry.interactorOperationSucceeded(flow: "commerce", operation: "start_checkout", metadata: ["source": "placeholder"])
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .navigationTitle("Creator Store")
        .task {
            featureTelemetry.presenterScreenEntered(flow: "commerce", screen: "creator_store_placeholder")
        }
    }
}
