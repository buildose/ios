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
                        NavigationLink {
                            IdeaBoardDetailView(initialBoard: board) { updated in
                                if let idx = boards.firstIndex(where: { $0.id == updated.id }) {
                                    boards[idx] = updated
                                }
                            }
                        } label: {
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

struct IdeaBoardDetailView: View {
    @Environment(AppEnvironment.self) private var env
    let initialBoard: IdeaBoard
    var onBoardUpdated: ((IdeaBoard) -> Void)? = nil

    @State private var board: IdeaBoard
    @State private var products: [ProductItem] = []
    @State private var isLoading = false
    @State private var errorMessage: String?

    private let columns = [
        GridItem(.adaptive(minimum: 168, maximum: 260), spacing: 12),
    ]

    init(initialBoard: IdeaBoard, onBoardUpdated: ((IdeaBoard) -> Void)? = nil) {
        self.initialBoard = initialBoard
        self.onBoardUpdated = onBoardUpdated
        self._board = State(initialValue: initialBoard)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BuildoseSpacing.md) {
                if let desc = board.description, !desc.isEmpty {
                    Text(desc)
                        .font(.subheadline)
                        .foregroundStyle(BuildoseColor.inkMuted)
                        .padding(.horizontal, BuildoseSpacing.md)
                }

                if isLoading && products.isEmpty {
                    ProgressView("Loading board…")
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                } else if products.isEmpty {
                    ContentUnavailableView(
                        "Empty Board",
                        systemImage: "square.grid.2x2",
                        description: Text("Tap Save to Board on any product to start curating \(board.name).")
                    )
                    .padding(.top, 40)
                } else {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(products) { product in
                            NavigationLink {
                                ProductDetailView(product: product)
                            } label: {
                                MaterialCardView(
                                    product: product,
                                    isSaved: env.savedProductIds.contains(product.id),
                                    isComparing: env.compareProducts.contains(where: { $0.id == product.id }),
                                    onToggleSave: { Task { await env.toggleSaved(productId: product.id) } },
                                    onToggleCompare: { env.toggleCompare(product: product) }
                                )
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button(role: .destructive) {
                                    Task { await removeProduct(product) }
                                } label: {
                                    Label("Remove from Board", systemImage: "folder.badge.minus")
                                }
                            }
                        }
                    }
                    .padding(.horizontal, BuildoseSpacing.md)
                }
            }
            .padding(.vertical, BuildoseSpacing.md)
        }
        .background(BuildoseColor.paper)
        .navigationTitle(board.name)
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load() }
        .task { await load() }
        .alert("Action Failed", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        if let refreshed = try? await env.catalogRepository.fetchIdeaBoard(id: initialBoard.id) {
            board = refreshed
            onBoardUpdated?(refreshed)
        }
        let ids = board.productIds
        if !ids.isEmpty {
            if let fetched = try? await env.catalogRepository.fetchProductsByIds(ids) {
                products = fetched
            }
        } else {
            products = []
        }
    }

    private func removeProduct(_ product: ProductItem) async {
        do {
            let updated = try await env.catalogRepository.removeProductFromBoard(boardId: board.id, productId: product.id)
            board = updated
            products.removeAll { $0.id == product.id }
            onBoardUpdated?(updated)
            BuildoseHaptics.impact(.light)
        } catch {
            errorMessage = error.localizedDescription
            BuildoseHaptics.notification(.error)
        }
    }
}

struct SaveToBoardSheet: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    let productId: String
    let productName: String

    @State private var boards: [IdeaBoard] = []
    @State private var isLoading = false
    @State private var newBoardName = ""
    @State private var isCreating = false
    @State private var updatingBoardIds: Set<String> = []
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Group {
                if !env.auth.isAuthenticated {
                    AuthRequiredView(
                        title: "Save to Idea Board",
                        message: "Sign in to organize materials into project moodboards and palettes.",
                        icon: "rectangle.stack.badge.plus"
                    ) {
                        Task { await env.auth.signIn() }
                    }
                } else {
                    List {
                        Section("New Board") {
                            HStack(spacing: 8) {
                                TextField("e.g. Master Bath Palette", text: $newBoardName)
                                    .submitLabel(.done)
                                    .onSubmit { Task { await createAndAdd() } }
                                Button {
                                    Task { await createAndAdd() }
                                } label: {
                                    if isCreating {
                                        ProgressView().scaleEffect(0.8)
                                    } else {
                                        Text("Create")
                                            .fontWeight(.semibold)
                                    }
                                }
                                .disabled(newBoardName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isCreating)
                            }
                        }

                        Section("Your Boards") {
                            if isLoading && boards.isEmpty {
                                ProgressView()
                            } else if boards.isEmpty {
                                Text("No boards yet. Create one above.")
                                    .font(.subheadline)
                                    .foregroundStyle(BuildoseColor.inkMuted)
                            } else {
                                ForEach(boards) { board in
                                    let isIncluded = board.productIds.contains(productId)
                                    let isBusy = updatingBoardIds.contains(board.id)
                                    Button {
                                        Task { await toggleMembership(board: board, isIncluded: isIncluded) }
                                    } label: {
                                        HStack(spacing: 12) {
                                            CachedAsyncImage(urlString: board.coverImageUrl)
                                                .frame(width: 40, height: 40)
                                                .clipShape(RoundedRectangle(cornerRadius: BuildoseRadius.sm, style: .continuous))
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(board.name)
                                                    .font(.subheadline.weight(.semibold))
                                                    .foregroundStyle(BuildoseColor.ink)
                                                Text("\(board.productIds.count) item\(board.productIds.count == 1 ? "" : "s")")
                                                    .font(.caption)
                                                    .foregroundStyle(BuildoseColor.inkMuted)
                                            }
                                            Spacer()
                                            if isBusy {
                                                ProgressView().scaleEffect(0.8)
                                            } else {
                                                Image(systemName: isIncluded ? "checkmark.circle.fill" : "circle")
                                                    .font(.title3)
                                                    .foregroundStyle(isIncluded ? BuildoseColor.signalOrange : BuildoseColor.inkMuted)
                                            }
                                        }
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(isBusy)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Save to Board")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Action Failed", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
            .task(id: env.auth.isAuthenticated) {
                if env.auth.isAuthenticated {
                    await load()
                }
            }
        }
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        if let fetched = try? await env.catalogRepository.fetchIdeaBoards() {
            boards = fetched
        }
    }

    private func toggleMembership(board: IdeaBoard, isIncluded: Bool) async {
        updatingBoardIds.insert(board.id)
        defer { updatingBoardIds.remove(board.id) }
        do {
            let updated = isIncluded
                ? try await env.catalogRepository.removeProductFromBoard(boardId: board.id, productId: productId)
                : try await env.catalogRepository.addProductToBoard(boardId: board.id, productId: productId)
            if let idx = boards.firstIndex(where: { $0.id == board.id }) {
                boards[idx] = updated
            }
            BuildoseHaptics.notification(.success)
        } catch {
            errorMessage = error.localizedDescription
            BuildoseHaptics.notification(.error)
        }
    }

    private func createAndAdd() async {
        let trimmed = newBoardName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        isCreating = true
        defer { isCreating = false }
        do {
            let created = try await env.catalogRepository.createIdeaBoard(name: trimmed)
            let updated = try await env.catalogRepository.addProductToBoard(boardId: created.id, productId: productId)
            boards.insert(updated, at: 0)
            newBoardName = ""
            BuildoseHaptics.notification(.success)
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
