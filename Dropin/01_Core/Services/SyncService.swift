//
//  SyncService.swift
//  Dropin

import Foundation

@MainActor
protocol SyncServiceProtocol: AnyObject {
    var syncStatus: SyncStatus { get }
    /// Total number of pending dirty entities (places + categories + tags + profile).
    /// Used by sign-out to warn the user about unsynced data.
    var pendingChangeCount: Int { get }
    func markPlaceDirty(_ id: UUID)
    func markCategoryDirty(_ id: UUID)
    func markTagDirty(_ id: UUID)
    func markSpaceDirty(_ id: UUID)
    func markPlacesDirty(_ ids: [UUID])
    func markCategoriesDirty(_ ids: [UUID])
    func markTagsDirty(_ ids: [UUID])
    func markSpacesDirty(_ ids: [UUID])
    func markImagesChanged()
    func markProfileDirty()
    func syncAll() async
    /// Re-enables syncing after `stop()` (next signed-in user)
    func start()
    /// Sign-out: blocks any new pull/push, cancels and awaits the in-flight ones,
    /// then drops every pending change and the last sync date.
    /// Must run before local data is wiped and before the session is cleared,
    /// so nothing is pushed as the next user, or as anon (supabase-swift falls back to the anon key without a session).
    func stop() async
}

/// Narrow surface for callers that only need to batch a series of mutations
/// without triggering a remote push per mutation. The closure-based shape
/// guarantees pushes are always resumed, even if `body` throws.
@MainActor
protocol SyncServicePausableProtocol: AnyObject {
    func withPausedPushes<T>(_ body: () async throws -> T) async rethrows -> T
}

@MainActor
@Observable final class SyncStatus {
    fileprivate(set) var isSyncing: Bool
    fileprivate(set) var lastSyncedAt: Date?

    init() {
        self.isSyncing = false
        self.lastSyncedAt = nil
    }
}

@MainActor
final class SyncService: SyncServiceProtocol, SyncServicePausableProtocol, ReachabilityListener {
    // MARK: - Observable state
    private(set) var syncStatus: SyncStatus

    // MARK: - Dirty sets (pending push)
    private var dirtyPlaceIds: Set<UUID> = []
    private var dirtyCategoryIds: Set<UUID> = []
    private var dirtyTagIds: Set<UUID> = []
    private var dirtySpaceIds: Set<UUID> = []
    // Profile is single-row; a bool suffices.
    private var dirtyProfile = false
    // Image dirty state lives on PlaceImageRecord itself (syncedAt == nil OR deletedAt != nil),
    // so no in-memory set is needed.

    // Single-flight push guard: coalesces bursts of mark*Dirty into one push.
    // `pendingPush` is set when a mark*Dirty arrives during an in-flight push,
    // ensuring the loop runs one more time so the new dirty IDs aren't stranded.
    private var pushTask: Task<Void, Never>?
    private var pendingPush: Bool = false

    // Batch primitive: when true, mark*Dirty still accumulates IDs in the dirty
    // sets but does NOT fire a push task. Set via `withPausedPushes`.
    private var pushesPaused: Bool = false

    // Set by `stop()`, cleared by `start()`: no pull or push in between.
    private var isStopped: Bool = false
    // In-flight `syncAll` work, tracked so `stop()` can cancel and await it.
    private var syncTask: Task<Void, Never>?

    /// Pulled rows upserted between two yields of the main actor
    private static let pullYieldInterval = 20

    // MARK: - Pending change accounting
    var pendingChangeCount: Int {
        dirtyPlaceIds.count
        + dirtyCategoryIds.count
        + dirtyTagIds.count
        + dirtySpaceIds.count
        + (dirtyProfile ? 1 : 0)
        + (pendingPush ? 1 : 0)
        // A push batch drains its dirty set (e.g. dirtyPlaceIds.removeAll() in
        // pushDirtyPlaces) before the network calls for that batch actually
        // complete, so the counts above can read 0 while a push is still mid-flight
        // (e.g. mid bulk import). pushTask stays non-nil for that whole span —
        // without this, sign-out's "any pending sync?" guard could pass and wipe
        // local data still being uploaded.
        + (pushTask != nil ? 1 : 0)
    }

    // MARK: - Dependencies
    private let localPlaceRepo: any PlaceRepository
    private let localCategoryRepo: any CategoryRepository
    private let localTagRepo: any TagRepository
    private let localImageRepo: any PlaceImageRepository
    private let localProfileRepo: any ProfileRepository
    private let localSpaceRepo: any SpaceRepository
    private let saveContext: SaveContext
    private let rollbackContext: RollbackContext
    private let remotePlaceRepo: any RemotePlaceRepository
    private let remoteCategoryRepo: any RemoteCategoryRepository
    private let remoteTagRepo: any RemoteTagRepository
    private let remoteImageRepo: any RemotePlaceImageRepository
    private let remoteProfileRepo: any RemoteProfileRepository
    private let remoteSpaceRepo: any RemoteSpaceRepository
    private let reachability: any ReachabilityServiceProtocol
    /// Set by AppContainer right after both are constructed — can't be a
    /// constructor param: AddressBackfillService writes through the
    /// syncing-decorated PlaceRepository, which itself needs this SyncService
    /// instance, so injecting it here would be circular.
    var addressBackfillService: (any AddressBackfillServiceProtocol)?
    private let userDefaults: UserDefaults

    init(localPlaceRepo: any PlaceRepository,
         localCategoryRepo: any CategoryRepository,
         localTagRepo: any TagRepository,
         localImageRepo: any PlaceImageRepository,
         localProfileRepo: any ProfileRepository,
         localSpaceRepo: any SpaceRepository,
         localGeneralRepo: any GeneralRepository,
         remotePlaceRepo: any RemotePlaceRepository,
         remoteCategoryRepo: any RemoteCategoryRepository,
         remoteTagRepo: any RemoteTagRepository,
         remoteImageRepo: any RemotePlaceImageRepository,
         remoteProfileRepo: any RemoteProfileRepository,
         remoteSpaceRepo: any RemoteSpaceRepository,
         reachability: any ReachabilityServiceProtocol,
         userDefaults: UserDefaults = .standard) {
        self.localPlaceRepo = localPlaceRepo
        self.localCategoryRepo = localCategoryRepo
        self.localTagRepo = localTagRepo
        self.localImageRepo = localImageRepo
        self.localProfileRepo = localProfileRepo
        self.localSpaceRepo = localSpaceRepo
        self.saveContext = SaveContext(repository: localGeneralRepo)
        self.rollbackContext = RollbackContext(repository: localGeneralRepo)
        self.remotePlaceRepo = remotePlaceRepo
        self.remoteCategoryRepo = remoteCategoryRepo
        self.remoteTagRepo = remoteTagRepo
        self.remoteImageRepo = remoteImageRepo
        self.remoteProfileRepo = remoteProfileRepo
        self.remoteSpaceRepo = remoteSpaceRepo
        self.reachability = reachability
        self.syncStatus = SyncStatus()
        self.userDefaults = userDefaults
        if let lastSync = userDefaults.object(forKey: DropinApp.userDefaultsKeys.lastSyncedAt) as? Date {
            self.syncStatus.lastSyncedAt = lastSync
        }
        reachability.addListener(self)
    }

    // MARK: - SyncServiceProtocol
    func start() {
        isStopped = false
    }

    func stop() async {
        isStopped = true
        syncTask?.cancel()
        pushTask?.cancel()
        pendingReachabilityTask?.cancel()
        await syncTask?.value
        await pushTask?.value
        await pendingReachabilityTask?.value
        // After the awaits: a failed push re-inserts its id into the dirty sets
        reset()
    }

    private func reset() {
        // Reset last sync date
        userDefaults.removeObject(forKey: DropinApp.userDefaultsKeys.lastSyncedAt)
        // Reset sync status
        syncStatus = SyncStatus()
        // Reset pending operations
        dirtyPlaceIds.removeAll()
        dirtyCategoryIds.removeAll()
        dirtyTagIds.removeAll()
        dirtySpaceIds.removeAll()
        dirtyProfile = false
        pendingPush = false
    }
            
    func markPlacesDirty(_ ids: [UUID]) {
        Log.debug("Mark \(ids.count) places dirty")
        dirtyPlaceIds.formUnion(ids)
        schedulePush()
    }

    func markPlaceDirty(_ id: UUID) {
        Log.debug("Mark place dirty \(id)")
        dirtyPlaceIds.insert(id)
        schedulePush()
    }

    func markCategoriesDirty(_ ids: [UUID]) {
        Log.debug("Mark \(ids.count) categories dirty")
        dirtyCategoryIds.formUnion(ids)
        schedulePush()
    }
    
    func markCategoryDirty(_ id: UUID) {
        Log.debug("Mark category dirty \(id)")
        dirtyCategoryIds.insert(id)
        schedulePush()
    }

    func markTagsDirty(_ ids: [UUID]) {
        Log.debug("Mark \(ids.count) tags dirty")
        dirtyTagIds.formUnion(ids)
        schedulePush()
    }

    func markTagDirty(_ id: UUID) {
        Log.debug("Mark tag dirty \(id)")
        dirtyTagIds.insert(id)
        schedulePush()
    }

    func markSpacesDirty(_ ids: [UUID]) {
        Log.debug("Mark \(ids.count) spaces dirty")
        dirtySpaceIds.formUnion(ids)
        schedulePush()
    }

    func markSpaceDirty(_ id: UUID) {
        Log.debug("Mark space dirty \(id)")
        dirtySpaceIds.insert(id)
        schedulePush()
    }

    /// Images carry their own dirty state on PlaceImageRecord — this just nudges a push attempt.
    func markImagesChanged() {
        schedulePush()
    }

    func markProfileDirty() {
        Log.debug("Mark profile dirty")
        dirtyProfile = true
        schedulePush()
    }

    /// Pull remote changes then flush dirty queue. No-op if already syncing.
    func syncAll() async {
        guard !isStopped else { return }
        guard !syncStatus.isSyncing else { return }
        guard reachability.isConnected else { return }
        syncStatus.isSyncing = true
        let task = Task {
            await self.pull()
            await self.pushIfOnline()
        }
        syncTask = task
        await task.value
        syncTask = nil
        syncStatus.isSyncing = false
    }

    // MARK: - SyncServicePausableProtocol

    func withPausedPushes<T>(_ body: () async throws -> T) async rethrows -> T {
        pushesPaused = true
        defer {
            pushesPaused = false
            schedulePush()   // one flush for everything that accumulated
        }
        return try await body()
    }

    // MARK: - ReachabilityListener
    /// Exposed only so tests can await the fire-and-forget sync this triggers, deterministically.
    @ObservationIgnored private(set) var pendingReachabilityTask: Task<Void, Never>?

    func reachabilityDidChange(isConnected: Bool) {
        guard isConnected else { return }
        pendingReachabilityTask = Task { await self.syncAll() }
    }

    // MARK: - Private

    /// Single-flight: at most one push task at a time. If a `mark*Dirty` lands
    /// while a push is in flight, `pendingPush` makes the loop run one more
    /// time so IDs added after their step's drain still get pushed.
    /// While `pushesPaused` is true, mark*Dirty still accumulates IDs but no
    /// push task is fired — the flush happens when the pause is lifted.
    private func schedulePush() {
        guard !isStopped else { return }
        guard !pushesPaused else { return }
        guard pushTask == nil else { pendingPush = true; return }
        pushTask = Task {
            await self.runPushLoop()
        }
    }

    private func runPushLoop() async {
        defer { pushTask = nil }
        repeat {
            pendingPush = false
            await pushIfOnline()
        } while pendingPush && !Task.isCancelled
    }

    private func pushIfOnline() async {
        guard !Task.isCancelled else { return }
        guard reachability.isConnected else { return }
        await push()
    }

    private func push() async {
        // Push order matters because of Postgres FK constraints:
        //   - places/categories/tags.space_id references spaces.id → spaces must exist remotely first
        //   - images.place_id references places.id → places must exist remotely before image rows
        // Profile is independent of everything else; tags/categories have no FK from places
        // (places.tag_ids[] and group_id are unconstrained), but we still push them
        // before places for symmetry with pull.
        await pushDirtyProfile()
        await pushDirtySpaces()
        await pushDirtyTags()
        await pushDirtyCategories()
        await pushDirtyPlaces()
        await pushDirtyImages()
        await pushDeletedImages()
    }

    private func pushDirtyProfile() async {
        guard dirtyProfile else { return }
        // Drain up-front so a concurrent markProfileDirty during the awaits
        // below stays sticky for the next push, not this one.
        dirtyProfile = false
        do {
            guard let profile = try await localProfileRepo.fetch() else { return }
            try await remoteProfileRepo.updateDisplayName(profile)
            Log.debug("Remote update PROFILE display name \(profile.id)")
        } catch {
            dirtyProfile = true   // re-arm on failure
            assertNoBug(error)
            Log.error("SyncService: push profile failed: \(error)")
        }
    }

    private func pushDirtySpaces() async {
        let ids = Array(dirtySpaceIds)
        dirtySpaceIds.removeAll()
        for (index, id) in ids.enumerated() {
            guard !Task.isCancelled else { return }
            do {
                let space = try await localSpaceRepo.fetch(id)
                try await remoteSpaceRepo.upsert(space)
                Log.debug("Remote upsert SPACE \(space.name)")
            } catch DataError.notFound(_) {
                Log.debug("SyncService: dropping dirty space \(id) — no longer exists locally")
            } catch where error.isAuthUnavailable {
                // Every next space would fail the same way: keep them all for the next push
                dirtySpaceIds.formUnion(ids[index...])
                Log.warning("SyncService: push space stopped, no usable session: \(error)")
                return
            } catch {
                dirtySpaceIds.insert(id)
                assertNoBug(error)
                Log.error("SyncService: push space \(id) failed: \(error)")
            }
        }
    }

    private func pushDirtyPlaces() async {
        let ids = Array(dirtyPlaceIds)
        dirtyPlaceIds.removeAll()
        for (index, id) in ids.enumerated() {
            guard !Task.isCancelled else { return }
            do {
                let place = try await localPlaceRepo.fetch(id)
                try await remotePlaceRepo.upsert(place)
                Log.debug("Remote upsert PLACE \(place.name)")
            } catch DataError.notFound(_) {
                // No longer exists locally (e.g. rolled back) — nothing to
                // push, and retrying would never succeed. Drop it.
                Log.debug("SyncService: dropping dirty place \(id) — no longer exists locally")
            } catch where error.isAuthUnavailable {
                // Every next place would fail the same way: keep them all for the next push
                dirtyPlaceIds.formUnion(ids[index...])
                Log.warning("SyncService: push place stopped, no usable session: \(error)")
                return
            } catch {
                dirtyPlaceIds.insert(id)
                assertNoBug(error)
                Log.error("SyncService: push place \(id) failed: \(error)")
            }
        }
    }

    private func pushDirtyCategories() async {
        let ids = Array(dirtyCategoryIds)
        dirtyCategoryIds.removeAll()
        for (index, id) in ids.enumerated() {
            guard !Task.isCancelled else { return }
            do {
                let category = try await localCategoryRepo.fetch(id)
                try await remoteCategoryRepo.upsert(category)
                Log.debug("Remote upsert GROUP \(category.name)")
            } catch DataError.notFound(_) {
                Log.debug("SyncService: dropping dirty category \(id) — no longer exists locally")
            } catch where error.isAuthUnavailable {
                // Every next category would fail the same way: keep them all for the next push
                dirtyCategoryIds.formUnion(ids[index...])
                Log.warning("SyncService: push category stopped, no usable session: \(error)")
                return
            } catch {
                dirtyCategoryIds.insert(id)
                assertNoBug(error)
                Log.error("SyncService: push category \(id) failed: \(error)")
            }
        }
    }

    private func pushDirtyTags() async {
        let ids = Array(dirtyTagIds)
        dirtyTagIds.removeAll()
        for (index, id) in ids.enumerated() {
            guard !Task.isCancelled else { return }
            do {
                let tag = try await localTagRepo.fetch(id)
                try await remoteTagRepo.upsert(tag)
                Log.debug("Remote upsert TAG \(tag.name)")
            } catch DataError.notFound(_) {
                Log.debug("SyncService: dropping dirty tag \(id) — no longer exists locally")
            } catch where error.isAuthUnavailable {
                // Every next tag would fail the same way: keep them all for the next push
                dirtyTagIds.formUnion(ids[index...])
                Log.warning("SyncService: push tag stopped, no usable session: \(error)")
                return
            } catch {
                dirtyTagIds.insert(id)
                assertNoBug(error)
                Log.error("SyncService: push tag \(id) failed: \(error)")
            }
        }
    }

    private func pushDirtyImages() async {
        do {
            let refs = try await localImageRepo.fetchUnsynced()
            for ref in refs {
                guard !Task.isCancelled else { return }
                do {
                    try await remoteImageRepo.upload(imageId: ref.id,
                                                     placeId: ref.placeId,
                                                     full: ref.full,
                                                     thumbnail: ref.thumbnail)
                    try await localImageRepo.markSynced(id: ref.id)
                } catch where error.isAuthUnavailable {
                    // Still unsynced locally, picked up by the next push
                    Log.warning("SyncService: push image stopped, no usable session: \(error)")
                    return
                } catch {
                    assertNoBug(error)
                    Log.error("SyncService: push image \(ref.id) failed: \(error)")
                }
            }
        } catch {
            assertNoBug(error)
            Log.error("SyncService: fetchUnsynced failed: \(error)")
        }
    }

    private func pushDeletedImages() async {
        do {
            let pending = try await localImageRepo.fetchPendingDelete()
            for (id, placeId) in pending {
                guard !Task.isCancelled else { return }
                do {
                    try await remoteImageRepo.delete(imageId: id, placeId: placeId)
                    try await localImageRepo.hardDelete(id: id)
                } catch where error.isAuthUnavailable {
                    // Still pending delete locally, picked up by the next push
                    Log.warning("SyncService: delete image stopped, no usable session: \(error)")
                    return
                } catch {
                    assertNoBug(error)
                    Log.error("SyncService: delete image \(id) failed: \(error)")
                }
            }
        } catch {
            assertNoBug(error)
            Log.error("SyncService: fetchPendingDelete failed: \(error)")
        }
    }

    private func pull() async {
        let since = syncStatus.lastSyncedAt ?? .distantPast
        // A first-ever pull starts from an empty local store, so there's items to tombstone
        // skip soft-deleted rows entirely.
        // Next pulls must still see them to propagate deletions
        let isFirstSync = since == .distantPast
        do {
            Log.debug("PULL since \(since) ...")
            let profile = try await remoteProfileRepo.fetch(updatedAfter: since)
            let spaces = try await remoteSpaceRepo.fetch(updatedAfter: since, excludeDeleted: isFirstSync)
            let places = try await remotePlaceRepo.fetch(updatedAfter: since, excludeDeleted: isFirstSync)
            let categories = try await remoteCategoryRepo.fetch(updatedAfter: since, excludeDeleted: isFirstSync)
            let tags = try await remoteTagRepo.fetch(updatedAfter: since, excludeDeleted: isFirstSync)
            Log.debug(" > PULLED \(spaces.count) spaces, \(places.count) places, \(categories.count) categories, \(tags.count) tags")

            // Pull order matters because of local linkage:
            //   - Profile has no relationship to other tables; can be applied first.
            //   - Tags/categories/places carry a spaceId, so spaces must be upserted locally first.
            //   - PlaceRepositoryImpl resolves tag_ids / group_id by looking them up in SwiftData,
            //     so tags and categories must be upserted locally before places.
            //   - PlaceImageRecord.place is a SwiftData relationship → places must exist locally before
            //     images are inserted.
            if let profile, !dirtyProfile { try await localProfileRepo.upsert(profile) }
            
            do {
                try await localSpaceRepo.upsert(spaces, shouldSave: false)
            } catch {
                assertNoBug(error)
                Log.error("SyncService: pull upsert failed for \(spaces.count) spaces: \(error)")
                throw error
            }
            //await Task.yield()

            #if false
            for (index, space) in spaces.enumerated() {
                await yieldIfNeeded(index)
                do {
                    try await localSpaceRepo.upsert(space, shouldSave: false)
                } catch {
                    assertNoBug(error)
                    Log.error("SyncService: pull upsert failed for space \(space.id) (\(space.name)): \(error)")
                }
            }
            #endif
            try await savePulled("spaces")
            
            
            do {
                try await localTagRepo.upsert(tags, shouldSave: false)
            } catch {
                assertNoBug(error)
                Log.error("SyncService: pull upsert failed for \(tags.count) tags: \(error)")
                throw error
            }
            #if false
            for (index, tag) in tags.enumerated() {
                await yieldIfNeeded(index)
                do {
                    // Pulled rows aren't necessarily in the currently active
                    // so the tag's own spaceId (from the remote row) must drive the insert branch
                    // instead of SpaceContext.currentSpaceId.
                    // SupabaseTagDTO.toDomain() always populates this from a non-optional column, so it's never nil here.
                    guard let spaceId = tag.spaceId else {
                        Log.error("SyncService: pulled tag \(tag.id) has no spaceId — dropping")
                        continue
                    }
                    try await upsertTagInSpace(tag, spaceId: spaceId, shouldSave: false)
                } catch {
                    assertNoBug(error)
                    Log.error("SyncService: pull upsert failed for tag \(tag.id) (\(tag.name)): \(error)")
                }
            }
            #endif
            try await savePulled("tags")
            
            
            do {
                try await localCategoryRepo.upsert(categories, shouldSave: false)
            } catch {
                assertNoBug(error)
                Log.error("SyncService: pull upsert failed for \(categories.count) categories: \(error)")
                throw error
            }
            #if false
            for (index, category) in categories.enumerated() {
                await yieldIfNeeded(index)
                do {
                    guard let spaceId = category.spaceId else {
                        Log.error("SyncService: pulled category \(category.id) has no spaceId — dropping")
                        continue
                    }
                    try await upsertCategoryInSpace(category, spaceId: spaceId, shouldSave: false)
                } catch {
                    assertNoBug(error)
                    Log.error("SyncService: pull upsert failed for category \(category.id) (\(category.name)): \(error)")
                }
            }
            #endif
            try await savePulled("categories")
            
            do {
                try await localPlaceRepo.upsert(places, shouldSave: false)
            } catch {
                assertNoBug(error)
                Log.error("SyncService: pull upsert failed for \(places.count) places: \(error)")
                throw error
            }
            for place in places where place.isActive {
                // A place synced down without an address (e.g. created offline on another device)
                // gets backfilled here rather than waiting for it to be displayed.
                addressBackfillService?.backfillIfNeeded(place)
            }
            
            #if false
            for (index, place) in places.enumerated() {
                await yieldIfNeeded(index)
                do {
                    guard let spaceId = place.spaceId else {
                        Log.error("SyncService: pulled place \(place.id) has no spaceId — dropping")
                        continue
                    }
                    try await upsertPlaceInSpace(place, spaceId: spaceId, shouldSave: false)
                    // A place synced down without an address (e.g. created offline on
                    // another device) gets backfilled here rather than waiting for it
                    // to be displayed.
                    addressBackfillService?.backfillIfNeeded(place)
                } catch {
                    assertNoBug(error)
                    Log.error("SyncService: pull upsert failed for place \(place.id) (\(place.name)): \(error)")
                }
            }
            #endif
            try await savePulled("places")

            // lazy PlaceImageLoader: this doesn't download bytes anymore, only inserts metadata stubs.
            await pullImages(since: since)

            syncStatus.lastSyncedAt = Date()
            Log.debug("Set last sync at \(syncStatus.lastSyncedAt!)")
            userDefaults.set(syncStatus.lastSyncedAt, forKey: DropinApp.userDefaultsKeys.lastSyncedAt)
        } catch {
            // Unsaved pulled changes are dropped: they'd be saved by the next unrelated save
            await rollbackContext()
            assertNoBug(error)
            Log.error("SyncService: pull failed: \(error)")
        }
    }
    
    /// One save per pulled table. A failure stops the pull: lastSyncedAt isn't moved, the next pull starts over
    private func savePulled(_ table: String) async throws {
        do {
            try await saveContext()
        } catch {
            Log.error("SyncService: pull save failed for \(table): \(error)")
            throw error
        }
    }

    /// Inserts metadata-only stubs for newly discovered remote images. Binary data
    /// (thumbnail + full) is fetched lazily on demand by GetPlaceThumbnails / GetPlaceImage.
    private func pullImages(since: Date) async {
        do {
            let remoteRefs = try await remoteImageRepo.fetch(createdAfter: since)
            for ref in remoteRefs {
                do {
                    let knownIds = try await localImageRepo.localImageIds(placeId: ref.placeId)
                    if knownIds.contains(ref.id) { continue }
                    try await localImageRepo.insertSynced(id: ref.id, placeId: ref.placeId)
                } catch {
                    assertNoBug(error)
                    Log.error("SyncService: pull image \(ref.id) failed: \(error)")
                }
            }
        } catch {
            assertNoBug(error)
            Log.error("SyncService: pullImages failed: \(error)")
        }
    }
}
