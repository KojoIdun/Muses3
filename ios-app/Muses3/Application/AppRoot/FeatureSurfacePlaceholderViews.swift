import SwiftUI

struct HomeHubView: View {
    let userID: UserID

    var body: some View {
        VStack(spacing: 12) {
            Text("Home View")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Signed in as \(userID.stringValue)")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding()
        .navigationTitle("Home")
    }
}
