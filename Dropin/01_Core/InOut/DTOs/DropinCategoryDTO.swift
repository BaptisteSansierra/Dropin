//
//  DropinCategoryDTO.swift
//  Dropin
//
//  Created by baptiste sansierra on 29/10/26.
//

import Foundation

/// .dropin wire format for a category.
/// `id` is a file-local reference (used by DropinPlaceDTO.categoryId), never persisted as is.
struct DropinCategoryDTO: Codable, Sendable {

    let id: UUID
    var name: String
    var icon: Icon
    var color: String
    // Optional metadata, only exported on demand (guest data)
    var createdAt: Date?
    var importedAt: Date?
    var importSrc: ImportSource?

    /// `metadata`: exports createdAt, importedAt, importSrc
    init(_ category: Category, metadata: Bool = false) {
        self.id = category.id
        self.name = category.name
        self.icon = category.icon
        self.color = category.color
        if metadata {
            self.createdAt = category.createdAt
            self.importedAt = category.importedAt
            self.importSrc = category.importSrc
        }
    }

    /// Creates a new domain category: fresh id, `createdAt` from the file else `importDate`, `updatedAt` = `importDate`.
    /// `stampImported`: importedAt / importSrc = `importDate` / .dropin, else taken from the file
    func toDomain(importDate: Date, stampImported: Bool = true) -> Category {
        Category(id: UUID(),
                 name: name,
                 color: color,
                 icon: icon,
                 createdAt: createdAt ?? importDate,
                 updatedAt: importDate,
                 deletedAt: nil,
                 importedAt: stampImported ? importDate : importedAt,
                 importSrc: stampImported ? .dropin : importSrc)
    }
}
