//
//  DropinTagDTO.swift
//  Dropin
//
//  Created by baptiste sansierra on 29/10/26.
//

import Foundation

/// .dropin wire format for a tag.
/// `id` is a file-local reference (used by DropinPlaceDTO.tagIds), never persisted as is.
struct DropinTagDTO: Codable, Sendable {

    let id: UUID
    var name: String
    var color: String
    // Optional metadata, only exported on demand (guest data)
    var createdAt: Date?
    var importedAt: Date?
    var importSrc: ImportSource?

    /// `metadata`: exports createdAt, importedAt, importSrc
    init(_ tag: Tag, metadata: Bool = false) {
        self.id = tag.id
        self.name = tag.name
        self.color = tag.color
        if metadata {
            self.createdAt = tag.createdAt
            self.importedAt = tag.importedAt
            self.importSrc = tag.importSrc
        }
    }

    /// Creates a new domain tag: fresh id, `createdAt` from the file else `importDate`, `updatedAt` = `importDate`.
    /// `stampImported`: importedAt / importSrc = `importDate` / .dropin, else taken from the file
    func toDomain(importDate: Date, stampImported: Bool = true) -> Tag {
        Tag(id: UUID(),
            name: name,
            color: color,
            createdAt: createdAt ?? importDate,
            updatedAt: importDate,
            deletedAt: nil,
            importedAt: stampImported ? importDate : importedAt,
            importSrc: stampImported ? .dropin : importSrc)
    }
}
