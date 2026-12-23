//
//  SupabaseTagRepository.swift
//  Dropin

import Supabase
import Foundation

final class SupabaseTagRepository: RemoteTagRepository {
    private let client: SupabaseClient
    private let auth: any AuthServiceProtocol

    /// Immutable after init; `.string(from:)` is documented thread-safe by Apple.
    nonisolated(unsafe) private static let dateFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    init(client: SupabaseClient, auth: any AuthServiceProtocol) {
        self.client = client
        self.auth = auth
    }

    func upsert(_ tag: Tag) async throws {
        let userId = try await auth.requireUserId()
        let dto = SupabaseTagDTO(from: tag, userId: userId)
        if tag.isActive {
            try await client.from("tags").upsert(dto, onConflict: "id").execute()
        } else {
            // Deletion: update only. A tag deleted before it ever reached the server
            try await client.from("tags").update(dto).eq("id", value: dto.id).execute()
        }
    }

    func fetch(updatedAfter date: Date, excludeDeleted: Bool) async throws -> [Tag] {
        _ = try await auth.requireUserId()
        let dateStr = Self.dateFormatter.string(from: date)
        let dtos: [SupabaseTagDTO] = try await SupabasePaginator.fetchAll { from, to in
            var query = client
                .from("tags")
                .select()
                .gte("updated_at", value: dateStr)
            if excludeDeleted {
                query = query.is("deleted_at", value: nil)
            }
            return query
                .order("id")
                .range(from: from, to: to)
        }
        return dtos.map { $0.toDomain() }
    }
}
