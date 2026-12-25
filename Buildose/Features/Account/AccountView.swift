import SwiftUI

struct AccountView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var showSignOutAlert = false

    var body: some View {
        NavigationStack {
            List {
                if env.auth.isAuthenticated {
                    Section {
                        HStack(spacing: 14) {
                            Image(systemName: "person.crop.circle.fill")
                                .font(.largeTitle)
                                .imageScale(.large)
                                .foregroundStyle(BuildoseColor.signalOrange)
                                .accessibilityHidden(true)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(env.profile?.displayName ?? "Buildose Member")
                                    .font(.headline)
                                if let email = env.profile?.email, !email.isEmpty {
                                    Text(email)
                                        .font(.caption)
                                        .foregroundStyle(BuildoseColor.inkMuted)
                                }
                                if let company = env.profile?.companyName, !company.isEmpty {
                                    Text(company)
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(BuildoseColor.blueprintTeal)
                                }
                            }
                        }
                        .padding(.vertical, 6)
                    }
                } else {
                    Section {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 12) {
                                Image("BuildoseMark")
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 40, height: 40)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Sign in to Buildose")
                                        .font(.headline)
                                    Text("Sync BOQs, quotes, orders & boards")
                                        .font(.caption)
                                        .foregroundStyle(BuildoseColor.inkMuted)
                                }
                            }

                            Button {
                                Task { await env.auth.signIn() }
                            } label: {
                                if env.auth.isBusy {
                                    ProgressView()
                                        .frame(maxWidth: .infinity)
                                } else {
                                    Text("Sign in with Buildose")
                                        .fontWeight(.semibold)
                                        .frame(maxWidth: .infinity)
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(BuildoseColor.signalOrange)
                            .disabled(env.auth.isBusy)

                            if case .error(let msg) = env.auth.state {
                                Text(msg)
                                    .font(.caption)
                                    .foregroundStyle(BuildoseColor.danger)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                }

                Section("Workspace") {
                    NavigationLink {
                        IdeaBoardsView()
                    } label: {
                        Label("Saved Shortlist & Boards", systemImage: "bookmark.fill")
                    }

                    HStack {
                        Label("Delivery Location", systemImage: "mappin.and.ellipse")
                        Spacer()
                        Text(env.selectedLocation)
                            .font(.caption)
                            .foregroundStyle(BuildoseColor.inkMuted)
                    }
                }

                Section("Security") {
                    if env.biometrics.canUseBiometrics {
                        Toggle(isOn: Binding(
                            get: { env.biometrics.isEnabled },
                            set: { env.biometrics.isEnabled = $0 }
                        )) {
                            Label("Lock with \(env.biometrics.biometricName)", systemImage: "faceid")
                        }
                    }

                    HStack {
                        Label("Token Storage", systemImage: "key.fill")
                        Spacer()
                        Text("iOS Keychain")
                            .font(.caption)
                            .foregroundStyle(BuildoseColor.inkMuted)
                    }
                }

                Section("About") {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0")
                            .monospacedDigit()
                            .foregroundStyle(BuildoseColor.inkMuted)
                    }
                    Link(destination: URL(string: "https://buildose.com")!) {
                        Label("buildose.com", systemImage: "safari")
                    }
                }

                if env.auth.isAuthenticated {
                    Section {
                        Button(role: .destructive) {
                            showSignOutAlert = true
                        } label: {
                            Label("Sign Out", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(BuildoseColor.paper)
            .navigationTitle("Account")
            .alert("Sign out of Buildose?", isPresented: $showSignOutAlert) {
                Button("Sign Out", role: .destructive) {
                    Task {
                        await env.auth.signOut()
                        env.profile = nil
                        env.cachedProjects = []
                    }
                }
                Button("Cancel", role: .cancel) {}
            }
            .task(id: env.auth.isAuthenticated) {
                if env.auth.isAuthenticated && env.profile == nil {
                    await env.refreshAccountContext()
                }
            }
        }
    }
}

#if DEBUG
#Preview("AccountView") {
    AccountView()
        .environment(PreviewFixtures.makeEnvironment())
}
#endif
