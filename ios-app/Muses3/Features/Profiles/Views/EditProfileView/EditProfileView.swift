//
//  EditProfileView.swift
//  Muses3
//
//  Placeholder for the Edit Profile gateway.
//
//  Per the build plan, Edit Profile is a hub with three entry points:
//  1. Identity editing   — display name, bio, profile photo
//  2. Moodboard editing  — entry into the Moodboard subsystem
//  3. Creator shop mgmt  — entry into the Commerce subsystem
//
//  This placeholder will be replaced once each sub-system is built.
//  The view is presented as a sheet from ProfileOwnerView.
//

import SwiftUI

struct EditProfileView: View {

    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Spacer()

                VStack(spacing: theme.spacing.sm) {
                    Text("Edit Profile")
                        .font(theme.typography.title)
                        .foregroundStyle(theme.colors.textPrimary)

                    Text("Identity, moodboard, and creator shop editing coming soon.")
                        .font(theme.typography.body)
                        .foregroundStyle(theme.colors.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, theme.spacing.section)
                }

                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(theme.colors.background.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: { dismiss() }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(theme.colors.textPrimary)
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                        .font(theme.typography.action)
                        .foregroundStyle(theme.colors.textPrimary)
                }
            }
        }
    }
}
