import SwiftUI

struct ExpandedProfileAvatarView: View {

    let url: URL?
    let onDismiss: () -> Void

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            avatarImage
                .frame(width: 280, height: 280)
                .clipShape(Circle())

            VStack {
                HStack {
                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(Color.white.opacity(0.22), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .padding(.leading, 20)
                    .padding(.top, 20)
                    Spacer()
                }
                Spacer()
            }
        }
    }

    @ViewBuilder
    private var avatarImage: some View {
        if let url {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFill()
                default:
                    Circle().fill(Color.white.opacity(0.15))
                }
            }
        } else {
            Circle().fill(Color.white.opacity(0.15))
        }
    }
}
