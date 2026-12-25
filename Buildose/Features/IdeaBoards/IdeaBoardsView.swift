import SwiftUI

struct IdeaBoardsView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var boards: [IdeaBoard] = []
    @State private var savedProducts: [ProductItem] = []
    @State private var isLoading = false
    @State private var showCreateBoardAlert = false
    @State private var newBoardName = ""
    @State private var renameTarget: IdeaBoard?
    @State private var renameText = ""
    @State private var errorMessage: String?

    var body: some View {
        List {
            Section("Saved Shortlist (\(env.savedProductIds.count))") {
                if savedProducts.isEmpty && !env.savedProductIds.isEmpty && isLoading {
                    ProgressView()
                } else if savedProducts.isEmpty {
                    Text("Bookmark materials in the Catalog to build your shortlist.")
                        .font(.subheadline)
                        .foregroundStyle(BuildoseColor.inkMuted)
                } else {
                    ForEach(savedProducts) { product in
                        NavigationLink {
                            ProductDetailView(product: product)
                        } label: {
                            HStack(spacing: 12) {
                                CachedAsyncImage(urlString: product.thumbnailUrls.first)
                                    .frame(width: 48, height: 48)
                                    .clipShape(RoundedRectangle(cornerRadius: BuildoseRadius.sm, style: .continuous))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(product.name)
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(1)
                                    Text("\(product.brandName) · \(product.startingPrice)")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(BuildoseColor.inkMuted)
                                }
                            }
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                Task {
                                    await env.toggleSaved(productId: product.id)
                                    savedProducts.removeAll { $0.id == product.id }
                                }
                            } label: {
                                Label("Remove", systemImage: "bookmark.slash")
                            }
                        }
                    }
                }
            }

            Section("Idea Boards") {
                if !env.auth.isAuthenticated {
                    Button {
                        Task { await env.auth.signIn() }
                    } label: {
                        Label("Sign in to sync Idea Boards", systemImage: "person.badge.key")
                            .foregroundStyle(BuildoseColor.signalOrange)
                    }
                } else if isLoading && boards.isEmpty {
                    ProgressView()
                } else if boards.isEmpty {
                    Text("No Idea Boards yet. Tap + to create a board.")
                        .font(.subheadline)
                        .foregroundStyle(BuildoseColor.inkMuted)
                } else {
                    ForEach(boards) { board in
                        HStack(spacing: 12) {
                            CachedAsyncImage(urlString: board.coverImageUrl)
                                .frame(width: 48, height: 48)
                                .clipShape(RoundedRectangle(cornerRadius: BuildoseRadius.sm, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(board.name)
                                    .font(.subheadline.weight(.semibold))
                                Text("\(board.productIds.count) item\(board.productIds.count == 1 ? "" : "s")")
                                    .font(.caption)
                                    .foregroundStyle(BuildoseColor.inkMuted)
                            }
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                Task { await deleteBoard(board) }
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            Button {
                                renameTarget = board
                                renameText = board.name
                            } label: {
                                Label("Rename", systemImage: "pencil")
                            }
                            .tint(BuildoseColor.blueprintTeal)
                        }
                    }
                }
            }
        }
        .navigationTitle("Saved Boards")
        .toolbar {
            if env.auth.isAuthenticated {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        newBoardName = ""
                        showCreateBoardAlert = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Create Idea Board")
                }
            }
        }
        .alert("New Idea Board", isPresented: $showCreateBoardAlert) {
            TextField("Board name (e.g. Lobby Finishes)", text: $newBoardName)
            Button("Create") {
                Task { await createBoard() }
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Rename Board", isPresented: Binding(
            get: { renameTarget != nil },
            set: { if !$0 { renameTarget = nil } }
        )) {
            TextField("New name", text: $renameText)
            Button("Save") {
                if let board = renameTarget {
                    Task { await renameBoard(board) }
                }
            }
            Button("Cancel", role: .cancel) { renameTarget = nil }
        }
        .alert("Action Failed", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .refreshable { await load() }
        .task { await load() }
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }

        if env.auth.isAuthenticated {
            async let favIdsTask = try? env.catalogRepository.fetchFavoriteProductIds()
            async let boardsTask = try? env.catalogRepository.fetchIdeaBoards()
            let (favIds, fetchedBoards) = await (favIdsTask, boardsTask)
            if let favIds { env.savedProductIds = favIds }
            if let fetchedBoards { boards = fetchedBoards }
        }

        let ids = Array(env.savedProductIds)
        if !ids.isEmpty {
            if let products = try? await env.catalogRepository.fetchProductsByIds(ids) {
                savedProducts = products
            }
        } else {
            savedProducts = []
        }
    }

    private func createBoard() async {
        let trimmed = newBoardName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        do {
            let created = try await env.catalogRepository.createIdeaBoard(name: trimmed)
            boards.insert(created, at: 0)
            BuildoseHaptics.notification(.success)
        } catch {
            errorMessage = error.localizedDescription
            BuildoseHaptics.notification(.error)
        }
    }

    private func renameBoard(_ board: IdeaBoard) async {
        let trimmed = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
        renameTarget = nil
        guard !trimmed.isEmpty else { return }
        do {
            let updated = try await env.catalogRepository.renameIdeaBoard(id: board.id, name: trimmed)
            if let idx = boards.firstIndex(where: { $0.id == board.id }) {
                boards[idx] = updated
            }
            BuildoseHaptics.selection()
        } catch {
            errorMessage = error.localizedDescription
            BuildoseHaptics.notification(.error)
        }
    }

    private func deleteBoard(_ board: IdeaBoard) async {
        do {
            try await env.catalogRepository.deleteIdeaBoard(id: board.id)
            boards.removeAll { $0.id == board.id }
            BuildoseHaptics.impact(.light)
        } catch {
            errorMessage = error.localizedDescription
            BuildoseHaptics.notification(.error)
        }
    }
}

#if DEBUG
#Preview("IdeaBoardsView") {
    NavigationStack {
        IdeaBoardsView()
    }
    .environment(PreviewFixtures.makeEnvironment())
}
#endif
