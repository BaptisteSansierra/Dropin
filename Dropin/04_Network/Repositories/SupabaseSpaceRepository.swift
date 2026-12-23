//
//  SupabaseSpaceRepository.swift
//  Dropin

import Supabase
import Foundation

final class SupabaseSpaceRepository: RemoteSpaceRepository {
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

    func upsert(_ space: Space) async throws {
        _ = try await auth.requireUserId()
        let dto = SupabaseSpaceDTO(from: space)
        if space.isActive {
            try await client.from("spaces").upsert(dto, onConflict: "id").execute()
        } else {
            // Deletion: update only. A space deleted before it ever reached the server
            try await client.from("spaces").update(dto).eq("id", value: dto.id).execute()
        }
    }

    func fetch(updatedAfter date: Date, excludeDeleted: Bool) async throws -> [Space] {
        _ = try await auth.requireUserId()
        let dateStr = Self.dateFormatter.string(from: date)
        let dtos: [SupabaseSpaceDTO] = try await SupabasePaginator.fetchAll { from, to in
            var query = client
                .from("spaces")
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
